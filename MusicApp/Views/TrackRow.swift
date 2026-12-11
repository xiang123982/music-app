import SwiftUI

struct TrackRow: View {
    let track: Track
    let onPlay: () -> Void
    @EnvironmentObject var player: PlayerViewModel

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(track: track, corner: 8)
                .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).lineLimit(1).font(.body)
                Text(track.artist).lineLimit(1).font(.caption).foregroundColor(.secondary)
            }
            Spacer()

            if !track.isLocal {
                if player.downloadingIDs.contains(track.id) {
                    ProgressView().frame(width: 24, height: 24)
                } else if player.isDownloaded(track) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                } else {
                    Button { Task { await player.download(track) } } label: {
                        Image(systemName: "arrow.down.circle")
                            .foregroundColor(.blue)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                }
            }

            // 收藏：独立按钮，不会触发播放
            Button { player.toggleFav(track) } label: {
                Image(systemName: player.isFav(track) ? "heart.fill" : "heart")
                    .foregroundColor(player.isFav(track) ? .pink : .gray)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)

            // 播放：独立按钮
            Button(action: onPlay) {
                Image(systemName: "play.circle.fill").font(.title2)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        // 点空白行体播放；按钮区域由按钮自身响应，不会误触爱心
        .onTapGesture { onPlay() }
    }
}
