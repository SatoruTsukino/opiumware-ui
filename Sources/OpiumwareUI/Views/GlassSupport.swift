import AppKit
import SwiftUI

struct FrostedGlassBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var transparency: Double = 0.51

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.alphaValue = CGFloat(max(0.28, min(0.95, transparency + 0.38)))
    }
}

struct WindowFramePersistence: NSViewRepresentable {
    let autosaveName: String
    var streamproof: Bool = true

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isOpaque = false
            window.backgroundColor = .clear
            window.isMovableByWindowBackground = true
            window.sharingType = streamproof ? .none : .readOnly
            window.styleMask.insert(.fullSizeContentView)
            window.standardWindowButton(.closeButton)?.isHidden = true
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
            window.setFrameAutosaveName(autosaveName)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            nsView.window?.sharingType = streamproof ? .none : .readOnly
        }
    }
}

struct WindowDragArea: NSViewRepresentable {
    final class DragNSView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }

    func makeNSView(context: Context) -> NSView { DragNSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct InlineTrafficLights: View {
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            circleButton(color: Color(hex: "#FF5F57") ?? .red, symbol: "xmark") {
                NSApp.keyWindow?.performClose(nil)
            }
            circleButton(color: Color(hex: "#FEBC2E") ?? .yellow, symbol: "minus") {
                NSApp.keyWindow?.miniaturize(nil)
            }
            circleButton(color: Color(hex: "#28C840") ?? .green, symbol: "plus") {
                NSApp.keyWindow?.zoom(nil)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(Color(red: 0.12, green: 0.11, blue: 0.15).opacity(0.55))
        )
        .overlay(
            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.24), .white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .onHover { hovering = $0 }
    }

    private func circleButton(color: Color, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 13, height: 13)
                if hovering {
                    Image(systemName: symbol)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.black.opacity(0.65))
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 14
    var tintOpacity: Double = 0.56
    var liquidGlass: Bool = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color(red: 0.11, green: 0.10, blue: 0.14).opacity(liquidGlass ? max(0.32, tintOpacity - 0.14) : tintOpacity))
                    if liquidGlass {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.11), .clear, .white.opacity(0.03)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(liquidGlass ? 0.34 : 0.22), .white.opacity(0.06), .white.opacity(liquidGlass ? 0.16 : 0.07)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: liquidGlass ? 1.15 : 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .shadow(color: .black.opacity(liquidGlass ? 0.22 : 0.1), radius: liquidGlass ? 10 : 4, y: 3)
    }
}

struct FrostedPill<Content: View>: View {
    var tint: Color = Color(red: 0.12, green: 0.11, blue: 0.15)
    var tintOpacity: Double = 0.58
    var borderTint: Color = .white
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .background(
                Capsule()
                    .fill(tint.opacity(tintOpacity))
            )
            .overlay(
                Capsule()
                    .stroke(
                        LinearGradient(
                            colors: [borderTint.opacity(0.28), borderTint.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .clipShape(Capsule())
    }
}

struct SlidingToggle: View {
    var icon: String? = nil
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var accent: Color

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(accent)
                    .frame(width: 18)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                    isOn.toggle()
                }
            } label: {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? accent : .white.opacity(0.14))
                        .frame(width: 34, height: 19)
                        .overlay(
                            Capsule()
                                .stroke(.white.opacity(isOn ? 0.32 : 0.12), lineWidth: 1)
                        )
                    Circle()
                        .fill(.white)
                        .frame(width: 15, height: 15)
                        .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
                        .padding(2)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

struct SegmentedPillPicker<Option: Hashable>: View {
    let options: [(Option, String)]
    @Binding var selection: Option
    var accent: Color

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.0) { value, label in
                let active = selection == value
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selection = value
                    }
                } label: {
                    Text(label)
                        .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? .white : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(active ? accent.opacity(0.85) : .clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(active ? .white.opacity(0.28) : .clear, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(.black.opacity(0.28))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.12), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
