import SwiftUI

struct FeedView: View {
    @EnvironmentObject var session: SessionStore
    @State private var items: [VideoItem] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var selected: VideoItem?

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
                            Button("重试") { Task { await load() } }
                        }
                        .padding()
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(items) { item in
                                Button { selected = item } label: {
                                    VideoCard(item: item)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                    }
                    .refreshable { await load() }
                }
            }
            .navigationTitle("推荐")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("刷新") { Task { await load() } }
                        Button("退出登录") { session.logout() }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .task { if items.isEmpty { await load() } }
            .sheet(item: $selected) { v in
                PlayerView(video: v)
            }
        }
    }

    private func load() async {
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            let list = try await FeedService.guessLike()
            if list.isEmpty {
                errorText = "接口通了但没解析出列表。去调试页看原始 JSON，把字段名对着 VideoItem.from 改一下。\n\n\(APIClient.shared.lastRawBody.prefix(800))"
            }
            items = list
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct VideoCard: View {
    let item: VideoItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                AsyncImage(url: URL(string: item.cover)) { phase in
                    switch phase {
                    case .success(let img): img.resizable().aspectRatio(contentMode: .fill)
                    default: Color.gray.opacity(0.25)
                    }
                }
                .frame(height: 180)
                .clipped()

                if item.isPremium {
                    Text("会员")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.yellow)
                        .foregroundColor(.black)
                        .cornerRadius(4)
                        .padding(6)
                }
            }
            .cornerRadius(10)

            Text(item.title)
                .font(.subheadline)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Text(item.author)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}
