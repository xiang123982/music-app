import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject var player: PlayerViewModel
    @Binding var showPlayer: Bool

    var body: some View {
        if let t = player.current {
            HStack(spacing: 12) {
                AsyncImage(url: t.artworkURL) { img in
                    img.resizable().scaledToFill()
                } placeholder: { Color.gray.opacity(0.4) }
                .frame(width: 38, height: 38).cornerRadius(6).clipped()

                VStack(alignment: .leading, spacing: 1) {
                    Text(t.title).lineLimit(1).font(.subheadline.bold())
                    Text(t.artist).lineLimit(1).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Button { player.togglePlay() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2)
                }
                Button { player.playNext() } label: {
                    Image(systemName: "forward.fill").font(.title2)
                }
            }
            .padding(10)
            .background(.ultraThinMaterial)
            .cornerRadius(12)
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
            .onTapGesture { showPlayer = true }
        }
    }
}
