import Foundation

enum APIError: LocalizedError {
    case badURL
    case http(Int, String)
    case decode(String)
    case business(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "BASE URL 未配置"
        case .http(let c, let b): return "HTTP \(c): \(b.prefix(200))"
        case .decode(let s): return "解析失败: \(s)"
        case .business(let s): return "业务失败: \(s)"
        }
    }
}

final class APIClient {

    static let shared = APIClient()

    var token: String? {
        get { UserDefaults.standard.string(forKey: "token") }
        set { UserDefaults.standard.set(newValue, forKey: "token") }
    }

    var lastRawBody = ""

    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 20
        return URLSession(configuration: c)
    }()

    private func url(_ path: String) throws -> URL {
        let base = Config.apiBase.hasSuffix("/") ? String(Config.apiBase.dropLast()) : Config.apiBase
        let p = path.hasPrefix("/") ? path : "/" + path
        guard let u = URL(string: base + Config.prefix + p) else { throw APIError.badURL }
        return u
    }

    func get(_ path: String, params: [String: String] = [:]) async throws -> JSON {
        var comps = URLComponents(url: try url(path), resolvingAgainstBaseURL: false)!
        if !params.isEmpty {
            comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "GET"
        Config.headers(token: token).forEach { req.setValue($0.value, forHTTPHeaderField: $0.key) }
        return try await send(req)
    }

    func post(_ path: String, json: [String: Any] = [:]) async throws -> JSON {
        var req = URLRequest(url: try url(path))
        req.httpMethod = "POST"
        req.httpBody = try JSONSerialization.data(withJSONObject: json)
        Config.headers(token: token).forEach { req.setValue($0.value, forHTTPHeaderField: $0.key) }
        return try await send(req)
    }

    /// 拉文本（播放列表用）
    func getText(_ absoluteURL: URL, headers: [String: String]) async throws -> String {
        var req = URLRequest(url: absoluteURL)
        headers.forEach { req.setValue($0.value, forHTTPHeaderField: $0.key) }
        let (data, _) = try await session.data(for: req)
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func send(_ req: URLRequest) async throws -> JSON {
        let (data, resp) = try await session.data(for: req)
        lastRawBody = String(data: data, encoding: .utf8) ?? ""
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw APIError.http(http.statusCode, lastRawBody)
        }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? JSON else {
            throw APIError.decode("非 JSON")
        }
        if let code = obj.int("code"), code != 200, code != 0 {
            throw APIError.business(obj.str("msg") ?? "code=\(code)")
        }
        return obj
    }
}
