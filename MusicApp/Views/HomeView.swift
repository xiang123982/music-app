import SwiftUI

/// 推荐页：专属精选推荐（横滑歌单卡）+ 新歌速递 + 近期热播，中文音源为主
struct HomeView: View {
    @EnvironmentObject var player: PlayerViewModel

    private var cardWidth: CGFloat { UIScreen.main.bounds.width * 0.62 }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("推荐").font(.system(size: 36, weight: .heavy))
                Text("专属精选推荐").font(.title3.bold())

                // 横滑歌单卡
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(player.playlists) { pl in
                            NavigationLink {
                                PlaylistDetailView(playlist: pl)
                            } label: {
                                playlistCard(pl)
                            }
                            .buttonStyle(.plain)
                        }
                        if player.playlists.isEmpty {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(Color.gray.opacity(0.15))
                                .frame(width: cardWidth, height: 330)
                                .overlay(ProgressView())
                        }
                    }
                    .padding(.horizontal, 18)
                }
                .padding(.horizontal, -18)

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

    private func playlistCard(_ pl: PlayerViewModel.Playlist) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let first = pl.tracks.first {
                ArtworkView(track: first, corner: 0)
                    .scaledToFill()
                    .frame(width: cardWidth, height: 330)
                    .clipped()
            } else {
                Color.gray.opacity(0.3)
            }
            // 底部渐变保证文字可读
            LinearGradient(colors: [.clear, .black.opacity(0.65)],
                           startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "music.note.circle.fill").font(.title3)
                    Text("音乐盒").font(.subheadline.bold())
                }
                Spacer()
                Text("推荐歌单").font(.caption).opacity(0.85)
                Text(pl.name).font(.title3.bold()).lineLimit(1)
                Text("\(pl.tracks.count) 首 · 点击播放").font(.caption).opacity(0.85)
            }
            .padding(16)
            .foregroundColor(.white)
        }
        .frame(width: cardWidth, height: 330)
        .cornerRadius(18)
        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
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
