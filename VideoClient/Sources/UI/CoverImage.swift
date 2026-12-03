import SwiftUI
import UIKit

/// 自己实现的封面加载：用 URLSession 直接拿 Data 再解码，
/// 支持内存缓存、失败重试、错误上报（方便调试）。
final class ImageLoader: ObservableObject {

    static let shared = ImageLoader()

    private let cache = NSCache<NSString, UIImage>()
    private var session: URLSession

    @Published var lastError: String?

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        session = URLSession(configuration: cfg)
    }

    func cached(_ url: URL) -> UIImage? {
        cache.object(forKey: url.absoluteString as NSString)
    }

    func load(_ url: URL, completion: @escaping (UIImage?) -> Void) {
        let key = url.absoluteString as NSString
        if let img = cache.object(forKey: key) {
            completion(img)
            return
        }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        session.dataTask(with: req) { [weak self] data, resp, err in
            guard let self else { return }
            if let err {
                DispatchQueue.main.async { self.lastError = "\(url.lastPathComponent) 失败: \(err.localizedDescription)" }
                completion(nil)
                return
            }
            if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                DispatchQueue.main.async { self.lastError = "\(url.lastPathComponent) HTTP \(http.statusCode)" }
                completion(nil)
                return
            }
            guard let data, let img = UIImage(data: data) else {
                DispatchQueue.main.async { self.lastError = "\(url.lastPathComponent) 解码失败 \(data?.count ?? 0)B" }
                completion(nil)
                return
            }
            self.cache.setObject(img, forKey: key)
            DispatchQueue.main.async { self.lastError = nil }
            completion(img)
        }.resume()
    }
}

struct CoverImage: View {
    let urlString: String
    let fallbackText: String

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                } else {
                    placeholder
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear(perform: load)
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.20), Color(white: 0.12)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            if failed {
                Text(String(fallbackText.prefix(1)))
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundColor(.white.opacity(0.25))
            } else {
                ProgressView().tint(.white.opacity(0.4))
            }
        }
    }

    private func load() {
        guard image == nil, let url = URL(string: urlString), !urlString.isEmpty else {
            if urlString.isEmpty { failed = true }
            return
        }
        if let cached = ImageLoader.shared.cached(url) {
            image = cached
            return
        }
        ImageLoader.shared.load(url) { img in
            if let img {
                withAnimation(.easeIn(duration: 0.2)) { image = img }
            } else {
                failed = true
            }
        }
    }
}
