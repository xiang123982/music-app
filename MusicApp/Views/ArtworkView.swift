import SwiftUI
import AVFoundation

/// 统一封面视图：优先内嵌数据 → 在线 URL → 本地文件自动提取（带缓存）
struct ArtworkView: View {
    let track: Track
    var corner: CGFloat = 8
    @State private var localImage: UIImage?

    private static let cache = NSCache<NSString, UIImage>()

    var body: some View {
        Group {
            if let d = track.artworkData, let img = UIImage(data: d) {
                Image(uiImage: img).resizable().scaledToFill()
            } else if let img = localImage {
                Image(uiImage: img).resizable().scaledToFill()
            } else if let url = track.artworkURL {
                AsyncImage(url: url) { img in
                    img.resizable().scaledToFill()
                } placeholder: {
                    placeholder
                }
            } else {
                placeholder
            }
        }
        .cornerRadius(corner)
        .clipped()
        .task(id: track.id) {
            guard track.artworkData == nil, track.artworkURL == nil,
                  track.isLocal, let url = track.streamURL, url.isFileURL else { return }
            let key = url.absoluteString as NSString
            if let hit = Self.cache.object(forKey: key) { localImage = hit; return }
            let asset = AVURLAsset(url: url)
            if let items = try? await asset.load(.commonMetadata) {
                for item in items where item.commonKey == .commonKeyArtwork {
                    if let data = try? await item.load(.dataValue), let img = UIImage(data: data) {
                        Self.cache.setObject(img, forKey: key)
                        localImage = img
                        break
                    }
                }
            }
        }
    }

    private var placeholder: some View {
        ZStack {
            Color.gray.opacity(0.25)
            Image(systemName: "music.note").foregroundColor(.gray)
        }
    }
}
