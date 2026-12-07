import Foundation
import WebKit
import UIKit
import AVFoundation

/// 包一层 WKWebView：全屏视频、自动播放、拦截弹窗、处理新窗口
final class WebController: NSObject, ObservableObject {

    let webView: WKWebView

    @Published var progress: Double = 0
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var pageTitle = ""
    @Published var currentURL = ""
    @Published var isLoading = false

    private var observations: [NSKeyValueObservation] = []

    override init() {
        let conf = WKWebViewConfiguration()
        conf.allowsInlineMediaPlayback = true
        conf.mediaTypesRequiringUserActionForPlayback = []
        conf.allowsPictureInPictureMediaPlayback = true
        conf.preferences.javaScriptCanOpenWindowsAutomatically = false
        conf.defaultWebpagePreferences.allowsContentJavaScript = true

        let ucc = WKUserContentController()

        // 拦弹窗：window.open 直接吞掉，target=_blank 改成当前页打开
        let js = """
        (function () {
          try { window.open = function () { return null; }; } catch (e) {}
          document.addEventListener('click', function (e) {
            var el = e.target;
            while (el && el.tagName !== 'A') { el = el.parentElement; }
            if (el && el.target && el.target !== '_self') { el.target = '_self'; }
          }, true);
          try {
            // 关掉部分站点用 alert/confirm 做的强制跳转
            var oldConfirm = window.confirm;
            window.confirm = function (m) { return true; };
          } catch (e) {}
        })();
        """
        ucc.addUserScript(WKUserScript(source: js,
                                       injectionTime: .atDocumentStart,
                                       forMainFrameOnly: false))
        conf.userContentController = ucc
        AdBlocker.install(on: ucc)

        webView = WKWebView(frame: .zero, configuration: conf)
        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsLinkPreview = true

        // 手机版 UA
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

        observations = [
            webView.observe(\.estimatedProgress) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.progress = wv.estimatedProgress }
            },
            webView.observe(\.canGoBack) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.canGoBack = wv.canGoBack }
            },
            webView.observe(\.canGoForward) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.canGoForward = wv.canGoForward }
            },
            webView.observe(\.title) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.pageTitle = wv.title ?? "" }
            },
            webView.observe(\.url) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.currentURL = wv.url?.absoluteString ?? "" }
            },
            webView.observe(\.isLoading) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.isLoading = wv.isLoading }
            },
        ]
    }

    // MARK: - 操作

    func load(_ string: String) {
        guard let url = WebController.normalize(string) else { return }
        webView.load(URLRequest(url: url))
    }

    func reload() { webView.reload() }
    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }

    func goHome(_ urlString: String) { load(urlString) }

    static func normalize(_ input: String) -> URL? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if !s.lowercased().hasPrefix("http://") && !s.lowercased().hasPrefix("https://") {
            s = "https://" + s
        }
        return URL(string: s)
    }

    /// 播放页进入时允许横屏，退出恢复竖屏
    func enableLandscape(_ on: Bool) {
        OrientationController.shared.set(on ? .allButUpsideDown : .portrait)
    }
}

// MARK: - 导航

extension WebController: WKNavigationDelegate {

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {

        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""

        // 站外协议交给系统
        if !["http", "https", "about", "blob", "data"].contains(scheme) {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
            return
        }

        // 新窗口在当前页打开
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
            decisionHandler(.cancel)
            return
        }

        // 拦自动跳转：主框架、非用户点击、且跳去站外 → 一律取消
        let isUserTap = navigationAction.navigationType == .linkActivated
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? false
        if isMainFrame, !isUserTap, let host = url.host, let ownHost = webView.url?.host, host != ownHost {
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.async {
            self.progress = 1
            self.currentURL = webView.url?.absoluteString ?? ""
            self.pageTitle = webView.title ?? ""
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {}
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {}
}

// MARK: - 新窗口 / 弹窗

extension WebController: WKUIDelegate {

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}
