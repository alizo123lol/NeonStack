import SwiftUI
import AVKit
import AVFoundation
import MediaPlayer

/// 自绘播放器：AVPlayerLayer + 自己的控件，替掉系统那套笨重的播放器界面
final class PlayerHolder: ObservableObject {
    @Published var player: AVPlayer?
}

struct PlayerView: View {
    let video: VideoItem

    @Environment(\.dismiss) private var dismiss
    @StateObject private var holder = PlayerHolder()

    @State private var errorText: String?
    @State private var loading = true

    @State private var isPlaying = false
    @State private var progress: Double = 0          // 0...1
    @State private var duration: Double = 0
    @State private var currentTime: Double = 0
    @State private var scrubbing = false

    @State private var speed: Float = 1.0
    @State private var fill = false
    @State private var showUI = true
    @State private var retryCount = 0
    @State private var hideTask: Task<Void, Never>?

    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player = holder.player {
                VideoSurface(player: player, fill: fill)
                    .ignoresSafeArea()
                    .onTapGesture(count: 2) {
                        handleDoubleTap()
                    }
                    .onTapGesture {
                        toggleUI()
                    }
            }

            if loading {
                ProgressView().tint(.white)
            }

            if let errorText {
                errorView(errorText)
            }

            if showUI {
                controls
                    .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .onReceive(timer) { _ in
            updateProgress()
        }
        .task { await load() }
        .onDisappear {
            holder.player?.pause()
            hideTask?.cancel()
        }
    }

    // MARK: - 控件

    private var controls: some View {
        VStack {
            topBar
            Spacer()
            centerButton
            Spacer()
            bottomBar
        }
        .background(
            LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.65)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Circle())
            }

            Text(video.title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
                .lineLimit(1)

            Spacer()

            Menu {
                ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                    Button {
                        speed = Float(rate)
                        applySpeed()
                    } label: {
                        if abs(Double(speed) - rate) < 0.01 {
                            Label(String(format: "%.2gx", rate), systemImage: "checkmark")
                        } else {
                            Text(String(format: "%.2gx", rate))
                        }
                    }
                }
            } label: {
                Text(speed == 1.0 ? "倍速" : String(format: "%.2gx", speed))
                    .font(.footnote.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Capsule())
            }

            Button {
                fill.toggle()
            } label: {
                Image(systemName: fill ? "rectangle.arrowtriangle.2.inward" : "rectangle.arrowtriangle.2.outward")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var centerButton: some View {
        Button {
            togglePlay()
            scheduleHide()
        } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 30))
                .foregroundColor(.white)
                .frame(width: 74, height: 74)
                .background(Color.black.opacity(0.35))
                .clipShape(Circle())
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Text(timeText(currentTime))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))

                Slider(value: Binding(
                    get: { progress },
                    set: { v in
                        progress = v
                        currentTime = v * duration
                    }
                ), in: 0...1, onEditingChanged: { editing in
                    scrubbing = editing
                    if !editing { seek(to: progress * duration) }
                })
                .tint(.white)

                Text(timeText(duration))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private func errorView(_ msg: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 30))
                .foregroundColor(.orange)
            Text(msg)
                .font(.footnote)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            HStack(spacing: 16) {
                Button("重试") { Task { await load() } }
                    .buttonStyle(.borderedProminent)
                Button("关闭") { dismiss() }
                    .buttonStyle(.bordered)
            }
        }
    }

    // MARK: - 逻辑

    private func timeText(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "00:00" }
        let s = Int(t)
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
        }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func togglePlay() {
        guard let p = holder.player else { return }
        if p.timeControlStatus == .playing {
            p.pause()
            isPlaying = false
        } else {
            p.play()
            applySpeed()
            isPlaying = true
        }
    }

    private func toggleUI() {
        withAnimation(.easeInOut(duration: 0.2)) { showUI.toggle() }
        if showUI { scheduleHide() }
    }

    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.25)) { showUI = false }
            }
        }
    }

    private func handleDoubleTap() {
        guard let p = holder.player else { return }
        let target = max(0, p.currentTime().seconds + 10)
        seek(to: target)
    }

    private func seek(to seconds: Double) {
        guard let p = holder.player else { return }
        p.seek(to: CMTime(seconds: seconds, preferredTimescale: 600),
               toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = seconds
        if duration > 0 { progress = min(1, seconds / duration) }
    }

    private func updateProgress() {
        guard let p = holder.player, !scrubbing else { return }
        let t = p.currentTime().seconds
        if t.isFinite {
            currentTime = t
            if duration > 0 { progress = min(1, max(0, t / duration)) }
        }
        isPlaying = p.timeControlStatus == .playing
    }

    private func applySpeed() {
        guard let p = holder.player else { return }
        if #available(iOS 16.0, *) { p.defaultRate = speed }
        if p.timeControlStatus == .playing { p.rate = speed }
    }

    private func load() async {
        loading = true
        errorText = nil
        defer { loading = false }

        do {
            let resolved = try await MediaResolver.resolve(video: video)
            let asset = MediaResolver.asset(for: resolved)
            let item = AVPlayerItem(asset: asset)
            item.preferredForwardBufferDuration = 5

            let player = AVPlayer(playerItem: item)
            player.automaticallyWaitsToMinimizeStalling = false
            holder.player = player

            duration = await durationOf(asset)
            player.play()
            isPlaying = true
            applySpeed()
            scheduleHide()
            watchForFailure(item, player: player)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func durationOf(_ asset: AVURLAsset) async -> Double {
        if #available(iOS 16.0, *) {
            if let d = try? await asset.load(.duration) {
                let s = d.seconds
                return s.isFinite ? s : 0
            }
            return 0
        } else {
            let s = asset.duration.seconds
            return s.isFinite ? s : 0
        }
    }

    private func watchForFailure(_ item: AVPlayerItem, player: AVPlayer) {
        Task {
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard player === holder.player else { return }
            if item.status == .failed || (player.timeControlStatus == .paused && player.currentTime().seconds < 0.2) {
                if retryCount < 2 {
                    retryCount += 1
                    await load()
                }
            }
        }
    }
}

/// 只负责显示画面和手势，控件全部自己画
struct VideoSurface: UIViewRepresentable {
    let player: AVPlayer
    let fill: Bool

    func makeUIView(context: Context) -> PlayerLayerView {
        let v = PlayerLayerView()
        v.backgroundColor = .black
        v.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
        v.playerLayer.player = player
        return v
    }

    func updateUIView(_ v: PlayerLayerView, context: Context) {
        v.playerLayer.player = player
        v.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
    }
}

final class PlayerLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}
