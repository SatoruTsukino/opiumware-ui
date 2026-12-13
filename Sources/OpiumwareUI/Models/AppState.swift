import Foundation
import SwiftUI

enum SidebarModule: String, CaseIterable, Identifiable, Codable {
    case explorer, search, ai, library, inspection, chat, music, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .explorer: return "Explorer"
        case .search: return "Search"
        case .ai: return "AI Assistant"
        case .library: return "Script Library"
        case .inspection: return "Inspection"
        case .chat: return "Global Chat"
        case .music: return "Music Player"
        case .settings: return "Settings"
        }
    }

    var symbolName: String {
        switch self {
        case .explorer: return "folder"
        case .search: return "magnifyingglass"
        case .ai: return "sparkles"
        case .library: return "books.vertical"
        case .inspection: return "viewfinder"
        case .chat: return "bubble.left.and.bubble.right"
        case .music: return "music.note"
        case .settings: return "gearshape"
        }
    }
}

struct GlobalChatMessage: Identifiable {
    let id = UUID()
    let sender: String
    let text: String
    let timestamp: String
    let isSelf: Bool
}

struct LibraryScript: Identifiable {
    let id: String
    let name: String
    let game: String
    let views: Int
    let viewsText: String
    let tags: [String]
    let source: String
    let slug: String
    let rawURL: String?
    let code: String?
}

enum SidebarSide: String, CaseIterable, Codable {
    case left = "Left"
    case right = "Right"
}

enum SidebarButtonsPosition: String, CaseIterable, Codable {
    case top = "Top"
    case bottom = "Bottom"
}

enum ConsoleTab: String, CaseIterable, Identifiable {
    case console = "Console"
    case rconsole = "RConsole"
    case problems = "Problems"
    case terminal = "Terminal"
    var id: String { rawValue }
}

enum ThemePreset: String, CaseIterable, Identifiable {
    case orchid = "Orchid"
    case cyber = "Cyber"
    case crimson = "Crimson"
    case emerald = "Emerald"
    case amber = "Amber"

    var id: String { rawValue }
    var hex: String {
        switch self {
        case .orchid: return "#AF65AC"
        case .cyber: return "#06B6D4"
        case .crimson: return "#F43F5E"
        case .emerald: return "#10B981"
        case .amber: return "#F59E0B"
        }
    }
}

struct EditorTab: Identifiable, Equatable {
    let id: UUID
    var name: String
    var path: String
    var content: String

    init(id: UUID = UUID(), name: String, path: String, content: String) {
        self.id = id
        self.name = name
        self.path = path
        self.content = content
    }
}

struct QuickScriptItem: Identifiable, Codable, Equatable {
    var id: String { name }
    var name: String
    var path: String
    var source: String
}

struct WorkspaceNode: Identifiable {
    var id: String { url.path }
    let url: URL
    let name: String
    let isDirectory: Bool
    var children: [WorkspaceNode]
}

struct ExecutorClient: Identifiable, Equatable {
    var id: Int { port }
    let port: Int
    var name: String
    var accountName: String?
    var displayName: String?
    var avatarURL: String?
    var pid: Int32?
    var placeID: String?
    var isConnected: Bool
    var isSelected: Bool
}

struct SavedRobloxAccount: Identifiable, Codable, Equatable {
    var id: Int { UserID }
    let UserID: Int
    let Username: String
    let DisplayName: String
    let AvatarURL: String?
    let AddedAt: Double?
    let LastLaunchedAt: Double?
}

struct SearchResult: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let line: Int?
    let preview: String
}

struct InspectionNode: Identifiable, Codable {
    var id: String { path }
    let name: String
    let className: String
    let path: String
    let children: [InspectionNode]?
}

struct ConsoleEntry: Identifiable {
    enum Level: String, CaseIterable {
        case log = "Logs"
        case error = "Errors"
        case warning = "Warnings"
        case info = "Info"
    }
    let id = UUID()
    let timestamp: String
    let level: Level
    let message: String
}

@MainActor
@Observable
final class AppState {
    // Layout & Sidebar
    var threeColumnSplit: Bool = true { didSet { save("threeColumnSplit", threeColumnSplit) } }
    var isDraggingSplit: Bool = false
    var sidebarWidth: Double = 285 { didSet { if !isDraggingSplit { save("sidebarWidth", sidebarWidth) } } }
    var consoleWidth: Double = 285 { didSet { if !isDraggingSplit { save("consoleWidth", consoleWidth) } } }
    var consoleHeight: Double = 185 { didSet { if !isDraggingSplit { save("consoleHeight", consoleHeight) } } }
    var consoleCollapsed: Bool = false { didSet { save("consoleCollapsed", consoleCollapsed) } }
    var sidebarSide: SidebarSide = .left { didSet { save("sidebarSide", sidebarSide.rawValue) } }
    var sidebarButtonsPosition: SidebarButtonsPosition = .top { didSet { save("sidebarButtonsPosition", sidebarButtonsPosition.rawValue) } }
    var sidebarCollapsed: Bool = false { didSet { save("sidebarCollapsed", sidebarCollapsed) } }
    var activeModule: SidebarModule = .explorer { didSet { save("activeModule", activeModule.rawValue) } }
    var hiddenModules: Set<SidebarModule> = [] {
        didSet { save("hiddenModules", hiddenModules.map(\.rawValue)) }
    }

    // Theme & Appearance
    var colorStyle: String = "Solid" { didSet { save("colorStyle", colorStyle); saveOpiumwarePref("opiumware.accentStyle", colorStyle.lowercased()) } }
    var accentHex: String = "#AF65AC" { didSet { save("accentHex", accentHex); saveOpiumwarePref("opiumware.accentColor", accentHex) } }
    var accentSecondaryHex: String = "#6366F1" { didSet { save("accentSecondaryHex", accentSecondaryHex); saveOpiumwarePref("opiumware.accentSecondaryColor", accentSecondaryHex) } }
    var colorSchemePref: String = "System" { didSet { save("colorSchemePref", colorSchemePref); saveOpiumwarePref("opiumware.colorScheme", colorSchemePref.lowercased()) } }
    var appearanceStyle: String = "Liquid Glass" { didSet { save("appearanceStyle", appearanceStyle); saveOpiumwarePref("opiumware.glassThemeEnabled", appearanceStyle != "Classic") } }
    var glassTransparency: Double = 0.51 { didSet { save("glassTransparency", glassTransparency); saveOpiumwarePref("opiumware.glassTransparency", glassTransparency) } }
    var uiBackgroundPath: String = "" { didSet { save("uiBackgroundPath", uiBackgroundPath) } }
    var editorBackgroundPath: String = "" { didSet { saveOpiumwarePref("opiumware.editorBackgroundPath", editorBackgroundPath) } }

    // Editor Settings
    var editorEngine: String = "Automatic" { didSet { saveOpiumwarePref("opiumware.editorEngine", editorEngine.lowercased()) } }
    var editorFontSize: Int = 15 { didSet { save("editorFontSize", editorFontSize) } }
    var editorFontFamily: String = "SF Mono" { didSet { save("editorFontFamily", editorFontFamily) } }
    var showMinimap: Bool = false { didSet { saveOpiumwarePref("opiumware.showMinimap", showMinimap) } }
    var smoothScrolling: Bool = true { didSet { save("smoothScrolling", smoothScrolling) } }
    var luauLSP: Bool = true { didSet { saveOpiumwarePref("opiumware.luauLSPEnabled", luauLSP); refreshDiagnostics() } }
    var luauIntellisense: Bool = true { didSet { saveOpiumwarePref("opiumware.luauIntellisenseEnabled", luauIntellisense) } }
    var reduceMotion: Bool = true { didSet { saveOpiumwarePref("opiumware.reduceMotion", reduceMotion) } }

    // Execution Settings (synced with ~/Opiumware/settings.json + com.opiumware.ui)
    var streamproof: Bool = true { didSet { syncOpiumwareSettings(); saveOpiumwarePref("opiumware.streamproofEnabled", streamproof) } }
    var enableRaknet: Bool = false {
        didSet {
            syncOpiumwareSettings()
            saveOpiumwarePref("opiumware.raknetEnabled", enableRaknet)
            if inspectionConnected { OpiumwareBridge.shared.setCapture(target: "raknet", enabled: enableRaknet, state: self) }
        }
    }
    var redirectErrors: Bool = true { didSet { syncOpiumwareSettings(); saveOpiumwarePref("opiumware.redirectErrorsEnabled", redirectErrors) } }
    var fpsCapEnabled: Bool = false {
        didSet {
            if !isLoadingSettings && fpsCapEnabled && uncapFPS { uncapFPS = false }
            syncOpiumwareSettings()
            saveOpiumwarePref("opiumware.uncapFPSEnabled", !fpsCapEnabled)
        }
    }
    var fpsCapTarget: Int = 60 { didSet { syncOpiumwareSettings(); saveOpiumwarePref("opiumware.uncapFPS", fpsCapTarget) } }
    var uncapFPS: Bool = false {
        didSet {
            if !isLoadingSettings && uncapFPS && fpsCapEnabled { fpsCapEnabled = false }
            syncOpiumwareSettings()
            saveOpiumwarePref("opiumware.uncapFPSEnabled", uncapFPS)
        }
    }
    var executorPort: Int = 8390 { didSet { saveOpiumwarePref("opiumware.executorPort", executorPort); inspectionPort = executorPort } }

    // AI Assistant & MCP Settings
    var aiProvider: String = "Google" { didSet { saveOpiumwarePref("opiumware.aiProvider", aiProvider.lowercased()) } }
    var aiModel: String = "gemini-3.8-flash" { didSet { saveOpiumwarePref("opiumware.aiGeminiModel", aiModel) } }
    var aiReasoning: String = "Auto"
    var aiEndpoint: String = "https://generativelanguage.googleapis.com" { didSet { saveOpiumwarePref("opiumware.aiCompatibleEndpoint", aiEndpoint) } }
    var aiApiKey: String = ""
    var mcpServerEnabled: Bool = true {
        didSet {
            if !isLoadingSettings {
                if mcpServerEnabled { OpiumwareBridge.shared.probeAllPorts(state: self) }
                else { OpiumwareBridge.shared.stopMCP(state: self) }
            }
        }
    }
    var includeOpenFile: Bool = true
    var includeWorkspace: Bool = true
    var inspectionTools: Bool = true
    var robloxLogs: Bool = true
    var workspaceTools: Bool = true
    var skipExecutionPrompts: Bool = true { didSet { saveOpiumwarePref("opiumware.ai.skipExecutionPrompts", skipExecutionPrompts) } }
    var webSearchEnabled: Bool = true
    var globalChatEnabled: Bool = false {
        didSet {
            saveOpiumwarePref("opiumware.globalChatEnabled", globalChatEnabled)
            if !globalChatEnabled && activeModule == .chat {
                activeModule = .explorer
            }
        }
    }
    var globalChatMessages: [GlobalChatMessage] = [
        GlobalChatMessage(sender: "System", text: "Connected to Global Chat (#general)", timestamp: "Now", isSelf: false)
    ]

    // Music
    var spotifyClientID: String = "b1dd327c64cb4f5895778899e35" { didSet { saveOpiumwarePref("opiumware.spotifyClientID", spotifyClientID) } }

    // Live UI State
    var commandPaletteOpen: Bool = false
    var commandQuery: String = ""
    var attachedClientName: String = "RobloxPlayer"
    var isAttached: Bool = true
    var supportedMCPTools: Set<String> = []
    var clients: [ExecutorClient] = []
    var savedAccounts: [SavedRobloxAccount] = []
    var selectedAccountID: Int = 0 {
        didSet { saveOpiumwarePref("com.opiumware.roblox.accounts.selected.v1", selectedAccountID) }
    }
    var executeOnAllConnected: Bool = false
    var clientPopoverOpen: Bool = false
    var searchResults: [SearchResult] = []
    var inspectionConnected: Bool = false
    var inspectionConnecting: Bool = false
    var inspectionPort: Int = 8390
    var inspectionPollSeconds: Double = 2.0
    var inspectionNodes: [InspectionNode] = []
    var inspectionRemotes: [String] = []
    var inspectionPackets: [String] = []
    var inspectionWatches: [String] = []
    var selectedInspectionNode: InspectionNode?
    var inspectionProperties: [(String, String)] = []
    var inspectionStatusText: String = "Disconnected"
    var inspectionPollTask: Task<Void, Never>?
    var tabs: [EditorTab] = []
    var activeTabID: UUID?
    var activeConsoleTab: ConsoleTab = .console
    var consoleFilter: String = ""
    var enabledLogLevels: Set<ConsoleEntry.Level> = Set(ConsoleEntry.Level.allCases)
    var consoleEntries: [ConsoleEntry] = []
    var problems: [String] = []
    var libraryScripts: [LibraryScript] = []
    var libraryLoading: Bool = false
    var libraryError: String?
    var quickScripts: [QuickScriptItem] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(quickScripts) {
                UserDefaults.standard.set(data, forKey: "ow.quickScripts")
            }
        }
    }
    var workspaceFiles: [URL] = []
    var workspaceTree: [WorkspaceNode] = []
    var importedFolderPaths: [String] = [] {
        didSet { save("importedFolders", importedFolderPaths) }
    }
    var importedFolderTrees: [(url: URL, nodes: [WorkspaceNode])] = []
    var expandedFolders: Set<String> = []
    var statusBanner: String?
    private var logTailTask: Task<Void, Never>?
    private var lastLogOffset: UInt64 = 0
    private var lastLogURL: URL?

    var accentColor: Color { Color(hex: accentHex) ?? Color(red: 0.686, green: 0.396, blue: 0.675) }
    var accentSecondaryColor: Color { Color(hex: accentSecondaryHex) ?? Color(red: 0.388, green: 0.400, blue: 0.945) }
    var accentFill: LinearGradient {
        if colorStyle == "Gradient" {
            return LinearGradient(
                colors: [accentColor, accentSecondaryColor],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(colors: [accentColor], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var activeTab: EditorTab? {
        get { tabs.first { $0.id == activeTabID } ?? tabs.first }
        set {
            guard let newValue, let idx = tabs.firstIndex(where: { $0.id == newValue.id }) else { return }
            tabs[idx] = newValue
            refreshDiagnostics()
        }
    }

    init() {
        loadOpiumwareSettings()

        let defaults = UserDefaults.standard
        isLoadingSettings = true
        if defaults.object(forKey: "ow.threeColumnSplit") != nil {
            threeColumnSplit = defaults.bool(forKey: "ow.threeColumnSplit")
        }
        if defaults.object(forKey: "ow.sidebarWidth") != nil {
            sidebarWidth = max(220, min(440, defaults.double(forKey: "ow.sidebarWidth")))
        }
        if defaults.object(forKey: "ow.consoleWidth") != nil {
            consoleWidth = max(220, min(520, defaults.double(forKey: "ow.consoleWidth")))
        }
        if defaults.object(forKey: "ow.consoleHeight") != nil {
            consoleHeight = max(120, min(420, defaults.double(forKey: "ow.consoleHeight")))
        }
        if let raw = defaults.string(forKey: "ow.sidebarSide"), let side = SidebarSide(rawValue: raw) {
            sidebarSide = side
        }
        if let raw = defaults.string(forKey: "ow.sidebarButtonsPosition"), let pos = SidebarButtonsPosition(rawValue: raw) {
            sidebarButtonsPosition = pos
        }
        sidebarCollapsed = defaults.bool(forKey: "ow.sidebarCollapsed")
        consoleCollapsed = defaults.bool(forKey: "ow.consoleCollapsed")
        if let modRaw = defaults.string(forKey: "ow.activeModule"), let mod = SidebarModule(rawValue: modRaw) {
            activeModule = mod
        }
        if let hidden = defaults.array(forKey: "ow.hiddenModules") as? [String] {
            hiddenModules = Set(hidden.compactMap(SidebarModule.init(rawValue:)))
        }
        if let imported = defaults.array(forKey: "ow.importedFolders") as? [String] {
            importedFolderPaths = imported
        }
        if let cs = defaults.string(forKey: "ow.colorStyle") { colorStyle = cs }
        if let hex = defaults.string(forKey: "ow.accentHex") { accentHex = hex }
        if let hex2 = defaults.string(forKey: "ow.accentSecondaryHex") { accentSecondaryHex = hex2 }
        if let scheme = defaults.string(forKey: "ow.colorSchemePref") { colorSchemePref = scheme }
        if let appStyle = defaults.string(forKey: "ow.appearanceStyle") { appearanceStyle = appStyle }
        if defaults.object(forKey: "ow.glassTransparency") != nil {
            glassTransparency = defaults.double(forKey: "ow.glassTransparency")
        }
        if defaults.object(forKey: "ow.editorFontSize") != nil {
            editorFontSize = max(10, min(24, defaults.integer(forKey: "ow.editorFontSize")))
        }
        if defaults.object(forKey: "ow.smoothScrolling") != nil {
            smoothScrolling = defaults.bool(forKey: "ow.smoothScrolling")
        }
        isLoadingSettings = false
        if let data = defaults.data(forKey: "ow.quickScripts"),
           let decoded = try? JSONDecoder().decode([QuickScriptItem].self, from: data) {
            quickScripts = decoded
        } else {
            quickScripts = [
                QuickScriptItem(name: "Infinite Yield", path: "hub://infinite-yield", source: "loadstring(game:HttpGet('https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source'))()"),
                QuickScriptItem(name: "Dex++ Explorer", path: "hub://dex-plus", source: "-- Dex++ Explorer")
            ]
        }

        reloadWorkspace()
        restoreInitialTabs()
        refreshDiagnostics()
        appendLog(.info, "Initialized Opiumware Custom UI (Port \(executorPort))")
        startRobloxLogTail()
        OpiumwareBridge.shared.startAutoHookMonitor(state: self)
    }

    private func saveOpiumwarePref(_ key: String, _ value: Any) {
        guard !isLoadingSettings else { return }
        UserDefaults(suiteName: "com.opiumware.ui")?.set(value, forKey: key)
    }

    private func opiumwareSettingsURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Opiumware/settings.json")
    }

    private var isLoadingSettings = false

    func loadOpiumwareSettings() {
        isLoadingSettings = true
        defer { isLoadingSettings = false }
        if let suite = UserDefaults(suiteName: "com.opiumware.ui") {
            if let v = suite.string(forKey: "opiumware.accentColor"), !v.isEmpty { accentHex = v }
            if let v = suite.string(forKey: "opiumware.accentStyle") { colorStyle = v.capitalized }
            if let v = suite.string(forKey: "opiumware.colorScheme") { colorSchemePref = v.capitalized }
            if suite.object(forKey: "opiumware.glassThemeEnabled") != nil {
                appearanceStyle = suite.bool(forKey: "opiumware.glassThemeEnabled") ? "Liquid Glass" : "Classic"
            }
            if suite.object(forKey: "opiumware.glassTransparency") != nil {
                glassTransparency = max(0.25, min(0.90, suite.double(forKey: "opiumware.glassTransparency")))
            }
            if let v = suite.string(forKey: "opiumware.editorEngine") { editorEngine = v.capitalized }
            if suite.object(forKey: "opiumware.showMinimap") != nil { showMinimap = suite.bool(forKey: "opiumware.showMinimap") }
            if suite.object(forKey: "opiumware.luauLSPEnabled") != nil { luauLSP = suite.bool(forKey: "opiumware.luauLSPEnabled") }
            if suite.object(forKey: "opiumware.luauIntellisenseEnabled") != nil { luauIntellisense = suite.bool(forKey: "opiumware.luauIntellisenseEnabled") }
            if suite.object(forKey: "opiumware.reduceMotion") != nil { reduceMotion = suite.bool(forKey: "opiumware.reduceMotion") }
            if let v = suite.string(forKey: "opiumware.editorBackgroundPath") { editorBackgroundPath = v }
            if suite.object(forKey: "opiumware.executorPort") != nil {
                let p = suite.integer(forKey: "opiumware.executorPort")
                if p > 0 { executorPort = p; inspectionPort = p }
            }
            if suite.object(forKey: "opiumware.ai.skipExecutionPrompts") != nil {
                skipExecutionPrompts = suite.bool(forKey: "opiumware.ai.skipExecutionPrompts")
            }
            if suite.object(forKey: "opiumware.globalChatEnabled") != nil {
                globalChatEnabled = suite.bool(forKey: "opiumware.globalChatEnabled")
            }
            if let data = suite.data(forKey: "com.opiumware.roblox.accounts.metadata.v1"),
               let decoded = try? JSONDecoder().decode([SavedRobloxAccount].self, from: data) {
                savedAccounts = decoded
            }
            if suite.object(forKey: "com.opiumware.roblox.accounts.selected.v1") != nil {
                selectedAccountID = suite.integer(forKey: "com.opiumware.roblox.accounts.selected.v1")
            }
        }
        if let uiBg = UserDefaults.standard.string(forKey: "ow.uiBackgroundPath") { uiBackgroundPath = uiBg }
        if UserDefaults.standard.object(forKey: "ow.editorFontSize") != nil {
            editorFontSize = max(10, min(24, UserDefaults.standard.integer(forKey: "ow.editorFontSize")))
        }
        if UserDefaults.standard.object(forKey: "ow.smoothScrolling") != nil {
            smoothScrolling = UserDefaults.standard.bool(forKey: "ow.smoothScrolling")
        }

        guard let data = try? Data(contentsOf: opiumwareSettingsURL()),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        if let v = json["streamproof"] as? Bool { streamproof = v }
        if let v = json["raknet"] as? Bool { enableRaknet = v }
        if let v = json["redirecterrors"] as? Bool { redirectErrors = v }
        if let v = json["uncapfps"] as? Bool { uncapFPS = v; fpsCapEnabled = !v }
        if let v = json["fpsCap"] as? Int { fpsCapTarget = v }
    }

    func refreshDiagnostics() {
        guard luauLSP, let tab = activeTab else {
            problems = []
            return
        }
        var found: [String] = []
        let lines = tab.content.components(separatedBy: .newlines)
        var parens = 0
        var braces = 0
        for (idx, line) in lines.enumerated() {
            for ch in line {
                if ch == "(" { parens += 1 }
                else if ch == ")" { parens -= 1 }
                else if ch == "{" { braces += 1 }
                else if ch == "}" { braces -= 1 }
            }
            if parens < 0 { found.append("L\(idx + 1): Unmatched ')'"); parens = 0 }
            if braces < 0 { found.append("L\(idx + 1): Unmatched '}'"); braces = 0 }
        }
        if parens > 0 { found.append("EOF: \(parens) unclosed '('") }
        if braces > 0 { found.append("EOF: \(braces) unclosed '{'") }
        problems = found
    }

    func syncOpiumwareSettings() {
        guard !isLoadingSettings else { return }
        let dict: [String: Any] = [
            "fpsCap": fpsCapTarget,
            "raknet": enableRaknet,
            "redirecterrors": redirectErrors,
            "streamproof": streamproof,
            "uncapfps": uncapFPS
        ]
        if let data = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: opiumwareSettingsURL())
        }
    }

    func performWorkspaceSearch(query: String, scope: String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { searchResults = []; return }
        var results: [SearchResult] = []
        func walk(_ nodes: [WorkspaceNode]) {
            for node in nodes {
                if node.isDirectory {
                    walk(node.children)
                } else {
                    if scope != "Text", node.name.localizedCaseInsensitiveContains(q) {
                        results.append(SearchResult(url: node.url, name: node.name, line: nil, preview: node.url.path))
                    }
                    if scope != "Files",
                       let content = try? String(contentsOf: node.url, encoding: .utf8) {
                        for (idx, line) in content.components(separatedBy: .newlines).enumerated() {
                            if line.localizedCaseInsensitiveContains(q) {
                                results.append(SearchResult(url: node.url, name: node.name, line: idx + 1, preview: line.trimmingCharacters(in: .whitespaces)))
                                if results.count >= 60 { return }
                            }
                        }
                    }
                }
                if results.count >= 60 { return }
            }
        }
        walk(workspaceTree)
        searchResults = results
    }

    private func save(_ key: String, _ value: Any) {
        UserDefaults.standard.set(value, forKey: "ow.\(key)")
    }

    func selectModule(_ module: SidebarModule) {
        if activeModule == module {
            sidebarCollapsed.toggle()
        } else {
            activeModule = module
            if sidebarCollapsed { sidebarCollapsed = false }
        }
    }

    func isModuleVisible(_ module: SidebarModule) -> Bool {
        module == .settings || !hiddenModules.contains(module)
    }

    func setModuleVisible(_ module: SidebarModule, visible: Bool) {
        guard module != .settings else { return }
        if visible { hiddenModules.remove(module) } else { hiddenModules.insert(module) }
    }

    func isPinnedToQuickMenu(_ name: String) -> Bool {
        quickScripts.contains { $0.name == name }
    }

    func toggleQuickScript(name: String, path: String, source: String) {
        if let idx = quickScripts.firstIndex(where: { $0.name == name }) {
            quickScripts.remove(at: idx)
            showBanner("Removed \(name) from Quick Menu")
        } else {
            quickScripts.append(QuickScriptItem(name: name, path: path, source: source))
            showBanner("Added \(name) to Quick Menu")
        }
    }

    func resolvedQuickScriptSource(_ item: QuickScriptItem) -> String {
        if let openTab = tabs.first(where: { $0.path == item.path }) {
            return openTab.content
        }
        if !item.path.isEmpty,
           !item.path.hasPrefix("hub://"),
           FileManager.default.fileExists(atPath: item.path),
           let disk = try? String(contentsOfFile: item.path, encoding: .utf8) {
            return disk
        }
        return item.source
    }

    func reloadWorkspace() {
        let opiumRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Opiumware")
        workspaceTree = Self.buildTree(at: opiumRoot, depth: 0)
        // Auto-expand workspace & autoexec on first load
        if expandedFolders.isEmpty {
            expandedFolders.insert(opiumRoot.appendingPathComponent("workspace").path)
            expandedFolders.insert(opiumRoot.appendingPathComponent("autoexec").path)
        }
        let wsRoot = opiumRoot.appendingPathComponent("workspace")
        var allFiles: [URL] = []
        if let items = try? FileManager.default.contentsOfDirectory(at: wsRoot, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            allFiles.append(contentsOf: items)
        }

        var importedTrees: [(url: URL, nodes: [WorkspaceNode])] = []
        for path in importedFolderPaths {
            let folderURL = URL(fileURLWithPath: path, isDirectory: true)
            guard FileManager.default.fileExists(atPath: folderURL.path) else { continue }
            let nodes = Self.buildTree(at: folderURL, depth: 0)
            importedTrees.append((url: folderURL, nodes: nodes))
            if let items = try? FileManager.default.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
                allFiles.append(contentsOf: items)
            }
        }
        importedFolderTrees = importedTrees
        workspaceFiles = allFiles.sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    func importFolder(_ url: URL) {
        let path = url.path
        if !importedFolderPaths.contains(path) {
            importedFolderPaths.append(path)
        }
        expandedFolders.insert(path)
        reloadWorkspace()
        showBanner("Imported \(url.lastPathComponent)")
    }

    func removeImportedFolder(_ path: String) {
        importedFolderPaths.removeAll { $0 == path }
        reloadWorkspace()
    }

    private static func buildTree(at url: URL, depth: Int) -> [WorkspaceNode] {
        guard depth < 4,
              let items = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        else { return [] }
        return items
            .sorted { a, b in
                let aDir = (try? a.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                let bDir = (try? b.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if aDir != bDir { return aDir && !bDir }
                return a.lastPathComponent.localizedCaseInsensitiveCompare(b.lastPathComponent) == .orderedAscending
            }
            .map { item in
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                return WorkspaceNode(
                    url: item,
                    name: item.lastPathComponent,
                    isDirectory: isDir,
                    children: isDir ? buildTree(at: item, depth: depth + 1) : []
                )
            }
    }

    func toggleFolder(_ path: String) {
        if expandedFolders.contains(path) { expandedFolders.remove(path) }
        else { expandedFolders.insert(path) }
    }

    private func restoreInitialTabs() {
        let opiumRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Opiumware")
        for sub in ["autoexec", "workspace"] where tabs.count < 4 {
            let dir = opiumRoot.appendingPathComponent(sub)
            if let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                let scripts = files.filter { ["lua", "luau", "txt"].contains($0.pathExtension.lowercased()) }
                for file in scripts where tabs.count < 4 {
                    openFile(file)
                }
            }
        }
        if tabs.isEmpty {
            let defaultTab = EditorTab(
                name: "init.luau",
                path: "Opiumware > workspace > init.luau",
                content: "-- Opiumware Custom UI\nlocal Players = game:GetService(\"Players\")\nlocal lp = Players.LocalPlayer\nprint(\"[Opiumware] Ready:\", lp and lp.Name or \"Studio\")\n"
            )
            tabs = [defaultTab]
            activeTabID = defaultTab.id
        }
    }

    func startRobloxLogTail() {
        logTailTask?.cancel()
        logTailTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.pollLatestRobloxLog()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func pollLatestRobloxLog() {
        let logsDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Roblox")
        guard let files = try? FileManager.default.contentsOfDirectory(at: logsDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else { return }
        let latest = files
            .filter { $0.pathExtension.lowercased() == "log" }
            .max {
                let d1 = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let d2 = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return d1 < d2
            }
        guard let logURL = latest else { return }
        if lastLogURL != logURL {
            lastLogURL = logURL
            lastLogOffset = 0
        }
        guard let handle = try? FileHandle(forReadingFrom: logURL) else { return }
        defer { try? handle.close() }
        let fileSize = (try? handle.seekToEnd()) ?? 0
        if lastLogOffset == 0 && fileSize > 8192 {
            lastLogOffset = fileSize - 8192
        }
        guard fileSize > lastLogOffset else { return }
        try? handle.seek(toOffset: lastLogOffset)
        let data = handle.readDataToEndOfFile()
        lastLogOffset = fileSize
        guard let text = String(data: data, encoding: .utf8) else { return }
        let lines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        for line in lines.suffix(40) {
            let level: ConsoleEntry.Level
            if line.contains("Error") || line.contains("[FLog::Error]") { level = .error }
            else if line.contains("Warning") || line.contains("Warn") { level = .warning }
            else if line.contains("[FLog::Output]") { level = .log }
            else { level = .info }
            appendLog(level, line)
        }
    }

    func openFile(_ url: URL) {
        let name = url.lastPathComponent
        if let existing = tabs.first(where: { $0.path == url.path }) {
            activeTabID = existing.id
            return
        }
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? "-- Unable to read \(name)"
        let tab = EditorTab(name: name, path: url.path, content: text)
        tabs.append(tab)
        activeTabID = tab.id
    }

    func addNewTab() {
        let idx = tabs.count + 1
        let tab = EditorTab(name: "script_\(idx).luau", path: "Opiumware > workspace > script_\(idx).luau", content: "-- New Luau script\n")
        tabs.append(tab)
        activeTabID = tab.id
    }

    func closeTab(_ tab: EditorTab) {
        tabs.removeAll { $0.id == tab.id }
        if tabs.isEmpty { addNewTab() }
        else if activeTabID == tab.id { activeTabID = tabs.last?.id }
    }

    func appendLog(_ level: ConsoleEntry.Level, _ message: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        consoleEntries.append(ConsoleEntry(timestamp: fmt.string(from: Date()), level: level, message: message))
        if consoleEntries.count > 400 { consoleEntries.removeFirst(consoleEntries.count - 400) }
    }

    func showBanner(_ text: String) {
        statusBanner = text
        Task {
            try? await Task.sleep(for: .seconds(2))
            if statusBanner == text { statusBanner = nil }
        }
    }
}

extension Color {
    init?(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let intVal = UInt64(cleaned, radix: 16) else { return nil }
        let r = Double((intVal >> 16) & 0xFF) / 255.0
        let g = Double((intVal >> 8) & 0xFF) / 255.0
        let b = Double(intVal & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }

    func toHex() -> String {
        guard let ns = NSColor(self).usingColorSpace(.sRGB) else { return "#AF65AC" }
        let r = Int(round(ns.redComponent * 255))
        let g = Int(round(ns.greenComponent * 255))
        let b = Int(round(ns.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
