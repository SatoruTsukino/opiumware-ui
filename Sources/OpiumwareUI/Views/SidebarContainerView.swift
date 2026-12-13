import SwiftUI

struct SidebarContainerView: View {
    @Bindable var state: AppState
    @State private var searchQuery: String = ""
    @State private var searchScope: String = "All"
    @State private var libraryQuery: String = ""
    @State private var librarySource: String = "All"
    @State private var librarySort: String = "Recommended"
    @State private var showLibraryFilters: Bool = false
    @State private var filterKeyless: Bool = false
    @State private var filterUniversal: Bool = false
    @State private var filterVerified: Bool = false
    @State private var musicTab: String = "Spotify"
    @State private var chatDraft: String = ""
    @State private var sidebarDragStart: Double?
    @State private var reloadRotation: Double = 0

    var visibleModules: [SidebarModule] {
        SidebarModule.allCases.filter { mod in
            if mod == .chat && !state.globalChatEnabled { return false }
            return state.isModuleVisible(mod)
        }
    }

    var collapseChevronName: String {
        let pointsRight = (state.sidebarCollapsed && state.sidebarSide == .left) || (!state.sidebarCollapsed && state.sidebarSide == .right)
        return pointsRight ? "chevron.right" : "chevron.left"
    }

    var body: some View {
        HStack(spacing: 0) {
            if !state.sidebarCollapsed && state.sidebarSide == .right {
                sidebarResizeHandle(invert: true)
            }
            GlassCard(liquidGlass: state.appearanceStyle == "Liquid Glass") {
                ZStack {
                    if state.sidebarCollapsed {
                        collapsedRail
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    } else {
                        expandedSidebar
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: state.sidebarSide == .left ? .leading : .trailing).combined(with: .opacity),
                                    removal: .move(edge: state.sidebarSide == .left ? .leading : .trailing).combined(with: .opacity)
                                )
                            )
                    }
                }
                .clipped()
            }
            .frame(width: state.sidebarCollapsed ? 48 : CGFloat(state.sidebarWidth))
            .animation(state.reduceMotion || state.isDraggingSplit ? nil : .spring(response: 0.30, dampingFraction: 0.84), value: state.sidebarCollapsed)

            if !state.sidebarCollapsed && state.sidebarSide == .left {
                sidebarResizeHandle(invert: false)
            }
        }
    }

    private func sidebarResizeHandle(invert: Bool) -> some View {
        ZStack {
            Color.clear
            Capsule()
                .fill(.white.opacity(0.18))
                .frame(width: 3, height: 32)
        }
        .frame(width: 8)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .onChanged { value in
                    if sidebarDragStart == nil {
                        sidebarDragStart = state.sidebarWidth
                        state.isDraggingSplit = true
                    }
                    let base = sidebarDragStart ?? state.sidebarWidth
                    let delta = invert ? -value.translation.width : value.translation.width
                    var tx = Transaction()
                    tx.disablesAnimations = true
                    withTransaction(tx) {
                        state.sidebarWidth = max(220, min(440, base + delta))
                    }
                }
                .onEnded { _ in
                    sidebarDragStart = nil
                    state.isDraggingSplit = false
                    state.sidebarWidth = state.sidebarWidth
                }
        )
    }

    private var collapsedRail: some View {
        VStack(spacing: 6) {
            if state.sidebarButtonsPosition == .top {
                collapseButton
            }
            GeometryReader { geo in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 6) {
                        Spacer(minLength: 0)
                        ForEach(visibleModules) { mod in
                            moduleIconButton(mod)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(width: geo.size.width)
                    .frame(minHeight: geo.size.height)
                    .padding(.vertical, 4)
                }
            }
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.06),
                        .init(color: .black, location: 0.94),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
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
                case .inspection: InspectionModuleView(state: state, isPopout: false)
                case .chat: chatView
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

            GeometryReader { geo in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        Spacer(minLength: 0)
                        ForEach(visibleModules) { mod in
                            moduleIconButton(mod)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 6)
                    .frame(minWidth: geo.size.width, minHeight: geo.size.height)
                }
            }
            .frame(height: 28)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.06),
                        .init(color: .black, location: 0.94),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )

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
                    let panel = NSOpenPanel()
                    panel.canChooseFiles = false
                    panel.canChooseDirectories = true
                    panel.allowsMultipleSelection = false
                    panel.prompt = "Import"
                    if panel.runModal() == .OK, let url = panel.url {
                        state.importFolder(url)
                    }
                } label: {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.plain)
                .help("Import Folder")

                Button {
                    let opiumRoot = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Opiumware")
                    NSWorkspace.shared.open(opiumRoot)
                } label: {
                    Image(systemName: "arrow.up.forward.square")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.plain)
                .help("Open ~/Opiumware Folder")

                Button {
                    withAnimation(.easeInOut(duration: 0.45)) {
                        reloadRotation += 360
                    }
                    state.reloadWorkspace()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                        .rotationEffect(.degrees(reloadRotation))
                }
                .buttonStyle(.plain)
                .help("Reload Workspace")

                Button {
                    state.addNewTab()
                } label: {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("New Tab")
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Quick Scripts")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(state.accentColor)
                        Spacer()
                        Text("\(state.quickScripts.count)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, 3)

                    if state.quickScripts.isEmpty {
                        Text("Pin scripts with + Quick below")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 4)
                    } else {
                        ForEach(state.quickScripts) { item in
                            HStack(spacing: 6) {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(state.accentColor)
                                Text(item.name)
                                    .font(.system(size: 13))
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    OpiumwareBridge.shared.execute(source: state.resolvedQuickScriptSource(item), state: state)
                                } label: {
                                    Text("Run")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 5)
                                        .background(state.accentColor.opacity(0.32))
                                        .clipShape(Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    state.toggleQuickScript(name: item.name, path: item.path, source: item.source)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 24, height: 24)
                                        .background(.white.opacity(0.06))
                                        .clipShape(Circle())
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .help("Remove from Quick Scripts")
                            }
                            .padding(.vertical, 4)
                            .padding(.horizontal, 4)
                        }
                    }

                    Divider().opacity(0.2).padding(.vertical, 6)

                    Text("~/Opiumware")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 4)

                    if state.workspaceTree.isEmpty {
                        Text("No files in ~/Opiumware")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(state.workspaceTree) { node in
                            workspaceNodeView(node, depth: 0)
                        }
                    }

                    if !state.importedFolderTrees.isEmpty {
                        Divider().opacity(0.25).padding(.vertical, 6)

                        Text("Imported Folders")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(state.accentColor)
                            .padding(.bottom, 2)

                        ForEach(state.importedFolderTrees, id: \.url.path) { entry in
                            let expanded = state.expandedFolders.contains(entry.url.path)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Button {
                                        state.toggleFolder(entry.url.path)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(.secondary)
                                                .frame(width: 12)
                                            Image(systemName: "folder.fill")
                                                .font(.system(size: 12.5))
                                                .foregroundStyle(state.accentColor)
                                            Text(entry.url.lastPathComponent)
                                                .font(.system(size: 13, weight: .medium))
                                                .lineLimit(1)
                                        }
                                        .padding(.vertical, 3)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        state.removeImportedFolder(entry.url.path)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(.secondary)
                                            .frame(width: 20, height: 20)
                                            .background(.white.opacity(0.06))
                                            .clipShape(Circle())
                                            .contentShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .help("Remove Imported Folder")
                                }

                                if expanded {
                                    ForEach(entry.nodes) { node in
                                        workspaceNodeView(node, depth: 1)
                                    }
                                }
                            }
                        }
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
                        HStack(spacing: 6) {
                            if node.isDirectory {
                                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 12)
                            } else {
                                Spacer().frame(width: 12)
                            }
                            Image(systemName: node.isDirectory ? "folder.fill" : "doc.text")
                                .font(.system(size: 12.5))
                                .foregroundStyle(node.isDirectory ? state.accentColor : .secondary)
                            Text(node.name)
                                .font(.system(size: 13))
                                .lineLimit(1)
                        }
                        .padding(.vertical, 3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if !node.isDirectory {
                        Button {
                            let content = (try? String(contentsOf: node.url, encoding: .utf8)) ?? ""
                            state.toggleQuickScript(name: node.name, path: node.url.path, source: content)
                        } label: {
                            Text(pinned ? "Pinned" : "+ Quick")
                                .font(.system(size: 11, weight: .medium))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(pinned ? state.accentColor.opacity(0.35) : .white.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .contentShape(RoundedRectangle(cornerRadius: 6))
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
                Text("Search").font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("⌘⇧F").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            TextField("Search workspace", text: $searchQuery)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                .onChange(of: searchQuery) { _, newVal in
                    state.performWorkspaceSearch(query: newVal, scope: searchScope)
                }
            SegmentedPillPicker(
                options: [("All", "All"), ("Files", "Files"), ("Text", "Text")],
                selection: $searchScope,
                accent: state.accentColor
            )
            .onChange(of: searchScope) { _, newScope in
                state.performWorkspaceSearch(query: searchQuery, scope: newScope)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if searchQuery.isEmpty {
                        Text("Type to search files & scripts in ~/Opiumware")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    } else if state.searchResults.isEmpty {
                        Text("No matches for \"\(searchQuery)\"")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(state.searchResults) { res in
                            Button {
                                state.openFile(res.url)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(res.name)
                                            .font(.system(size: 12, weight: .semibold))
                                        Spacer()
                                        if let line = res.line {
                                            Text("L\(line)")
                                                .font(.system(size: 10, design: .monospaced))
                                                .foregroundStyle(state.accentColor)
                                        }
                                    }
                                    Text(res.preview)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .padding(7)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.white.opacity(0.05))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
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
        let filtered = state.libraryScripts.filter { item in
            (librarySource == "All" || item.source == librarySource) &&
            (!filterKeyless || item.tags.contains("Keyless")) &&
            (!filterUniversal || item.tags.contains("Universal")) &&
            (!filterVerified || item.tags.contains("Verified"))
        }

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Script Library").font(.system(size: 13, weight: .semibold))
                Spacer()
                if state.libraryLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Text("\(filtered.count) results")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Button {
                    OpiumwareBridge.shared.fetchLibraryScripts(query: libraryQuery, source: librarySource, sort: librarySort, state: state)
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                TextField("Search scripts", text: $libraryQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .onSubmit {
                        OpiumwareBridge.shared.fetchLibraryScripts(query: libraryQuery, source: librarySource, sort: librarySort, state: state)
                    }
                if !libraryQuery.isEmpty {
                    Button {
                        libraryQuery = ""
                        OpiumwareBridge.shared.fetchLibraryScripts(query: "", source: librarySource, sort: librarySort, state: state)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(.black.opacity(0.24))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.12), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            SegmentedPillPicker(
                options: [("All", "All"), ("ScriptBlox", "ScriptBlox"), ("Rscripts", "Rscripts")],
                selection: $librarySource,
                accent: state.accentColor
            )
            .onChange(of: librarySource) { _, newVal in
                OpiumwareBridge.shared.fetchLibraryScripts(query: libraryQuery, source: newVal, sort: librarySort, state: state)
            }

            HStack(spacing: 6) {
                Menu {
                    Button("Recommended") { librarySort = "Recommended" }
                    Button("Most Viewed") { librarySort = "Most Viewed" }
                    Button("Newest") { librarySort = "Newest" }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles").font(.system(size: 10))
                        Text(librarySort).font(.system(size: 10.5, weight: .medium))
                        Image(systemName: "chevron.down").font(.system(size: 8))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .menuStyle(.borderlessButton)
                .onChange(of: librarySort) { _, newVal in
                    OpiumwareBridge.shared.fetchLibraryScripts(query: libraryQuery, source: librarySource, sort: newVal, state: state)
                }

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { showLibraryFilters.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "line.3.horizontal.decrease").font(.system(size: 10))
                        Text("Filters").font(.system(size: 10.5, weight: .medium))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(showLibraryFilters ? state.accentColor.opacity(0.28) : .white.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
            }

            if showLibraryFilters {
                HStack(spacing: 5) {
                    filterChip("Keyless", active: $filterKeyless)
                    filterChip("Universal", active: $filterUniversal)
                    filterChip("Verified", active: $filterVerified)
                }
            }

            if let err = state.libraryError, filtered.isEmpty {
                Text(err)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
            }

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(filtered) { item in
                        libraryCard(item)
                    }
                }
            }
        }
        .onAppear {
            if state.libraryScripts.isEmpty && !state.libraryLoading {
                OpiumwareBridge.shared.fetchLibraryScripts(query: libraryQuery, source: librarySource, sort: librarySort, state: state)
            }
        }
    }

    private func filterChip(_ title: String, active: Binding<Bool>) -> some View {
        Button {
            active.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(active.wrappedValue ? state.accentColor.opacity(0.32) : .white.opacity(0.06))
                .overlay(Capsule().stroke(active.wrappedValue ? state.accentColor.opacity(0.6) : .white.opacity(0.1), lineWidth: 1))
                .clipShape(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func libraryCard(_ item: LibraryScript) -> some View {
        let pinned = state.isPinnedToQuickMenu(item.name)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Spacer()
                HStack(spacing: 3) {
                    Image(systemName: "eye").font(.system(size: 9.5))
                    Text(item.viewsText).font(.system(size: 10))
                }
                .foregroundStyle(.secondary)
            }

            HStack {
                Text(item.game)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(item.source)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 4) {
                ForEach(item.tags, id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 9.5, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(state.accentColor.opacity(0.18))
                        .foregroundStyle(state.accentColor)
                        .clipShape(Capsule())
                }
            }

            HStack(spacing: 6) {
                Button("Run") {
                    Task {
                        let code = await OpiumwareBridge.shared.resolveLibraryCode(item)
                        OpiumwareBridge.shared.execute(source: code, state: state)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(state.accentColor)
                .controlSize(.small)

                Button("Load") {
                    Task {
                        let code = await OpiumwareBridge.shared.resolveLibraryCode(item)
                        let tab = EditorTab(name: "\(item.name).luau", path: "hub://\(item.name)", content: code)
                        state.tabs.append(tab)
                        state.activeTabID = tab.id
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(pinned ? "Pinned" : "+ Quick") {
                    Task {
                        let code = await OpiumwareBridge.shared.resolveLibraryCode(item)
                        state.toggleQuickScript(name: item.name, path: "hub://\(item.name)", source: code)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.05))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.1), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var chatView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Global Chat")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("#general")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.white.opacity(0.06))
                    .clipShape(Capsule())
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(state.globalChatMessages) { msg in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 5) {
                                    Text(msg.sender)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(msg.isSelf ? state.accentColor : .cyan)
                                    Text(msg.timestamp)
                                        .font(.system(size: 9))
                                        .foregroundStyle(.secondary)
                                }
                                Text(msg.text)
                                    .font(.system(size: 11.5))
                                    .textSelection(.enabled)
                            }
                            .padding(7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(msg.isSelf ? state.accentColor.opacity(0.14) : .white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .id(msg.id)
                        }
                    }
                }
                .onChange(of: state.globalChatMessages.count) { _, _ in
                    if let last = state.globalChatMessages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            HStack(spacing: 6) {
                TextField("Message #general…", text: $chatDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .onSubmit { sendChatDraft() }

                Button {
                    sendChatDraft()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(state.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func sendChatDraft() {
        let trimmed = chatDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        state.globalChatMessages.append(
            GlobalChatMessage(sender: NSUserName(), text: trimmed, timestamp: df.string(from: Date()), isSelf: true)
        )
        chatDraft = ""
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

struct InspectionModuleView: View {
    @Bindable var state: AppState
    var isPopout: Bool
    @State private var inspectionMode: String = "Dex"
    @State private var inspectionQuery: String = ""
    @State private var expandedPaths: Set<String> = []
    @State private var captureRemotes: Bool = false
    @State private var captureRaknet: Bool = false
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 13))
                        .foregroundStyle(state.accentColor)
                    Text("Inspection")
                        .font(.system(size: 14, weight: .semibold))
                }
                Spacer()
                if !isPopout {
                    Button {
                        openWindow(id: "inspection")
                    } label: {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 12))
                            .padding(5)
                            .background(.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .help("Popout Inspection")
                }
            }

            HStack(spacing: 6) {
                Menu {
                    ForEach(8390...8395, id: \.self) { port in
                        Button("Port \(String(port))") {
                            state.inspectionPort = port
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "server.rack")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Text("Port \(String(state.inspectionPort))")
                            .font(.system(size: 12, design: .monospaced))
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.06))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.1), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .menuStyle(.borderlessButton)

                Button {
                    if state.inspectionConnected {
                        OpiumwareBridge.shared.disconnectInspection(state: state)
                    } else {
                        OpiumwareBridge.shared.connectInspection(state: state)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: state.inspectionConnected ? "xmark.circle" : "link").font(.system(size: 10.5))
                        Text(state.inspectionConnecting ? "..." : (state.inspectionConnected ? "Disconnect" : "Connect"))
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(state.inspectionConnected ? Color.red.opacity(0.75) : state.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .contentShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(state.inspectionConnecting)
            }

            HStack {
                Menu {
                    Button("Poll: 1s") { state.inspectionPollSeconds = 1.0 }
                    Button("Poll: 2s") { state.inspectionPollSeconds = 2.0 }
                    Button("Poll: 5s") { state.inspectionPollSeconds = 5.0 }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "clock.arrow.circlepath").font(.system(size: 10.5))
                        Text("Poll: \(Int(state.inspectionPollSeconds))s").font(.system(size: 11))
                        Image(systemName: "chevron.down").font(.system(size: 8))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .menuStyle(.borderlessButton)

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: state.inspectionConnected ? "checkmark.circle.fill" : "xmark.circle")
                        .font(.system(size: 10.5))
                    Text(state.inspectionStatusText)
                        .font(.system(size: 11))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((state.inspectionConnected ? Color.green : Color.white).opacity(state.inspectionConnected ? 0.16 : 0.06))
                .foregroundStyle(state.inspectionConnected ? Color.green : .secondary)
                .clipShape(RoundedRectangle(cornerRadius: 7))
            }

            SegmentedPillPicker(
                options: [("Dex", "Dex"), ("Remotes", "Remotes"), ("Raknet", "Raknet"), ("Watch", "Watch")],
                selection: $inspectionMode,
                accent: state.accentColor
            )

            if !state.inspectionConnected {
                VStack(spacing: 6) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                    Text("Connect the Inspection tool")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("Click Connect to inspect live DataModel & Remotes on port :\(String(state.executorPort == state.inspectionPort ? state.executorPort : state.inspectionPort))")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                if inspectionMode == "Dex" {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        TextField("Search instances...", text: $inspectionQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .onSubmit {
                                OpiumwareBridge.shared.searchInspection(query: inspectionQuery, state: state)
                            }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.22))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.1), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        if inspectionMode == "Dex" {
                            if state.inspectionStatusText.contains("In Menu") {
                                Text("Roblox is on Home Menu — join a game to inspect.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            } else if state.inspectionNodes.isEmpty {
                                Text("Waiting for snapshot from Roblox...")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(state.inspectionNodes) { node in
                                    inspectionNodeRow(node, depth: 0)
                                }
                            }
                        } else if inspectionMode == "Remotes" {
                            SlidingToggle(title: "Capture Remotes", isOn: $captureRemotes, accent: state.accentColor)
                                .onChange(of: captureRemotes) { _, on in
                                    OpiumwareBridge.shared.setCapture(target: "remotes", enabled: on, state: state)
                                }
                            if state.inspectionRemotes.isEmpty {
                                Text("No RemoteEvents captured yet")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(state.inspectionRemotes, id: \.self) { remote in
                                    Text(remote)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .padding(.vertical, 2)
                                }
                            }
                        } else if inspectionMode == "Raknet" {
                            SlidingToggle(title: "Capture Raknet", isOn: $captureRaknet, accent: state.accentColor)
                                .onChange(of: captureRaknet) { _, on in
                                    OpiumwareBridge.shared.setCapture(target: "raknet", enabled: on, state: state)
                                }
                            if state.inspectionPackets.isEmpty {
                                Text("No RakNet packets captured yet")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(state.inspectionPackets, id: \.self) { pkt in
                                    Text(pkt)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .padding(.vertical, 2)
                                }
                            }
                        } else {
                            if state.inspectionWatches.isEmpty {
                                Text("No watched properties")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(state.inspectionWatches, id: \.self) { w in
                                    Text(w)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .padding(.vertical, 2)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if inspectionMode == "Dex", let sel = state.selectedInspectionNode {
                    Divider().opacity(0.2)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 5) {
                            let icon = classIcon(for: sel.className)
                            Image(systemName: icon.symbol)
                                .font(.system(size: 11))
                                .foregroundStyle(icon.color)
                            Text(sel.name)
                                .font(.system(size: 11.5, weight: .semibold))
                            Spacer()
                            if sel.className.contains("Script") {
                                Button("Decompile") {
                                    OpiumwareBridge.shared.decompileNode(sel, state: state)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(state.accentColor)
                                .controlSize(.mini)
                            }
                        }
                        ScrollView {
                            VStack(alignment: .leading, spacing: 3) {
                                ForEach(state.inspectionProperties, id: \.0) { k, v in
                                    HStack {
                                        Text(k)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(v)
                                            .font(.system(size: 10, design: .monospaced))
                                            .lineLimit(1)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 115)
                    }
                    .padding(8)
                    .background(.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private func inspectionNodeRow(_ node: InspectionNode, depth: Int) -> AnyView {
        let expanded = expandedPaths.contains(node.path)
        let isSelected = state.selectedInspectionNode?.path == node.path
        return AnyView(
            VStack(alignment: .leading, spacing: 2) {
                Button {
                    OpiumwareBridge.shared.inspectNode(node, state: state)
                    if expanded {
                        expandedPaths.remove(node.path)
                    } else {
                        expandedPaths.insert(node.path)
                        Task {
                            await OpiumwareBridge.shared.fetchInspectionChildren(nodeID: node.path, state: state)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                            .frame(width: 10)
                        let icon = classIcon(for: node.className)
                        Image(systemName: icon.symbol)
                            .font(.system(size: 10.5))
                            .foregroundStyle(icon.color)
                            .frame(width: 13)
                        Text(node.name)
                            .font(.system(size: 11.5, weight: .medium))
                        Text(node.className)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.leading, CGFloat(depth) * 12)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 4)
                    .background(isSelected ? state.accentColor.opacity(0.22) : .clear)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if expanded, let children = node.children {
                    ForEach(children) { child in
                        inspectionNodeRow(child, depth: depth + 1)
                    }
                }
            }
        )
    }

    private func classIcon(for className: String) -> (symbol: String, color: Color) {
        switch className {
        case "DataModel": return ("globe", .cyan)
        case "Workspace": return ("cube.transparent", .blue)
        case "Players": return ("person.2.fill", .green)
        case "Player": return ("person.fill", .green)
        case "Lighting": return ("sun.max.fill", .yellow)
        case "ReplicatedStorage", "ReplicatedFirst", "ServerStorage": return ("archivebox.fill", .indigo)
        case "ServerScriptService": return ("terminal.fill", .orange)
        case "StarterGui", "PlayerGui", "ScreenGui": return ("macwindow", .pink)
        case "StarterPack", "Backpack", "Tool": return ("backpack.fill", .brown)
        case "StarterPlayer", "StarterPlayerScripts", "StarterCharacterScripts": return ("figure.walk", .mint)
        case "SoundService", "Sound": return ("speaker.wave.2.fill", .teal)
        case "LocalScript": return ("doc.text.fill", .cyan)
        case "ModuleScript": return ("shippingbox.fill", .purple)
        case "Script": return ("scroll.fill", .green)
        case "RemoteEvent", "UnreliableRemoteEvent": return ("bolt.horizontal.fill", .yellow)
        case "RemoteFunction": return ("arrow.left.arrow.right", .orange)
        case "BindableEvent", "BindableFunction": return ("link", .indigo)
        case "Folder": return ("folder.fill", .yellow)
        case "Model": return ("cube.fill", .orange)
        case "Part", "MeshPart", "UnionOperation", "WedgePart", "CornerWedgePart": return ("square.3.layers.3d", .gray)
        case "Camera": return ("camera.fill", .red)
        case "Humanoid": return ("figure.stand", .mint)
        case "Frame", "ScrollingFrame", "TextLabel", "TextButton", "ImageLabel", "ImageButton", "TextBox": return ("rectangle.on.rectangle", .pink)
        case "ValueBase", "StringValue", "IntValue", "NumberValue", "BoolValue", "ObjectValue": return ("tag.fill", .teal)
        default: return ("puzzlepiece.extension.fill", .secondary)
        }
    }
}
