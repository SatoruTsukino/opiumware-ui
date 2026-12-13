import AppKit
import Foundation

enum CopiumwareMCPServer {
    static func runLoop() -> Never {
        var lineData = Data()
        while true {
            let chunk = FileHandle.standardInput.availableData
            if chunk.isEmpty { break }
            lineData.append(chunk)
            while let nl = lineData.firstIndex(of: 0x0A) {
                let single = lineData.subdata(in: 0..<nl)
                lineData.removeSubrange(0...nl)
                if !single.isEmpty {
                    handleLine(single)
                }
            }
        }
        exit(0)
    }

    private static func handleLine(_ data: Data) {
        guard let req = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let method = req["method"] as? String else { return }
        let id = req["id"]

        switch method {
        case "initialize":
            sendResult(id: id, result: [
                "protocolVersion": "2024-11-05",
                "capabilities": ["tools": ["listChanged": false]],
                "serverInfo": ["name": "copiumware", "title": "Copiumware", "version": "1.0.0"]
            ])
        case "notifications/initialized":
            break
        case "tools/list":
            sendResult(id: id, result: ["tools": toolDefinitions()])
        case "tools/call":
            let params = req["params"] as? [String: Any] ?? [:]
            let name = params["name"] as? String ?? ""
            let args = params["arguments"] as? [String: Any] ?? [:]
            let (content, isError) = executeTool(name: name, args: args)
            sendResult(id: id, result: [
                "content": [["type": "text", "text": content]],
                "isError": isError
            ])
        default:
            if id != nil {
                sendError(id: id, code: -32601, message: "Method not found: \(method)")
            }
        }
    }

    private static func toolDefinitions() -> [[String: Any]] {
        [
            [
                "name": "copiumware_status",
                "description": "Check Copiumware status, listening Roblox executor ports (8390..8420), and workspace path.",
                "inputSchema": ["type": "object", "properties": [:]]
            ],
            [
                "name": "execute_script",
                "description": "Execute Luau code directly on a connected Roblox executor port (8390..8420) via Opiumware TCP+zlib.",
                "inputSchema": [
                    "type": "object",
                    "properties": [
                        "source": ["type": "string", "description": "Luau source code to execute"],
                        "port": ["type": "integer", "description": "Optional target port (8390..8420)"]
                    ],
                    "required": ["source"]
                ]
            ],
            [
                "name": "roblox_log",
                "description": "Read recent lines from the active RobloxPlayer log.",
                "inputSchema": [
                    "type": "object",
                    "properties": [
                        "lines": ["type": "integer", "description": "Number of trailing lines (default 60)"]
                    ]
                ]
            ],
            [
                "name": "workspace",
                "description": "List, read, or write files inside ~/Opiumware/workspace.",
                "inputSchema": [
                    "type": "object",
                    "properties": [
                        "operation": ["type": "string", "enum": ["list", "read", "write"]],
                        "path": ["type": "string", "description": "Relative path inside ~/Opiumware/workspace"],
                        "content": ["type": "string", "description": "File contents for write"]
                    ],
                    "required": ["operation"]
                ]
            ]
        ]
    }

    private static func executeTool(name: String, args: [String: Any]) -> (String, Bool) {
        switch name {
        case "copiumware_status", "opiumware_status":
            let openPorts = (8390...8420).filter {
                if case .success = OpiumwareBridge.sendOpiumwarePayload("NULL", port: $0) { return true }
                return false
            }
            let pids = NSWorkspace.shared.runningApplications
                .filter { ($0.localizedName ?? "").localizedCaseInsensitiveContains("Roblox") }
                .map { Int($0.processIdentifier) }
            let ws = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Opiumware").path
            let payload: [String: Any] = [
                "App": "Copiumware",
                "Ports": openPorts,
                "RobloxPIDs": pids,
                "Workspace": ws
            ]
            return (jsonString(payload), false)

        case "execute_script":
            guard let src = args["source"] as? String, !src.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return (jsonString(["error": "Provide nonempty Luau source"]), true)
            }
            let candidatePorts: [Int]
            if let p = args["port"] as? Int {
                candidatePorts = [p]
            } else {
                candidatePorts = Array(8390...8420)
            }
            let wire = "OpiumwareScript " + src
            for p in candidatePorts {
                if case .success(let bytes) = OpiumwareBridge.sendOpiumwarePayload(wire, port: p) {
                    return (jsonString(["port": p, "status": "submitted", "bytes": bytes]), false)
                }
            }
            return (jsonString(["error": "Failed to connect on ports \(candidatePorts.first ?? 8390)...\(candidatePorts.last ?? 8420)"]), true)

        case "roblox_log":
            let count = max(1, min(400, args["lines"] as? Int ?? 60))
            let logsDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Roblox")
            guard let files = try? FileManager.default.contentsOfDirectory(at: logsDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else {
                return ("No Roblox logs directory", true)
            }
            let latest = files.filter { $0.lastPathComponent.contains("Player") && $0.pathExtension == "log" }.sorted {
                let d1 = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let d2 = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return d1 > d2
            }.first
            guard let url = latest, let text = try? String(contentsOf: url, encoding: .utf8) else {
                return ("No Roblox log file found", true)
            }
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false).suffix(count).joined(separator: "\n")
            return (lines, false)

        case "workspace":
            let op = args["operation"] as? String ?? "list"
            let wsRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Opiumware/workspace", isDirectory: true)
            try? FileManager.default.createDirectory(at: wsRoot, withIntermediateDirectories: true)
            let rel = (args["path"] as? String ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let target = rel.isEmpty ? wsRoot : wsRoot.appendingPathComponent(rel)
            guard target.standardizedFileURL.path.hasPrefix(wsRoot.standardizedFileURL.path) else {
                return ("Path escapes workspace", true)
            }
            switch op {
            case "list":
                let items = (try? FileManager.default.contentsOfDirectory(atPath: target.path)) ?? []
                return (jsonString(["files": items.sorted()]), false)
            case "read":
                guard let content = try? String(contentsOf: target, encoding: .utf8) else {
                    return ("Failed to read \(rel)", true)
                }
                return (content, false)
            case "write":
                let content = args["content"] as? String ?? ""
                do {
                    try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try content.write(to: target, atomically: true, encoding: .utf8)
                    return (jsonString(["written": rel]), false)
                } catch {
                    return ("Write failed: \(error.localizedDescription)", true)
                }
            default:
                return ("Unknown workspace operation: \(op)", true)
            }

        default:
            return ("Unknown tool: \(name)", true)
        }
    }

    private static func jsonString(_ obj: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]),
              let str = String(data: data, encoding: .utf8) else { return "{}" }
        return str
    }

    private static func sendResult(id: Any?, result: [String: Any]) {
        var payload: [String: Any] = ["jsonrpc": "2.0", "result": result]
        if let id { payload["id"] = id }
        writeLine(payload)
    }

    private static func sendError(id: Any?, code: Int, message: String) {
        var payload: [String: Any] = ["jsonrpc": "2.0", "error": ["code": code, "message": message]]
        if let id { payload["id"] = id }
        writeLine(payload)
    }

    private static func writeLine(_ obj: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: obj) else { return }
        data.append(0x0A)
        FileHandle.standardOutput.write(data)
    }
}
