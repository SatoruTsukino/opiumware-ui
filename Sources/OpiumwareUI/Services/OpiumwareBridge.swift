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

        let port = UInt16(clamping: state.executorPort)
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            state.appendLog(.error, "Invalid executor port: \(state.executorPort)")
            return
        }

        let connection = NWConnection(host: "127.0.0.1", port: nwPort, using: .tcp)
        connection.stateUpdateHandler = { [weak state] connState in
            let capturedState = state
            Task { @MainActor in
                switch connState {
                case .ready:
                    let payload = Data(trimmed.utf8)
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
                    capturedState?.appendLog(.warning, "Executor port :\(port) unreachable (\(err.localizedDescription)) — is Opiumware/Roblox running?")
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
        let port = UInt16(clamping: state.executorPort)
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return }
        let connection = NWConnection(host: "127.0.0.1", port: nwPort, using: .tcp)
        connection.stateUpdateHandler = { [weak state] connState in
            Task { @MainActor in
                switch connState {
                case .ready:
                    state?.isAttached = true
                    state?.appendLog(.info, "Connected to Opiumware port :\(port)")
                    connection.cancel()
                case .failed:
                    state?.isAttached = false
                    connection.cancel()
                default:
                    break
                }
            }
        }
        connection.start(queue: .global(qos: .utility))
    }
}
