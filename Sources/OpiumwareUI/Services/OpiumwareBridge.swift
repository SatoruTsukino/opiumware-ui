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
                    let payload = Data(source.utf8)
                    connection.send(content: payload, completion: .contentProcessed { sendErr in
                        Task { @MainActor in
                            if let sendErr {
                                capturedState?.appendLog(.error, "Send error (:\(port)): \(sendErr.localizedDescription)")
                            } else {
                                capturedState?.appendLog(.info, "Executed script (\(payload.count) B) on 127.0.0.1:\(port)")
                                capturedState?.showBanner("Executed on :\(port)")
                            }
                            connection.cancel()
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
}
