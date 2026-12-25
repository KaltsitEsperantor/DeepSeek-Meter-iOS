import SwiftUI
import WebKit

/// WKWebView wrapper.
///
/// In `.login` mode it injects the same `localStorage["userToken"]` hook the
/// Android app uses and reports the session token through a script message
/// handler, only when the page is on a deepseek.com host.
struct WebView: UIViewRepresentable {
    enum Mode {
        case login(onToken: (String) -> Void)
        case plain
    }

    let url: URL
    let mode: Mode

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true

        if case .login = mode {
            configuration.userContentController.add(context.coordinator, name: Self.bridgeName)
            let script = WKUserScript(
                source: Self.tokenHookScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
            configuration.userContentController.addUserScript(script)
        }

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        context.coordinator.webView = webView
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.stopLoading()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: Self.bridgeName)
        uiView.navigationDelegate = nil
        uiView.uiDelegate = nil
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: WebView
        weak var webView: WKWebView?

        init(_ parent: WebView) {
            self.parent = parent
        }

        /// Only http(s) navigation is allowed inside the web view; custom
        /// schemes (e.g. app deep links) are cancelled, matching Android's
        /// `shouldOverrideUrlLoading`.
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            let scheme = navigationAction.request.url?.scheme?.lowercased()
            if scheme == "http" || scheme == "https" {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
        }

        /// Open `target="_blank"` / popup links in the same web view.
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == WebView.bridgeName,
                  case .login(let onToken) = parent.mode,
                  let token = message.body as? String else { return }
            DispatchQueue.main.async { [weak self] in
                let host = self?.webView?.url?.host?.lowercased() ?? ""
                if host == "platform.deepseek.com" || host.hasSuffix(".deepseek.com") {
                    onToken(token)
                }
            }
        }
    }

    static let bridgeName = "DeepSeekMeterBridge"

    /// Port of the Android `TOKEN_HOOK` script. `window.DeepSeekMeterBridge.onSessionToken`
    /// is replaced by the WebKit message handler.
    static let tokenHookScript = """
    (function() {
      var key = 'userToken';
      function extract() {
        try {
          var raw = localStorage.getItem(key);
          if (!raw) return null;
          var parsed = JSON.parse(raw);
          if (parsed && typeof parsed.value === 'string') return parsed.value;
          if (parsed && typeof parsed.token === 'string') return parsed.token;
          if (typeof parsed === 'string') return parsed;
        } catch (ignored) {}
        return null;
      }
      function notify() {
        var token = extract();
        if (token && token.length > 20 && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.DeepSeekMeterBridge) {
          window.webkit.messageHandlers.DeepSeekMeterBridge.postMessage(token);
        }
      }
      if (!window.__deepSeekMeterTokenHookInstalled) {
        window.__deepSeekMeterTokenHookInstalled = true;
        var originalSetItem = localStorage.setItem.bind(localStorage);
        localStorage.setItem = function(name, value) {
          originalSetItem(name, value);
          if (name === key) notify();
        };
        window.addEventListener('pageshow', notify, false);
        window.addEventListener('popstate', notify, false);
        document.addEventListener('visibilitychange', notify, false);
        setTimeout(notify, 100);
        setTimeout(notify, 1200);
      } else {
        notify();
      }
    })();
    """
}
