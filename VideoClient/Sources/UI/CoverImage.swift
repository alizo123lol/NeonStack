import SwiftUI
import UIKit

/// 图片加载器：保留给调试用，正常情况下封面走首帧抽取或占位卡。
final class ImageLoader: ObservableObject {

    static let shared = ImageLoader()

    private let cache = NSCache<NSString, UIImage>()
    private let session: URLSession

    @Published var lastError: String?

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12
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
                self.report("\(url.lastPathComponent) \(err.localizedDescription)")
                completion(nil)
                return
            }
            if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                self.report("\(url.lastPathComponent) HTTP \(http.statusCode)")
                completion(nil)
                return
            }
            guard let data, data.count > 32 else {
                self.report("\(url.lastPathComponent) 空数据")
                completion(nil)
                return
            }
            if ImageLoader.looksLikeImage(data), let img = UIImage(data: data) {
                self.cache.setObject(img, forKey: key)
                self.report(nil)
                completion(img)
            } else {
                self.report("\(url.lastPathComponent) 非标准图片 \(data.count)B")
                completion(nil)
            }
        }.resume()
    }

    private func report(_ msg: String?) {
        DispatchQueue.main.async { self.lastError = msg }
    }

    static func looksLikeImage(_ d: Data) -> Bool {
        guard d.count > 12 else { return false }
        let b = [UInt8](d.prefix(12))
        let riff = b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46
        let webp = b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50
        let jpeg = b[0] == 0xFF && b[1] == 0xD8
        let png = b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47
        let gif = b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46
        return (riff && webp) || jpeg || png || gif
    }
}

/// 封面：优先用视频首帧（可开关），没有就显示渐变占位卡
struct CoverImage: View {
    let fallbackText: String
    var tagText: String = ""
    var video: VideoItem?

    @AppStorage("frameCover") private var useFrame = false
    @State private var image: UIImage?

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
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear(perform: load)
    }

    private var palette: [Color] {
        let palettes: [[UInt32]] = [
            [0x1F2A44, 0x2F4C8C],
            [0x2B1B33, 0x5B2E6B],
            [0x1B2E2E, 0x2E6B5B],
            [0x33221B, 0x8C5A2F],
            [0x2A1F2B, 0x6B3E5B],
            [0x1B2333, 0x35507A],
            [0x2F2A1B, 0x7A6A2F],
            [0x1F2B33, 0x2E6B7A],
        ]
        let h = abs(fallbackText.hashValue)
        let p = palettes[h % palettes.count]
        return [Color(hex: p[0]), Color(hex: p[1])]
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: palette, startPoint: .topLeading, endPoint: .bottomTrailing)

            GeometryReader { g in
                Path { path in
                    let w = g.size.width, h = g.size.height
                    var x: CGFloat = -h
                    while x < w {
                        path.move(to: CGPoint(x: x, y: h))
                        path.addLine(to: CGPoint(x: x + h, y: 0))
                        x += 28
                    }
                }
                .stroke(Color.white.opacity(0.04), lineWidth: 1)
            }

            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.22), lineWidth: 1.2)
                        .frame(width: 46, height: 46)
                    Image(systemName: "play.fill")
                        .font(.system(size: 17))
                        .foregroundColor(.white.opacity(0.55))
                        .offset(x: 1.5)
                }
                if !tagText.isEmpty {
                    Text(tagText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                }
            }
        }
    }

    private func load() {
        guard image == nil, useFrame, let video else { return }
        if let cached = FrameCoverLoader.shared.cached(video.id) {
            image = cached
            return
        }
        FrameCoverLoader.shared.load(video) { img in
            guard let img else { return }
            withAnimation(.easeIn(duration: 0.2)) { image = img }
        }
    }
}

// MARK: - 颜色工具

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
