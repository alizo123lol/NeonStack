import SwiftUI
import AVKit
import AVFoundation

/// 持有 AVPlayer，避免 View 重建时被释放
final class PlayerHolder: ObservableObject {
    @Published var player: AVPlayer?
}

struct PlayerView: View {
    let video: VideoItem

    @Environment(\.dismiss) private var dismiss
    @StateObject private var holder = PlayerHolder()
    @State private var errorText: String?
    @State private var loading = true
    @State private var fill = false          // false = 等比留黑边，true = 铺满
    @State private var showUI = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player = holder.player {
                PlayerSurface(player: player, fill: fill)
                    .ignoresSafeArea()
            }

            if loading {
                VStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text("解析播放地址…").font(.caption).foregroundColor(.white.opacity(0.7))
                }
            }

            if let errorText {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 32))
                        .foregroundColor(.orange)
                    Text(errorText)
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

            if showUI {
                VStack {
                    HStack(alignment: .center, spacing: 12) {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.white.opacity(0.9))
                        }

                        Text(video.title)
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .lineLimit(1)

                        Spacer()

                        Button {
                            fill.toggle()
                        } label: {
                            Image(systemName: fill ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                                .font(.title3)
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                    .background(
                        LinearGradient(colors: [.black.opacity(0.65), .clear],
                                       startPoint: .top, endPoint: .bottom)
                    )

                    Spacer()
                }
                .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) { showUI.toggle() }
        }
        .task { await load() }
        .onDisappear { holder.player?.pause() }
    }

    private func load() async {
        loading = true
        errorText = nil
        defer { loading = false }

        do {
            let resolved = try await MediaResolver.resolve(video: video)
            let asset = MediaResolver.asset(for: resolved)
            let item = AVPlayerItem(asset: asset)
            let player = AVPlayer(playerItem: item)
            player.rate = 1.0
            holder.player = player
            player.play()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

/// 原生 AVPlayerViewController：自带全屏按钮、手势、画中画
struct PlayerSurface: UIViewControllerRepresentable {
    let player: AVPlayer
    let fill: Bool

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.player = player
        vc.showsPlaybackControls = true
        vc.allowsPictureInPicturePlayback = true
        vc.videoGravity = fill ? .resizeAspectFill : .resizeAspect
        vc.updatesNowPlayingInfoCenter = false
        return vc
    }

    func updateUIViewController(_ vc: AVPlayerViewController, context: Context) {
        vc.player = player
        vc.videoGravity = fill ? .resizeAspectFill : .resizeAspect
    }
}
