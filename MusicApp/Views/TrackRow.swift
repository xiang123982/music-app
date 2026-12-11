import SwiftUI

struct TrackRow: View {
    let track: Track
    let onPlay: () -> Void
    @EnvironmentObject var player: PlayerViewModel

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: track.artworkURL) { img in
                img.resizable().scaledToFill()
            } placeholder: {
                Color.gray.opacity(0.3)
            }
            .frame(width: 48, height: 48)
            .cornerRadius(8)
            .clipped()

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
                        Image(systemName: "arrow.down.circle").foregroundColor(.blue)
                    }
                }
            }

            Button { player.toggleFav(track) } label: {
                Image(systemName: player.isFav(track) ? "heart.fill" : "heart")
                    .foregroundColor(player.isFav(track) ? .pink : .gray)
            }
            Button(action: onPlay) {
                Image(systemName: "play.circle.fill").font(.title2)
            }
        }
        .padding(.vertical, 6)
    }
}
