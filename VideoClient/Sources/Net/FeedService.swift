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

    /// cdn 用于把相对封面路径拼成完整地址
    static func from(_ j: JSON, cdn: String = "") -> VideoItem? {
        guard let id = j.str("videoId") ?? j.str("id") else { return nil }

        var cover = ""

        // 1. 服务端已经给好的带鉴权封面
        if let arr = j.array("authCoverImg"), let first = arr.first as? String, !first.isEmpty {
            cover = first
        }
        // 2. 相对路径 + 图片 CDN
        if cover.isEmpty, let arr = j.array("coverImg"), let first = arr.first as? String, !first.isEmpty {
            cover = first.hasPrefix("http") ? first : cdn + first
        }
        // 3. 其它可能的字段
        if cover.isEmpty {
            cover = j.str("cover") ?? j.str("coverUrl") ?? ""
        }

        var title = j.str("title") ?? j.str("name") ?? "未命名"
        if title.count > 40 {
            title = String(title.prefix(40)) + "..."
        }

        var tags = ""
        if let arr = j.array("tagTitles") {
            tags = arr.compactMap { $0 as? String }.joined(separator: " · ")
        }

        return VideoItem(
            id: id,
            title: title,
            cover: cover,
            author: tags,
            isPremium: false,
            raw: j
        )
    }
}

struct FeedPage {
    let items: [VideoItem]
    let total: Int
}

enum FeedService {

    /// 服务端单页最多给 8 条，翻页取更多
    static func guessLike(seed: String = "822929", page: Int = 1, size: Int = 20) async throws -> FeedPage {
        let r = try await APIClient.shared.get(Config.Path.guessLike,
                                               params: ["videoId": seed,
                                                        "page": "\(page)",
                                                        "pageSize": "\(size)"])
        let data = r.dict("data") ?? [:]
        let cdn = data.str("authImageCdn") ?? data.str("domain") ?? ""
        let raw = data.array("data") ?? []
        let items = raw.compactMap { ($0 as? JSON).flatMap { VideoItem.from($0, cdn: cdn) } }
        return FeedPage(items: items, total: data.int("total") ?? items.count)
    }

    static func detail(id: String) async throws -> JSON {
        let r = try await APIClient.shared.get(Config.Path.videoByID, params: ["videoId": id])
        return r.dict("data") ?? r
    }

    static func canWatch(id: String) async throws -> JSON {
        let r = try await APIClient.shared.get(Config.Path.canWatch, params: ["videoId": id])
        return r.dict("data") ?? r
    }

    // MARK: - 可播放性筛选

    private static var playableCache: [String: Bool] = [:]

    /// 单个视频是否可播。网络异常时返回 true，避免误杀。
    static func isPlayable(_ id: String) async -> Bool {
        if let cached = playableCache[id] { return cached }
        do {
            let meta = try await canWatch(id: id)
            let ok = meta.bool("canWatch") ?? true
            playableCache[id] = ok
            return ok
        } catch {
            return true
        }
    }

    /// 并发探测并过滤，返回可播放的子集
    static func filterPlayable(_ items: [VideoItem], concurrency: Int = 6) async -> [VideoItem] {
        var out: [VideoItem] = []
        var index = 0
        while index < items.count {
            let end = min(index + concurrency, items.count)
            let chunk = Array(items[index..<end])

            let flags = await withTaskGroup(of: (Int, Bool).self) { group -> [(Int, Bool)] in
                for (offset, item) in chunk.enumerated() {
                    group.addTask { (offset, await isPlayable(item.id)) }
                }
                var result: [(Int, Bool)] = []
                for await pair in group { result.append(pair) }
                return result
            }

            let allowed = Set(flags.filter { $0.1 }.map { $0.0 })
            for (offset, item) in chunk.enumerated() where allowed.contains(offset) {
                out.append(item)
            }
            index = end
        }
        return out
    }
    // MARK: - 分类 / 搜索

    struct Category: Identifiable {
        let id: Int
        let title: String
    }

    static func categories() async throws -> [Category] {
        let r = try await APIClient.shared.get(Config.Path.classifyList)
        let arr = (r.path("data") as? [Any]) ?? []
        return arr.compactMap { item -> Category? in
            guard let d = item as? JSON,
                  let id = d.int("classifyId"),
                  let title = d.str("classifyTitle") else { return nil }
            return Category(id: id, title: title)
        }
    }

    static func classifyVideos(classifyId: Int, page: Int = 1, size: Int = 20) async throws -> FeedPage {
        let r = try await APIClient.shared.get(Config.Path.classifyVideos,
                                               params: ["classifyId": "\(classifyId)",
                                                        "sortType": "1",
                                                        "page": "\(page)",
                                                        "pageSize": "\(size)"])
        return parsePage(r)
    }

    static func search(keyword: String, page: Int = 1, size: Int = 20) async throws -> FeedPage {
        let r = try await APIClient.shared.get(Config.Path.search,
                                               params: ["keyword": keyword,
                                                        "page": "\(page)",
                                                        "pageSize": "\(size)"])
        let data = r.dict("data") ?? [:]
        let cdn = data.str("domain") ?? data.str("authImageCdn") ?? ""
        let raw = data.array("videoList") ?? []
        let items = raw.compactMap { ($0 as? JSON).flatMap { VideoItem.from($0, cdn: cdn) } }
        return FeedPage(items: items, total: data.int("count") ?? items.count)
    }

    private static func parsePage(_ r: JSON) -> FeedPage {
        let data = r.dict("data") ?? [:]
        let cdn = data.str("authImageCdn") ?? data.str("domain") ?? ""
        let raw = data.array("data") ?? []
        let items = raw.compactMap { ($0 as? JSON).flatMap { VideoItem.from($0, cdn: cdn) } }
        return FeedPage(items: items, total: data.int("total") ?? items.count)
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

        // 服务端明确说不能看：常见于需要积分 / 开通的内容
        if let can = meta.bool("canWatch"), can == false {
            let reason = meta.int("reasonType") ?? 0
            throw APIError.business("该视频需要开通后才能观看（reason=\(reason)）")
        }

        guard let path = meta.str("videoUrl"), !path.isEmpty else {
            throw APIError.business("没有拿到播放地址")
        }
        let authKey = meta.str("authKey") ?? ""

        let timeResp = try await APIClient.shared.get(Config.Path.playTime)
        let ts = (timeResp.path("data", "timestamp") as? Int) ?? Int(Date().timeIntervalSince1970)

        let keyResp = try await APIClient.shared.get(Config.Path.playSign)
        let signKey = keyResp.dict("data")?.str("signKey") ?? ""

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
