import SwiftUI

struct SidebarContainerView: View {
    @Bindable var state: AppState
    @State private var searchQuery: String = ""
    @State private var searchScope: String = "All"
    @State private var libraryQuery: String = ""
    @State private var librarySource: String = "All"
    @State private var inspectionMode: String = "Dex"
    @State private var musicTab: String = "Spotify"

    var visibleModules: [SidebarModule] {
        SidebarModule.allCases.filter { state.isModuleVisible($0) }
    }

    var collapseChevronName: String {
        let pointsRight = (state.sidebarCollapsed && state.sidebarSide == .left) || (!state.sidebarCollapsed && state.sidebarSide == .right)
        return pointsRight ? "chevron.right" : "chevron.left"
    }

    var body: some View {
        GlassCard {
            if state.sidebarCollapsed {
                collapsedRail
            } else {
                expandedSidebar
            }
        }
        .frame(width: state.sidebarCollapsed ? 48 : 265)
        .animation(state.reduceMotion ? nil : .easeInOut(duration: 0.18), value: state.sidebarCollapsed)
    }

    private var collapsedRail: some View {
        VStack(spacing: 8) {
            if state.sidebarButtonsPosition == .top {
                collapseButton
            }
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(visibleModules) { mod in
                        moduleIconButton(mod)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            if state.sidebarButtonsPosition == .bottom {
                collapseButton
            }
        }
        .padding(6)
    }

    private var expandedSidebar: some View {
        VStack(spacing: 8) {
            if state.sidebarButtonsPosition == .top {
                horizontalIconStrip
            }

            Group {
                switch state.activeModule {
                case .explorer: explorerView
                case .search: searchView
                case .ai: aiView
                case .library: libraryView
                case .inspection: inspectionView
                case .music: musicView
                case .settings: SettingsModuleView(state: state)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if state.sidebarButtonsPosition == .bottom {
                horizontalIconStrip
            }
        }
        .padding(8)
    }

    private var horizontalIconStrip: some View {
        HStack(spacing: 4) {
            if state.sidebarSide == .right {
                collapseButton
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(visibleModules) { mod in
                        moduleIconButton(mod)
                    }
                }
                .frame(minWidth: state.sidebarCollapsed ? 0 : 196, alignment: .center)
            }

            if state.sidebarSide == .left {
                collapseButton
            }
        }
        .padding(4)
        .background(.white.opacity(0.05))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.1), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func moduleIconButton(_ mod: SidebarModule) -> some View {
        let isActive = state.activeModule == mod
        return Button {
            state.selectModule(mod)
        } label: {
            Image(systemName: mod.symbolName)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 27, height: 27)
                .background(isActive ? state.accentColor.opacity(0.32) : .clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(isActive ? state.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .help(mod.title)
    }

    private var collapseButton: some View {
        Button {
            state.sidebarCollapsed.toggle()
        } label: {
            Image(systemName: collapseChevronName)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 27, height: 27)
                .background(.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .help(state.sidebarCollapsed ? "Expand Sidebar" : "Collapse Sidebar")
    }

    // MARK: - Module Views

    private var explorerView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Explorer")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button {
                    state.reloadWorkspace()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                Button {
                    state.addNewTab()
                } label: {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    Text("~/Opiumware")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 3)

                    if state.workspaceTree.isEmpty {
                        Text("No files in ~/Opiumware")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(state.workspaceTree) { node in
                            workspaceNodeView(node, depth: 0)
                        }
                    }

                    Divider().opacity(0.2).padding(.vertical, 6)

                    HStack {
                        Text("Quick Scripts")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(state.accentColor)
                        Spacer()
                        Text("\(state.quickScripts.count)")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, 2)

                    ForEach(state.quickScripts) { item in
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 9.5))
                                .foregroundStyle(state.accentColor)
                            Text(item.name)
                                .font(.system(size: 11.5))
                                .lineLimit(1)
                            Spacer()
                            Button("Run") {
                                OpiumwareBridge.shared.execute(source: item.source, state: state)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(state.accentColor.opacity(0.28))
                            .clipShape(Capsule())
                        }
                        .padding(.vertical, 3)
                        .padding(.horizontal, 4)
                    }
                }
            }
        }
    }

    private func workspaceNodeView(_ node: WorkspaceNode, depth: Int) -> AnyView {
        let expanded = state.expandedFolders.contains(node.url.path)
        let pinned = state.isPinnedToQuickMenu(node.name)
        return AnyView(
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Button {
                        if node.isDirectory {
                            state.toggleFolder(node.url.path)
                        } else {
                            state.openFile(node.url)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            if node.isDirectory {
                                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 10)
                            } else {
                                Spacer().frame(width: 10)
                            }
                            Image(systemName: node.isDirectory ? "folder.fill" : "doc.text")
                                .font(.system(size: 11))
                                .foregroundStyle(node.isDirectory ? state.accentColor : .secondary)
                            Text(node.name)
                                .font(.system(size: 11.5))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)

                    if !node.isDirectory {
                        Button {
                            let content = (try? String(contentsOf: node.url, encoding: .utf8)) ?? ""
                            state.toggleQuickScript(name: node.name, path: node.url.path, source: content)
                        } label: {
                            Text(pinned ? "Pinned" : "+ Quick")
                                .font(.system(size: 9.5, weight: .medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(pinned ? state.accentColor.opacity(0.35) : .white.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 5))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, CGFloat(depth) * 12)
                .padding(.vertical, 3)
                .padding(.horizontal, 4)

                if node.isDirectory && expanded {
                    ForEach(node.children) { child in
                        workspaceNodeView(child, depth: depth + 1)
                    }
                }
            }
        )
    }

    private var searchView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Search").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("⌘⇧F").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            TextField("Search workspace", text: $searchQuery)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11.5))
            Picker("", selection: $searchScope) {
                Text("All").tag("All")
                Text("Files").tag("Files")
                Text("Text").tag("Text")
            }
            .pickerStyle(.segmented)
            Spacer()
        }
    }

    private var aiView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AI Assistant").font(.system(size: 13, weight: .semibold))
            VStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 22))
                    .foregroundStyle(state.accentColor)
                Text(state.aiApiKey.isEmpty ? "Set up the assistant" : "Ready (\(state.aiModel))")
                    .font(.system(size: 12, weight: .semibold))
                Text(state.aiApiKey.isEmpty ? "Add an API key in Settings to use the assistant" : "Connected to \(state.aiProvider)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Open Settings") {
                    state.activeModule = .settings
                }
                .buttonStyle(.borderedProminent)
                .tint(state.accentColor)
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            Spacer()
        }
    }

    private var libraryView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Script Library").font(.system(size: 13, weight: .semibold))
            TextField("Search scripts", text: $libraryQuery)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11.5))
            Picker("", selection: $librarySource) {
                Text("All").tag("All")
                Text("ScriptBlox").tag("ScriptBlox")
                Text("Rscripts").tag("Rscripts")
            }
            .pickerStyle(.segmented)

            ScrollView {
                VStack(spacing: 8) {
                    libraryCard(name: "Infinite Yield", subtitle: "Universal Admin · ScriptBlox", code: "loadstring(game:HttpGet('https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source'))()")
                    libraryCard(name: "Dex++ Explorer", subtitle: "Instance Inspector · Opiumware", code: "-- Dex++ Explorer")
                    libraryCard(name: "SimpleSpy V3", subtitle: "RemoteEvent Spy · ScriptBlox", code: "loadstring(game:HttpGet('https://raw.githubusercontent.com/exxtremestuffs/SimpleSpySource/master/SimpleSpy.lua'))()")
                }
            }
        }
    }

    private func libraryCard(name: String, subtitle: String, code: String) -> some View {
        let pinned = state.isPinnedToQuickMenu(name)
        return VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.system(size: 11.5, weight: .semibold))
            Text(subtitle).font(.system(size: 10)).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                Button("Load") {
                    let tab = EditorTab(name: "\(name).luau", path: "hub://\(name)", content: code)
                    state.tabs.append(tab)
                    state.activeTabID = tab.id
                }
                .buttonStyle(.borderedProminent)
                .tint(state.accentColor)
                .controlSize(.small)

                Button(pinned ? "Pinned" : "+ Quick") {
                    state.toggleQuickScript(name: name, path: "hub://\(name)", source: code)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var inspectionView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Inspection").font(.system(size: 13, weight: .semibold))
            HStack {
                Text("Port \(state.executorPort)")
                    .font(.system(size: 11, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                Button("Connect") {
                    OpiumwareBridge.shared.probePort(state: state)
                }
                .buttonStyle(.borderedProminent)
                .tint(state.accentColor)
                .controlSize(.small)
            }

            Picker("", selection: $inspectionMode) {
                Text("Dex").tag("Dex")
                Text("Remotes").tag("Remotes")
                Text("Raknet").tag("Raknet")
                Text("Watch").tag("Watch")
            }
            .pickerStyle(.segmented)

            VStack(spacing: 6) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
                Text(state.isAttached ? "Inspection ready (\(inspectionMode))" : "Connect Inspection to port :\(state.executorPort)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var musicView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Music Player").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("⌘⇧M").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Picker("", selection: $musicTab) {
                Text("Spotify").tag("Spotify")
                Text("Library").tag("Library")
            }
            .pickerStyle(.segmented)
            VStack(alignment: .leading, spacing: 8) {
                Text("Connect Spotify").font(.system(size: 12, weight: .semibold))
                Text("Spotify Client ID").font(.system(size: 10)).foregroundStyle(.secondary)
                TextField("Client ID", text: $state.spotifyClientID)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))
                Button("Connect Spotify") {
                    state.showBanner("Spotify OAuth ready")
                }
                .buttonStyle(.borderedProminent)
                .tint(state.accentColor)
            }
            .padding(10)
            .background(.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            Spacer()
        }
    }
}
