import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject var player: PlayerViewModel
    @Binding var showPlayer: Bool

    var body: some View {
        if let t = player.current {
            HStack(spacing: 12) {
                ArtworkView(track: t, corner: 8)
                    .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 1) {
                    Text(t.title).lineLimit(1).font(.subheadline.bold())
                    Text(t.artist).lineLimit(1).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Button { player.playPrev() } label: {
                    Image(systemName: "backward.fill")
                        .font(.title3)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button { player.togglePlay() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button { player.playNext() } label: {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.gray.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            .contentShape(Capsule())
            .onTapGesture { showPlayer = true }
        }
    }
}
