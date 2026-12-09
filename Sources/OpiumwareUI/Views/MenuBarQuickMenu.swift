import AppKit
import CoreImage
import SwiftUI

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private weak var state: AppState?

    func setup(state: AppState) {
        self.state = state
        let item = NSStatusBar.system.statusItem(withLength: 30)
        item.isVisible = true
        if let button = item.button {
            button.image = Self.loadMenuBarIcon()
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleProportionallyDown
            button.toolTip = "Opiumware Quick Menu"
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        statusItem = item

        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: 275, height: 320)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarQuickMenuView(state: state)
        )
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private static func loadMenuBarIcon() -> NSImage {
        let candidates: [URL?] = [
            Bundle.main.resourceURL?.appendingPathComponent("OpiumwareUI_OpiumwareUI.bundle/CopiumwareLogo.png"),
            Bundle.main.resourceURL?.appendingPathComponent("CopiumwareLogo.png"),
            Bundle.module.url(forResource: "CopiumwareLogo", withExtension: "png"),
            Bundle.main.resourceURL?.appendingPathComponent("OpiumwareUI_OpiumwareUI.bundle/OpiumwareLogo.png"),
            Bundle.main.resourceURL?.appendingPathComponent("OpiumwareLogo.png"),
            Bundle.module.url(forResource: "OpiumwareLogo", withExtension: "png")
        ]
        for url in candidates.compactMap({ $0 }) {
            if let img = NSImage(contentsOf: url),
               let tiff = img.tiffRepresentation,
               let ciInput = CIImage(data: tiff) {
                let context = CIContext()
                let filter = CIFilter(name: "CIMorphologyMaximum")
                filter?.setValue(ciInput, forKey: kCIInputImageKey)
                filter?.setValue(3.5, forKey: kCIInputRadiusKey)
                let output = filter?.outputImage ?? ciInput
                let targetSize = NSSize(width: 22, height: 22)
                if let cgOut = context.createCGImage(output, from: ciInput.extent) {
                    let thickened = NSImage(cgImage: cgOut, size: img.size)
                    let target = NSImage(size: targetSize)
                    target.lockFocus()
                    let inset = NSRect(x: img.size.width * 0.14, y: img.size.height * 0.14, width: img.size.width * 0.72, height: img.size.height * 0.72)
                    thickened.draw(in: NSRect(origin: .zero, size: targetSize), from: inset, operation: .sourceOver, fraction: 1.0)
                    target.unlockFocus()
                    target.isTemplate = true
                    return target
                }
            }
        }
        let fallback = NSImage(systemSymbolName: "circle.hexagongrid.fill", accessibilityDescription: "Opiumware") ?? NSImage()
        fallback.isTemplate = true
        return fallback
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
                        .foregroundStyle(.white.opacity(0.75))
                        .font(.system(size: 11))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(state.accentColor)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)

            SlidingToggle(title: "Uncap FPS (240)", isOn: $state.uncapFPS, accent: state.accentColor)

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
                                    .font(.system(size: 12.5))
                                    .lineLimit(1)
                                Spacer()
                                Text("Run")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .contentShape(Rectangle())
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
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            Divider()

            Button("Show Main Window") {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 275)
    }
}
