import SwiftUI

struct CategoryView: View {
    @State private var categories: [FeedService.Category] = []
    @State private var selectedId: Int?
    @State private var items: [VideoItem] = []
    @State private var page = 1
    @State private var hasMore = true
    @State private var loading = false
    @State private var errorText: String?
    @State private var selected: VideoItem?
    @AppStorage("onlyPlayable") private var onlyPlayable = true

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                chips
                Divider().opacity(0.3)
                content
            }
            .navigationTitle("分类")
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item: $selected) { v in
                PlayerView(video: v)
            }
        }
        .task { await loadCategories() }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories) { c in
                    Button {
                        guard selectedId != c.id else { return }
                        selectedId = c.id
                        Task { await load(reset: true) }
                    } label: {
                        Text(c.title)
                            .font(.subheadline)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(selectedId == c.id ? Color.accentColor : Color(.secondarySystemBackground))
                            .foregroundColor(selectedId == c.id ? .white : .primary)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var content: some View {
        if loading && items.isEmpty {
            Spacer()
            ProgressView("加载中…")
            Spacer()
        } else if let errorText, items.isEmpty {
            Spacer()
            VStack(spacing: 12) {
                Text(errorText).font(.footnote).foregroundColor(.red).multilineTextAlignment(.center)
                Button("重试") { Task { await load(reset: true) } }
            }
            .padding()
            Spacer()
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                    GridItem(.flexible(), spacing: 12)], spacing: 16) {
                    ForEach(items) { item in
                        Button { selected = item } label: { VideoCard(item: item) }
                            .buttonStyle(.plain)
                            .onAppear {
                                if item.id == items.last?.id, hasMore, !loading {
                                    Task { await load(reset: false) }
                                }
                            }
                    }
                }
                .padding(12)

                if loading && !items.isEmpty { ProgressView().padding(.bottom, 20) }
            }
            .refreshable { await load(reset: true) }
        }
    }

    private func loadCategories() async {
        guard categories.isEmpty else { return }
        do {
            categories = try await FeedService.categories()
            selectedId = categories.first?.id
            await load(reset: true)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func load(reset: Bool) async {
        guard let cid = selectedId, !loading else { return }
        loading = true
        defer { loading = false }
        if reset { errorText = nil }

        let target = reset ? 1 : page + 1
        do {
            let feed = try await FeedService.classifyVideos(classifyId: cid, page: target)
            let usable = onlyPlayable ? await FeedService.filterPlayable(feed.items) : feed.items
            if reset {
                items = usable
                page = 1
            } else {
                let ids = Set(items.map(\.id))
                items.append(contentsOf: usable.filter { !ids.contains($0.id) })
                page = target
            }
            hasMore = !feed.items.isEmpty && page < 50
        } catch {
            errorText = error.localizedDescription
            hasMore = false
        }
    }
}
