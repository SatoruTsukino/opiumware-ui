import SwiftUI
import WebKit

struct LuauCodeEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: Int
    var accentHex: String
    var showMinimap: Bool = false
    var smoothScrolling: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "editorChanged")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView
        webView.loadHTMLString(Self.htmlTemplate(fontSize: fontSize, accentHex: accentHex, showMinimap: showMinimap, smoothScrolling: smoothScrolling), baseURL: nil)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.isLoaded && context.coordinator.lastKnownText != text {
            context.coordinator.lastKnownText = text
            let escaped = Self.jsString(text)
            webView.evaluateJavaScript("window.setEditorText(\(escaped));", completionHandler: nil)
        }
        webView.evaluateJavaScript("window.setFontSize(\(fontSize));", completionHandler: nil)
        let accentEsc = Self.jsString(accentHex)
        webView.evaluateJavaScript("window.setAccentColor(\(accentEsc));", completionHandler: nil)
        webView.evaluateJavaScript("window.setEditorPrefs(\(showMinimap), \(smoothScrolling));", completionHandler: nil)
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
        var lastKnownText = ""

        init(_ parent: LuauCodeEditor) {
            self.parent = parent
            self.lastKnownText = parent.text
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoaded = true
            let escaped = LuauCodeEditor.jsString(parent.text)
            lastKnownText = parent.text
            webView.evaluateJavaScript("window.setEditorText(\(escaped));", completionHandler: nil)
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

    private static func htmlTemplate(fontSize: Int, accentHex: String, showMinimap: Bool, smoothScrolling: Bool) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <style>
          * { box-sizing: border-box; margin: 0; padding: 0; }
          html, body {
            width: 100%; height: 100%; overflow: hidden;
            background: transparent;
            color: #e4e4e7;
            font-family: "SF Mono", ui-monospace, Menlo, monospace;
          }
          .wrap {
            display: flex; width: 100%; height: 100%; overflow: auto;
            padding: 8px 0;
          }
          .wrap::-webkit-scrollbar { width: 8px; height: 8px; }
          .wrap::-webkit-scrollbar-track { background: transparent; }
          .wrap::-webkit-scrollbar-corner { background: transparent; }
          .wrap::-webkit-scrollbar-thumb {
            background: var(--scroll-thumb, rgba(175, 101, 172, 0.36));
            border-radius: 999px;
          }
          .wrap::-webkit-scrollbar-thumb:hover {
            background: var(--scroll-thumb-hover, rgba(175, 101, 172, 0.58));
          }
          .gutter {
            user-select: none; text-align: right;
            white-space: pre;
            padding: 0 12px 0 12px;
            color: rgba(255,255,255,0.32);
            font-size: \(fontSize)px;
            line-height: 1.5;
            min-width: 42px;
          }
          .code-wrap {
            position: relative; flex: 1; min-height: 100%;
          }
          pre, textarea {
            font-family: "SF Mono", ui-monospace, Menlo, monospace;
            font-size: \(fontSize)px;
            line-height: 1.5;
            tab-size: 2;
            white-space: pre;
            padding: 0 14px 20px 0;
            border: none; outline: none; background: transparent;
            width: 100%; min-height: 100%;
          }
          pre {
            pointer-events: none;
            margin: 0;
            color: #e4e4e7;
          }
          textarea {
            position: absolute; inset: 0;
            resize: none;
            color: transparent;
            caret-color: \(accentHex);
            overflow: hidden;
          }
          .minimap {
            display: none;
            width: 72px;
            padding: 6px;
            border-left: 1px solid rgba(255,255,255,0.08);
            font-size: 3.5px;
            line-height: 1.3;
            color: rgba(255,255,255,0.45);
            white-space: pre;
            overflow: hidden;
            user-select: none;
            pointer-events: none;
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
            <div class="minimap" id="minimap"></div>
          </div>
          <script>
            const ta = document.getElementById('ta');
            const hi = document.getElementById('hi');
            const gutter = document.getElementById('gutter');
            const minimap = document.getElementById('minimap');
            const wrap = document.getElementById('wrap');

            function esc(s) {
              return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
            }

            const tokenRe = /(--[^\\n]*)|(&quot;[^&\\n]*?&quot;|'[^'\\n]*?')|\\b(local|function|if|then|else|elseif|end|for|in|do|while|repeat|until|return|break|and|or|not|true|false|nil)\\b|\\b(game|workspace|script|Enum|task|math|string|table|print|warn|pcall|xpcall|pairs|ipairs|GetService|FindFirstChild|WaitForChild|IsA|GetChildren)\\b|\\b(\\d+(?:\\.\\d+)?)\\b/g;

            function highlight(src) {
              const out = esc(src).replace(tokenRe, (m, cm, str, kw, fn, num) => {
                if (cm) return '<span class="cm">' + cm + '</span>';
                if (str) return '<span class="str">' + str + '</span>';
                if (kw) return '<span class="kw">' + kw + '</span>';
                if (fn) return '<span class="fn">' + fn + '</span>';
                if (num) return '<span class="num">' + num + '</span>';
                return m;
              });
              return out + '\\n';
            }

            function render() {
              const val = ta.value;
              hi.innerHTML = highlight(val);
              minimap.textContent = val;
              const lines = val.split('\\n').length;
              let g = '';
              for (let i = 1; i <= lines; i++) g += i + (i < lines ? '\\n' : '');
              gutter.textContent = g;
              ta.style.height = hi.scrollHeight + 'px';
            }

            ta.addEventListener('input', () => {
              render();
              if (window.webkit?.messageHandlers?.editorChanged) {
                window.webkit.messageHandlers.editorChanged.postMessage(ta.value);
              }
            });

            ta.addEventListener('keydown', (e) => {
              if (e.key === 'Tab') {
                e.preventDefault();
                const s = ta.selectionStart, end = ta.selectionEnd;
                ta.value = ta.value.substring(0, s) + '  ' + ta.value.substring(end);
                ta.selectionStart = ta.selectionEnd = s + 2;
                ta.dispatchEvent(new Event('input'));
              }
            });

            window.setEditorText = (text) => {
              ta.value = text || '';
              render();
            };
            window.setFontSize = (sz) => {
              ta.style.fontSize = sz + 'px';
              hi.style.fontSize = sz + 'px';
              gutter.style.fontSize = sz + 'px';
              render();
            };
            window.setAccentColor = (hex) => {
              const m = /^#?([0-9a-f]{6})$/i.exec((hex || '').trim());
              if (!m) return;
              const r = parseInt(m[1].slice(0,2), 16);
              const g = parseInt(m[1].slice(2,4), 16);
              const b = parseInt(m[1].slice(4,6), 16);
              document.documentElement.style.setProperty('--scroll-thumb', `rgba(${r},${g},${b},0.36)`);
              document.documentElement.style.setProperty('--scroll-thumb-hover', `rgba(${r},${g},${b},0.58)`);
              ta.style.caretColor = '#' + m[1];
            };
            window.setEditorPrefs = (showMap, smooth) => {
              minimap.classList.toggle('on', !!showMap);
              wrap.style.scrollBehavior = smooth ? 'smooth' : 'auto';
            };
            window.setAccentColor('\(accentHex)');
            window.setEditorPrefs(\(showMinimap), \(smoothScrolling));
            render();
          </script>
        </body>
        </html>
        """
    }
}
