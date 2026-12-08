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
                            captured?.clients.append(ExecutorClient(port: portInt, name: "RobloxPlayer #\(portInt - 8389)", isConnected: true, isSelected: true))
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
}
