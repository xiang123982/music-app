import SwiftUI

/// 探索页（汽水风格）：搜索框 + 热搜词 + 排行榜
struct ExploreView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var kw = ""
    @FocusState private var searching: Bool

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text("探索").font(.system(size: 36, weight: .heavy))

                // 搜索框
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.gray)
                    TextField("搜索歌曲、歌手、专辑、歌单", text: $kw)
                        .focused($searching)
                        .onSubmit { Task { await player.search(kw) } }
                    if !kw.isEmpty {
                        Button { kw = ""; player.searchResults = [] } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.gray)
                        }
                    }
                }
                .padding(14)
                .background(Color.gray.opacity(0.12))
                .cornerRadius(14)

                // 热搜词
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(player.hotSearches, id: \.self) { word in
                            Button {
                                kw = word
                                Task { await player.search(word) }
                            } label: {
                                Text(word).font(.subheadline)
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(Color.pink.opacity(0.12))
                                    .foregroundColor(.pink)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                // 搜索结果或排行榜
                if !player.searchResults.isEmpty {
                    Text("搜索结果").font(.title2.bold())
                    ForEach(player.searchResults) { t in
                        TrackRow(track: t) { player.play(t, from: player.searchResults) }
                    }
                } else {
                    HStack {
                        Text("排行榜").font(.title2.bold())
                        Image(systemName: "chevron.right").foregroundColor(.pink)
                    }
                    Text("热歌榜 · Audius 热门").font(.caption).foregroundColor(.secondary)
                    ForEach(Array(player.charts.prefix(15).enumerated()), id: \.element.id) { idx, t in
                        Button { player.play(t, from: player.charts) } label: {
                            HStack(spacing: 14) {
                                Text("\(idx + 1)")
                                    .font(.title3.bold())
                                    .foregroundColor(idx < 3 ? .red : .secondary)
                                    .frame(width: 28)
                                ArtworkView(track: t, corner: 8).frame(width: 48, height: 48)
                                VStack(alignment: .leading) {
                                    Text(t.title).font(.headline).lineLimit(1)
                                    Text(t.artist).font(.subheadline).foregroundColor(.secondary).lineLimit(1)
                                }
                                Spacer()
                            }
                        }
                        .foregroundColor(.primary)
                    }
                    if player.charts.isEmpty {
                        Text("加载中…").foregroundColor(.secondary).frame(maxWidth: .infinity).padding()
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 90)
        }
    }
}
