import AppKit
import Foundation

final class OpiumwareMCPTransport: @unchecked Sendable {
    private var process: Process?
    private var stdinPipe: Pipe?
    private var stdoutPipe: Pipe?
    private let queue = DispatchQueue(label: "com.satorutsukino.opiumware-ui.mcp")
    private var nextID: Int = 1
    private var buffer = Data()
    private var pending: [Int: CheckedContinuation<[String: Any], Error>] = [:]
    private var initialized = false

    private static let binaryPath = "/Applications/Opiumware.app/Contents/MacOS/OpiumwareUIV3"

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

    func stop() {
        queue.sync {
            initialized = false
            if process?.isRunning == true {
                process?.terminate()
            }
            process = nil
            stdinPipe = nil
            stdoutPipe = nil
        }
    }

    private func ensureStarted() async throws {
        let needsStart: Bool = queue.sync {
            process == nil || !(process?.isRunning ?? false) || !initialized
        }
        if !needsStart { return }

        // Ensure Opiumware.app is running so --mcp has an active host
        await MainActor.run {
            let running = NSWorkspace.shared.runningApplications.contains {
                $0.bundleIdentifier == "com.opiumware.ui" || ($0.executableURL?.path == Self.binaryPath)
            }
            if !running {
                let appURL = URL(fileURLWithPath: "/Applications/Opiumware.app")
                let cfg = NSWorkspace.OpenConfiguration()
                cfg.activates = false
                cfg.hides = true
                NSWorkspace.shared.openApplication(at: appURL, configuration: cfg)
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
            "clientInfo": ["name": "OpiumwareUI", "version": "1.0.0"]
        ])
        sendNotification(method: "notifications/initialized", params: [:])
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
    private init() {}

    func execute(source: String, state: AppState) {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            state.showBanner("Nothing to execute")
            return
        }

        let targetPorts: [Int]
        if state.executeOnAllConnected {
            let connected = state.clients.filter(\.isConnected).map(\.port)
            targetPorts = connected.isEmpty ? [state.executorPort] : connected
        } else {
            let selected = state.clients.filter { $0.isSelected && $0.isConnected }.map(\.port)
            targetPorts = selected.isEmpty ? [state.executorPort] : selected
        }

        for portInt in targetPorts {
            Task {
                do {
                    _ = try await mcp.callTool(name: "execute_script", arguments: [
                        "source": trimmed,
                        "port": portInt
                    ])
                    state.appendLog(.info, "Executed script via Opiumware on :\(portInt)")
                    state.showBanner("Executed on :\(portInt)")
                } catch {
                    state.appendLog(.error, "Execute failed (:\(portInt)): \(error.localizedDescription)")
                    state.showBanner("Execute failed (:\(portInt))")
                }
            }
        }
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

    func probeAllPorts(state: AppState) {
        let robloxApps = NSWorkspace.shared.runningApplications.filter {
            ($0.localizedName ?? "").localizedCaseInsensitiveContains("Roblox")
        }
        Task {
            do {
                let status = try await mcp.callTool(name: "opiumware_status", arguments: [:])
                let insp = status["Inspection"] as? [String: Any]
                let ports = (insp?["Ports"] as? [Int]) ?? [state.executorPort]
                let game = insp?["Game"] as? String
                let placeID = insp?["PlaceId"] as? String
                let inspState = (insp?["State"] as? String) ?? "disconnected"

                var nextClients: [ExecutorClient] = []
                for (idx, p) in ports.enumerated() {
                    let pid = idx < robloxApps.count ? robloxApps[idx].processIdentifier : nil
                    let existing = state.clients.first(where: { $0.port == p })
                    nextClients.append(ExecutorClient(
                        port: p,
                        name: (game?.isEmpty == false ? game! : (pid != nil ? "RobloxPlayer (\(pid!))" : "Client :\(p)")),
                        pid: pid,
                        placeID: placeID?.isEmpty == false ? placeID : nil,
                        isConnected: true,
                        isSelected: existing?.isSelected ?? (idx == 0)
                    ))
                }
                if nextClients.isEmpty {
                    nextClients = [ExecutorClient(port: 8390, name: "RobloxPlayer", pid: robloxApps.first?.processIdentifier, placeID: nil, isConnected: false, isSelected: true)]
                }
                state.clients = nextClients
                state.isAttached = !ports.isEmpty
                if let firstGame = game, !firstGame.isEmpty {
                    state.attachedClientName = firstGame
                }
                state.inspectionConnected = (inspState == "connected")
                state.inspectionStatusText = inspState.capitalized
            } catch {
                state.appendLog(.warning, "Opiumware MCP status: \(error.localizedDescription)")
            }
        }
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
