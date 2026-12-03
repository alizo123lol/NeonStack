import Foundation
import SwiftUI

final class SessionStore: ObservableObject {

    @Published var token: String? = APIClient.shared.token
    @Published var userInfo: JSON?
    @Published var isLoggingIn = false
    @Published var errorText: String?

    var isLoggedIn: Bool { (token ?? "").isEmpty == false }

    /// 游客登录：服务端只认 deviceId，随便一个 32 位 hex 就发新号 + token
    func guestLogin() async {
        isLoggingIn = true
        errorText = nil
        defer { isLoggingIn = false }

        do {
            let r = try await APIClient.shared.post(Config.Path.traveler,
                                                    json: ["deviceId": Config.deviceID])
            let data = r.dict("data") ?? r
            guard let t = data.str("token"), !t.isEmpty else {
                throw APIError.decode("没有 token：\(r)")
            }
            APIClient.shared.token = t
            token = t
            userInfo = data
        } catch {
            errorText = error.localizedDescription
        }
    }

    func applyToken(_ raw: String) {
        let v = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { errorText = "token 是空的"; return }
        APIClient.shared.token = v
        token = v
        errorText = nil
    }

    func logout() {
        APIClient.shared.token = nil
        token = nil
        userInfo = nil
    }
}

struct RootView: View {
    @EnvironmentObject var session: SessionStore

    var body: some View {
        Group {
            if session.isLoggedIn {
                TabView {
                    FeedView()
                        .tabItem { Label("推荐", systemImage: "play.rectangle.fill") }
                    CategoryView()
                        .tabItem { Label("分类", systemImage: "square.grid.2x2.fill") }
                }
            } else {
                LoginView()
            }
        }
    }
}
