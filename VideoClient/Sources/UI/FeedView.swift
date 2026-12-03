import SwiftUI

struct FeedView: View {
    @EnvironmentObject var session: SessionStore
    @State private var items: [VideoItem] = []
    @State private var page = 1
    @State private var seed = "822929"
    @State private var hasMore = true
    @State private var loading = false
    @State private var errorText: String?
    @State private var selected: VideoItem?
    @AppStorage("onlyPlayable") private var onlyPlayable = true

    var body: some View {
        NavigationView {
            Group {
                if loading && items.isEmpty {
                    ProgressView("加载中…")
                } else if let errorText, items.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("拉取失败").font(.headline)
                            Text(errorText).font(.footnote).foregroundColor(.red)
                            Button("重试") { Task { await load(reset: true) } }
                        }
                        .padding()
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                            GridItem(.flexible(), spacing: 12)],
                                  spacing: 16) {
                            ForEach(items) { item in
                                Button { selected = item } label: {
                                    VideoCard(item: item)
                                }
                                .buttonStyle(.plain)
                                .onAppear {
                                    if item.id == items.last?.id, hasMore, !loading {
                                        Task { await load(reset: false) }
                                    }
                                }
                            }
                        }
                        .padding(12)

                        if loading && !items.isEmpty {
                            ProgressView().padding(.bottom, 24)
                        }
                    }
                    .refreshable { await load(reset: true) }
                }
            }
            .navigationTitle("推荐")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(onlyPlayable ? "显示全部（含需解锁）" : "只看可播放") {
                            onlyPlayable.toggle()
                            Task { await load(reset: true) }
                        }
                        Button("换一批") {
                            seed = ["824211", "92523", "266535", "815343", "1000568"].randomElement() ?? "822929"
                            Task { await load(reset: true) }
                        }
                        Button("刷新") { Task { await load(reset: true) } }
                        Button("退出登录") { session.logout() }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .task { if items.isEmpty { await load(reset: true) } }
            .fullScreenCover(item: $selected) { v in
                PlayerView(video: v)
            }        }
    }

    private func load(reset: Bool) async {
        guard !loading else { return }
        loading = true
        if reset { errorText = nil }
        defer { loading = false }

        let target = reset ? 1 : page + 1
        do {
            let feed = try await FeedService.guessLike(seed: seed, page: target)
            let usable = onlyPlayable ? await FeedService.filterPlayable(feed.items) : feed.items

            if reset {
                items = usable
                page = 1
            } else {
                // 去重，防止翻页重复
                let ids = Set(items.map(\.id))
                items.append(contentsOf: usable.filter { !ids.contains($0.id) })
                page = target
            }
            // 服务端 total 不准，用“本页是否还有数据 + 页数上限”判断
            hasMore = !feed.items.isEmpty && page < 20
            if items.isEmpty { errorText = "接口通了但没解析出列表，去调试页看原始 JSON" }
        } catch {
            errorText = error.localizedDescription
            hasMore = false
        }
    }
}

struct VideoCard: View {
    let item: VideoItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                coverView
                    .frame(height: 170)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .cornerRadius(10)
            }
            Text(item.title)
                .font(.subheadline)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .foregroundColor(.primary)

            Text(item.author)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var coverView: some View {
        if let u = URL(string: item.cover), !item.cover.isEmpty {
            AsyncImage(url: u, transaction: Transaction(animation: .easeIn(duration: 0.25))) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().aspectRatio(contentMode: .fill)
                case .failure:
                    placeholder(systemName: "photo.badge.exclamationmark")
                default:
                    placeholder(systemName: "photo")
                }
            }
        } else {
            placeholder(systemName: "photo")
        }
    }

    private func placeholder(systemName: String) -> some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.18), Color(white: 0.12)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: systemName)
                .font(.system(size: 26))
                .foregroundColor(.white.opacity(0.25))
        }
    }
}
