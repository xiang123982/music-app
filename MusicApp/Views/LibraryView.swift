import SwiftUI

/// 音乐库页：个人信息 + 收藏/本地/云盘 + 设置入口
struct LibraryView: View {
    @EnvironmentObject var player: PlayerViewModel

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // 顶部：标题 + 设置
                HStack {
                    Text("音乐库").font(.system(size: 36, weight: .heavy))
                    Spacer()
                    NavigationLink { SourceSettingsView() } label: {
                        Image(systemName: "gearshape.fill").font(.title2).foregroundColor(.pink)
                    }
                }

                // 用户信息
                HStack(spacing: 16) {
                    Circle()
                        .fill(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 72, height: 72)
                        .overlay(Image(systemName: "person.fill").font(.largeTitle).foregroundColor(.white))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("音乐盒").font(.subheadline).foregroundColor(.secondary)
                        Text("我的音乐库").font(.title2.bold())
                    }
                    Spacer()
                }

                // 快捷入口（云盘=WebDAV 网盘，合并为一个）
                HStack(spacing: 30) {
                    NavigationLink { WebDAVView() } label: { quickLabel("cloud", "云盘") }
                        .foregroundColor(.primary)
                    quickIcon("clock", "最近") { }
                    quickIcon("arrow.down", "下载") { }
                }

                // 歌单
                NavigationLink {
                    FavoritesListView()
                } label: {
                    playlistCard(icon: "heart.fill", title: "喜欢的音乐",
                                 count: player.favorites.count, color: .pink)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    LocalListView()
                } label: {
                    playlistCard(icon: "folder.fill", title: "本地音乐",
                                 count: player.localTracks.count, color: .blue)
                }
                .buttonStyle(.plain)

                NavigationLink { SourceSettingsView() } label: {
                    playlistCard(icon: "square.stack.3d.up", title: "自定义音源",
                                 count: player.customSources.count, color: .green)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 90)
        }
    }

    private func quickIcon(_ name: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: name).font(.title2)
                Text(label).font(.caption)
            }
            .frame(width: 56, height: 56)
        }
        .foregroundColor(.primary)
    }

    private func quickLabel(_ name: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: name).font(.title2)
            Text(label).font(.caption)
        }
        .frame(width: 56, height: 56)
    }

    private func playlistCard(icon: String, title: String, count: Int, color: Color) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: [color.opacity(0.8), color.opacity(0.5)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 96, height: 96)
                .overlay(Image(systemName: icon).font(.title).foregroundColor(.white))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text("\(count) 首歌曲").font(.subheadline).foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundColor(.secondary)
        }
    }
}

/// 收藏列表
struct FavoritesListView: View {
    @EnvironmentObject var player: PlayerViewModel
    var body: some View {
        List {
            ForEach(player.favorites) { t in
                TrackRow(track: t) { player.play(t, from: player.favorites) }
            }
        }
        .navigationTitle("喜欢的音乐")
    }
}

/// 本地列表
struct LocalListView: View {
    @EnvironmentObject var player: PlayerViewModel
    var body: some View {
        List {
            ForEach(player.localTracks) { t in
                TrackRow(track: t) { player.play(t, from: player.localTracks) }
            }
        }
        .navigationTitle("本地音乐")
    }
}
