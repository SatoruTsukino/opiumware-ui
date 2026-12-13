import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()
    let menuBar = MenuBarController()
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar.setup(state: state)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if mods == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
                if let tab = self.state.activeTab {
                    self.state.closeTab(tab)
                    return nil
                }
            }
            if mods == .command, event.charactersIgnoringModifiers == "," {
                self.state.activeModule = .settings
                self.state.sidebarCollapsed = false
                return nil
            }
            return event
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            if let win = NSApp.windows.first(where: { $0.canBecomeMain }) ?? NSApp.windows.first {
                win.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        OpiumwareBridge.shared.stopMCP(state: state)
    }
}

@main
enum CopiumwareEntryPoint {
    static func main() {
        if CommandLine.arguments.contains("--mcp") {
            CopiumwareMCPServer.runLoop()
        } else {
            OpiumwareUIApp.main()
        }
    }
}

struct OpiumwareUIApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView(state: appDelegate.state)
                .preferredColorScheme(preferredScheme)
        }
        .defaultSize(width: 1120, height: 700)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    appDelegate.state.activeModule = .settings
                    appDelegate.state.sidebarCollapsed = false
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(replacing: .newItem) {
                Button("New Script Tab") {
                    appDelegate.state.addNewTab()
                }
                .keyboardShortcut("t", modifiers: .command)
            }
            CommandMenu("Executor") {
                Button("Execute Active Tab") {
                    if let tab = appDelegate.state.activeTab {
                        OpiumwareBridge.shared.execute(source: tab.content, state: appDelegate.state)
                    }
                }
                .keyboardShortcut(.return, modifiers: .command)

                Button("Execute Clipboard") {
                    OpiumwareBridge.shared.executeClipboard(state: appDelegate.state)
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])

                Divider()

                Button("Toggle 3-Column Split") {
                    appDelegate.state.threeColumnSplit.toggle()
                }
                .keyboardShortcut("\\", modifiers: [.command, .shift])
            }
        }

        Window("Console", id: "console") {
            ZStack {
                FrostedGlassBackground(transparency: appDelegate.state.glassTransparency)
                    .ignoresSafeArea()
                ConsolePanelView(state: appDelegate.state, isPopout: true)
                    .padding(10)
            }
            .preferredColorScheme(preferredScheme)
        }
        .defaultSize(width: 480, height: 420)

        Window("Inspection", id: "inspection") {
            ZStack {
                FrostedGlassBackground(transparency: appDelegate.state.glassTransparency)
                    .ignoresSafeArea()
                InspectionModuleView(state: appDelegate.state, isPopout: true)
                    .padding(12)
            }
            .preferredColorScheme(preferredScheme)
        }
        .defaultSize(width: 420, height: 540)
    }

    private var preferredScheme: ColorScheme? {
        switch appDelegate.state.colorSchemePref {
        case "Light": return .light
        case "Dark": return .dark
        default: return nil
        }
    }
}
