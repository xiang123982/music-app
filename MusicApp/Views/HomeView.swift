import SwiftUI

/// 推荐页：顶部搜索 + 专属精选两列歌单网格 + 新歌速递 + 近期热播，中文音源为主
struct HomeView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var kw = ""
    @FocusState private var searching: Bool

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("推荐").font(.system(size: 36, weight: .heavy))

                // 顶部搜索框
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("搜索歌曲、歌手", text: $kw)
                        .focused($searching)
                        .onSubmit { Task { await player.search(kw) } }
                    if !kw.isEmpty {
                        Button { kw = ""; player.searchResults = [] } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Color.gray.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .onChange(of: kw) { _, v in
                    Task { try? await Task.sleep(nanoseconds: 500_000_000); await player.search(v) }
                }

                if kw.isEmpty {
                    Text("专属精选推荐").font(.title3.bold())

                    // 两列歌单网格（封面图 + 标题 + 副标题）
                    let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(player.playlists) { pl in
                            NavigationLink {
                                PlaylistDetailView(playlist: pl)
                            } label: {
                                gridCard(pl)
                            }
                            .buttonStyle(.plain)
                        }
                        if player.playlists.isEmpty {
                            ForEach(0..<4) { _ in
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color.gray.opacity(0.15))
                                    .aspectRatio(0.95, contentMode: .fit)
                                    .overlay(ProgressView())
                            }
                        }
                    }

                    // 新歌速递
                    sectionHeader("新歌速递")
                    ForEach(Array(player.charts.prefix(6))) { t in
                        songRow(t) { player.play(t, from: player.charts) }
                    }

                    // 近期热播
                    sectionHeader("近期热播")
                    ForEach(Array(player.charts.dropFirst(6).prefix(8))) { t in
                        songRow(t) { player.play(t, from: player.charts) }
                    }
                    if player.charts.isEmpty {
                        Text("加载中…").foregroundColor(.secondary).frame(maxWidth: .infinity).padding()
                    }
                } else {
                    // 搜索结果
                    Text("搜索结果").font(.title3.bold())
                    ForEach(player.searchResults) { t in
                        TrackRow(track: t) { player.play(t, from: player.searchResults) }
                    }
                    if player.searchResults.isEmpty {
                        Text("没有找到相关歌曲").foregroundColor(.secondary).frame(maxWidth: .infinity).padding(.top, 30)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .onAppear {
            if player.charts.isEmpty { Task { await player.loadCharts() } }
            if player.playlists.isEmpty { Task { await player.loadPlaylists() } }
        }
    }

    /// 网格歌单卡：整图封面 + 左下标题/副标题
    private func gridCard(_ pl: PlayerViewModel.Playlist) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let first = pl.tracks.first {
                ArtworkView(track: first, corner: 0)
                    .scaledToFill()
                    .clipped()
            } else {
                Color.gray.opacity(0.3)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.6)],
                           startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 3) {
                Text(pl.name).font(.headline).lineLimit(1)
                Text("\(pl.tracks.count) 首 · 点击播放").font(.caption).opacity(0.85)
            }
            .padding(14)
            .foregroundColor(.white)
        }
        .aspectRatio(0.95, contentMode: .fit)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
    }

    private func sectionHeader(_ title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "music.note").font(.subheadline.bold())
            Text(title).font(.title3.bold())
            Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundColor(.red)
        }
        .padding(.top, 6)
    }

    private func songRow(_ t: Track, play: @escaping () -> Void) -> some View {
        Button(action: play) {
            HStack(spacing: 12) {
                ArtworkView(track: t, corner: 6).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).font(.body).lineLimit(1)
                    Text("\(t.artist) - \(t.album)").font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer()
                if t.duration > 0 {
                    Text(String(format: "%d:%02d", t.duration / 60, t.duration % 60))
                        .font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .foregroundColor(.primary)
    }
}

/// 歌单详情
struct PlaylistDetailView: View {
    let playlist: PlayerViewModel.Playlist
    @EnvironmentObject var player: PlayerViewModel

    var body: some View {
        List {
            Button {
                if let first = playlist.tracks.first { player.play(first, from: playlist.tracks) }
            } label: {
                Label("播放全部（\(playlist.tracks.count) 首）", systemImage: "play.fill")
                    .foregroundColor(.red)
            }
            ForEach(playlist.tracks) { t in
                TrackRow(track: t) { player.play(t, from: playlist.tracks) }
            }
        }
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
