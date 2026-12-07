import SwiftUI
import WebKit

struct BrowserScreen: View {
    @AppStorage("siteURL") private var siteURL: String = "https://9jhfb13kj.fzce44pz.work"
    @StateObject private var controller = WebController()
    @State private var showSetup = false

    var body: some View {
        Group {
            if siteURL.isEmpty {
                SetupView { url in
                    siteURL = url
                    controller.load(url)
                }
            } else {
                browser
            }
        }
        .onAppear {
            if !siteURL.isEmpty, controller.webView.url == nil {
                controller.load(siteURL)
            }
        }
        .sheet(isPresented: $showSetup) {
            SetupView { url in
                siteURL = url
                controller.load(url)
                showSetup = false
            }
        }
    }

    /// 网页在下、白色工具栏在底部；网页自身遵守顶部安全区，站点顶部的搜索框不会再被灵动岛挡住
    private var browser: some View {
        WebContainer(controller: controller)
            .background(Color.white)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomBar
            }
            .ignoresSafeArea(edges: .horizontal)
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.black.opacity(0.08))
                .frame(height: 0.5)

            HStack(spacing: 0) {
                barButton("chevron.left", enabled: controller.canGoBack) {
                    controller.goBack()
                }
                barButton("chevron.right", enabled: controller.canGoForward) {
                    controller.goForward()
                }
                barButton(controller.isLoading ? "xmark" : "arrow.clockwise", enabled: true) {
                    if controller.isLoading {
                        controller.webView.stopLoading()
                    } else {
                        controller.reload()
                    }
                }
                barButton("house", enabled: true) {
                    controller.goHome(siteURL)
                }
                menuButton
            }
            .frame(height: 50)
            .padding(.bottom, 2)
        }
        .background(Color.white.ignoresSafeArea(edges: .bottom))
    }

    private func barButton(_ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .medium))
                .foregroundColor(enabled ? Color.black.opacity(0.75) : Color.black.opacity(0.2))
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .contentShape(Rectangle())
        }
        .disabled(!enabled)
    }

    private var menuButton: some View {
        Menu {
            Button("更换网址") { showSetup = true }
            Button("在 Safari 中打开") {
                if let u = WebController.normalize(controller.currentURL) {
                    UIApplication.shared.open(u)
                }
            }
            Button("清除缓存", role: .destructive) { clearCache() }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 19, weight: .medium))
                .foregroundColor(Color.black.opacity(0.75))
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .contentShape(Rectangle())
        }
    }

    private func clearCache() {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.removeData(ofTypes: types, modifiedSince: .distantPast) {
            controller.reload()
        }
    }
}

struct WebContainer: UIViewRepresentable {
    let controller: WebController

    func makeUIView(context: Context) -> WKWebView {
        controller.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
