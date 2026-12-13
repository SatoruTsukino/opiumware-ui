import AppKit
import Darwin
import Foundation
import zlib

final class OpiumwareMCPTransport: @unchecked Sendable {
    private var process: Process?
    private var hostProcess: Process?
    private var stdinPipe: Pipe?
    private var stdoutPipe: Pipe?
    private let queue = DispatchQueue(label: "com.satorutsukino.opiumware-ui.mcp")
    private var nextID: Int = 1
    private var buffer = Data()
    private var pending: [Int: CheckedContinuation<[String: Any], Error>] = [:]
    private var initialized = false
    private var startingTask: Task<Void, Error>?

    private(set) var supportedTools: Set<String> = []

    private static var binaryPath: String {
        "/Applications/Opiumware.app/Contents/MacOS/OpiumwareUIV3"
    }

    private static var noGUIShimPath: String? {
        if let res = Bundle.main.resourceURL?.appendingPathComponent("libNoGUI.dylib").path,
           FileManager.default.fileExists(atPath: res) {
            return res
        }
        return nil
    }

    func callTool(name: String, arguments: [String: Any]) async throws -> [String: Any] {
        try await ensureStarted()
        let response = try await sendRequest(method: "tools/call", params: [
            "name": name,
            "arguments": arguments
        ])
        if let errObj = response["error"] as? [String: Any],
           let msg = errObj["message"] as? String {
            throw NSError(domain: "OpiumwareMCP", code: -1, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        guard let result = response["result"] as? [String: Any] else {
            return response
        }
        if let content = result["content"] as? [[String: Any]],
           let firstText = content.first?["text"] as? String {
            if let isErr = result["isError"] as? Bool, isErr {
                throw NSError(domain: "OpiumwareMCP", code: -2, userInfo: [NSLocalizedDescriptionKey: firstText])
            }
            if let data = firstText.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return json
            }
            return ["text": firstText]
        }
        return result
    }

    func resetMCP() {
        queue.sync {
            initialized = false
            startingTask = nil
            if process?.isRunning == true {
                process?.terminate()
            }
            process = nil
            stdinPipe = nil
            stdoutPipe = nil
        }
    }

    func stop() {
        resetMCP()
        queue.sync {
            if hostProcess?.isRunning == true {
                hostProcess?.terminate()
            }
            hostProcess = nil
        }
    }

    private func ensureStarted() async throws {
        let existingTask: Task<Void, Error>? = queue.sync {
            if process != nil && (process?.isRunning ?? false) && initialized {
                return nil
            }
            if let t = startingTask {
                return t
            }
            let t = Task {
                try await self.performStart()
            }
            startingTask = t
            return t
        }
        guard let task = existingTask else { return }
        do {
            try await task.value
            queue.sync { startingTask = nil }
        } catch {
            queue.sync { startingTask = nil }
            throw error
        }
    }

    private func performStart() async throws {
        guard FileManager.default.fileExists(atPath: Self.binaryPath) else {
            throw NSError(domain: "OpiumwareMCP", code: -404, userInfo: [NSLocalizedDescriptionKey: "Opiumware.app not found in /Applications (needed for Inspection)"])
        }

        let needsHost: Bool = queue.sync {
            hostProcess == nil || !(hostProcess?.isRunning ?? false)
        }
        if needsHost {
            let externalRunning = await MainActor.run {
                NSWorkspace.shared.runningApplications.contains {
                    $0.bundleIdentifier == "com.opiumware.ui"
                }
            }
            if !externalRunning {
                queue.sync {
                    let host = Process()
                    host.executableURL = URL(fileURLWithPath: Self.binaryPath)
                    if let shimPath = Self.noGUIShimPath {
                        var env = ProcessInfo.processInfo.environment
                        env["DYLD_INSERT_LIBRARIES"] = shimPath
                        host.environment = env
                    }
                    host.standardOutput = FileHandle.nullDevice
                    host.standardError = FileHandle.nullDevice
                    try? host.run()
                    self.hostProcess = host
                }
                try? await Task.sleep(nanoseconds: 1_600_000_000)
            }
        }

        queue.sync {
            if process?.isRunning == true {
                process?.terminate()
            }
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: Self.binaryPath)
            proc.arguments = ["--mcp"]
            let inPipe = Pipe()
            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardInput = inPipe
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let chunk = handle.availableData
                guard !chunk.isEmpty, let self else { return }
                self.queue.async {
                    self.handleStdout(chunk)
                }
            }
            proc.terminationHandler = { [weak self] _ in
                self?.queue.async {
                    self?.initialized = false
                    let all = self?.pending ?? [:]
                    self?.pending.removeAll()
                    for (_, cont) in all {
                        cont.resume(throwing: NSError(domain: "OpiumwareMCP", code: -3, userInfo: [NSLocalizedDescriptionKey: "MCP process terminated"]))
                    }
                }
            }

            do {
                try proc.run()
                self.process = proc
                self.stdinPipe = inPipe
                self.stdoutPipe = outPipe
                self.buffer.removeAll()
                self.initialized = false
            } catch {
                self.process = nil
            }
        }

        _ = try await sendRequest(method: "initialize", params: [
            "protocolVersion": "2024-11-05",
            "capabilities": [:],
            "clientInfo": ["name": "Copiumware", "version": "1.0.0"]
        ])
        sendNotification(method: "notifications/initialized", params: [:])
        if let listResp = try? await sendRequest(method: "tools/list", params: [:]),
           let res = listResp["result"] as? [String: Any],
           let tools = res["tools"] as? [[String: Any]] {
            let names = Set(tools.compactMap { $0["name"] as? String })
            queue.sync { self.supportedTools = names }
        }
        queue.sync { initialized = true }
    }

    private func sendNotification(method: String, params: [String: Any]) {
        let payload: [String: Any] = ["jsonrpc": "2.0", "method": method, "params": params]
        guard var data = try? JSONSerialization.data(withJSONObject: payload) else { return }
        data.append(0x0A)
        queue.async {
            try? self.stdinPipe?.fileHandleForWriting.write(contentsOf: data)
        }
    }

    private func sendRequest(method: String, params: [String: Any]) async throws -> [String: Any] {
        try await withCheckedThrowingContinuation { cont in
            queue.async {
                let id = self.nextID
                self.nextID += 1
                let payload: [String: Any] = [
                    "jsonrpc": "2.0",
                    "id": id,
                    "method": method,
                    "params": params
                ]
                guard var data = try? JSONSerialization.data(withJSONObject: payload),
                      let writer = self.stdinPipe?.fileHandleForWriting else {
                    cont.resume(throwing: NSError(domain: "OpiumwareMCP", code: -4, userInfo: [NSLocalizedDescriptionKey: "MCP stdin unavailable"]))
                    return
                }
                data.append(0x0A)
                self.pending[id] = cont
                do {
                    try writer.write(contentsOf: data)
                } catch {
                    self.pending.removeValue(forKey: id)
                    cont.resume(throwing: error)
                }
            }
        }
    }

    private func handleStdout(_ chunk: Data) {
        buffer.append(chunk)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let lineData = buffer.subdata(in: 0..<newline)
            buffer.removeSubrange(0...newline)
            guard !lineData.isEmpty,
                  let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let id = obj["id"] as? Int,
                  let cont = pending.removeValue(forKey: id) else { continue }
            cont.resume(returning: obj)
        }
    }
}

@MainActor
final class OpiumwareBridge {
    static let shared = OpiumwareBridge()
    private let mcp = OpiumwareMCPTransport()
    private var hookedPorts: Set<Int> = []
    private var autoHookTask: Task<Void, Never>?
    private var launchedAccountByPID: [Int32: SavedRobloxAccount] = [:]
    private init() {}

    func launchNewInstance(for account: SavedRobloxAccount?, placeID: String?, state: AppState) {
        let existingPIDs = Set(
            NSWorkspace.shared.runningApplications
                .filter { ($0.localizedName ?? "").localizedCaseInsensitiveContains("Roblox") }
                .map(\.processIdentifier)
        )
        let acctLabel = account.map { "@\($0.Username)" } ?? "current account"
        let cleanPlace = (placeID ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        Task {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            if !cleanPlace.isEmpty, cleanPlace.allSatisfy(\.isNumber) {
                proc.arguments = ["-n", "-a", "/Applications/Roblox.app", "roblox://placeId=\(cleanPlace)"]
            } else {
                proc.arguments = ["-n", "/Applications/Roblox.app"]
            }
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            do {
                try proc.run()
                proc.waitUntilExit()
                state.showBanner("Launching new instance (\(acctLabel))...")
                state.appendLog(.info, "Launching new Roblox instance for \(acctLabel)")
            } catch {
                state.showBanner("Launch failed: \(error.localizedDescription)")
                return
            }

            // Wait up to 4s for the new RobloxPlayer PID so we bind it to the selected account
            for _ in 0..<8 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                let current = NSWorkspace.shared.runningApplications
                    .filter { ($0.localizedName ?? "").localizedCaseInsensitiveContains("Roblox") }
                if let newApp = current.first(where: { !existingPIDs.contains($0.processIdentifier) }) {
                    if let account {
                        launchedAccountByPID[newApp.processIdentifier] = account
                    }
                    state.appendLog(.info, "Bound new instance PID \(newApp.processIdentifier) to \(acctLabel)")
                    break
                }
            }
            probeAllPorts(state: state)
        }
    }

    func startAutoHookMonitor(state: AppState) {
        autoHookTask?.cancel()
        autoHookTask = Task { [weak state] in
            while !Task.isCancelled {
                if let state {
                    probeAllPorts(state: state, autoExecOnNew: true)
                }
                try? await Task.sleep(nanoseconds: 2_500_000_000)
            }
        }
    }

    func execute(source: String, state: AppState) {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            state.showBanner("Nothing to execute")
            return
        }

        let targetPorts: [Int]
        if state.executeOnAllConnected {
            let connected = state.clients.filter(\.isConnected).map(\.port)
            targetPorts = connected.isEmpty ? Array(8390...8420) : connected
        } else {
            let selected = state.clients.filter { $0.isSelected && $0.isConnected }.map(\.port)
            targetPorts = selected.isEmpty ? [state.executorPort] : selected
        }

        let payload = "OpiumwareScript " + trimmed
        let executeAll = state.executeOnAllConnected
        Task {
            var executedPorts: [Int] = []
            var lastError: String?

            for portInt in targetPorts {
                let res = await Task.detached(priority: .userInitiated) {
                    Self.sendOpiumwarePayload(payload, port: portInt)
                }.value
                switch res {
                case .success(let compressedBytes):
                    executedPorts.append(portInt)
                    state.appendLog(.info, "Executed on :\(portInt) (\(compressedBytes) bytes)")
                    if !executeAll && state.clients.filter({ $0.isSelected && $0.isConnected }).isEmpty {
                        break
                    }
                case .failure(let err):
                    lastError = err.localizedDescription
                    state.appendLog(.warning, "Port :\(portInt): \(err.localizedDescription)")
                }
            }

            if !executedPorts.isEmpty {
                let summary = executedPorts.map { ":\($0)" }.joined(separator: ", ")
                state.showBanner("Executed on \(summary)")
            } else {
                let msg = lastError ?? "Failed to connect on all ports"
                state.appendLog(.error, "Execute failed: \(msg)")
                state.showBanner("Execute failed: \(msg)")
            }
        }
    }

    nonisolated static func zlibDeflate(_ data: Data) -> Data? {
        guard !data.isEmpty else { return Data([0x78, 0x9C, 0x03, 0x00, 0x00, 0x00, 0x00, 0x01]) }
        var stream = z_stream()
        guard deflateInit_(&stream, Z_DEFAULT_COMPRESSION, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else {
            return nil
        }
        defer { deflateEnd(&stream) }

        var out = Data()
        let chunkSize = 16_384
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        let status: Int32 = data.withUnsafeBytes { rawPtr in
            guard let base = rawPtr.bindMemory(to: Bytef.self).baseAddress else { return Z_DATA_ERROR }
            stream.next_in = UnsafeMutablePointer(mutating: base)
            stream.avail_in = uInt(data.count)
            repeat {
                let rc: Int32 = buffer.withUnsafeMutableBytes { outRaw in
                    stream.next_out = outRaw.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(chunkSize)
                    return deflate(&stream, Z_FINISH)
                }
                if rc == Z_STREAM_ERROR { return rc }
                let have = chunkSize - Int(stream.avail_out)
                if have > 0 { out.append(buffer, count: have) }
            } while stream.avail_out == 0
            return Z_STREAM_END
        }
        return status == Z_STREAM_END ? out : nil
    }

    nonisolated static func sendOpiumwarePayload(_ code: String, port: Int) -> Result<Int, Error> {
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else {
            return .failure(NSError(domain: "OpiumwareTCP", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: String(cString: strerror(errno))]))
        }
        defer { Darwin.close(fd) }

        var tv = timeval(tv_sec: 1, tv_usec: 500_000)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(UInt16(port).bigEndian)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")

        let connRes = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard connRes == 0 else {
            return .failure(NSError(domain: "OpiumwareTCP", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: "Failed to connect on :\(port) (\(String(cString: strerror(errno))))"]))
        }

        if code == "NULL" {
            return .success(0)
        }

        guard let compressed = zlibDeflate(Data(code.utf8)) else {
            return .failure(NSError(domain: "OpiumwareTCP", code: -2, userInfo: [NSLocalizedDescriptionKey: "Zlib compression failed"]))
        }

        let sent = compressed.withUnsafeBytes { rawPtr -> Int in
            guard let base = rawPtr.baseAddress else { return -1 }
            var total = 0
            while total < compressed.count {
                let n = Darwin.send(fd, base.advanced(by: total), compressed.count - total, 0)
                if n <= 0 { return -1 }
                total += n
            }
            return total
        }
        guard sent == compressed.count else {
            return .failure(NSError(domain: "OpiumwareTCP", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: "Write failed on :\(port)"]))
        }
        return .success(compressed.count)
    }

    func executeClipboard(state: AppState) {
        guard let clip = NSPasteboard.general.string(forType: .string), !clip.isEmpty else {
            state.showBanner("Clipboard is empty")
            return
        }
        execute(source: clip, state: state)
    }

    func probePort(state: AppState) {
        probeAllPorts(state: state)
    }

    func stopMCP(state: AppState) {
        mcp.stop()
        state.appendLog(.info, "MCP server stopped")
        state.showBanner("MCP server stopped")
    }

    static var copiumwareMCPCommand: String {
        let installed = "/Applications/Copiumware.app/Contents/MacOS/Copiumware"
        if FileManager.default.fileExists(atPath: installed) { return installed }
        return Bundle.main.executableURL?.path ?? installed
    }

    static var copiumwareMCPConfigJSON: String {
        """
        {
          "mcpServers": {
            "copiumware": {
              "command": "\(copiumwareMCPCommand)",
              "args": ["--mcp"]
            }
          }
        }
        """
    }

    func installAgentMCPConfig(state: AppState) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [
            home.appendingPathComponent(".gemini/antigravity/mcp_config.json"),
            home.appendingPathComponent(".cursor/mcp.json"),
            home.appendingPathComponent("Library/Application Support/Claude/claude_desktop_config.json")
        ]
        var updated: [String] = []
        let entry: [String: Any] = ["command": Self.copiumwareMCPCommand, "args": ["--mcp"]]

        for url in candidates {
            let parent = url.deletingLastPathComponent()
            guard FileManager.default.fileExists(atPath: parent.path) else { continue }
            var root: [String: Any] = [:]
            if let data = try? Data(contentsOf: url),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                root = obj
            }
            var servers = root["mcpServers"] as? [String: Any] ?? [:]
            servers["copiumware"] = entry
            root["mcpServers"] = servers
            if let out = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys]) {
                let resolved = url.resolvingSymlinksInPath()
                if (try? out.write(to: resolved, options: .atomic)) != nil {
                    updated.append(url.lastPathComponent)
                }
            }
        }

        if updated.isEmpty {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(Self.copiumwareMCPConfigJSON, forType: .string)
            state.showBanner("Copied MCP JSON (no agent config dir found)")
        } else {
            state.appendLog(.info, "Connected Copiumware MCP to \(updated.joined(separator: ", "))")
            state.showBanner("Connected MCP → \(updated.joined(separator: ", "))")
        }
    }

    func testCopiumwareMCP(state: AppState, completion: @escaping @MainActor (String) -> Void) {
        let bin = Self.copiumwareMCPCommand
        Task.detached(priority: .userInitiated) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: bin)
            proc.arguments = ["--mcp"]
            let inPipe = Pipe()
            let outPipe = Pipe()
            proc.standardInput = inPipe
            proc.standardOutput = outPipe
            proc.standardError = FileHandle.nullDevice
            do {
                try proc.run()
                let initReq = "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"protocolVersion\":\"2024-11-05\",\"capabilities\":{},\"clientInfo\":{\"name\":\"self-test\",\"version\":\"1.0\"}}}\n{\"jsonrpc\":\"2.0\",\"method\":\"notifications/initialized\",\"params\":{}}\n{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/list\",\"params\":{}}\n"
                if let d = initReq.data(using: .utf8) {
                    inPipe.fileHandleForWriting.write(d)
                }
                try? inPipe.fileHandleForWriting.close()
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                let outStr = String(data: outData, encoding: .utf8) ?? ""
                let ok = outStr.contains("\"execute_script\"") && outStr.contains("\"copiumware_status\"")
                await MainActor.run {
                    if ok {
                        state.appendLog(.info, "Copiumware MCP self-test passed (4 tools ready)")
                        completion("Ready · 4 tools")
                    } else {
                        completion("Failed")
                    }
                }
            } catch {
                await MainActor.run { completion("Error") }
            }
        }
    }

    func probeAllPorts(state: AppState, autoExecOnNew: Bool = false) {
        let robloxApps = NSWorkspace.shared.runningApplications.filter {
            ($0.localizedName ?? "").localizedCaseInsensitiveContains("Roblox")
        }
        Task {
            let scanned = await Task.detached(priority: .utility) {
                Self.scanListeningExecutorPorts()
            }.value
            let accountByPID = await Task.detached(priority: .utility) {
                Self.resolveAccountNames()
            }.value

            var portPIDs: [(port: Int, pid: Int32?)] = scanned.sorted(by: { $0.port < $1.port })
            var seenPorts = Set(portPIDs.map(\.port))
            let tcpOpenPorts = await Task.detached(priority: .utility) {
                (8390...8420).filter { port in
                    if case .success = Self.sendOpiumwarePayload("NULL", port: port) { return true }
                    return false
                }
            }.value
            for p in tcpOpenPorts where seenPorts.insert(p).inserted {
                portPIDs.append((p, nil))
            }
            portPIDs.sort { $0.port < $1.port }

            var nextClients: [ExecutorClient] = []
            for (idx, item) in portPIDs.enumerated() {
                let existing = state.clients.first(where: { $0.port == item.port })
                let pid = item.pid ?? (idx < robloxApps.count ? robloxApps[idx].processIdentifier : nil)
                let logAcct = pid.flatMap { accountByPID[$0] } ?? accountByPID[0]
                let matchedSaved: SavedRobloxAccount? = {
                    if let pid, let bound = launchedAccountByPID[pid] {
                        return bound
                    }
                    if let logAcct {
                        if let exact = state.savedAccounts.first(where: { $0.Username.caseInsensitiveCompare(logAcct) == .orderedSame }) {
                            return exact
                        }
                    }
                    if idx == 0, let sel = state.savedAccounts.first(where: { $0.UserID == state.selectedAccountID }) {
                        return sel
                    }
                    return idx < state.savedAccounts.count ? state.savedAccounts[idx] : nil
                }()
                let acct = logAcct ?? matchedSaved?.Username
                let disp = matchedSaved?.DisplayName
                let avatar = matchedSaved?.AvatarURL
                let label: String
                if let disp, !disp.isEmpty {
                    label = disp
                } else if let acct, !acct.isEmpty {
                    label = "@\(acct)"
                } else if let pid {
                    label = "RobloxPlayer (\(pid))"
                } else {
                    label = "Client :\(item.port)"
                }
                nextClients.append(ExecutorClient(
                    port: item.port,
                    name: label,
                    accountName: acct,
                    displayName: disp,
                    avatarURL: avatar,
                    pid: pid,
                    placeID: existing?.placeID,
                    isConnected: true,
                    isSelected: existing?.isSelected ?? (idx == 0)
                ))
            }

            let activePortSet = Set(portPIDs.map(\.port))
            hookedPorts.formIntersection(activePortSet)
            let newlyHooked = activePortSet.subtracting(hookedPorts).sorted()
            if !newlyHooked.isEmpty {
                hookedPorts.formUnion(newlyHooked)
                for p in newlyHooked {
                    state.appendLog(.info, "Attached via Opiumware on :\(p)")
                }
            }

            if nextClients.isEmpty {
                nextClients = [ExecutorClient(
                    port: state.executorPort,
                    name: "RobloxPlayer",
                    pid: robloxApps.first?.processIdentifier,
                    placeID: nil,
                    isConnected: false,
                    isSelected: true
                )]
            }

            state.clients = nextClients
            state.isAttached = !activePortSet.isEmpty
            if let firstConnected = nextClients.first(where: \.isConnected) {
                if !activePortSet.contains(state.executorPort) {
                    state.executorPort = firstConnected.port
                }
                if !state.inspectionConnected && !state.inspectionConnecting {
                    state.inspectionPort = firstConnected.port
                }
                state.attachedClientName = firstConnected.name
            } else {
                state.attachedClientName = "Not Attached"
            }

            if activePortSet.isEmpty || !activePortSet.contains(state.inspectionPort) {
                if state.inspectionConnected {
                    state.inspectionPollTask?.cancel()
                    state.inspectionPollTask = nil
                    state.inspectionNodes = []
                    state.inspectionProperties = []
                    state.selectedInspectionNode = nil
                    state.appendLog(.info, "Inspection disconnected (Roblox closed)")
                }
                state.inspectionConnected = false
                state.inspectionConnecting = false
                state.inspectionStatusText = "Disconnected"
            }
        }
    }

    nonisolated private static func scanListeningExecutorPorts() -> [(port: Int, pid: Int32?)] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        proc.arguments = ["-iTCP:8390-8420", "-sTCP:LISTEN", "-P", "-n", "-F", "pn"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        guard (try? proc.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard let output = String(data: data, encoding: .utf8) else { return [] }

        var results: [(port: Int, pid: Int32?)] = []
        var currentPID: Int32?
        for line in output.split(separator: "\n") {
            if line.hasPrefix("p"), let pid = Int32(line.dropFirst()) {
                currentPID = pid
            } else if line.hasPrefix("n"), let colon = line.lastIndex(of: ":") {
                let portStr = line[line.index(after: colon)...]
                if let port = Int(portStr), (8390...8420).contains(port) {
                    results.append((port, currentPID))
                }
            }
        }
        return results
    }

    nonisolated private static func resolveAccountNames() -> [Int32: String] {
        var map: [Int32: String] = [:]
        let home = FileManager.default.homeDirectoryForCurrentUser

        // Fallback default account from ~/Opiumware/account.json
        let acctURL = home.appendingPathComponent("Opiumware/account.json")
        if let data = try? Data(contentsOf: acctURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let user = (json["username"] as? String) ?? (json["Username"] as? String) ?? (json["name"] as? String), !user.isEmpty {
                map[0] = user
            }
        }

        // Per-PID Roblox logs in ~/Library/Logs/Roblox/
        let logsDir = home.appendingPathComponent("Library/Logs/Roblox")
        if let files = try? FileManager.default.contentsOfDirectory(at: logsDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) {
            let recent = files
                .filter { $0.pathExtension == "log" }
                .sorted {
                    let d1 = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    let d2 = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    return d1 > d2
                }
                .prefix(8)
            for url in recent {
                guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
                var pid: Int32?
                var user: String?
                for line in text.split(separator: "\n").prefix(120) {
                    let s = String(line)
                    if pid == nil, let r = s.range(of: "PID=") {
                        let tail = s[r.upperBound...].prefix { $0.isNumber }
                        pid = Int32(tail)
                    }
                    if user == nil, let r = s.range(of: "\"UserName\":\"") {
                        let tail = s[r.upperBound...]
                        if let end = tail.firstIndex(of: "\"") { user = String(tail[..<end]) }
                    } else if user == nil, let r = s.range(of: "PlayerName:") {
                        let tail = s[r.upperBound...].trimmingCharacters(in: .whitespaces)
                        if let first = tail.split(separator: " ").first { user = String(first) }
                    }
                }
                if let pid, let user, !user.isEmpty { map[pid] = user }
            }
        }
        return map
    }

    // MARK: - Script Library (ScriptBlox + Rscripts)

    func fetchLibraryScripts(query: String, source: String, sort: String, state: AppState) {
        state.libraryLoading = true
        state.libraryError = nil
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        Task {
            var collected: [LibraryScript] = []
            var errors: [String] = []

            if source == "All" || source == "ScriptBlox" {
                do {
                    let sb = try await Self.fetchScriptBlox(query: trimmed)
                    collected.append(contentsOf: sb)
                } catch {
                    errors.append("ScriptBlox: \(error.localizedDescription)")
                }
            }

            if source == "All" || source == "Rscripts" {
                do {
                    let rs = try await Self.fetchRscripts(query: trimmed)
                    collected.append(contentsOf: rs)
                } catch {
                    errors.append("Rscripts: \(error.localizedDescription)")
                }
            }

            if sort == "Most Viewed" {
                collected.sort { $0.views > $1.views }
            }

            state.libraryScripts = collected
            state.libraryLoading = false
            if collected.isEmpty && !errors.isEmpty {
                state.libraryError = errors.joined(separator: " · ")
            }
        }
    }

    func resolveLibraryCode(_ item: LibraryScript) async -> String {
        if let code = item.code, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return code
        }
        if item.source == "ScriptBlox", !item.slug.isEmpty,
           let encoded = item.slug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
           let url = URL(string: "https://scriptblox.com/api/script/\(encoded)") {
            var req = URLRequest(url: url, timeoutInterval: 10)
            req.setValue("OpiumwareUI/1.0", forHTTPHeaderField: "User-Agent")
            if let (data, _) = try? await URLSession.shared.data(for: req),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let scriptObj = json["script"] as? [String: Any],
               let code = scriptObj["script"] as? String {
                return code
            }
        }
        if let raw = item.rawURL, let url = URL(string: raw) {
            var req = URLRequest(url: url, timeoutInterval: 10)
            req.setValue("OpiumwareUI/1.0", forHTTPHeaderField: "User-Agent")
            if let (data, _) = try? await URLSession.shared.data(for: req),
               let text = String(data: data, encoding: .utf8), !text.isEmpty {
                return text
            }
        }
        return "-- Failed to fetch script source for \(item.name)"
    }

    nonisolated private static func fetchScriptBlox(query: String) async throws -> [LibraryScript] {
        let urlStr: String
        if query.isEmpty {
            urlStr = "https://scriptblox.com/api/script/fetch?page=1"
        } else {
            let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
            urlStr = "https://scriptblox.com/api/script/search?q=\(q)&page=1"
        }
        guard let url = URL(string: urlStr) else { return [] }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("OpiumwareUI/1.0", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = root["result"] as? [String: Any],
              let arr = result["scripts"] as? [[String: Any]] else { return [] }

        return arr.compactMap { obj in
            guard let id = obj["_id"] as? String,
                  let title = obj["title"] as? String else { return nil }
            let gameObj = obj["game"] as? [String: Any]
            let gameName = (gameObj?["name"] as? String) ?? "Universal"
            let views = obj["views"] as? Int ?? 0
            let verified = obj["verified"] as? Bool ?? false
            let hasKey = obj["key"] as? Bool ?? false
            let isUniversal = obj["isUniversal"] as? Bool ?? false
            let slug = obj["slug"] as? String ?? ""
            let code = obj["script"] as? String
            var tags: [String] = []
            if !hasKey { tags.append("Keyless") }
            if isUniversal { tags.append("Universal") }
            if verified { tags.append("Verified") }
            if tags.isEmpty { tags.append("ScriptBlox") }
            return LibraryScript(
                id: "sb-\(id)",
                name: title,
                game: gameName,
                views: views,
                viewsText: formatViews(views),
                tags: tags,
                source: "ScriptBlox",
                slug: slug,
                rawURL: nil,
                code: code
            )
        }
    }

    nonisolated private static func fetchRscripts(query: String) async throws -> [LibraryScript] {
        var urlStr = "https://rscripts.net/api/v2/scripts?page=1&orderBy=date&sort=desc"
        if !query.isEmpty {
            let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
            urlStr += "&q=\(q)"
        }
        guard let url = URL(string: urlStr) else { return [] }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("OpiumwareUI/1.0", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = root["scripts"] as? [[String: Any]] else { return [] }

        return arr.compactMap { obj in
            guard let id = obj["_id"] as? String,
                  let title = obj["title"] as? String else { return nil }
            let gameObj = obj["game"] as? [String: Any]
            let gameName = (gameObj?["title"] as? String) ?? (gameObj?["name"] as? String) ?? "Roblox"
            let views = obj["views"] as? Int ?? 0
            let keySystem = obj["keySystem"] as? Bool ?? false
            let mobileReady = obj["mobileReady"] as? Bool ?? false
            let rawScript = obj["rawScript"] as? String
            let code = obj["script"] as? String
            var tags: [String] = []
            if !keySystem { tags.append("Keyless") }
            if mobileReady { tags.append("Universal") }
            if tags.isEmpty { tags.append("Rscripts") }
            return LibraryScript(
                id: "rs-\(id)",
                name: title,
                game: gameName,
                views: views,
                viewsText: formatViews(views),
                tags: tags,
                source: "Rscripts",
                slug: obj["slug"] as? String ?? "",
                rawURL: rawScript,
                code: code
            )
        }
    }

    nonisolated private static func formatViews(_ views: Int) -> String {
        if views >= 1_000_000 { return String(format: "%.1fM", Double(views) / 1_000_000) }
        if views >= 1_000 { return String(format: "%.1fk", Double(views) / 1_000) }
        return "\(views)"
    }

    // MARK: - Live Inspection via OpiumwareV3 --mcp

    func connectInspection(state: AppState) {
        let portInt = state.inspectionPort
        state.inspectionConnecting = true
        state.inspectionStatusText = "Connecting..."
        Task {
            do {
                let res = try await mcp.callTool(name: "inspection", arguments: [
                    "operation": "connect",
                    "port": portInt
                ])
                state.inspectionConnecting = false
                let okState = (res["State"] as? String) ?? "connected"
                state.inspectionConnected = (okState == "connected" || okState == "ready" || res["error"] == nil)
                state.inspectionStatusText = state.inspectionConnected ? "Connected" : okState.capitalized
                if state.inspectionConnected {
                    state.appendLog(.info, "Inspection connected on :\(portInt)")
                    await fetchInspectionChildren(nodeID: nil, state: state)
                    startInspectionPolling(state: state)
                }
            } catch {
                state.inspectionConnecting = false
                state.inspectionConnected = false
                state.inspectionStatusText = "Disconnected"
                state.appendLog(.error, "Inspection connect error: \(error.localizedDescription)")
                state.showBanner("Inspection connect failed")
            }
        }
    }

    func disconnectInspection(state: AppState) {
        state.inspectionPollTask?.cancel()
        state.inspectionPollTask = nil
        state.inspectionConnected = false
        state.inspectionConnecting = false
        state.inspectionStatusText = "Disconnected"
        Task {
            _ = try? await mcp.callTool(name: "inspection", arguments: ["operation": "disconnect"])
        }
    }

    func startInspectionPolling(state: AppState) {
        state.inspectionPollTask?.cancel()
        state.inspectionPollTask = Task { [weak state] in
            while !Task.isCancelled {
                guard let state, state.inspectionConnected else { break }
                await fetchInspectionChildren(nodeID: nil, state: state)
                await fetchInspectionEvents(target: "remotes", state: state)
                await fetchInspectionEvents(target: "raknet", state: state)
                await fetchInspectionEvents(target: "watches", state: state)
                try? await Task.sleep(for: .seconds(state.inspectionPollSeconds))
            }
        }
    }

    func fetchInspectionChildren(nodeID: String?, state: AppState) async {
        var args: [String: Any] = ["operation": "children"]
        if let nodeID { args["node"] = nodeID }
        do {
            let res = try await mcp.callTool(name: "inspection", arguments: args)
            let rawList = (res["Children"] as? [[String: Any]]) ?? (res["Nodes"] as? [[String: Any]]) ?? []
            let parsed = rawList.compactMap { item -> InspectionNode? in
                guard let name = item["Name"] as? String else { return nil }
                let cls = (item["ClassName"] as? String) ?? "Instance"
                let id = (item["Id"] as? String) ?? (item["Node"] as? String) ?? name
                return InspectionNode(name: name, className: cls, path: id, children: nil)
            }
            if nodeID == nil {
                if !parsed.isEmpty { state.inspectionNodes = parsed }
            } else if let targetID = nodeID {
                state.inspectionNodes = Self.attachChildren(parsed, to: targetID, in: state.inspectionNodes)
            }
        } catch {
            // Keep existing tree on transient poll error
        }
    }

    func fetchInspectionEvents(target: String, state: AppState) async {
        do {
            let res = try await mcp.callTool(name: "inspection", arguments: [
                "operation": "events",
                "target": target,
                "limit": 40
            ])
            let rows = (res["Events"] as? [[String: Any]]) ?? []
            let formatted = rows.map { row in
                let name = (row["Name"] as? String) ?? (row["Path"] as? String) ?? "Event"
                let kind = (row["ClassName"] as? String) ?? (row["Type"] as? String) ?? target
                let args = (row["Args"] as? String) ?? (row["Summary"] as? String) ?? ""
                return args.isEmpty ? "\(name) (\(kind))" : "\(name) (\(kind)) · \(args)"
            }
            if target == "remotes" { state.inspectionRemotes = formatted }
            else if target == "raknet" { state.inspectionPackets = formatted }
            else if target == "watches" { state.inspectionWatches = formatted }
        } catch {}
    }

    func inspectNode(_ node: InspectionNode, state: AppState) {
        state.selectedInspectionNode = node
        Task {
            do {
                let res = try await mcp.callTool(name: "inspection", arguments: [
                    "operation": "inspect",
                    "node": node.path
                ])
                var props: [(String, String)] = [
                    ("Name", node.name),
                    ("ClassName", node.className)
                ]
                if let pDict = res["Properties"] as? [String: Any] {
                    for (k, v) in pDict.sorted(by: { $0.key < $1.key }).prefix(20) {
                        props.append((k, "\(v)"))
                    }
                }
                if let aDict = res["Attributes"] as? [String: Any] {
                    for (k, v) in aDict.sorted(by: { $0.key < $1.key }).prefix(10) {
                        props.append(("@\(k)", "\(v)"))
                    }
                }
                state.inspectionProperties = props
            } catch {
                state.inspectionProperties = [("Name", node.name), ("ClassName", node.className)]
            }
        }
    }

    func searchInspection(query: String, state: AppState) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            Task { await fetchInspectionChildren(nodeID: nil, state: state) }
            return
        }
        Task {
            do {
                let res = try await mcp.callTool(name: "inspection", arguments: [
                    "operation": "search",
                    "query": q,
                    "limit": 40
                ])
                let rawList = (res["Results"] as? [[String: Any]]) ?? (res["Nodes"] as? [[String: Any]]) ?? (res["Children"] as? [[String: Any]]) ?? []
                state.inspectionNodes = rawList.compactMap { item in
                    guard let name = item["Name"] as? String else { return nil }
                    let cls = (item["ClassName"] as? String) ?? "Instance"
                    let id = (item["Id"] as? String) ?? (item["Node"] as? String) ?? name
                    return InspectionNode(name: name, className: cls, path: id, children: nil)
                }
            } catch {}
        }
    }

    func decompileNode(_ node: InspectionNode, state: AppState) {
        Task {
            do {
                let res = try await mcp.callTool(name: "inspection", arguments: [
                    "operation": "script",
                    "node": node.path,
                    "view": "decompiled",
                    "limit": 8000
                ])
                let src = (res["Source"] as? String) ?? (res["text"] as? String) ?? "-- No decompiled source returned"
                let tab = EditorTab(name: "\(node.name).luau", path: "inspect://\(node.path)", content: src)
                state.tabs.append(tab)
                state.activeTabID = tab.id
                state.showBanner("Decompiled \(node.name)")
            } catch {
                state.appendLog(.error, "Decompile failed: \(error.localizedDescription)")
            }
        }
    }

    func setCapture(target: String, enabled: Bool, state: AppState) {
        Task {
            _ = try? await mcp.callTool(name: "inspection", arguments: [
                "operation": "capture",
                "target": target,
                "enabled": enabled
            ])
            state.appendLog(.info, "Inspection capture \(target): \(enabled ? "ON" : "OFF")")
        }
    }

    private static func attachChildren(_ children: [InspectionNode], to targetID: String, in nodes: [InspectionNode]) -> [InspectionNode] {
        nodes.map { node in
            if node.path == targetID {
                return InspectionNode(name: node.name, className: node.className, path: node.path, children: children)
            } else if let existing = node.children {
                return InspectionNode(name: node.name, className: node.className, path: node.path, children: attachChildren(children, to: targetID, in: existing))
            }
            return node
        }
    }
}
