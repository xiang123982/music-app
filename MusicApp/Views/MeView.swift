import SwiftUI

struct MeView: View {
    @EnvironmentObject var player: PlayerViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("音源") {
                    NavigationLink { SourceSettingsView() } label: {
                        Label("自定义音源", systemImage: "square.stack.3d.up")
                    }
                }
                Section("外观") {
                    Toggle("深色模式", isOn: Binding(get: { player.darkMode }, set: { _ in player.toggleDark() }))
                }
                Section("音量") {
                    HStack {
                        Image(systemName: "speaker.fill")
                        Slider(value: Binding(get: { player.volume }, set: { player.setVolume($0) }), in: 0...100)
                        Image(systemName: "speaker.wave.3.fill")
                    }
                }
                Section("我的收藏（\(player.favorites.count)）") {
                    ForEach(player.favorites) { t in
                        TrackRow(track: t) { player.play(t, from: player.favorites) }
                    }
                    if player.favorites.isEmpty {
                        Text("还没有收藏，点歌曲旁的心形收藏").foregroundColor(.secondary)
                    }
                }
                Section("关于") {
                    LabeledContent("版本", value: "1.0.0")
                    Text("在线音源来自 Audius 公开曲库；支持系统音乐库、本地文件与公开直链导入。")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            .navigationTitle("我的")
        }
    }
}
