import SwiftUI
import WebKit

struct BrowserScreen: View {
    @AppStorage("siteURL") private var siteURL: String = "https://9jhfb13kj.fzce44pz.work"
    @StateObject private var controller = WebController()
    @State private var showSetup = false
    @State private var showBar = false
    @State private var hideTask: Task<Void, Never>?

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

    /// 只有网页，没有任何常驻工具栏。
    /// 工具栏靠「从屏幕顶部往下拉」唤出，3 秒自动收起。
    private var browser: some View {
        WebContainer(controller: controller)
            .background(Color.black)
            .overlay(alignment: .top) {
                if showBar {
                    bar
                        .padding(.top, 6)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: showBar)
            .simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onEnded { value in
                        // 从顶部区域往下拉 → 唤出工具栏
                        if value.startLocation.y < 100, value.translation.height > 40 {
                            reveal()
                        }
                    }
            )
    }

    private var bar: some View {
        HStack(spacing: 22) {
            Button { controller.goBack() } label: {
                Image(systemName: "chevron.left")
                    .opacity(controller.canGoBack ? 1 : 0.3)
            }
            .disabled(!controller.canGoBack)

            Button { controller.goForward() } label: {
                Image(systemName: "chevron.right")
                    .opacity(controller.canGoForward ? 1 : 0.3)
            }
            .disabled(!controller.canGoForward)

            Button {
                if controller.isLoading { controller.webView.stopLoading() } else { controller.reload() }
            } label: {
                Image(systemName: controller.isLoading ? "xmark" : "arrow.clockwise")
            }

            Button { controller.goHome(siteURL) } label: {
                Image(systemName: "house")
            }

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
            }
        }
        .font(.system(size: 16, weight: .medium))
        .foregroundColor(.primary)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1))
        .shadow(color: .black.opacity(0.22), radius: 14, y: 4)
    }

    private func reveal() {
        showBar = true
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.25)) { showBar = false }
            }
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
