import SwiftUI
import UIKit

/// 图片加载器。
/// 服务端返回的图片是做过异或处理的（前 4 字节不是 RIFF/JPEG/PNG），
/// 这里下载后先判断、必要时还原再解码。
final class ImageLoader: ObservableObject {

    static let shared = ImageLoader()

    /// 还原用的密钥
    private let xorKey = Array("2020-zq3-888".utf8)

    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession

    @Published var lastError: String?

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cache.countLimit = 300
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
        req.setValue("okhttp/4.9.3", forHTTPHeaderField: "User-Agent")

        session.dataTask(with: req) { [weak self] data, resp, err in
            guard let self else { return }

            if let err {
                self.report("\(url.lastPathComponent) 失败: \(err.localizedDescription)")
                completion(nil)
                return
            }
            if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                self.report("\(url.lastPathComponent) HTTP \(http.statusCode)")
                completion(nil)
                return
            }
            guard let data, data.count > 32 else {
                self.report("\(url.lastPathComponent) 数据为空")
                completion(nil)
                return
            }

            if let img = Self.decode(data, key: self.xorKey) {
                self.cache.setObject(img, forKey: key)
                self.report(nil)
                completion(img)
            } else {
                self.report("\(url.lastPathComponent) 解码失败 \(data.count)B")
                completion(nil)
            }
        }.resume()
    }

    private func report(_ msg: String?) {
        DispatchQueue.main.async { self.lastError = msg }
    }

    // MARK: - 解码

    private static func looksLikeImage(_ d: Data) -> Bool {
        guard d.count > 12 else { return false }
        let b = [UInt8](d.prefix(12))
        let riff = b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46
        let webp = b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50
        let jpeg = b[0] == 0xFF && b[1] == 0xD8
        let png = b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47
        let gif = b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46
        return (riff && webp) || jpeg || png || gif
    }

    static func decode(_ data: Data, key: [UInt8]) -> UIImage? {
        if looksLikeImage(data), let img = UIImage(data: data) {
            return img
        }
        // 还原
        var bytes = [UInt8](data)
        guard !key.isEmpty else { return nil }
        for i in 0..<bytes.count {
            bytes[i] ^= key[i % key.count]
        }
        let plain = Data(bytes)
        if let img = UIImage(data: plain) { return img }
        // 部分格式（动图）UIImage 可能只支持首帧，再试一次
        return UIImage(data: plain)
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
