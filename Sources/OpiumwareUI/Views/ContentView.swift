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
            .padding(.top, 10)
            .padding(.horizontal, 10)
            .padding(.bottom, 10)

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
        .frame(minWidth: 720, minHeight: 480)
        .onAppear {
            OpiumwareBridge.shared.probePort(state: state)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            // Leave room for macOS traffic lights
            Spacer().frame(width: 68)

            Button {
                state.commandPaletteOpen.toggle()
            } label: {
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
                .background(.white.opacity(0.08))
                .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .keyboardShortcut("k", modifiers: .command)

            Button {
                state.addNewTab()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(.white.opacity(0.08))
                    .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            // Client Island Pill
            HStack(spacing: 6) {
                Circle()
                    .fill(state.isAttached ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                Text(state.attachedClientName)
                    .font(.system(size: 11.5, weight: .medium))
                Text("\(state.executorPort)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(.white.opacity(0.08))
            .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
            .clipShape(Capsule())
            .onTapGesture {
                OpiumwareBridge.shared.probePort(state: state)
            }

            Spacer()

            Button {
                if let tab = state.activeTab {
                    OpiumwareBridge.shared.execute(source: tab.content, state: state)
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 10))
                    Text("Execute")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(state.accentColor.opacity(0.35))
                .overlay(Capsule().stroke(state.accentColor.opacity(0.65), lineWidth: 1))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: .command)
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
                    .padding(10)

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
            .padding(10)
            .frame(width: 380)
            .background(.ultraThinMaterial)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.2), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }
}
