import SwiftUI

struct EditorConsoleView: View {
    @Bindable var state: AppState

    var body: some View {
        if state.threeColumnSplit {
            if state.sidebarSide == .left {
                HStack(spacing: 8) {
                    GlassCard { editorPane }
                    GlassCard { consolePane }.frame(width: 280)
                }
            } else {
                HStack(spacing: 8) {
                    GlassCard { consolePane }.frame(width: 280)
                    GlassCard { editorPane }
                }
            }
        } else {
            VStack(spacing: 8) {
                GlassCard { editorPane }
                GlassCard { consolePane }.frame(height: 175)
            }
        }
    }

    private var editorPane: some View {
        VStack(spacing: 0) {
            // Editor Tabs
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
                            .onTapGesture { state.activeTabID = tab.id }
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

            // Breadcrumb + Quick Menu Pin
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

            // Syntax-Highlighted Luau Editor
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
                accentHex: state.accentHex
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var consolePane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(ConsoleTab.allCases) { tab in
                            let isActive = state.activeConsoleTab == tab
                            Button {
                                state.activeConsoleTab = tab
                            } label: {
                                Text(tab.rawValue)
                                    .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(isActive ? state.accentColor.opacity(0.28) : .clear)
                                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(isActive ? state.accentColor.opacity(0.5) : .clear, lineWidth: 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Spacer()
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
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            Divider().opacity(0.12)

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
