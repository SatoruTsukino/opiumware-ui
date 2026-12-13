import SwiftUI

struct ContentView: View {
    @Bindable var state: AppState
    @State private var launchPlaceID: String = ""

    var body: some View {
        ZStack {
            if state.appearanceStyle == "Liquid Glass" {
                ZStack {
                    FrostedGlassBackground(
                        material: .hudWindow,
                        transparency: state.glassTransparency
                    )
                    RadialGradient(
                        colors: [state.accentColor.opacity(0.14), state.accentSecondaryColor.opacity(0.06), .clear],
                        center: .topLeading,
                        startRadius: 20,
                        endRadius: 680
                    )
                }
                .ignoresSafeArea()
            } else if state.appearanceStyle == "Frosted Glass" {
                FrostedGlassBackground(
                    material: .sidebar,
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
                            .font(.system(size: 13))
                        Text("Search or run command")
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Text("⌘K")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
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
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 34, height: 34)
                }
            }
            .buttonStyle(.plain)

            Button {
                state.addNewTab()
            } label: {
                FrostedPill {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 34, height: 34)
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 6)

            // Centered Attachment Pill + Game Icon (never overlaps when compact)
            let connectedCount = state.clients.filter(\.isConnected).count
            let selectedCount = state.executeOnAllConnected ? connectedCount : state.clients.filter { $0.isSelected && $0.isConnected }.count
            let activeClient = state.clients.first(where: { $0.port == state.executorPort }) ?? state.clients.first(where: { $0.isConnected && $0.isSelected })
            Button {
                state.clientPopoverOpen.toggle()
                OpiumwareBridge.shared.probeAllPorts(state: state)
            } label: {
                FrostedPill {
                    HStack(spacing: 7) {
                        Image(systemName: "gamecontroller.fill")
                            .font(.system(size: 12.5))
                            .foregroundStyle(connectedCount > 0 ? state.accentColor : .secondary)
                        Circle()
                            .fill(connectedCount > 0 ? Color.green : Color.orange)
                            .frame(width: 8, height: 8)
                        Text(connectedCount > 1 ? "\(connectedCount) Accounts (\(selectedCount) active)" : (activeClient?.accountName.map { "@\($0) · \(state.attachedClientName)" } ?? state.attachedClientName))
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Text(String(activeClient?.port ?? state.executorPort))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .fixedSize()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
            }
            .buttonStyle(.plain)
            .popover(isPresented: $state.clientPopoverOpen, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Multi-Instance Accounts")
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
                            if let urlStr = client.avatarURL, let url = URL(string: urlStr) {
                                AsyncImage(url: url) { phase in
                                    if let img = phase.image {
                                        img.resizable().scaledToFill()
                                    } else {
                                        Image(systemName: "person.crop.circle.fill")
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .frame(width: 24, height: 24)
                                .clipShape(Circle())
                            } else {
                                Circle()
                                    .fill(client.isConnected ? Color.green : Color.gray.opacity(0.45))
                                    .frame(width: 8, height: 8)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(client.displayName.map { "\($0) (@\(client.accountName ?? ""))" } ?? client.accountName.map { "@\($0) · \(client.name)" } ?? client.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                Text("Port \(String(client.port))\(client.pid.map { " · PID \($0)" } ?? "")\(client.placeID.map { " · Place \($0)" } ?? "")")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                state.executorPort = client.port
                                state.inspectionPort = client.port
                                state.attachedClientName = client.name
                                client.isSelected = true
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

                    Divider()
                    let selectedAcct = state.savedAccounts.first(where: { $0.UserID == state.selectedAccountID }) ?? state.savedAccounts.first
                    HStack(spacing: 6) {
                        TextField("Place ID (optional)", text: $launchPlaceID)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                        Button {
                            OpiumwareBridge.shared.launchNewInstance(for: selectedAcct, placeID: launchPlaceID, state: state)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus.rectangle.on.rectangle")
                                    .font(.system(size: 10.5))
                                Text(selectedAcct.map { "New (@\($0.Username))" } ?? "New Instance")
                                    .font(.system(size: 11, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(state.accentColor)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }

                    if !state.savedAccounts.isEmpty {
                        Divider()
                        Text("SAVED ACCOUNTS (v3)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                        ForEach(state.savedAccounts) { acct in
                            let isCurrent = state.selectedAccountID == acct.UserID
                            Button {
                                state.selectedAccountID = acct.UserID
                                state.showBanner("Selected @\(acct.Username)")
                            } label: {
                                HStack(spacing: 8) {
                                    if let urlStr = acct.AvatarURL, let url = URL(string: urlStr) {
                                        AsyncImage(url: url) { phase in
                                            if let img = phase.image {
                                                img.resizable().scaledToFill()
                                            } else {
                                                Image(systemName: "person.crop.circle.fill")
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .frame(width: 22, height: 22)
                                        .clipShape(Circle())
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(acct.DisplayName)
                                            .font(.system(size: 11.5, weight: .medium))
                                        Text("@\(acct.Username)")
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if isCurrent {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 12))
                                            .foregroundStyle(state.accentColor)
                                    }
                                }
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(12)
                .frame(width: 310)
            }

            Spacer(minLength: 6)

            Button {
                if let tab = state.activeTab {
                    OpiumwareBridge.shared.execute(source: tab.content, state: state)
                }
            } label: {
                FrostedPill(tint: state.accentColor, tintOpacity: 0.42, borderTint: state.accentColor) {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12))
                        Text("Execute")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(state.colorStyle == "Gradient" ? AnyShapeStyle(state.accentFill.opacity(0.48)) : AnyShapeStyle(Color.clear))
                }
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: .command)

            Button {
                OpiumwareBridge.shared.probePort(state: state)
                state.showBanner("Probed port :\(state.executorPort)")
            } label: {
                FrostedPill {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 34, height: 34)
                }
            }
            .buttonStyle(.plain)
            .help("Probe / Re-scan Roblox Ports")
        }
        .frame(height: 42)
        .background(WindowDragArea())
    }

    private var commandPaletteOverlay: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { state.commandPaletteOpen = false }

            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    TextField("Search scripts, open tabs, or modules...", text: $state.commandQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .onExitCommand { state.commandPaletteOpen = false }
                    Button {
                        state.commandPaletteOpen = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)

                Divider()

                let q = state.commandQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                let matchingTabs = state.tabs.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.content.localizedCaseInsensitiveContains(q) }
                let matchingFiles = state.workspaceFiles.filter { q.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(q) }.prefix(8)
                let mods = SidebarModule.allCases.filter { q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) }

                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        if !matchingTabs.isEmpty {
                            Text("OPEN TABS")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.top, 2)
                            ForEach(matchingTabs) { tab in
                                Button {
                                    state.activeTabID = tab.id
                                    state.commandPaletteOpen = false
                                } label: {
                                    HStack {
                                        Image(systemName: "doc.plaintext")
                                        Text(tab.name)
                                        Spacer()
                                        Text("Tab").font(.system(size: 10)).foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if !matchingFiles.isEmpty {
                            Text("WORKSPACE SCRIPTS")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.top, 4)
                            ForEach(Array(matchingFiles), id: \.path) { url in
                                Button {
                                    state.openFile(url)
                                    state.commandPaletteOpen = false
                                } label: {
                                    HStack {
                                        Image(systemName: "doc.text")
                                        Text(url.lastPathComponent)
                                        Spacer()
                                        Text(url.deletingLastPathComponent().lastPathComponent)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if !mods.isEmpty {
                            Text("MODULES")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.top, 4)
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
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.bottom, 8)
                }
                .frame(maxHeight: 280)
            }
            .frame(width: 420)
            .background(.ultraThinMaterial)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.2), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .onExitCommand { state.commandPaletteOpen = false }
        }
        .onKeyPress(.escape) {
            state.commandPaletteOpen = false
            return .handled
        }
    }
}
