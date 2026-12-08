import SwiftUI

struct ContentView: View {
    @Bindable var state: AppState

    var body: some View {
        ZStack {
            if state.appearanceStyle == "Liquid Glass" {
                FrostedGlassBackground(
                    material: .hudWindow,
                    transparency: state.glassTransparency
                )
                .ignoresSafeArea()
            } else {
                Color(red: 0.08, green: 0.08, blue: 0.10)
                    .ignoresSafeArea()
            }

            if !state.uiBackgroundPath.isEmpty,
               let bgImg = NSImage(contentsOfFile: state.uiBackgroundPath) {
                Image(nsImage: bgImg)
                    .resizable()
                    .scaledToFill()
                    .opacity(0.28)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            WindowFramePersistence(autosaveName: "OpiumwareCustomUIMainWindow", streamproof: state.streamproof)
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

            // Client Island Pill (Multi-Instance Selector)
            let connectedCount = state.clients.filter(\.isConnected).count
            let selectedCount = state.executeOnAllConnected ? connectedCount : state.clients.filter { $0.isSelected && $0.isConnected }.count
            Button {
                state.clientPopoverOpen.toggle()
                OpiumwareBridge.shared.probeAllPorts(state: state)
            } label: {
                FrostedPill {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(connectedCount > 0 ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(connectedCount > 1 ? "\(connectedCount) Clients (\(selectedCount) active)" : state.attachedClientName)
                            .font(.system(size: 11.5, weight: .medium))
                        Text(String(state.clients.first(where: { $0.isConnected && $0.isSelected })?.port ?? state.executorPort))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }
            .buttonStyle(.plain)
            .popover(isPresented: $state.clientPopoverOpen, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Multi-Instance Clients")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Button {
                            OpiumwareBridge.shared.probeAllPorts(state: state)
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.plain)
                    }

                    SlidingToggle(title: "Execute on All Connected", isOn: $state.executeOnAllConnected, accent: state.accentColor)

                    Divider()

                    ForEach($state.clients) { $client in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(client.isConnected ? Color.green : Color.gray.opacity(0.45))
                                .frame(width: 7, height: 7)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(client.name)
                                    .font(.system(size: 12, weight: .medium))
                                Text("Port \(String(client.port))\(client.placeID.map { " · Place \($0)" } ?? "") · \(client.isConnected ? "Connected" : "Offline")")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                state.executorPort = client.port
                                state.inspectionPort = client.port
                                state.attachedClientName = client.name
                            }
                            Spacer()
                            if let pid = client.pid {
                                Button {
                                    NSRunningApplication(processIdentifier: pid)?.activate()
                                } label: {
                                    Image(systemName: "macwindow")
                                        .font(.system(size: 11))
                                }
                                .buttonStyle(.plain)
                                .help("Focus Roblox Window")
                            }
                            Toggle("", isOn: $client.isSelected)
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                                .disabled(state.executeOnAllConnected)
                        }
                    }
                }
                .padding(12)
                .frame(width: 260)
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
                    .background(state.colorStyle == "Gradient" ? AnyShapeStyle(state.accentFill.opacity(0.35)) : AnyShapeStyle(Color.clear))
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

                let q = state.commandQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                let mods = SidebarModule.allCases.filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) }
                ForEach(mods) { mod in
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
                        .contentShape(Rectangle())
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
