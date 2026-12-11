import SwiftUI

/// Apple Music 风格播放页：封面模糊背景 + 大封面 + 左对齐标题 + 细进度条 + 大播放键 + 音量 + 歌词切换
struct NowPlayingView: View {
    @EnvironmentObject var player: PlayerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showLyrics = false

    var body: some View {
        ZStack {
            background
            VStack(spacing: 0) {
                // 顶部抓手
                Capsule().fill(.white.opacity(0.4))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)
                    .onTapGesture { dismiss() }

                Spacer(minLength: 12)

                if showLyrics {
                    lyricsPane
                } else {
                    coverPane
                }

                Spacer(minLength: 12)

                // 标题 + 收藏
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(player.current?.title ?? "未播放")
                            .font(.title2.bold()).lineLimit(1)
                        Text(player.current?.artist ?? "")
                            .font(.title3).foregroundColor(.white.opacity(0.6)).lineLimit(1)
                    }
                    Spacer()
                    if let t = player.current {
                        Button { player.toggleFav(t) } label: {
                            Image(systemName: player.isFav(t) ? "heart.fill" : "heart")
                                .font(.title2)
                                .foregroundColor(player.isFav(t) ? .pink : .white.opacity(0.8))
                                .frame(width: 44, height: 44)
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 18)

                // 进度
                VStack(spacing: 4) {
                    Slider(value: Binding(get: { player.position },
                                          set: { player.seek(to: $0) }),
                           in: 0...max(player.engine.duration, 1))
                        .tint(.white.opacity(0.85))
                    HStack {
                        Text(timeString(player.position))
                        Spacer()
                        Text("-" + timeString(max(player.engine.duration - player.position, 0)))
                    }
                    .font(.caption.monospaced())
                    .foregroundColor(.white.opacity(0.55))
                }
                .padding(.horizontal, 28)
                .padding(.top, 10)

                // 播放控制
                HStack(spacing: 56) {
                    Button { player.playPrev() } label: {
                        Image(systemName: "backward.fill").font(.system(size: 30))
                            .frame(width: 60, height: 60)
                    }
                    Button { player.togglePlay() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 44))
                            .frame(width: 80, height: 80)
                    }
                    Button { player.playNext() } label: {
                        Image(systemName: "forward.fill").font(.system(size: 30))
                            .frame(width: 60, height: 60)
                    }
                }
                .padding(.top, 6)

                // 音量
                HStack(spacing: 10) {
                    Image(systemName: "speaker.fill").font(.caption)
                    Slider(value: Binding(get: { player.volume },
                                          set: { player.setVolume($0) }), in: 0...100)
                        .tint(.white.opacity(0.85))
                    Image(systemName: "speaker.wave.3.fill").font(.caption)
                }
                .foregroundColor(.white.opacity(0.55))
                .padding(.horizontal, 28)
                .padding(.top, 10)

                // 底部工具
                HStack(spacing: 60) {
                    Button { } label: {
                        Image(systemName: "airplayaudio").font(.title3)
                    }
                    Button { withAnimation(.easeInOut(duration: 0.2)) { showLyrics.toggle() } } label: {
                        Image(systemName: showLyrics ? "music.note" : "quote.bubble")
                            .font(.title3)
                            .foregroundColor(showLyrics ? .white : .white.opacity(0.7))
                    }
                    Button { dismiss() } label: {
                        Image(systemName: "list.bullet").font(.title3)
                    }
                }
                .foregroundColor(.white.opacity(0.7))
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
    }

    // 封面模糊铺底
    private var background: some View {
        ZStack {
            if let t = player.current {
                ArtworkView(track: t, corner: 0)
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .blur(radius: 60)
                    .overlay(Color.black.opacity(0.35))
            } else {
                Color(white: 0.12)
            }
        }
        .ignoresSafeArea()
    }

    private var coverPane: some View {
        Group {
            if let t = player.current {
                ArtworkView(track: t, corner: 10)
                    .aspectRatio(1, contentMode: .fit)
                    .padding(.horizontal, 36)
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                    .scaleEffect(player.isPlaying ? 1.0 : 0.88)
                    .animation(.spring(duration: 0.35), value: player.isPlaying)
            }
        }
    }

    private var lyricsPane: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    if player.lyricLines.isEmpty {
                        Text("暂无歌词\n播放时会自动在线匹配")
                            .foregroundColor(.white.opacity(0.5))
                            .padding(.top, 40)
                    }
                    ForEach(Array(player.lyricLines.enumerated()), id: \.element.id) { i, line in
                        Text(line.text)
                            .font(.title3.bold())
                            .foregroundColor(i == player.currentLyricIndex ? .white : .white.opacity(0.35))
                            .scaleEffect(i == player.currentLyricIndex ? 1.02 : 1, anchor: .leading)
                            .id(line.id)
                            .onTapGesture { player.seek(to: line.time) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 30)
                .padding(.vertical, 12)
                .onChange(of: player.currentLyricIndex) { _, idx in
                    guard player.lyricLines.indices.contains(idx) else { return }
                    withAnimation { proxy.scrollTo(player.lyricLines[idx].id, anchor: .center) }
                }
            }
            .padding(.horizontal, 8)
        }
    }

    private func timeString(_ s: TimeInterval) -> String {
        let m = Int(s) / 60, sec = Int(s) % 60
        return String(format: "%d:%02d", m, sec)
    }
}
