import SwiftUI

/// Apple Music 风格播放页：封面模糊背景 + 大封面 + 左对齐标题 + 细进度条 + 随机/循环 + 音量 + 歌词切换
struct NowPlayingView: View {
    @EnvironmentObject var player: PlayerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showLyrics = false
    @State private var spin: Double = 0
    private let spinTimer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    private var coverSide: CGFloat {
        min(UIScreen.main.bounds.width - 72, UIScreen.main.bounds.height * 0.42)
    }

    private var hasArtwork: Bool {
        guard let t = player.current else { return false }
        return t.artworkData != nil || t.artworkURL != nil
    }

    var body: some View {
        ZStack {
            background
            VStack(spacing: 0) {
            Capsule().fill(.white.opacity(0.4))
                .frame(width: 40, height: 5)
                .padding(.top, 10)
                .onTapGesture { dismiss() }

                Spacer()

                if showLyrics {
                    lyricsPane
                } else {
                    coverPane
                }

                Spacer()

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

                // 播放控制：随机 / 上一首 / 播放 / 下一首 / 单曲循环
                HStack(spacing: 0) {
                    Button { player.isShuffle.toggle() } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(player.isShuffle ? .pink : .white.opacity(0.7))
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    Button { player.playPrev() } label: {
                        Image(systemName: "backward.fill").font(.system(size: 30))
                            .frame(maxWidth: .infinity, minHeight: 60)
                    }
                    Button { player.togglePlay() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 44))
                            .frame(maxWidth: .infinity, minHeight: 80)
                    }
                    Button { player.playNext() } label: {
                        Image(systemName: "forward.fill").font(.system(size: 30))
                            .frame(maxWidth: .infinity, minHeight: 60)
                    }
                    Button { player.repeatOne.toggle() } label: {
                        Image(systemName: player.repeatOne ? "repeat.1" : "repeat")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(player.repeatOne ? .pink : .white.opacity(0.7))
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                }
                .padding(.horizontal, 16)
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

                // 底部工具：歌词 / 收起
                HStack(spacing: 80) {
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
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaPadding(.top, 8)
        }
        .ignoresSafeArea()
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
    }

    // 背景：暖色渐变打底，有封面时叠加模糊封面（overlay 不影响布局）
    private var background: some View {
        LinearGradient(colors: [Color(red: 0.42, green: 0.30, blue: 0.20),
                                Color(red: 0.16, green: 0.11, blue: 0.08)],
                       startPoint: .top, endPoint: .bottom)
            .overlay {
                if hasArtwork, let t = player.current {
                    ArtworkView(track: t, corner: 0)
                        .scaledToFill()
                        .blur(radius: 60)
                        .opacity(0.9)
                }
            }
            .overlay(Color.black.opacity(0.3))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .clipped()
    }

    /// 旋转碟片 + 碟片下方歌词：播放时碟片匀速旋转，当前歌词固定显示在碟片正下方，点碟片可展开完整歌词
    private var coverPane: some View {
        VStack(spacing: 20) {
            // 碟片本体（随播放旋转）
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color(white: 0.18), .black],
                                         center: .center, startRadius: 20, endRadius: coverSide / 2))
                ForEach(0..<5) { i in
                    Circle().stroke(Color.white.opacity(0.06), lineWidth: 1)
                        .padding(coverSide * 0.02 + CGFloat(i) * coverSide * 0.035)
                }
                if let t = player.current, hasArtwork {
                    ArtworkView(track: t, corner: 0)
                        .frame(width: coverSide * 0.62, height: coverSide * 0.62)
                        .clipShape(Circle())
                } else {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [Color(white: 0.32), Color(white: 0.18)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                        Image(systemName: "music.note")
                            .font(.system(size: 44))
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .frame(width: coverSide * 0.62, height: coverSide * 0.62)
                }
                Circle().fill(Color.black)
                    .frame(width: coverSide * 0.07, height: coverSide * 0.07)
                Circle().stroke(Color.white.opacity(0.25), lineWidth: 1)
                    .frame(width: coverSide * 0.07, height: coverSide * 0.07)
            }
            .frame(width: coverSide, height: coverSide)
            .rotationEffect(.degrees(spin))
            .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
            .scaleEffect(player.isPlaying ? 1.0 : 0.92)
            .animation(.spring(duration: 0.35), value: player.isPlaying)
            .onReceive(spinTimer) { _ in
                if player.isPlaying { spin = (spin + 0.36).truncatingRemainder(dividingBy: 360) }
            }
            .onTapGesture { withAnimation(.easeInOut(duration: 0.2)) { showLyrics.toggle() } }

            // 歌词固定显示在碟片正下方（不遮挡封面、不随碟片旋转）
            VStack(spacing: 6) {
                if !player.lyricLines.isEmpty, player.lyricLines.indices.contains(player.currentLyricIndex) {
                    Text(player.lyricLines[player.currentLyricIndex].text)
                        .font(.title3.bold())
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    if player.lyricLines.indices.contains(player.currentLyricIndex + 1) {
                        Text(player.lyricLines[player.currentLyricIndex + 1].text)
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                            .lineLimit(1)
                    }
                } else {
                    Text("歌词加载中…")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.4))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 28)
            .animation(.easeInOut(duration: 0.2), value: player.currentLyricIndex)
            .onTapGesture { withAnimation(.easeInOut(duration: 0.2)) { showLyrics.toggle() } }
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
            .frame(height: coverSide + 40)
            .padding(.horizontal, 8)
        }
    }

    private func timeString(_ s: TimeInterval) -> String {
        let m = Int(s) / 60, sec = Int(s) % 60
        return String(format: "%d:%02d", m, sec)
    }
}
