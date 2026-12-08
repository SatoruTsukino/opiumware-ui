import SwiftUI

@main
struct OpiumwareUIApp: App {
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView(state: state)
                .preferredColorScheme(preferredScheme)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Script Tab") {
                    state.addNewTab()
                }
                .keyboardShortcut("t", modifiers: .command)
            }
            CommandMenu("Executor") {
                Button("Execute Active Tab") {
                    if let tab = state.activeTab {
                        OpiumwareBridge.shared.execute(source: tab.content, state: state)
                    }
                }
                .keyboardShortcut(.return, modifiers: .command)

                Button("Execute Clipboard") {
                    OpiumwareBridge.shared.executeClipboard(state: state)
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])

                Divider()

                Button("Toggle 3-Column Split") {
                    state.threeColumnSplit.toggle()
                }
                .keyboardShortcut("\\", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra {
            MenuBarQuickMenuView(state: state)
        } label: {
            MenuBarLabelView()
        }
        .menuBarExtraStyle(.window)
    }

    private var preferredScheme: ColorScheme? {
        switch state.colorSchemePref {
        case "Light": return .light
        case "Dark": return .dark
        default: return nil
        }
    }
}
