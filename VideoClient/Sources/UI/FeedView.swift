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
    @State private var showSearch = false

    @AppStorage("onlyPlayable") private var onlyPlayable = true
    @AppStorage("frameCover") private var frameCover = false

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
                            Button("重试") { Task { await reload() } }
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
                                        Task { await loadMore() }
                                    }
                                }
                            }
                        }
                        .padding(12)

                        if loading && !items.isEmpty {
                            ProgressView().padding(.bottom, 24)
                        }
                    }
                    .refreshable { await reload() }
                }
            }
            .navigationTitle("推荐")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 16) {
                        Button {
                            showSearch = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        menuButton
                    }
                }
            }
            .task {
                if items.isEmpty { await reload() }
            }
            .sheet(isPresented: $showSearch) {
                SearchView()
            }
            .fullScreenCover(item: $selected) { v in
                PlayerView(video: v)
            }
        }
    }

    private var menuButton: some View {
        Menu {
            Menu {
                Button(frameCover ? "关闭（显示渐变卡）" : "开启（消耗流量）") {
                    frameCover.toggle()
                }
            } label: {
                Text(frameCover ? "封面：视频抽帧" : "封面：渐变卡")
            }
            Button(onlyPlayable ? "显示全部（含受限内容）" : "只看可播放") {
                onlyPlayable.toggle()
                Task { await reload() }
            }
            Button("换一批") {
                seed = ["824211", "92523", "266535", "815343", "1000568"].randomElement() ?? "822929"
                Task { await reload() }
            }
            Button("刷新") { Task { await reload() } }
            Button("退出登录") { session.logout() }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
    }

    // MARK: - 数据

    private func reload() async {
        guard !loading else { return }
        loading = true
        errorText = nil
        defer { loading = false }

        do {
            let feed = try await FeedService.guessLike(seed: seed, page: 1)
            let usable = onlyPlayable ? await FeedService.filterPlayable(feed.items) : feed.items
            items = usable
            page = 1
            hasMore = !feed.items.isEmpty
            if items.isEmpty { errorText = "接口通了但没解析出列表，去调试页看原始 JSON" }
        } catch {
            errorText = error.localizedDescription
            hasMore = false
        }
    }

    private func loadMore() async {
        guard !loading, hasMore else { return }
        loading = true
        defer { loading = false }

        let target = page + 1
        do {
            let feed = try await FeedService.guessLike(seed: seed, page: target)
            guard !feed.items.isEmpty else {
                hasMore = false
                return
            }
            let usable = onlyPlayable ? await FeedService.filterPlayable(feed.items) : feed.items
            let ids = Set(items.map(\.id))
            items.append(contentsOf: usable.filter { !ids.contains($0.id) })
            page = target
            if page >= 20 { hasMore = false }
        } catch {
            hasMore = false
        }
    }
}

struct VideoCard: View {
    let item: VideoItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CoverImage(fallbackText: item.title, tagText: item.author, video: item)
                .frame(height: 170)
                .frame(maxWidth: .infinity)
                .cornerRadius(10)
                .clipped()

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
}
