import SwiftUI

struct SearchView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var keyword = ""
    @State private var items: [VideoItem] = []
    @State private var page = 1
    @State private var hasMore = true
    @State private var loading = false
    @State private var searched = false
    @State private var errorText: String?
    @State private var selected: VideoItem?
    @FocusState private var focused: Bool
    @AppStorage("onlyPlayable") private var onlyPlayable = true

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                        TextField("输入关键词", text: $keyword)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focused)
                            .onSubmit { Task { await search(reset: true) } }
                        if !keyword.isEmpty {
                            Button { keyword = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                    Button("搜索") { Task { await search(reset: true) } }
                        .disabled(keyword.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(12)

                Divider().opacity(0.3)

                content
            }
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .fullScreenCover(item: $selected) { v in
                PlayerView(video: v)
            }
            .onAppear { focused = true }
        }
    }

    @ViewBuilder
    private var content: some View {
        if loading && items.isEmpty {
            Spacer(); ProgressView("搜索中…"); Spacer()
        } else if let errorText, items.isEmpty {
            Spacer()
            Text(errorText).font(.footnote).foregroundColor(.red).padding()
            Spacer()
        } else if !searched {
            Spacer()
            Text("输入关键词搜索").font(.footnote).foregroundColor(.secondary)
            Spacer()
        } else if items.isEmpty {
            Spacer()
            Text("没有找到相关内容").font(.footnote).foregroundColor(.secondary)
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
                                    Task { await search(reset: false) }
                                }
                            }
                    }
                }
                .padding(12)
                if loading && !items.isEmpty { ProgressView().padding(.bottom, 20) }
            }
        }
    }

    private func search(reset: Bool) async {
        let kw = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !kw.isEmpty, !loading else { return }
        loading = true
        defer { loading = false }
        if reset { errorText = nil; focused = false }

        let target = reset ? 1 : page + 1
        do {
            let feed = try await FeedService.search(keyword: kw, page: target)
            let usable = onlyPlayable ? await FeedService.filterPlayable(feed.items) : feed.items
            if reset {
                items = usable
                page = 1
            } else {
                let ids = Set(items.map(\.id))
                items.append(contentsOf: usable.filter { !ids.contains($0.id) })
                page = target
            }
            searched = true
            hasMore = !feed.items.isEmpty && page < 20
        } catch {
            errorText = error.localizedDescription
            hasMore = false
        }
    }
}
