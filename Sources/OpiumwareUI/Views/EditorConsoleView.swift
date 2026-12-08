import SwiftUI

struct EditorConsoleView: View {
    @Bindable var state: AppState

    var body: some View {
        Group {
            if state.threeColumnSplit {
                if state.sidebarSide == .left {
                    HStack(spacing: 0) {
                        editorPane
                        Divider().opacity(0.25)
                        consolePane.frame(width: 265)
                    }
                } else {
                    HStack(spacing: 0) {
                        consolePane.frame(width: 265)
                        Divider().opacity(0.25)
                        editorPane
                    }
                }
            } else {
                VStack(spacing: 0) {
                    editorPane
                    Divider().opacity(0.25)
                    consolePane.frame(height: 165)
                }
            }
        }
        .background(.white.opacity(0.05))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.14), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14))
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
                                Text(tab.name)
                                    .font(.system(size: 11.5, weight: isActive ? .semibold : .regular))
                                Button {
                                    state.closeTab(tab)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9))
                                        .opacity(0.7)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(isActive ? state.accentColor.opacity(0.25) : .clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isActive ? state.accentColor.opacity(0.45) : .clear, lineWidth: 1)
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
                        .padding(6)
                        .background(.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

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
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(pinned ? state.accentColor.opacity(0.32) : .white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
            }

            Divider().opacity(0.12)

            // Code Editor
            TextEditor(text: Binding(
                get: { state.activeTab?.content ?? "" },
                set: { newValue in
                    guard var tab = state.activeTab else { return }
                    tab.content = newValue
                    state.activeTab = tab
                }
            ))
            .font(.system(size: CGFloat(state.editorFontSize), design: .monospaced))
            .scrollContentBackground(.hidden)
            .padding(6)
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
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(isActive ? state.accentColor.opacity(0.28) : .clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Spacer()
                Button("Clear") {
                    state.consoleEntries.removeAll()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            Divider().opacity(0.15)

            HStack(spacing: 6) {
                TextField("Filter", text: $state.consoleFilter)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10.5))
                ForEach(ConsoleEntry.Level.allCases, id: \.self) { lvl in
                    let on = state.enabledLogLevels.contains(lvl)
                    Button {
                        if on { state.enabledLogLevels.remove(lvl) }
                        else { state.enabledLogLevels.insert(lvl) }
                    } label: {
                        Text(lvl.rawValue)
                            .font(.system(size: 9.5, weight: .medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(on ? levelColor(lvl).opacity(0.25) : .white.opacity(0.05))
                            .foregroundStyle(on ? levelColor(lvl) : .secondary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)

            Divider().opacity(0.12)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    ForEach(filteredLogs) { entry in
                        HStack(alignment: .top, spacing: 6) {
                            Text(entry.timestamp)
                                .foregroundStyle(.secondary)
                            Text("[\(entry.level.rawValue)]")
                                .foregroundStyle(levelColor(entry.level))
                            Text(entry.message)
                                .textSelection(.enabled)
                        }
                        .font(.system(size: 10.5, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(8)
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
