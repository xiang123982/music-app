import MediaPlayer
import AVFoundation

/// 读取 iPhone 系统音乐资料库（爱思/iTunes 同步进去的歌），仅非 DRM 曲目可播
enum MusicLibrarySource {
    static func requestAuth() async -> Bool {
        await withCheckedContinuation { cont in
            MPMediaLibrary.requestAuthorization { status in
                cont.resume(returning: status == .authorized)
            }
        }
    }

    static func songs() -> [Track] {
        guard let items = MPMediaQuery.songs().items else { return [] }
        return items.compactMap { it in
            guard !it.hasProtectedAsset, let url = it.assetURL else { return nil }
            return Track(id: "mlib-\(it.persistentID)",
                         title: it.title ?? "未命名",
                         artist: it.artist ?? "未知歌手",
                         album: it.albumTitle ?? "音乐资料库",
                         duration: Int(it.playbackDuration),
                         streamURL: url,
                         artworkURL: nil,
                         lyrics: [], isLocal: true)
        }
    }
}
