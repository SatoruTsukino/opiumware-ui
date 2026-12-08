import AppKit
import SwiftUI

struct MenuBarLabelView: View {
    var body: some View {
        if let url = Bundle.module.url(forResource: "OpiumwareLogo", withExtension: "png"),
           let nsImg = NSImage(contentsOf: url) {
            let resized: NSImage = {
                let target = NSImage(size: NSSize(width: 18, height: 18))
                target.lockFocus()
                nsImg.draw(in: NSRect(x: 0, y: 0, width: 18, height: 18), from: .zero, operation: .sourceOver, fraction: 1.0)
                target.unlockFocus()
                return target
            }()
            Image(nsImage: resized)
        } else {
            Image(systemName: "sparkles")
        }
    }
}

struct MenuBarQuickMenuView: View {
    @Bindable var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Quick Menu · Port \(state.executorPort)")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(state.isAttached ? "Auto-Attached" : "Offline")
                    .font(.system(size: 10, weight: .medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background((state.isAttached ? Color.green : Color.orange).opacity(0.22))
                    .foregroundStyle(state.isAttached ? Color.green : Color.orange)
                    .clipShape(Capsule())
            }

            Divider()

            Button {
                OpiumwareBridge.shared.executeClipboard(state: state)
            } label: {
                HStack {
                    Text("Execute Clipboard")
                    Spacer()
                    Text("⌘⇧E")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 11))
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(state.accentColor)

            Toggle("Uncap FPS (240)", isOn: $state.uncapFPS)
                .toggleStyle(.switch)
                .controlSize(.small)

            Divider()

            Text("QUICK SCRIPTS")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)

            if state.quickScripts.isEmpty {
                Text("No scripts pinned yet")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(state.quickScripts) { item in
                    HStack(spacing: 6) {
                        Button {
                            OpiumwareBridge.shared.execute(source: item.source, state: state)
                        } label: {
                            HStack {
                                Text(item.name)
                                    .lineLimit(1)
                                Spacer()
                                Text("Run")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)

                        Button {
                            state.toggleQuickScript(name: item.name, path: item.path, source: item.source)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10))
                                .padding(6)
                                .background(.white.opacity(0.06))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let tab = state.activeTab, !state.isPinnedToQuickMenu(tab.name) {
                Button {
                    state.toggleQuickScript(name: tab.name, path: tab.path, source: tab.content)
                } label: {
                    Text("+ Add \(tab.name) to Quick Menu")
                        .frame(maxWidth: .infinity)
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                .tint(state.accentColor)
            }

            Divider()

            Button("Show Main Window") {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first?.makeKeyAndOrderFront(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 270)
    }
}
