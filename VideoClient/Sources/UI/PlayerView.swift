import SwiftUI
import AVKit
import AVFoundation

struct PlayerView: View {
    let video: VideoItem

    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var errorText: String?
    @State private var loading = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            }

            if loading {
                ProgressView("解析播放地址…").tint(.white)
            }

            if let errorText {
                VStack(spacing: 12) {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                    Button("重试") { Task { await load() } }
                }
                .padding()
            }

            VStack {
                HStack {
                    Text(video.title)
                        .font(.headline)
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                }
                Spacer()
            }
            .padding()
        }
        .task { await load() }
        .onDisappear { player?.pause() }
    }

    private func load() async {
        loading = true
        errorText = nil
        defer { loading = false }

        do {
            let resolved = try await MediaResolver.resolve(video: video)
            let asset = MediaResolver.asset(for: resolved)
            let item = AVPlayerItem(asset: asset)
            let p = AVPlayer(playerItem: item)
            p.rate = 1.0
            p.play()
            player = p
        } catch {
            errorText = error.localizedDescription
        }
    }
}
