import SwiftUI
import WebKit

struct LuauCodeEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: Int
    var accentHex: String
    var showMinimap: Bool = false
    var smoothScrolling: Bool = true
    var intellisense: Bool = true
    var editorEngine: String = "Automatic"

    private static var v3EditorDir: URL {
        let bundled = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/OpiumwareHost.app/Contents/Resources/OpiumwareUIV3_OpiumwareUIV3.bundle/Editor", isDirectory: true)
        if FileManager.default.fileExists(atPath: bundled.path) {
            return bundled
        }
        return URL(fileURLWithPath: "/Applications/Opiumware.app/Contents/Resources/OpiumwareUIV3_OpiumwareUIV3.bundle/Editor", isDirectory: true)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "editorChanged")
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView
        loadEngine(into: webView, coordinator: context.coordinator)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.loadedEngine != editorEngine {
            loadEngine(into: webView, coordinator: context.coordinator)
            return
        }
        guard context.coordinator.isLoaded else { return }
        if context.coordinator.lastKnownText != text {
            context.coordinator.lastKnownText = text
            let escaped = Self.jsString(text)
            webView.evaluateJavaScript("window.setEditorText(\(escaped));", completionHandler: nil)
        }
        webView.evaluateJavaScript("window.setFontSize(\(fontSize));", completionHandler: nil)
        let accentEsc = Self.jsString(accentHex)
        webView.evaluateJavaScript("window.setAccentColor(\(accentEsc));", completionHandler: nil)
        webView.evaluateJavaScript("window.setEditorPrefs(\(showMinimap), \(smoothScrolling), \(intellisense));", completionHandler: nil)
    }

    private func loadEngine(into webView: WKWebView, coordinator: Coordinator) {
        coordinator.isLoaded = false
        coordinator.loadedEngine = editorEngine
        let hasV3Monaco = FileManager.default.fileExists(atPath: Self.v3EditorDir.appendingPathComponent("monaco/vs/loader.js").path)
        let hasV3Ace = FileManager.default.fileExists(atPath: Self.v3EditorDir.appendingPathComponent("ace/ace.js").path)

        let tempDir = FileManager.default.temporaryDirectory
        if editorEngine == "Ace", hasV3Ace {
            let html = Self.aceHTML(fontSize: fontSize, accentHex: accentHex, showMinimap: showMinimap, smoothScrolling: smoothScrolling, intellisense: intellisense)
            let url = tempDir.appendingPathComponent("opiumware_ace.html")
            if (try? html.write(to: url, atomically: true, encoding: .utf8)) != nil {
                webView.loadFileURL(url, allowingReadAccessTo: URL(fileURLWithPath: "/"))
                return
            }
        } else if (editorEngine == "Monaco" || editorEngine == "Automatic"), hasV3Monaco {
            let html = Self.monacoHTML(fontSize: fontSize, accentHex: accentHex, showMinimap: showMinimap, smoothScrolling: smoothScrolling, intellisense: intellisense)
            let url = tempDir.appendingPathComponent("opiumware_monaco.html")
            if (try? html.write(to: url, atomically: true, encoding: .utf8)) != nil {
                webView.loadFileURL(url, allowingReadAccessTo: URL(fileURLWithPath: "/"))
                return
            }
        }
        webView.loadHTMLString(Self.fallbackHTML(fontSize: fontSize, accentHex: accentHex, showMinimap: showMinimap, smoothScrolling: smoothScrolling, intellisense: intellisense), baseURL: nil)
    }

    private static func jsString(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              let json = String(data: data, encoding: .utf8),
              json.count >= 2 else { return "\"\"" }
        return String(json.dropFirst().dropLast())
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var parent: LuauCodeEditor
        weak var webView: WKWebView?
        var isLoaded = false
        var loadedEngine = ""
        var lastKnownText = ""

        init(_ parent: LuauCodeEditor) {
            self.parent = parent
            self.lastKnownText = parent.text
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoaded = true
            let escaped = LuauCodeEditor.jsString(parent.text)
            let accentEsc = LuauCodeEditor.jsString(parent.accentHex)
            lastKnownText = parent.text
            webView.evaluateJavaScript("""
                window.setEditorText(\(escaped));
                window.setFontSize(\(parent.fontSize));
                window.setAccentColor(\(accentEsc));
                window.setEditorPrefs(\(parent.showMinimap), \(parent.smoothScrolling), \(parent.intellisense));
            """, completionHandler: nil)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "editorChanged", let body = message.body as? String else { return }
            if body != lastKnownText {
                lastKnownText = body
                DispatchQueue.main.async {
                    self.parent.text = body
                }
            }
        }
    }

    private static func monacoHTML(fontSize: Int, accentHex: String, showMinimap: Bool, smoothScrolling: Bool, intellisense: Bool) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <base href="\(v3EditorDir.absoluteString)">
        <style>
          html, body, #container { width: 100%; height: 100%; margin: 0; padding: 0; overflow: hidden; background: transparent !important; }
          .monaco-editor, .monaco-editor-background, .monaco-editor .margin { background: transparent !important; }
        </style>
        </head>
        <body>
          <div id="container"></div>
          <script src="monaco/vs/loader.js"></script>
          <script>
            let editor = null;
            let pendingText = null;
            let suppressChange = false;
            let prefs = { fontSize: \(fontSize), showMap: \(showMinimap), smooth: \(smoothScrolling), intel: \(intellisense), accent: '\(accentHex)' };

            require.config({ paths: { vs: 'monaco/vs' } });
            require(['vs/editor/editor.main'], function () {
              monaco.editor.defineTheme('opiumware-dark', {
                base: 'vs-dark',
                inherit: true,
                rules: [
                  { token: 'keyword', foreground: 'c084fc', fontStyle: 'bold' },
                  { token: 'string', foreground: 'f59e0b' },
                  { token: 'comment', foreground: '71717a', fontStyle: 'italic' },
                  { token: 'number', foreground: '4ade80' }
                ],
                colors: {
                  'editor.background': '#00000000',
                  'editorGutter.background': '#00000000',
                  'minimap.background': '#00000022',
                  'editorCursor.foreground': prefs.accent
                }
              });

              const luauWords = [
                'local','function','if','then','else','elseif','end','for','in','do','while','repeat','until','return','break',
                'game','workspace','script','Enum','task.wait','task.spawn','task.defer','Instance.new',
                'GetService','FindFirstChild','WaitForChild','GetChildren','GetDescendants','IsA',
                'Players','ReplicatedStorage','RunService','UserInputService','TweenService','HttpService','Workspace',
                'print','warn','error','pcall','xpcall','pairs','ipairs','loadstring','getgenv','hookfunction','getrawmetatable','firesignal','firetouchinterest'
              ];
              monaco.languages.registerCompletionItemProvider('lua', {
                provideCompletionItems: function () {
                  if (!prefs.intel) return { suggestions: [] };
                  return {
                    suggestions: luauWords.map(w => ({
                      label: w,
                      kind: monaco.languages.CompletionItemKind.Keyword,
                      insertText: w
                    }))
                  };
                }
              });

              editor = monaco.editor.create(document.getElementById('container'), {
                value: pendingText || '',
                language: 'lua',
                theme: 'opiumware-dark',
                fontFamily: '"SF Mono", ui-monospace, Menlo, monospace',
                fontSize: prefs.fontSize,
                automaticLayout: true,
                minimap: { enabled: prefs.showMap },
                smoothScrolling: prefs.smooth,
                quickSuggestions: prefs.intel,
                suggestOnTriggerCharacters: prefs.intel,
                scrollBeyondLastLine: false,
                renderLineHighlight: 'line',
                tabSize: 2
              });

              editor.onDidChangeModelContent(() => {
                if (suppressChange) return;
                if (window.webkit?.messageHandlers?.editorChanged) {
                  window.webkit.messageHandlers.editorChanged.postMessage(editor.getValue());
                }
              });
            });

            setTimeout(() => {
              if (editor) return;
              const c = document.getElementById('container');
              c.innerHTML = '<textarea id="fb" spellcheck="false" style="width:100%;height:100%;background:transparent;color:#e4e4e7;border:none;outline:none;padding:10px;font:13px/1.5 \\"SF Mono\\",monospace;resize:none;"></textarea>';
              const fb = document.getElementById('fb');
              fb.value = pendingText || '';
              fb.addEventListener('input', () => {
                window.webkit?.messageHandlers?.editorChanged?.postMessage(fb.value);
              });
              window.setEditorText = (t) => { pendingText = t || ''; fb.value = pendingText; };
              window.setFontSize = (sz) => { fb.style.fontSize = sz + 'px'; };
            }, 700);

            window.setEditorText = (text) => {
              pendingText = text || '';
              if (!editor) return;
              if (editor.getValue() === pendingText) return;
              suppressChange = true;
              editor.setValue(pendingText);
              suppressChange = false;
            };
            window.setFontSize = (sz) => {
              prefs.fontSize = sz;
              if (editor) editor.updateOptions({ fontSize: sz });
            };
            window.setAccentColor = (hex) => {
              prefs.accent = hex || '#AF65AC';
            };
            window.setEditorPrefs = (showMap, smooth, intel) => {
              prefs.showMap = !!showMap;
              prefs.smooth = !!smooth;
              prefs.intel = intel !== false;
              if (editor) {
                editor.updateOptions({
                  minimap: { enabled: prefs.showMap },
                  smoothScrolling: prefs.smooth,
                  quickSuggestions: prefs.intel,
                  suggestOnTriggerCharacters: prefs.intel
                });
              }
            };
          </script>
        </body>
        </html>
        """
    }

    private static func aceHTML(fontSize: Int, accentHex: String, showMinimap: Bool, smoothScrolling: Bool, intellisense: Bool) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <base href="\(v3EditorDir.absoluteString)">
        <style>
          html, body { width: 100%; height: 100%; margin: 0; padding: 0; overflow: hidden; background: transparent !important; display: flex; }
          #editor { flex: 1; height: 100%; background: transparent !important; font-family: "SF Mono", ui-monospace, Menlo, monospace; }
          .ace_editor, .ace_gutter { background: transparent !important; }
          .ace_gutter { color: rgba(255,255,255,0.35) !important; }
          #minimap { display: none; width: 76px; height: 100%; padding: 6px; border-left: 1px solid rgba(255,255,255,0.1); font-family: "SF Mono", monospace; font-size: 3.5px; line-height: 1.3; color: rgba(255,255,255,0.48); white-space: pre; overflow: hidden; user-select: none; }
          #minimap.on { display: block; }
        </style>
        </head>
        <body>
          <div id="editor"></div>
          <div id="minimap"></div>
          <script src="ace/ace.js"></script>
          <script src="ace/theme-one_dark.js"></script>
          <script src="ace/mode-swift.js"></script>
          <script>
            const minimap = document.getElementById('minimap');
            const editor = ace.edit('editor');
            editor.setTheme('ace/theme/one_dark');
            editor.session.setMode('ace/mode/swift');
            editor.setShowPrintMargin(false);
            editor.setFontSize(\(fontSize));
            editor.setOption('animatedScroll', \(smoothScrolling));
            editor.setOption('tabSize', 2);
            let suppressChange = false;

            editor.session.on('change', () => {
              const val = editor.getValue();
              minimap.textContent = val;
              if (suppressChange) return;
              if (window.webkit?.messageHandlers?.editorChanged) {
                window.webkit.messageHandlers.editorChanged.postMessage(val);
              }
            });

            window.setEditorText = (text) => {
              const val = text || '';
              minimap.textContent = val;
              if (editor.getValue() === val) return;
              suppressChange = true;
              editor.setValue(val, -1);
              suppressChange = false;
            };
            window.setFontSize = (sz) => { editor.setFontSize(sz); };
            window.setAccentColor = (hex) => {
              const cur = document.querySelector('.ace_cursor');
              if (cur && hex) cur.style.borderColor = hex;
            };
            window.setEditorPrefs = (showMap, smooth, intel) => {
              minimap.classList.toggle('on', !!showMap);
              editor.setOption('animatedScroll', !!smooth);
              editor.resize();
            };
            window.setEditorPrefs(\(showMinimap), \(smoothScrolling), \(intellisense));
          </script>
        </body>
        </html>
        """
    }

    private static func fallbackHTML(fontSize: Int, accentHex: String, showMinimap: Bool, smoothScrolling: Bool, intellisense: Bool) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <base href="\(v3EditorDir.absoluteString)">
        <style>
          * { box-sizing: border-box; margin: 0; padding: 0; }
          html, body {
            width: 100%; height: 100%; overflow: hidden;
            background: transparent;
            color: #e4e4e7;
            font-family: "SF Mono", ui-monospace, Menlo, monospace;
            display: flex;
          }
          .wrap {
            display: flex; flex: 1; height: 100%; overflow: auto;
            padding: 8px 0;
          }
          .wrap::-webkit-scrollbar { width: 8px; height: 8px; }
          .wrap::-webkit-scrollbar-track { background: transparent; }
          .wrap::-webkit-scrollbar-corner { background: transparent; }
          .wrap::-webkit-scrollbar-thumb {
            background: var(--scroll-thumb, rgba(175, 101, 172, 0.36));
            border-radius: 999px;
          }
          .gutter {
            user-select: none; text-align: right; white-space: pre;
            padding: 0 12px; color: rgba(255,255,255,0.32);
            font-size: \(fontSize)px; line-height: 1.5; min-width: 42px;
          }
          .code-wrap { position: relative; flex: 1; min-height: 100%; }
          pre, textarea {
            font-family: "SF Mono", ui-monospace, Menlo, monospace;
            font-size: \(fontSize)px; line-height: 1.5; tab-size: 2; white-space: pre;
            padding: 0 14px 20px 0; border: none; outline: none; background: transparent;
            width: 100%; min-height: 100%;
          }
          pre { pointer-events: none; margin: 0; color: #e4e4e7; }
          textarea { position: absolute; inset: 0; resize: none; color: transparent; caret-color: \(accentHex); overflow: hidden; }
          .minimap {
            display: none; width: 76px; height: 100%; flex-shrink: 0; padding: 6px;
            border-left: 1px solid rgba(255,255,255,0.08);
            font-size: 3.5px; line-height: 1.3; color: rgba(255,255,255,0.45);
            white-space: pre; overflow: hidden; user-select: none; pointer-events: none;
          }
          .minimap.on { display: block; }
          .kw { color: #c084fc; font-weight: 500; }
          .fn { color: #60a5fa; }
          .str { color: #f59e0b; }
          .cm { color: #71717a; font-style: italic; }
          .num { color: #4ade80; }
        </style>
        </head>
        <body>
          <div class="wrap" id="wrap">
            <div class="gutter" id="gutter">1</div>
            <div class="code-wrap">
              <pre id="hi"></pre>
              <textarea id="ta" spellcheck="false" autocomplete="off" autocorrect="off" autocapitalize="off"></textarea>
            </div>
          </div>
          <div class="minimap" id="minimap"></div>
          <script>
            const ta = document.getElementById('ta'), hi = document.getElementById('hi'), gutter = document.getElementById('gutter'), minimap = document.getElementById('minimap'), wrap = document.getElementById('wrap');
            function esc(s) { return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;'); }
            const tokenRe = /(--[^\\n]*)|(&quot;[^&\\n]*?&quot;|'[^'\\n]*?')|\\b(local|function|if|then|else|elseif|end|for|in|do|while|repeat|until|return|break|and|or|not|true|false|nil)\\b|\\b(game|workspace|script|Enum|task|math|string|table|print|warn|pcall|xpcall|pairs|ipairs|GetService|FindFirstChild|WaitForChild|IsA|GetChildren)\\b|\\b(\\d+(?:\\.\\d+)?)\\b/g;
            function render() {
              const val = ta.value;
              hi.innerHTML = esc(val).replace(tokenRe, (m, cm, str, kw, fn, num) => cm ? '<span class="cm">'+cm+'</span>' : str ? '<span class="str">'+str+'</span>' : kw ? '<span class="kw">'+kw+'</span>' : fn ? '<span class="fn">'+fn+'</span>' : num ? '<span class="num">'+num+'</span>' : m) + '\\n';
              minimap.textContent = val;
              const lines = val.split('\\n').length;
              gutter.textContent = Array.from({length: lines}, (_, i) => i + 1).join('\\n');
              ta.style.height = hi.scrollHeight + 'px';
            }
            ta.addEventListener('input', () => { render(); window.webkit?.messageHandlers?.editorChanged?.postMessage(ta.value); });
            window.setEditorText = (t) => { ta.value = t || ''; render(); };
            window.setFontSize = (sz) => { ta.style.fontSize = hi.style.fontSize = gutter.style.fontSize = sz + 'px'; render(); };
            window.setAccentColor = (hex) => { if (hex) ta.style.caretColor = hex; };
            window.setEditorPrefs = (showMap, smooth, intel) => { minimap.classList.toggle('on', !!showMap); wrap.style.scrollBehavior = smooth ? 'smooth' : 'auto'; };
            window.setEditorPrefs(\(showMinimap), \(smoothScrolling), \(intellisense));
            render();
          </script>
        </body>
        </html>
        """
    }
}
