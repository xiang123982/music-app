import SwiftUI
import UniformTypeIdentifiers
import AVFoundation

struct LocalView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var showPicker = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(player.localTracks) { t in
                    TrackRow(track: t) { player.play(t, from: player.localTracks) }
                }
                if player.localTracks.isEmpty {
                    ContentUnavailableView("暂无本地音乐", systemImage: "folder",
                                           description: Text("点击右上角从“文件”导入 mp3 / m4a"))
                }
            }
            .navigationTitle("本地音乐")
            .toolbar {
                Button { showPicker = true } label: { Image(systemName: "plus") }
            }
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.audio],
                          allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls):
                    for u in urls {
                        let ok = u.startAccessingSecurityScopedResource()
                        defer { if ok { u.stopAccessingSecurityScopedResource() } }
                        let dur = AVDuration(for: u)
                        player.addLocalTrack(u, title: u.deletingPathExtension().lastPathComponent,
                                             artist: "本地文件", duration: Int(dur ?? 0))
                    }
                case .failure: break
                }
            }
        }
    }
}

private func AVDuration(for url: URL) -> TimeInterval? {
    let asset = AVURLAsset(url: url)
    let d = asset.duration
    return d.isIndefinite ? nil : CMTimeGetSeconds(d)
}
