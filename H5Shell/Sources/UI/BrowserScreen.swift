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

    private var browser: some View {
        ZStack(alignment: .top) {
            WebContainer(controller: controller)
                .ignoresSafeArea()

            VStack(spacing: 6) {
                handle
                if showBar { bar.transition(.move(edge: .top).combined(with: .opacity)) }
                Spacer()
            }
            .padding(.top, 6)
            .animation(.easeOut(duration: 0.2), value: showBar)
        }
        .background(Color.black)
    }

    // MARK: - 顶部小把手

    private var handle: some View {
        Capsule()
            .fill(Color.white.opacity(0.28))
            .frame(width: 42, height: 5)
            .padding(.vertical, 8)
            .padding(.horizontal, 30)
            .contentShape(Rectangle())
            .onTapGesture { toggleBar() }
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

            Button { controller.reload() } label: {
                if controller.isLoading {
                    ProgressView().scaleEffect(0.65)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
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
        .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
    }

    // MARK: - 逻辑

    private func toggleBar() {
        showBar.toggle()
        if showBar { scheduleHide() }
    }

    private func scheduleHide() {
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
