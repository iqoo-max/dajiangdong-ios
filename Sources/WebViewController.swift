import UIKit
import WebKit

/// 应用唯一界面：全屏 WKWebView 加载内置的「大江东处理中心」单页应用。
final class WebViewController: UIViewController {
    private var webView: WKWebView!
    private var isDarkTheme = true

    private static let darkBackground = UIColor(red: 0x22 / 255.0, green: 0x22 / 255.0, blue: 0x22 / 255.0, alpha: 1)
    private static let lightBackground = UIColor.white

    /// 注入脚本：把页面的 data-theme 变化（深色/浅色主题）同步给原生层，用于状态栏文字颜色与底色。
    private static let themeBridgeScript = """
    (function () {
      function report() {
        try {
          var theme = document.documentElement.getAttribute('data-theme') || 'light';
          if (window.__djTheme !== theme) {
            window.__djTheme = theme;
            window.webkit.messageHandlers.theme.postMessage(theme);
          }
        } catch (e) {}
      }
      report();
      try {
        new MutationObserver(report).observe(document.documentElement, {
          attributes: true,
          attributeFilter: ['data-theme']
        });
      } catch (e) {}
      window.addEventListener('pageshow', report);
      window.addEventListener('load', report);
    })();
    """

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Self.darkBackground

        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(AppSchemeHandler(), forURLScheme: AppSchemeHandler.scheme)
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.allowsInlineMediaPlayback = true

        let contentController = WKUserContentController()
        contentController.add(self, name: "theme")
        contentController.addUserScript(
            WKUserScript(
                source: Self.themeBridgeScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
        )
        configuration.userContentController = contentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.bounces = false
        // 安全区交给页面 CSS 的 env(safe-area-inset-*) 处理，避免系统再叠加一层内边距
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.backgroundColor = Self.darkBackground

        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        self.webView = webView

        if let url = URL(string: "\(AppSchemeHandler.scheme)://\(AppSchemeHandler.host)/index.html") {
            webView.load(URLRequest(url: url))
        }
    }

    // MARK: - 状态栏

    override var preferredStatusBarStyle: UIStatusBarStyle {
        isDarkTheme ? .lightContent : .darkContent
    }

    private func apply(theme: String) {
        let dark = theme != "light"
        guard dark != isDarkTheme else { return }
        isDarkTheme = dark
        let bg = dark ? Self.darkBackground : Self.lightBackground
        view.backgroundColor = bg
        webView.scrollView.backgroundColor = bg
        setNeedsStatusBarAppearanceUpdate()
    }
}

// MARK: - 原生调用桥（主题同步）

extension WebViewController: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "theme", let theme = message.body as? String else { return }
        apply(theme: theme)
    }
}

// MARK: - 导航策略

extension WebViewController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.cancel)
            return
        }
        switch scheme {
        case AppSchemeHandler.scheme, "about", "data", "blob":
            decisionHandler(.allow)
        case "http", "https":
            // 外部链接交给系统浏览器
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        default:
            decisionHandler(.cancel)
        }
    }
}

// MARK: - 页面弹窗兜底（页面主流程已使用应用内弹窗，这里只处理原生 confirm 等）

extension WebViewController: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: "大江东处理中心", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let alert = UIAlertController(title: "大江东处理中心", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        completionHandler(nil)
    }
}
