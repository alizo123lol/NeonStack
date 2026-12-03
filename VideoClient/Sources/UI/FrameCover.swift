import Foundation
import UIKit
import AVFoundation

/// 用视频首帧当封面：拿到播放地址后抽 1~2 秒处的一帧，存本地缓存。
/// 开销较大（每个视频都要拉一次播放列表和首段切片），默认关闭，由用户手动开启。
final class FrameCoverLoader: ObservableObject {

    static let shared = FrameCoverLoader()

    private var inFlight = Set<String>()
    private var diskCache: [String: UIImage] = [:]
    private let queue: OperationQueue = {
        let q = OperationQueue()
        q.maxConcurrentOperationCount = 1
        q.qualityOfService = .utility
        return q
    }()

    private lazy var dir: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let d = base.appendingPathComponent("FrameCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    private func fileURL(_ id: String) -> URL {
        dir.appendingPathComponent("\(id).jpg")
    }

    func cached(_ id: String) -> UIImage? {
        if let img = diskCache[id] { return img }
        let url = fileURL(id)
        if let data = try? Data(contentsOf: url), let img = UIImage(data: data) {
            diskCache[id] = img
            return img
        }
        return nil
    }

    func load(_ video: VideoItem, completion: @escaping (UIImage?) -> Void) {
        if let img = cached(video.id) {
            completion(img)
            return
        }
        guard !inFlight.contains(video.id) else { return }
        inFlight.insert(video.id)

        queue.addOperation { [weak self] in
            guard let self else { return }
            Task {
                let image = await self.generate(video)
                self.inFlight.remove(video.id)
                if let image {
                    self.diskCache[video.id] = image
                    if let data = image.jpegData(compressionQuality: 0.8) {
                        try? data.write(to: self.fileURL(video.id))
                    }
                }
                DispatchQueue.main.async { completion(image) }
            }
        }
    }

    private func generate(_ video: VideoItem) async -> UIImage? {
        do {
            let resolved = try await MediaResolver.resolve(video: video)
            let asset = AVURLAsset(url: resolved.url,
                                   options: ["AVURLAssetHTTPHeaderFieldsKey": resolved.headers])
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 720, height: 720)
            gen.requestedTimeToleranceBefore = CMTime(seconds: 2, preferredTimescale: 600)
            gen.requestedTimeToleranceAfter = CMTime(seconds: 2, preferredTimescale: 600)

            let time = CMTime(seconds: 1.5, preferredTimescale: 600)
            if #available(iOS 16.0, *) {
                if let cg = try? await gen.image(at: time).image {
                    return UIImage(cgImage: cg)
                }
                return nil
            } else {
                if let cg = try? gen.copyCGImage(at: time, actualTime: nil) {
                    return UIImage(cgImage: cg)
                }
                return nil
            }
        } catch {
            return nil
        }
    }
}
