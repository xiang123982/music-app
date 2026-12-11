import SwiftUI

struct LocalView: View {
    @EnvironmentObject var player: PlayerViewModel

    var body: some View {
        NavigationStack {
            List {
                ForEach(player.localTracks) { t in
                    TrackRow(track: t) { player.play(t, from: player.localTracks) }
                }
                if player.localTracks.isEmpty {
                    ContentUnavailableView("暂无本地音乐", systemImage: "folder",
                                           description: Text("在「我的 → 自定义音源」里从文件或链接添加，也可把在线歌曲点下载离线收听。"))
                }
            }
            .navigationTitle("本地")
            .toolbar {
                NavigationLink { SourceSettingsView() } label: {
                    Image(systemName: "plus")
                }
            }
        }
    }
}
