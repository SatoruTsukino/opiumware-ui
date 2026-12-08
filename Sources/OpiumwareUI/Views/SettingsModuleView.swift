import SwiftUI

struct SettingsModuleView: View {
    @Bindable var state: AppState
    @State private var customColor: Color = .purple
    @State private var hexField: String = "#AF65AC"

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

                // Layout & Sidebar
                settingsHeader("Layout & Sidebar")
                settingsCard {
                    Toggle("3-Column Split", isOn: $state.threeColumnSplit)
                        .font(.system(size: 11.5))

                    Text("Sidebar Side (Console flips opposite)")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Picker("", selection: $state.sidebarSide) {
                        ForEach(SidebarSide.allCases, id: \.self) { side in
                            Text(side.rawValue).tag(side)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text("Sidebar Buttons Position")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Picker("", selection: $state.sidebarButtonsPosition) {
                        ForEach(SidebarButtonsPosition.allCases, id: \.self) { pos in
                            Text(pos.rawValue).tag(pos)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Sidebar Modules visibility
                settingsHeader("Sidebar Modules")
                settingsCard {
                    ForEach(SidebarModule.allCases.filter { $0 != .settings }) { mod in
                        Toggle(mod.title, isOn: Binding(
                            get: { state.isModuleVisible(mod) },
                            set: { state.setModuleVisible(mod, visible: $0) }
                        ))
                        .font(.system(size: 11.5))
                    }
                }

                // Theme Color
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
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Picker("", selection: $state.colorStyle) {
                        Text("Solid").tag("Solid")
                        Text("Gradient").tag("Gradient")
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Custom Accent")
                            .font(.system(size: 11.5))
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
                }

                // Appearance & Liquid Glass
                settingsHeader("Appearance & Liquid Glass")
                settingsCard {
                    Picker("", selection: $state.colorSchemePref) {
                        Text("System").tag("System")
                        Text("Light").tag("Light")
                        Text("Dark").tag("Dark")
                    }
                    .pickerStyle(.segmented)

                    Picker("", selection: $state.appearanceStyle) {
                        Text("Classic").tag("Classic")
                        Text("Liquid Glass").tag("Liquid Glass")
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Transparency")
                            .font(.system(size: 11.5))
                        Spacer()
                        Text("\(Int(state.glassTransparency * 100))%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $state.glassTransparency, in: 0.25...0.90)
                        .tint(state.accentColor)
                }

                // Editor
                settingsHeader("Editor")
                settingsCard {
                    Picker("", selection: $state.editorEngine) {
                        Text("Automatic").tag("Automatic")
                        Text("Monaco").tag("Monaco")
                        Text("Ace").tag("Ace")
                    }
                    .pickerStyle(.segmented)

                    Stepper("Font Size: \(state.editorFontSize) pt", value: $state.editorFontSize, in: 10...24)
                        .font(.system(size: 11.5))
                    Toggle("Show Minimap", isOn: $state.showMinimap).font(.system(size: 11.5))
                    Toggle("Smooth Scrolling", isOn: $state.smoothScrolling).font(.system(size: 11.5))
                    Toggle("Luau LSP", isOn: $state.luauLSP).font(.system(size: 11.5))
                    Toggle("Luau Intellisense", isOn: $state.luauIntellisense).font(.system(size: 11.5))
                    Toggle("Reduce Motion", isOn: $state.reduceMotion).font(.system(size: 11.5))
                }

                // Execution
                settingsHeader("Execution")
                settingsCard {
                    Toggle("Streamproof", isOn: $state.streamproof).font(.system(size: 11.5))
                    Toggle("Enable Raknet", isOn: $state.enableRaknet).font(.system(size: 11.5))
                    Toggle("Redirect Errors", isOn: $state.redirectErrors).font(.system(size: 11.5))
                    Toggle("FPS Cap (\(state.fpsCapTarget) FPS)", isOn: $state.fpsCapEnabled).font(.system(size: 11.5))
                    HStack {
                        Text("Executor Port")
                            .font(.system(size: 11.5))
                        Spacer()
                        TextField("8390", value: $state.executorPort, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 68)
                            .font(.system(size: 11, design: .monospaced))
                    }
                }

                // AI Assistant & MCP
                settingsHeader("AI Assistant & MCP")
                settingsCard {
                    Picker("", selection: $state.aiProvider) {
                        Text("OpenAI").tag("OpenAI")
                        Text("Anthropic").tag("Anthropic")
                        Text("Google").tag("Google")
                        Text("Other").tag("Other")
                    }
                    .pickerStyle(.segmented)

                    TextField("Model", text: $state.aiModel)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    TextField("Endpoint", text: $state.aiEndpoint)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    SecureField("API key", text: $state.aiApiKey)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))

                    Toggle("MCP Server", isOn: $state.mcpServerEnabled).font(.system(size: 11.5))
                    Toggle("Include Open File", isOn: $state.includeOpenFile).font(.system(size: 11.5))
                    Toggle("Include Workspace", isOn: $state.includeWorkspace).font(.system(size: 11.5))
                    Toggle("Inspection tools", isOn: $state.inspectionTools).font(.system(size: 11.5))
                    Toggle("Roblox logs", isOn: $state.robloxLogs).font(.system(size: 11.5))
                    Toggle("Workspace tools", isOn: $state.workspaceTools).font(.system(size: 11.5))
                    Toggle("Skip execution prompts", isOn: $state.skipExecutionPrompts).font(.system(size: 11.5))
                    Toggle("Web search", isOn: $state.webSearchEnabled).font(.system(size: 11.5))
                }

                // Global Chat
                settingsHeader("Global Chat")
                settingsCard {
                    Toggle("Enable Global Chat", isOn: $state.globalChatEnabled).font(.system(size: 11.5))
                }
            }
            .padding(2)
        }
        .onAppear {
            hexField = state.accentHex
            customColor = state.accentColor
        }
    }

    private func settingsHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(state.accentColor)
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(9)
        .background(.white.opacity(0.05))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.1), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
