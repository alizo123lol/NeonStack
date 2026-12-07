import SwiftUI
import WebKit

struct BrowserScreen: View {
    @AppStorage("siteURL") private var siteURL: String = "https://9jhfb13kj.fzce44pz.work"
    @StateObject private var controller = WebController()
    @State private var showSetup = false
    @State private var showMenu = false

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

    private var browser: some View {
        ZStack(alignment: .top) {
            WebContainer(controller: controller)
                .ignoresSafeArea(edges: .bottom)

            topOverlay
        }
        .background(Color.black)
        .statusBarHidden(false)
    }

    private var topOverlay: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                Button { controller.goBack() } label: {
                    Image(systemName: "chevron.left")
                        .opacity(controller.canGoBack ? 1 : 0.25)
                }
                .disabled(!controller.canGoBack)

                Button { controller.goForward() } label: {
                    Image(systemName: "chevron.right")
                        .opacity(controller.canGoForward ? 1 : 0.25)
                }
                .disabled(!controller.canGoForward)

                Spacer()

                Text(controller.pageTitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                Spacer()

                Button { controller.reload() } label: {
                    if controller.isLoading {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }

                Menu {
                    Button("回到首页") { controller.goHome(siteURL) }
                    Button("更换网址") { showSetup = true }
                    Button("在 Safari 中打开") {
                        if let u = WebController.normalize(controller.currentURL) {
                            UIApplication.shared.open(u)
                        }
                    }
                    Divider()
                    Button("清除缓存", role: .destructive) { clearCache() }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
            .font(.system(size: 17))
            .foregroundColor(.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)

            GeometryReader { geo in
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: geo.size.width * controller.progress, height: 2)
                    .animation(.easeOut(duration: 0.2), value: controller.progress)
                    .opacity(controller.isLoading ? 1 : 0)
            }
            .frame(height: 2)

            Spacer()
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
