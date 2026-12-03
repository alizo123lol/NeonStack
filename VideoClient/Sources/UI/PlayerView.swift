import SwiftUI
import AVKit
import AVFoundation
import Combine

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
    @State private var progress: Double = 0
    @State private var duration: Double = 0
    @State private var currentTime: Double = 0
    @State private var scrubbing = false

    @State private var speed: Float = 1.0
    @State private var isFullscreen = false
    @State private var showUI = true
    @State private var retryCount = 0
    @State private var hideTask: Task<Void, Never>?

    private let timer = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player = holder.player {
                VideoSurface(player: player, fill: isFullscreen)
                    .ignoresSafeArea()
                    .onTapGesture(count: 2) { seekBy(10) }
                    .onTapGesture { toggleUI() }
            }

            if loading { ProgressView().tint(.white) }
            if let errorText { errorView(errorText) }
            if showUI { controls.transition(.opacity) }
        }
        .statusBarHidden(true)
        .onAppear(perform: setupAudioSession)
        .onDisappear(perform: teardown)
        .onReceive(timer) { _ in tick() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { note in
            handleInterruption(note)
        }
        .task { await load() }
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
        HStack(spacing: 10) {
            Button { close() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.14))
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
                        setSpeed(Float(rate))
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
                    .background(Color.white.opacity(0.14))
                    .clipShape(Capsule())
            }

            Button { toggleFullscreen() } label: {
                Image(systemName: isFullscreen
                      ? "arrow.down.right.and.arrow.up.left"
                      : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.14))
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
        HStack(spacing: 10) {
            Text(timeText(currentTime))
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 46, alignment: .leading)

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
                .frame(width: 46, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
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
                Button("关闭") { close() }
                    .buttonStyle(.bordered)
            }
        }
    }

    // MARK: - 生命周期

    private func setupAudioSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .moviePlayback, options: [])
        try? s.setActive(true)
        UIApplication.shared.isIdleTimerDisabled = true
    }

    private func teardown() {
        holder.player?.pause()
        holder.player = nil
        hideTask?.cancel()
        NotificationCenter.default.post(name: Notification.Name("PlayerClosed"), object: nil)
        OrientationController.shared.set(.portrait)
        UIApplication.shared.isIdleTimerDisabled = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func close() {
        if isFullscreen {
            isFullscreen = false
            OrientationController.shared.set(.portrait)
        }
        dismiss()
    }

    // MARK: - 播放逻辑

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
            player.automaticallyWaitsToMinimizeStalling = true
            holder.player = player

            duration = await durationOf(asset)
            player.play()
            isPlaying = true
            applySpeed()
            scheduleHide()
            watchForStall(item, player: player)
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

    private func setSpeed(_ v: Float) {
        speed = v
        applySpeed()
        scheduleHide()
    }

    private func applySpeed() {
        guard let p = holder.player else { return }
        if #available(iOS 16.0, *) { p.defaultRate = speed }
        if p.timeControlStatus == .playing || isPlaying {
            p.rate = speed
        }
    }

    /// 倍速会被播放器在某些情况下重置，这里盯着重新设回去
    private func tick() {
        guard let p = holder.player, !scrubbing else { return }
        let t = p.currentTime().seconds
        if t.isFinite {
            currentTime = t
            if duration > 0 { progress = min(1, max(0, t / duration)) }
        }
        let playing = p.timeControlStatus == .playing
        if playing != isPlaying { isPlaying = playing }
        if playing, abs(p.rate - speed) > 0.01 {
            p.rate = speed
        }
    }

    private func seek(to seconds: Double) {
        guard let p = holder.player else { return }
        p.seek(to: CMTime(seconds: max(0, seconds), preferredTimescale: 600),
               toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = seconds
        if duration > 0 { progress = min(1, max(0, seconds / duration)) }
    }

    private func seekBy(_ delta: Double) {
        guard let p = holder.player else { return }
        seek(to: p.currentTime().seconds + delta)
        scheduleHide()
    }

    private func handleInterruption(_ note: Notification) {
        guard let info = note.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .ended {
            try? AVAudioSession.sharedInstance().setActive(true)
            holder.player?.play()
            applySpeed()
        }
    }

    /// 长视频卡顿/掉线时自动恢复播放
    private func watchForStall(_ item: AVPlayerItem, player: AVPlayer) {
        Task {
            for _ in 0..<120 {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard player === holder.player else { return }
                if item.status == .failed {
                    if retryCount < 2 {
                        retryCount += 1
                        await load()
                    }
                    return
                }
                if player.timeControlStatus == .paused, player.rate == 0, isPlaying {
                    player.play()
                    applySpeed()
                }
            }
        }
    }

    private func toggleUI() {
        withAnimation(.easeInOut(duration: 0.2)) { showUI.toggle() }
        if showUI { scheduleHide() }
    }

    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.25)) { showUI = false }
            }
        }
    }

    private func toggleFullscreen() {
        isFullscreen.toggle()
        OrientationController.shared.set(isFullscreen
            ? .landscapeRight
            : .portrait)
        scheduleHide()
    }

    private func timeText(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "00:00" }
        let s = Int(t)
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
        }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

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
