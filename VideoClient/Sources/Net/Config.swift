import Foundation

/// 全局常量。接口参数与签名规则已按实际服务端行为校准。
enum Config {

    // MARK: - 服务器

    /// 接口域名。这个 App 用随机生成的防封域名，会轮换。
    /// 示例：c9n3.70e00fiu.work / b9.nhzf8j9b.work，失效时在调试页替换。
    static var apiBase: String {
        get { UserDefaults.standard.string(forKey: "apiBase") ?? "https://c9n3.70e00fiu.work" }
        set { UserDefaults.standard.set(newValue, forKey: "apiBase") }
    }

    /// 所有业务接口都在 /v1 前缀下
    static let prefix = "/v1"

    enum Path {
        static let traveler   = "/api/user/traveler"        // POST {"deviceId": "..."} → 游客 token
        static let baseInfo   = "/api/user/base/info"
        static let canWatch   = "/api/video/can/watch"      // ?videoId= → videoUrl + authKey
        static let videoByID  = "/api/video/getVideoById"
        static let guessLike  = "/api/video/guessLike"
        static let classify   = "/api/video/getClassifyVideos"
        static let playTime   = "/api/v2/m3u8/play/time"    // 服务器时间
        static let playSign   = "/api/v2/m3u8/play/signKey" // 签名密钥
        static let play       = "/api/v2/m3u8/play"         // ?path&token&ts&nonce&sign&domain&authKey
        static let classifyList = "/api/video/classifyList"
        static let classifyVideos = "/api/video/getClassifyVideos"
        static let search     = "/api/search/keyWord"
    }

    // MARK: - 请求头（全部必需，缺了会被区别对待）

    static let tokenHeader = "authorization"
    static let appId = "fanqie-android"
    static let appVersion = "2.3.6"

    static var commonHeaders: [String: String] {
        [
            "x-client-kind": "android",
            "x-app-id": appId,
            "x-app-version": appVersion,
            "user-mark": "android",
            "Accept": "application/json",
            "Content-Type": "application/json; charset=utf-8",
            "User-Agent": "okhttp/4.9.3",
        ]
    }

    /// 设备号：随便一个 32 位 hex 就能注册游客，服务端不校验真伪
    static var deviceID: String {
        if let v = UserDefaults.standard.string(forKey: "deviceId"), !v.isEmpty { return v }
        let v = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        UserDefaults.standard.set(v, forKey: "deviceId")
        return v
    }

    static func headers(token: String?) -> [String: String] {
        var h = commonHeaders
        h["x-device-id"] = deviceID
        h["x-anon-sid"] = "anon_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        if let t = token, !t.isEmpty {
            h["authorization"] = "Bearer " + t
        }
        return h
    }
}
