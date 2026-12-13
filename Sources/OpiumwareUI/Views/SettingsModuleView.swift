import SwiftUI
import UniformTypeIdentifiers

struct SettingsModuleView: View {
    @Bindable var state: AppState
    @State private var customColor: Color = .purple
    @State private var secondaryColor: Color = .indigo
    @State private var hexField: String = "#AF65AC"
    @State private var secondaryHexField: String = "#6366F1"
    @State private var mcpTestStatus: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Settings")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("⌘,")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                settingsHeader("Layout & Sidebar")
                settingsCard {
                    SlidingToggle(icon: "rectangle.split.3x1", title: "3-Column Split", isOn: $state.threeColumnSplit, accent: state.accentColor)

                    Text("Sidebar Side (Console flips opposite)")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    SegmentedPillPicker(
                        options: SidebarSide.allCases.map { ($0, $0.rawValue) },
                        selection: $state.sidebarSide,
                        accent: state.accentColor
                    )

                    Text("Sidebar Buttons Position")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    SegmentedPillPicker(
                        options: SidebarButtonsPosition.allCases.map { ($0, $0.rawValue) },
                        selection: $state.sidebarButtonsPosition,
                        accent: state.accentColor
                    )
                }

                settingsHeader("Sidebar Modules")
                settingsCard {
                    ForEach(SidebarModule.allCases.filter { $0 != .settings }) { mod in
                        SlidingToggle(
                            title: mod.title,
                            isOn: Binding(
                                get: { state.isModuleVisible(mod) },
                                set: { state.setModuleVisible(mod, visible: $0) }
                            ),
                            accent: state.accentColor
                        )
                    }
                }

                settingsHeader("Theme Color")
                settingsCard {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 6)], spacing: 6) {
                        ForEach(ThemePreset.allCases) { preset in
                            Button {
                                state.accentHex = preset.hex
                                hexField = preset.hex
                                customColor = state.accentColor
                            } label: {
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(Color(hex: preset.hex) ?? .purple)
                                        .frame(width: 9, height: 9)
                                    Text(preset.rawValue)
                                        .font(.system(size: 10.5, weight: .medium))
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .frame(maxWidth: .infinity)
                                .background(state.accentHex.uppercased() == preset.hex ? state.accentColor.opacity(0.28) : .white.opacity(0.06))
                                .overlay(Capsule().stroke(state.accentHex.uppercased() == preset.hex ? state.accentColor.opacity(0.6) : .white.opacity(0.1), lineWidth: 1))
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    SegmentedPillPicker(
                        options: [("Solid", "Solid"), ("Gradient", "Gradient")],
                        selection: $state.colorStyle,
                        accent: state.accentColor
                    )

                    HStack {
                        Text("Custom Accent")
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                        TextField("#AF65AC", text: $hexField)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                            .frame(width: 78)
                            .onSubmit {
                                if Color(hex: hexField) != nil {
                                    state.accentHex = hexField.uppercased()
                                    customColor = state.accentColor
                                }
                            }
                        ColorPicker("", selection: $customColor, supportsOpacity: false)
                            .labelsHidden()
                            .onChange(of: customColor) { _, newColor in
                                let hex = newColor.toHex()
                                state.accentHex = hex
                                hexField = hex
                            }
                    }

                    if state.colorStyle == "Gradient" {
                        HStack {
                            Text("Gradient End")
                                .font(.system(size: 11.5, weight: .medium))
                            Spacer()
                            TextField("#6366F1", text: $secondaryHexField)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11, design: .monospaced))
                                .frame(width: 78)
                                .onSubmit {
                                    if Color(hex: secondaryHexField) != nil {
                                        state.accentSecondaryHex = secondaryHexField.uppercased()
                                        secondaryColor = state.accentSecondaryColor
                                    }
                                }
                            ColorPicker("", selection: $secondaryColor, supportsOpacity: false)
                                .labelsHidden()
                                .onChange(of: secondaryColor) { _, newColor in
                                    let hex = newColor.toHex()
                                    state.accentSecondaryHex = hex
                                    secondaryHexField = hex
                                }
                        }

                        RoundedRectangle(cornerRadius: 6)
                            .fill(state.accentFill)
                            .frame(height: 10)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.2), lineWidth: 0.7))
                    }
                }

                settingsHeader("Appearance & Glass")
                settingsCard {
                    SegmentedPillPicker(
                        options: [("System", "System"), ("Light", "Light"), ("Dark", "Dark")],
                        selection: $state.colorSchemePref,
                        accent: state.accentColor
                    )

                    SegmentedPillPicker(
                        options: [("Classic", "Classic"), ("Frosted Glass", "Frosted Glass"), ("Liquid Glass", "Liquid Glass")],
                        selection: $state.appearanceStyle,
                        accent: state.accentColor
                    )

                    HStack {
                        Text("Transparency")
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                        Text("\(Int(state.glassTransparency * 100))%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $state.glassTransparency, in: 0.25...0.90)
                        .tint(state.accentColor)

                    backgroundPickerRow(title: "UI Background", path: $state.uiBackgroundPath)
                    backgroundPickerRow(title: "Editor Background", path: $state.editorBackgroundPath)
                }

                settingsHeader("Editor")
                settingsCard {
                    SegmentedPillPicker(
                        options: [("Automatic", "Automatic"), ("Monaco", "Monaco"), ("Ace", "Ace")],
                        selection: $state.editorEngine,
                        accent: state.accentColor
                    )

                    Stepper("Font Size: \(state.editorFontSize) pt", value: $state.editorFontSize, in: 10...24)
                        .font(.system(size: 11.5, weight: .medium))
                    SlidingToggle(icon: "map", title: "Show Minimap", isOn: $state.showMinimap, accent: state.accentColor)
                    SlidingToggle(icon: "arrow.up.arrow.down", title: "Smooth Scrolling", subtitle: "Animate editor scrolling", isOn: $state.smoothScrolling, accent: state.accentColor)
                    SlidingToggle(icon: "checkmark.seal", title: "Luau LSP", subtitle: "Analyze workspace for problems", isOn: $state.luauLSP, accent: state.accentColor)
                    SlidingToggle(icon: "sparkles", title: "Luau Intellisense", subtitle: "Show code suggestions", isOn: $state.luauIntellisense, accent: state.accentColor)
                    SlidingToggle(icon: "figure.walk", title: "Reduce Motion", subtitle: "Disable animations", isOn: $state.reduceMotion, accent: state.accentColor)
                }

                settingsHeader("Execution")
                settingsCard {
                    SlidingToggle(icon: "eye.slash", title: "Streamproof", subtitle: "Hide executor drawings", isOn: $state.streamproof, accent: state.accentColor)
                    SlidingToggle(icon: "globe", title: "Enable Raknet", subtitle: "Enable the Raknet library", isOn: $state.enableRaknet, accent: state.accentColor)
                    SlidingToggle(icon: "exclamationmark.arrow.circlepath", title: "Redirect Errors", subtitle: "Redirect script errors to rconsole", isOn: $state.redirectErrors, accent: state.accentColor)
                    SlidingToggle(icon: "gauge.with.dots.needle.67percent", title: "FPS Cap (\(state.fpsCapTarget) FPS)", subtitle: "Set scheduler FPS target", isOn: $state.fpsCapEnabled, accent: state.accentColor)
                    HStack {
                        Text("Executor Port")
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                        TextField("8390", value: $state.executorPort, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 68)
                            .font(.system(size: 11, design: .monospaced))
                    }
                }

                settingsHeader("AI Assistant & MCP")
                settingsCard {
                    SegmentedPillPicker(
                        options: [("OpenAI", "OpenAI"), ("Anthropic", "Anthropic"), ("Google", "Google"), ("Other", "Other")],
                        selection: $state.aiProvider,
                        accent: state.accentColor
                    )

                    TextField("Model", text: $state.aiModel)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    TextField("Endpoint", text: $state.aiEndpoint)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    SecureField("API key", text: $state.aiApiKey)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))

                    SlidingToggle(icon: "point.3.connected.trianglepath.dotted", title: "MCP Server", subtitle: "Connect MCP clients to Copiumware", isOn: $state.mcpServerEnabled, accent: state.accentColor)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Copiumware MCP")
                                .font(.system(size: 11, weight: .semibold))
                            Spacer()
                            if !mcpTestStatus.isEmpty {
                                Text(mcpTestStatus)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(mcpTestStatus.hasPrefix("Ready") ? .green : .orange)
                            }
                        }
                        Text("\(OpiumwareBridge.copiumwareMCPCommand) --mcp")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        HStack(spacing: 6) {
                            Button("Connect Agent") {
                                OpiumwareBridge.shared.installAgentMCPConfig(state: state)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(state.accentColor)
                            .controlSize(.small)

                            Button("Copy JSON") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(OpiumwareBridge.copiumwareMCPConfigJSON, forType: .string)
                                state.showBanner("Copied Copiumware MCP JSON")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button("Test") {
                                mcpTestStatus = "Testing…"
                                OpiumwareBridge.shared.testCopiumwareMCP(state: state) { status in
                                    mcpTestStatus = status
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                    .padding(8)
                    .background(.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    SlidingToggle(icon: "doc.text.magnifyingglass", title: "Include Open File", isOn: $state.includeOpenFile, accent: state.accentColor)
                    SlidingToggle(icon: "folder.badge.gearshape", title: "Include Workspace", isOn: $state.includeWorkspace, accent: state.accentColor)
                    SlidingToggle(icon: "viewfinder", title: "Inspection tools", isOn: $state.inspectionTools, accent: state.accentColor)
                    SlidingToggle(icon: "terminal", title: "Roblox logs", isOn: $state.robloxLogs, accent: state.accentColor)
                    SlidingToggle(icon: "folder", title: "Workspace tools", isOn: $state.workspaceTools, accent: state.accentColor)
                    SlidingToggle(icon: "bolt.fill", title: "Skip execution prompts", isOn: $state.skipExecutionPrompts, accent: state.accentColor)
                    SlidingToggle(icon: "globe", title: "Web search", isOn: $state.webSearchEnabled, accent: state.accentColor)
                }

                settingsHeader("Global Chat")
                settingsCard {
                    SlidingToggle(icon: "bubble.left.and.bubble.right", title: "Enable Global Chat", subtitle: "Enable the chat service", isOn: $state.globalChatEnabled, accent: state.accentColor)
                }
            }
            .padding(2)
        }
        .onAppear {
            hexField = state.accentHex
            customColor = state.accentColor
            secondaryHexField = state.accentSecondaryHex
            secondaryColor = state.accentSecondaryColor
        }
    }

    private func settingsHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(state.accentColor)
    }

    private func backgroundPickerRow(title: String, path: Binding<String>) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                Text(path.wrappedValue.isEmpty ? "None" : URL(fileURLWithPath: path.wrappedValue).lastPathComponent)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if !path.wrappedValue.isEmpty {
                Button("Clear") {
                    path.wrappedValue = ""
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
            Button("Choose…") {
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.png, .jpeg, .heic, .image]
                panel.canChooseFiles = true
                panel.canChooseDirectories = false
                if panel.runModal() == .OK, let url = panel.url {
                    path.wrappedValue = url.path
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            content()
        }
        .padding(10)
        .background(.white.opacity(0.05))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(.white.opacity(0.1), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }
}
