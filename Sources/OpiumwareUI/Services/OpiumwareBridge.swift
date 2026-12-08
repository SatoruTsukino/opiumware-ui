import AppKit
import Foundation
import Network

@MainActor
final class OpiumwareBridge {
    static let shared = OpiumwareBridge()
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
            send(trimmed, to: portInt, state: state)
        }
    }

    private func send(_ source: String, to portInt: Int, state: AppState) {
        let port = UInt16(clamping: portInt)
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            state.appendLog(.error, "Invalid executor port: \(portInt)")
            return
        }

        let connection = NWConnection(host: "127.0.0.1", port: nwPort, using: .tcp)
        connection.stateUpdateHandler = { [weak state] connState in
            let capturedState = state
            Task { @MainActor in
                switch connState {
                case .ready:
                    let prefixed = "OpiumwareScript " + source
                    let rawData = Data(prefixed.utf8)
                    let payload = ((try? (rawData as NSData).compressed(using: .zlib)) as Data?) ?? rawData
                    connection.send(content: payload, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { sendErr in
                        Task { @MainActor in
                            if let sendErr {
                                capturedState?.appendLog(.error, "Send error (:\(port)): \(sendErr.localizedDescription)")
                                connection.cancel()
                            } else {
                                capturedState?.appendLog(.info, "Executed script (\(payload.count) B) on 127.0.0.1:\(port)")
                                capturedState?.showBanner("Executed on :\(port)")
                                // Give server a moment to read FIN before closing
                                DispatchQueue.global().asyncAfter(deadline: .now() + 0.15) {
                                    connection.cancel()
                                }
                            }
                        }
                    })
                case .failed(let err):
                    capturedState?.appendLog(.warning, "Executor port :\(port) unreachable (\(err.localizedDescription))")
                    capturedState?.showBanner("Port :\(port) offline")
                    connection.cancel()
                default:
                    break
                }
            }
        }
        connection.start(queue: .global(qos: .userInitiated))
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

    func probeAllPorts(state: AppState) {
        let robloxApps = NSWorkspace.shared.runningApplications.filter {
            ($0.localizedName ?? "").localizedCaseInsensitiveContains("Roblox")
        }
        let placeID = Self.latestPlaceIDFromLogs()
        let discovered: [ExecutorClient] = (8390...8395).enumerated().map { idx, p in
            let pid = idx < robloxApps.count ? robloxApps[idx].processIdentifier : nil
            let existing = state.clients.first(where: { $0.port == p })
            return ExecutorClient(
                port: p,
                name: pid != nil ? "RobloxPlayer (\(pid!))" : "Client #\(idx + 1)",
                pid: pid,
                placeID: pid != nil ? placeID : nil,
                isConnected: existing?.isConnected ?? false,
                isSelected: existing?.isSelected ?? (p == 8390)
            )
        }
        state.clients = discovered

        for portInt in 8390...8399 {
            guard let nwPort = NWEndpoint.Port(rawValue: UInt16(portInt)) else { continue }
            let connection = NWConnection(host: "127.0.0.1", port: nwPort, using: .tcp)
            connection.stateUpdateHandler = { [weak state] connState in
                let captured = state
                Task { @MainActor in
                    switch connState {
                    case .ready:
                        if let idx = captured?.clients.firstIndex(where: { $0.port == portInt }) {
                            captured?.clients[idx].isConnected = true
                        } else {
                            captured?.clients.append(ExecutorClient(port: portInt, name: "Client :\(portInt)", pid: nil, placeID: placeID, isConnected: true, isSelected: true))
                        }
                        captured?.isAttached = true
                        connection.cancel()
                    case .failed:
                        if let idx = captured?.clients.firstIndex(where: { $0.port == portInt }) {
                            captured?.clients[idx].isConnected = false
                        }
                        if let anyConnected = captured?.clients.contains(where: \.isConnected) {
                            captured?.isAttached = anyConnected
                        }
                        connection.cancel()
                    default:
                        break
                    }
                }
            }
            connection.start(queue: .global(qos: .utility))
        }
    }

    private static func latestPlaceIDFromLogs() -> String? {
        let logsDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Roblox")
        guard let files = try? FileManager.default.contentsOfDirectory(at: logsDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else { return nil }
        guard let latest = files.filter({ $0.pathExtension.lowercased() == "log" }).max(by: {
            let d1 = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let d2 = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return d1 < d2
        }),
        let text = try? String(contentsOf: latest, encoding: .utf8) else { return nil }
        if let range = text.range(of: #"place (\d+)"#, options: [.regularExpression, .backwards]) {
            return String(text[range]).replacingOccurrences(of: "place ", with: "")
        }
        return nil
    }

    // MARK: - Live Inspection

    func connectInspection(state: AppState) {
        let portInt = state.inspectionPort
        guard let nwPort = NWEndpoint.Port(rawValue: UInt16(clamping: portInt)) else {
            state.inspectionStatusText = "Invalid port"
            return
        }
        state.inspectionConnecting = true
        state.inspectionStatusText = "Connecting..."

        let connection = NWConnection(host: "127.0.0.1", port: nwPort, using: .tcp)
        connection.stateUpdateHandler = { [weak state] connState in
            let captured = state
            Task { @MainActor in
                switch connState {
                case .ready:
                    connection.cancel()
                    guard let captured else { return }
                    captured.inspectionConnecting = false
                    captured.inspectionConnected = true
                    captured.inspectionStatusText = "Connected"
                    captured.appendLog(.info, "Inspection connected on port :\(portInt)")
                    self.startInspectionPolling(state: captured)
                case .failed(let err):
                    connection.cancel()
                    captured?.inspectionConnecting = false
                    captured?.inspectionConnected = false
                    captured?.inspectionStatusText = "Offline (:\(portInt))"
                    captured?.appendLog(.error, "Inspection connect failed (:\(portInt)): \(err.localizedDescription)")
                    captured?.showBanner("Inspection port :\(portInt) offline")
                default:
                    break
                }
            }
        }
        connection.start(queue: .global(qos: .userInitiated))
    }

    func disconnectInspection(state: AppState) {
        state.inspectionPollTask?.cancel()
        state.inspectionPollTask = nil
        state.inspectionConnected = false
        state.inspectionConnecting = false
        state.inspectionStatusText = "Disconnected"
        state.appendLog(.info, "Inspection disconnected")
    }

    func startInspectionPolling(state: AppState) {
        state.inspectionPollTask?.cancel()
        state.inspectionPollTask = Task { [weak state] in
            while !Task.isCancelled {
                guard let state, state.inspectionConnected else { break }
                if Self.isRobloxOnHomeMenu() {
                    state.inspectionStatusText = "In Menu (join game)"
                } else {
                    state.inspectionStatusText = "Connected"
                    self.requestInspectionSnapshot(state: state)
                    self.readInspectionSnapshot(state: state)
                }
                try? await Task.sleep(for: .seconds(state.inspectionPollSeconds))
            }
        }
    }

    private static func isRobloxOnHomeMenu() -> Bool {
        let logsDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Roblox")
        guard let files = try? FileManager.default.contentsOfDirectory(at: logsDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]),
              let latest = files.filter({ $0.pathExtension.lowercased() == "log" }).max(by: {
                  let d1 = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                  let d2 = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                  return d1 < d2
              }),
              let text = try? String(contentsOf: latest, encoding: .utf8) else { return false }
        let lastApp = text.range(of: "stage:LuaApp", options: .backwards)?.lowerBound
        let lastJoin = text.range(of: "Joining game", options: .backwards)?.lowerBound
        if let lastApp {
            if let lastJoin { return lastApp > lastJoin }
            return true
        }
        return false
    }

    private func requestInspectionSnapshot(state: AppState) {
        let luau = """
        pcall(function()
          if not writefile then return end
          local hs = game:GetService("HttpService")
          local function snap(inst, depth)
            if depth > 2 then return nil end
            local ch = {}
            for i, c in ipairs(inst:GetChildren()) do
              if i > 25 then break end
              local n = snap(c, depth + 1)
              if n then table.insert(ch, n) end
            end
            return { name = inst.Name, className = inst.ClassName, path = inst:GetFullName(), children = ch }
          end
          local roots = {}
          for _, svc in ipairs({"Workspace", "Players", "ReplicatedStorage", "StarterGui"}) do
            local s = game:FindFirstChild(svc)
            if s then table.insert(roots, snap(s, 1)) end
          end
          local remotes = {}
          local rs = game:FindFirstChild("ReplicatedStorage")
          if rs then
            for _, d in ipairs(rs:GetDescendants()) do
              if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                table.insert(remotes, d:GetFullName() .. " (" .. d.ClassName .. ")")
                if #remotes >= 40 then break end
              end
            end
          end
          writefile(".inspection_snapshot.json", hs:JSONEncode({ nodes = roots, remotes = remotes }))
        end)
        """
        send(luau, to: state.inspectionPort, state: state)
    }

    private func readInspectionSnapshot(state: AppState) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [
            home.appendingPathComponent("Opiumware/workspace/.inspection_snapshot.json"),
            home.appendingPathComponent("Opiumware/.inspection_snapshot.json")
        ]
        guard let data = candidates.compactMap({ try? Data(contentsOf: $0) }).first,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        if let nodesObj = json["nodes"],
           let nodesData = try? JSONSerialization.data(withJSONObject: nodesObj),
           let decoded = try? JSONDecoder().decode([InspectionNode].self, from: nodesData) {
            state.inspectionNodes = decoded
        }
        if let remotes = json["remotes"] as? [String] {
            state.inspectionRemotes = remotes
        }
    }
}
