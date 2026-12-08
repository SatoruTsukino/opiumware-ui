import SwiftUI

struct ContentView: View {
    @Bindable var state: AppState

    var body: some View {
        ZStack {
            FrostedGlassBackground(
                material: state.appearanceStyle == "Liquid Glass" ? .hudWindow : .underWindowBackground,
                transparency: state.glassTransparency
            )
            .ignoresSafeArea()

            WindowFramePersistence(autosaveName: "OpiumwareCustomUIMainWindow")
                .frame(width: 0, height: 0)

            VStack(spacing: 8) {
                topBar

                HStack(spacing: 8) {
                    if state.sidebarSide == .left {
                        SidebarContainerView(state: state)
                        EditorConsoleView(state: state)
                    } else {
                        EditorConsoleView(state: state)
                        SidebarContainerView(state: state)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
            .padding(.top, 10)
            .ignoresSafeArea(.container, edges: .top)

            if state.commandPaletteOpen {
                commandPaletteOverlay
            }

            if let banner = state.statusBanner {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Text(banner)
                            .font(.system(size: 11.5, weight: .medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(state.accentColor.opacity(0.6), lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .padding(18)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .frame(minWidth: 780, minHeight: 500)
        .onAppear {
            OpiumwareBridge.shared.probePort(state: state)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            InlineTrafficLights()

            Button {
                state.commandPaletteOpen.toggle()
            } label: {
                FrostedPill {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11))
                        Text("Search or run command")
                            .font(.system(size: 11.5))
                        Text("⌘K")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }
            .buttonStyle(.plain)
            .keyboardShortcut("k", modifiers: .command)

            Button {
                state.activeModule = .ai
                state.sidebarCollapsed = false
            } label: {
                FrostedPill {
                    Image(systemName: "mic")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
            }
            .buttonStyle(.plain)

            Button {
                state.addNewTab()
            } label: {
                FrostedPill {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            // Client Island Pill
            FrostedPill {
                HStack(spacing: 6) {
                    Circle()
                        .fill(state.isAttached ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(state.attachedClientName)
                        .font(.system(size: 11.5, weight: .medium))
                    Text(String(state.executorPort))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .onTapGesture {
                OpiumwareBridge.shared.probePort(state: state)
            }

            Spacer()

            Button {
                if let tab = state.activeTab {
                    OpiumwareBridge.shared.execute(source: tab.content, state: state)
                }
            } label: {
                FrostedPill(tint: state.accentColor, tintOpacity: 0.42, borderTint: state.accentColor) {
                    HStack(spacing: 5) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10))
                        Text("Execute")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                }
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: .command)

            Button {
                OpiumwareBridge.shared.probePort(state: state)
                state.showBanner("Probed port :\(state.executorPort)")
            } label: {
                FrostedPill {
                    Image(systemName: "cube.transparent")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
            }
            .buttonStyle(.plain)
        }
        .frame(height: 34)
    }

    private var commandPaletteOverlay: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture { state.commandPaletteOpen = false }

            VStack(spacing: 8) {
                TextField("Type a command or module...", text: $state.commandQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .padding(.horizontal, 10)
            .padding(.bottom, 10)
            .padding(.top, 10)
            .ignoresSafeArea(.container, edges: .top)

                Divider()

                ForEach(SidebarModule.allCases) { mod in
                    Button {
                        state.activeModule = mod
                        state.sidebarCollapsed = false
                        state.commandPaletteOpen = false
                    } label: {
                        HStack {
                            Image(systemName: mod.symbolName)
                            Text("Open \(mod.title)")
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
            .padding(.top, 10)
            .ignoresSafeArea(.container, edges: .top)
            .frame(width: 380)
            .background(.ultraThinMaterial)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.2), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }
}
