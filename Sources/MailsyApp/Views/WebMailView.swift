import AppKit
import SwiftUI
import WebKit

struct WebMailView: NSViewRepresentable {
    let htmlContent: String
    let blockRemoteImages: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.isElementFullscreenEnabled = false
        config.defaultWebpagePreferences.allowsContentJavaScript = false

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let wrapped = wrapHTML(htmlContent)
        webView.loadHTMLString(wrapped, baseURL: nil)
    }

    private func wrapHTML(_ body: String) -> String {
        let csp = blockRemoteImages
            ? "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; style-src 'unsafe-inline'; img-src data:;\">"
            : ""
        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        \(csp)
        <style>
            :root {
                color-scheme: light dark;
            }
            body {
                font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif;
                font-size: 14px;
                line-height: 1.55;
                margin: 16px 20px;
                color: #1d1d1f;
                background-color: transparent;
                word-wrap: break-word;
            }
            @media (prefers-color-scheme: dark) {
                body {
                    color: #f5f5f7;
                }
                a {
                    color: #4da3ff;
                }
            }
            img {
                max-width: 100%;
                height: auto;
            }
            pre, code {
                font-family: "SF Mono", Menlo, monospace;
                font-size: 12px;
                white-space: pre-wrap;
            }
            blockquote {
                border-left: 3px solid #8e8e93;
                margin-left: 0;
                padding-left: 12px;
                opacity: 0.85;
            }
        </style>
        </head>
        <body>
        \(body)
        </body>
        </html>
        """
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if navigationAction.navigationType == .linkActivated,
               let url = navigationAction.request.url {
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
