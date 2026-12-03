import Foundation
import CryptoKit
import AVFoundation

struct VideoItem: Identifiable {
    let id: String
    var title: String
    var cover: String
    var author: String
    var isPremium: Bool
    var raw: JSON

    static func from(_ j: JSON) -> VideoItem? {
        let id = j.str("videoId") ?? j.str("id")
        guard let id else { return nil }
        let covers = j.listDicts("authCoverImg")
        var cover = j.str("cover") ?? ""
        if cover.isEmpty, let arr = j.array("authCoverImg"), let first = arr.first as? String {
            cover = first
        }
        if cover.isEmpty, let c = covers.first?.str("url") {
            cover = c
        }
        return VideoItem(
            id: id,
            title: j.str("title") ?? j.str("name") ?? "未命名",
            cover: cover,
            author: j.str("nickName") ?? j.str("userName") ?? "",
            isPremium: (j.int("isVip") ?? 0) > 0,
            raw: j
        )
    }
}

enum FeedService {

    static func guessLike(videoId: String = "822929", page: Int = 1, size: Int = 20) async throws -> [VideoItem] {
        let r = try await APIClient.shared.get(Config.Path.guessLike,
                                               params: ["videoId": videoId,
                                                        "page": "\(page)",
                                                        "pageSize": "\(size)"])
        let arr = r.path("data", "data") as? [Any]
        return (arr ?? []).compactMap { ($0 as? JSON).flatMap(VideoItem.from) }
    }

    static func detail(id: String) async throws -> JSON {
        let r = try await APIClient.shared.get(Config.Path.videoByID, params: ["videoId": id])
        return r.dict("data") ?? r
    }

    static func canWatch(id: String) async throws -> JSON {
        let r = try await APIClient.shared.get(Config.Path.canWatch, params: ["videoId": id])
        return r.dict("data") ?? r
    }
}

/// 播放链路：取时间和密钥 → HMAC 签名 → 请求 m3u8 列表
///
/// sign = HMAC-SHA256(key = signKey, msg = path + token + ts + nonce + "domain=" + domain)
enum MediaResolver {

    static let cdnDomainDefault = "b80q9jz7n5ug.shfrda.com"

    struct Resolved {
        let url: URL
        let headers: [String: String]
    }

    static func resolve(video: VideoItem) async throws -> Resolved {
        guard let token = APIClient.shared.token else { throw APIError.business("没有 token") }

        let meta = try await FeedService.canWatch(id: video.id)
        guard let path = meta.str("videoUrl"), !path.isEmpty else {
            throw APIError.business("can/watch 没给 videoUrl：\(meta)")
        }
        let authKey = meta.str("authKey") ?? ""

        let timeResp = try await APIClient.shared.get(Config.Path.playTime)
        let ts = timeResp.path("data", "timestamp") as? Int ?? Int(Date().timeIntervalSince1970)

        let keyResp = try await APIClient.shared.get(Config.Path.playSign)
        let signKey = (keyResp.dict("data")?.str("signKey")) ?? ""

        let nonce = UUID().uuidString.lowercased()
        let domain = cdnDomainDefault

        let msg = path + token + String(ts) + nonce + "domain=" + domain
        let sign = hmacSHA256Hex(key: signKey, message: msg)

        let base = Config.apiBase.hasSuffix("/") ? String(Config.apiBase.dropLast()) : Config.apiBase
        var comps = URLComponents(string: base + Config.prefix + Config.Path.play)!
        comps.queryItems = [
            URLQueryItem(name: "path", value: path),
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "ts", value: String(ts)),
            URLQueryItem(name: "nonce", value: nonce),
            URLQueryItem(name: "sign", value: sign),
            URLQueryItem(name: "domain", value: domain),
            URLQueryItem(name: "authKey", value: authKey),
            URLQueryItem(name: "version", value: Config.appVersion),
        ]

        guard let final = comps.url else { throw APIError.badURL }

        return Resolved(
            url: final,
            headers: [
                "authorization": "Bearer " + token,
                "User-Agent": "okhttp/4.9.3",
                "Accept": "*/*",
            ]
        )
    }

    static func asset(for r: Resolved) -> AVURLAsset {
        AVURLAsset(url: r.url, options: ["AVURLAssetHTTPHeaderFieldsKey": r.headers])
    }

    static func hmacSHA256Hex(key: String, message: String) -> String {
        let mac = HMAC<SHA256>.authenticationCode(
            for: Data(message.utf8),
            using: SymmetricKey(data: Data(key.utf8))
        )
        return mac.map { String(format: "%02x", $0) }.joined()
    }
}
