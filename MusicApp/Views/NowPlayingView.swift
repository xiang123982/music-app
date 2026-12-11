import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject var player: PlayerViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.pink.opacity(0.35), Color.black],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 24) {
                        AsyncImage(url: player.current?.artworkURL) { img in
                            img.resizable().scaledToFit()
                        } placeholder: {
                            RoundedRectangle(cornerRadius: 16).fill(.gray.opacity(0.3))
                        }
                        .frame(height: 260).cornerRadius(16).shadow(radius: 20)
                        .padding(.horizontal, 32)

                        VStack(spacing: 4) {
                            Text(player.current?.title ?? "未播放")
                                .font(.title.bold())
                            Text(player.current?.artist ?? "")
                                .foregroundColor(.secondary)
                        }

                        Slider(value: Binding(get: { player.position },
                                              set: { player.seek(to: $0) }),
                               in: 0...max(player.engine.duration, 1))
                        HStack {
                            Text(timeString(player.position))
                            Spacer()
                            Text(timeString(player.engine.duration))
                        }
                        .font(.caption.monospaced())

                        HStack(spacing: 48) {
                            Button { player.playPrev() } label: {
                                Image(systemName: "backward.fill").font(.largeTitle)
                            }
                            Button { player.togglePlay() } label: {
                                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                    .font(.system(size: 72))
                            }
                            Button { player.playNext() } label: {
                                Image(systemName: "forward.fill").font(.largeTitle)
                            }
                        }
                        .padding(.vertical, 8)

                        // 歌词区
                        if !player.lyricLines.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                ForEach(Array(player.lyricLines.enumerated()), id: \.element.id) { i, line in
                                    Text(line.text)
                                        .font(i == player.currentLyricIndex ? .headline.bold() : .body)
                                        .foregroundColor(i == player.currentLyricIndex ? .white : .secondary)
                                        .id(line.id)
                                }
                            }
                            .padding(.horizontal, 24)
                            .onChange(of: player.currentLyricIndex) { _, idx in
                                guard player.lyricLines.indices.contains(idx) else { return }
                                withAnimation { proxy.scrollTo(player.lyricLines[idx].id, anchor: .center) }
                            }
                        } else {
                            Text("暂无歌词").foregroundColor(.secondary)
                        }
                    }
                    .padding(.bottom, 40)
                }
            }
        }
        .foregroundColor(.white)
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down.circle.fill").font(.title)
            }
            .padding()
        }
    }

    private func timeString(_ s: TimeInterval) -> String {
        let m = Int(s) / 60, sec = Int(s) % 60
        return String(format: "%d:%02d", m, sec)
    }
}
