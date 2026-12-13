import SwiftUI
import UniformTypeIdentifiers

struct EditorConsoleView: View {
    @Bindable var state: AppState
    @State private var dragStartSize: Double?
    @State private var dragStartedCollapsed: Bool = false
    @State private var hoveringHandle: Bool = false
    @State private var draggingTab: EditorTab?

    var body: some View {
        if state.threeColumnSplit {
            if state.sidebarSide == .left {
                HStack(spacing: 0) {
                    GlassCard(liquidGlass: state.appearanceStyle == "Liquid Glass") { editorPane }
                    horizontalResizeHandle(invert: true)
                    if !state.consoleCollapsed {
                        GlassCard(liquidGlass: state.appearanceStyle == "Liquid Glass") { ConsolePanelView(state: state, isPopout: false) }
                            .frame(width: CGFloat(state.consoleWidth))
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .animation(state.reduceMotion || state.isDraggingSplit ? nil : .spring(response: 0.28, dampingFraction: 0.85), value: state.consoleCollapsed)
            } else {
                HStack(spacing: 0) {
                    if !state.consoleCollapsed {
                        GlassCard(liquidGlass: state.appearanceStyle == "Liquid Glass") { ConsolePanelView(state: state, isPopout: false) }
                            .frame(width: CGFloat(state.consoleWidth))
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                    horizontalResizeHandle(invert: false)
                    GlassCard(liquidGlass: state.appearanceStyle == "Liquid Glass") { editorPane }
                }
                .animation(state.reduceMotion || state.isDraggingSplit ? nil : .spring(response: 0.28, dampingFraction: 0.85), value: state.consoleCollapsed)
            }
        } else {
            VStack(spacing: 0) {
                GlassCard(liquidGlass: state.appearanceStyle == "Liquid Glass") { editorPane }
                verticalResizeHandle
                if !state.consoleCollapsed {
                    GlassCard(liquidGlass: state.appearanceStyle == "Liquid Glass") { ConsolePanelView(state: state, isPopout: false) }
                        .frame(height: CGFloat(state.consoleHeight))
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(state.reduceMotion || state.isDraggingSplit ? nil : .spring(response: 0.28, dampingFraction: 0.85), value: state.consoleCollapsed)
        }
    }

    private func horizontalResizeHandle(invert: Bool) -> some View {
        ZStack {
            Color.clear
            Capsule()
                .fill(.white.opacity(hoveringHandle || state.consoleCollapsed ? 0.42 : 0.18))
                .frame(width: 4, height: state.consoleCollapsed ? 44 : 32)
        }
        .frame(width: 10)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveringHandle = inside
            if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .onTapGesture {
            if state.consoleCollapsed {
                withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                    state.consoleCollapsed = false
                }
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if dragStartSize == nil {
                        dragStartedCollapsed = state.consoleCollapsed
                        dragStartSize = dragStartedCollapsed ? 0 : state.consoleWidth
                        state.isDraggingSplit = true
                    }
                    let base = dragStartSize ?? state.consoleWidth
                    let delta = invert ? -value.translation.width : value.translation.width
                    let candidate = base + delta

                    if dragStartedCollapsed {
                        if candidate > 45 {
                            withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                state.consoleCollapsed = false
                            }
                            dragStartedCollapsed = false
                            dragStartSize = 220 - delta
                            var tx = Transaction()
                            tx.disablesAnimations = true
                            withTransaction(tx) {
                                state.consoleWidth = max(220, min(520, candidate))
                            }
                        }
                        return
                    }

                    if candidate < 140 {
                        if !state.consoleCollapsed {
                            withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                state.consoleCollapsed = true
                            }
                        }
                    } else {
                        if state.consoleCollapsed {
                            withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                state.consoleCollapsed = false
                            }
                        }
                        var tx = Transaction()
                        tx.disablesAnimations = true
                        withTransaction(tx) {
                            state.consoleWidth = max(220, min(520, candidate))
                        }
                    }
                }
                .onEnded { _ in
                    dragStartSize = nil
                    dragStartedCollapsed = false
                    state.isDraggingSplit = false
                    state.consoleWidth = state.consoleWidth
                }
        )
        .help(state.consoleCollapsed ? "Click or drag to expand Console" : "Drag to resize · Keep dragging past edge to collapse")
    }

    private var verticalResizeHandle: some View {
        ZStack {
            Color.clear
            Capsule()
                .fill(.white.opacity(hoveringHandle || state.consoleCollapsed ? 0.42 : 0.18))
                .frame(width: state.consoleCollapsed ? 44 : 32, height: 4)
        }
        .frame(height: 10)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveringHandle = inside
            if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
        }
        .onTapGesture {
            if state.consoleCollapsed {
                withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                    state.consoleCollapsed = false
                }
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if dragStartSize == nil {
                        dragStartedCollapsed = state.consoleCollapsed
                        dragStartSize = dragStartedCollapsed ? 0 : state.consoleHeight
                        state.isDraggingSplit = true
                    }
                    let base = dragStartSize ?? state.consoleHeight
                    let candidate = base - value.translation.height

                    if dragStartedCollapsed {
                        if candidate > 45 {
                            withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                state.consoleCollapsed = false
                            }
                            dragStartedCollapsed = false
                            dragStartSize = 120 + value.translation.height
                            var tx = Transaction()
                            tx.disablesAnimations = true
                            withTransaction(tx) {
                                state.consoleHeight = max(120, min(420, candidate))
                            }
                        }
                        return
                    }

                    if candidate < 40 {
                        if !state.consoleCollapsed {
                            withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                state.consoleCollapsed = true
                            }
                        }
                    } else {
                        if state.consoleCollapsed {
                            withAnimation(state.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                state.consoleCollapsed = false
                            }
                        }
                        var tx = Transaction()
                        tx.disablesAnimations = true
                        withTransaction(tx) {
                            state.consoleHeight = max(120, min(420, candidate))
                        }
                    }
                }
                .onEnded { _ in
                    dragStartSize = nil
                    dragStartedCollapsed = false
                    state.isDraggingSplit = false
                    state.consoleHeight = state.consoleHeight
                }
        )
        .help(state.consoleCollapsed ? "Click or drag to expand Console" : "Drag to resize · Keep dragging past edge to collapse")
    }

    private var editorPane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(state.tabs) { tab in
                            let isActive = state.activeTab?.id == tab.id
                            HStack(spacing: 6) {
                                Image(systemName: "doc.text")
                                    .font(.system(size: 10))
                                    .foregroundStyle(isActive ? state.accentColor : .secondary)
                                Text(tab.name)
                                    .font(.system(size: 11.5, weight: isActive ? .semibold : .regular))
                                Button {
                                    state.closeTab(tab)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .semibold))
                                        .opacity(0.65)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(isActive ? state.accentColor.opacity(0.24) : .white.opacity(0.04))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isActive ? state.accentColor.opacity(0.55) : .white.opacity(0.08), lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                            .onTapGesture { state.activeTabID = tab.id }
                            .onDrag {
                                draggingTab = tab
                                return NSItemProvider(object: tab.id.uuidString as NSString)
                            }
                            .onDrop(of: [.text], delegate: TabReorderDropDelegate(targetTab: tab, tabs: $state.tabs, draggingTab: $draggingTab, reduceMotion: state.reduceMotion))
                        }
                    }
                }

                Button {
                    state.addNewTab()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(.white.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(.white.opacity(0.14), lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)

            Divider().opacity(0.18)

            if let tab = state.activeTab {
                let pinned = state.isPinnedToQuickMenu(tab.name)
                HStack {
                    Text(tab.path)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        state.toggleQuickScript(name: tab.name, path: tab.path, source: tab.content)
                    } label: {
                        Text(pinned ? "Pinned to Quick Menu" : "+ Quick Menu")
                            .font(.system(size: 10, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(pinned ? state.accentColor.opacity(0.32) : .white.opacity(0.08))
                            .overlay(Capsule().stroke(pinned ? state.accentColor.opacity(0.55) : .white.opacity(0.12), lineWidth: 1))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }

            Divider().opacity(0.12)

            ZStack {
                if !state.editorBackgroundPath.isEmpty,
                   let img = NSImage(contentsOfFile: state.editorBackgroundPath) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .opacity(0.22)
                        .clipped()
                        .allowsHitTesting(false)
                }
                LuauCodeEditor(
                    text: Binding(
                        get: { state.activeTab?.content ?? "" },
                        set: { newValue in
                            guard var tab = state.activeTab else { return }
                            tab.content = newValue
                            state.activeTab = tab
                        }
                    ),
                    fontSize: state.editorFontSize,
                    accentHex: state.accentHex,
                    showMinimap: state.showMinimap,
                    smoothScrolling: state.smoothScrolling,
                    intellisense: state.luauIntellisense,
                    editorEngine: state.editorEngine
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
    }
}

struct ConsolePanelView: View {
    @Bindable var state: AppState
    var isPopout: Bool
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(ConsoleTab.allCases) { tab in
                            let isActive = state.activeConsoleTab == tab
                            Button {
                                state.activeConsoleTab = tab
                                if tab == .problems { state.refreshDiagnostics() }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(tab.rawValue)
                                    if tab == .problems && !state.problems.isEmpty {
                                        Text("\(state.problems.count)")
                                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Color.orange.opacity(0.28))
                                            .foregroundStyle(.orange)
                                            .clipShape(Capsule())
                                    }
                                }
                                .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(isActive ? state.accentColor.opacity(0.28) : .clear)
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(isActive ? state.accentColor.opacity(0.5) : .clear, lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Spacer()
                if !isPopout {
                    Button {
                        openWindow(id: "console")
                    } label: {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Popout Console")
                }
                Button {
                    state.consoleEntries.removeAll()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear Console")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)

            Divider().opacity(0.15)

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    TextField("Filter console", text: $state.consoleFilter)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.black.opacity(0.24))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.1), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 8))

                HStack(spacing: 4) {
                    ForEach(ConsoleEntry.Level.allCases, id: \.self) { lvl in
                        let on = state.enabledLogLevels.contains(lvl)
                        Button {
                            if on { state.enabledLogLevels.remove(lvl) }
                            else { state.enabledLogLevels.insert(lvl) }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: on ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 9))
                                Text(lvl == .warning ? "Warn" : lvl.rawValue)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3)
                            .frame(maxWidth: .infinity)
                            .background(on ? levelColor(lvl).opacity(0.22) : .white.opacity(0.05))
                            .foregroundStyle(on ? levelColor(lvl) : .secondary)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(on ? levelColor(lvl).opacity(0.45) : .clear, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            Divider().opacity(0.12)

            if state.activeConsoleTab == .problems {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        if !state.luauLSP {
                            Text("Luau LSP is disabled in Settings")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        } else if state.problems.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text("No problems detected")
                                    .foregroundStyle(.secondary)
                            }
                            .font(.system(size: 11))
                        } else {
                            ForEach(Array(state.problems.enumerated()), id: \.offset) { _, prob in
                                HStack(alignment: .top, spacing: 6) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.orange)
                                        .padding(.top, 2)
                                    Text(prob)
                                        .font(.system(size: 11, design: .monospaced))
                                        .textSelection(.enabled)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(10)
                }
            } else {
                ScrollViewReader { proxy in
                    ZStack(alignment: .bottomTrailing) {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 5) {
                                ForEach(filteredLogs) { entry in
                                    HStack(alignment: .top, spacing: 6) {
                                        Circle()
                                            .fill(levelColor(entry.level))
                                            .frame(width: 5, height: 5)
                                            .padding(.top, 5)
                                        Text(entry.timestamp)
                                            .foregroundStyle(.secondary)
                                        Text(entry.message)
                                            .textSelection(.enabled)
                                    }
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id(entry.id)
                                }
                            }
                            .padding(10)
                        }

                        if let last = filteredLogs.last {
                            Button {
                                withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                            } label: {
                                Image(systemName: "arrow.down")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(state.accentColor)
                                    .clipShape(Circle())
                                    .shadow(radius: 4)
                            }
                            .buttonStyle(.plain)
                            .padding(10)
                        }
                    }
                }
            }
        }
    }

    private var filteredLogs: [ConsoleEntry] {
        state.consoleEntries.filter { entry in
            state.enabledLogLevels.contains(entry.level) &&
            (state.consoleFilter.isEmpty || entry.message.localizedCaseInsensitiveContains(state.consoleFilter))
        }
    }

    private func levelColor(_ level: ConsoleEntry.Level) -> Color {
        switch level {
        case .log: return .purple
        case .error: return .red
        case .warning: return .orange
        case .info: return .blue
        }
    }
}

private struct TabReorderDropDelegate: DropDelegate {
    let targetTab: EditorTab
    @Binding var tabs: [EditorTab]
    @Binding var draggingTab: EditorTab?
    let reduceMotion: Bool

    func dropEntered(info: DropInfo) {
        guard let dragging = draggingTab,
              dragging.id != targetTab.id,
              let from = tabs.firstIndex(where: { $0.id == dragging.id }),
              let to = tabs.firstIndex(where: { $0.id == targetTab.id }) else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.84)) {
            tabs.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingTab = nil
        return true
    }
}
