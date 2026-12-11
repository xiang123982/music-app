import SwiftUI

/// 推荐页（网易云风格）：横滑大卡片（每日推荐/私人雷达）+ 喜爱推荐 + 近期热播
struct HomeView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var loved: [Track] = []

    private var cardWidth: CGFloat { UIScreen.main.bounds.width * 0.72 }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                Text("推荐")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, alignment: .center)

                // 横滑大卡片
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        dailyCard
                        radarCard
                    }
                    .padding(.horizontal, 18)
                }
                .padding(.horizontal, -18)

                // 根据你喜爱的歌曲推荐
                sectionHeader("根据你喜爱的歌曲推荐")
                ForEach(lovedList) { t in
                    songRow(t) { player.play(t, from: lovedList) }
                }

                // 近期热播
                sectionHeader("近期热播")
                ForEach(Array(player.charts.prefix(8))) { t in
                    songRow(t) { player.play(t, from: player.charts) }
                }
                if player.charts.isEmpty {
                    Text("加载中…").foregroundColor(.secondary).frame(maxWidth: .infinity).padding()
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .onAppear {
            if player.charts.isEmpty { Task { await player.loadCharts() } }
            Task { await loadLoved() }
        }
    }

    private var lovedList: [Track] {
        loved.isEmpty ? Array(player.charts.dropFirst(4).prefix(6)) : loved
    }

    private func loadLoved() async {
        // 有收藏时按收藏歌手找相似，否则用热门
        if let fav = player.favorites.first {
            if let list = try? await AudiusSource.byQuery(fav.artist), !list.isEmpty {
                loved = Array(list.prefix(6))
            }
        }
    }

    // 每日推荐红卡
    private var dailyCard: some View {
        Button {
            if let first = player.charts.first { player.play(first, from: player.charts) }
        } label: {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [Color(red: 0.95, green: 0.25, blue: 0.2),
                                        Color(red: 0.9, green: 0.4, blue: 0.35)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(alignment: .leading, spacing: 8) {
                    Spacer()
                    Text("每日推荐").font(.system(size: 40, weight: .heavy))
                    Spacer()
                    Text("专属推荐").font(.subheadline)
                    Text(artistLine).font(.subheadline).lineLimit(3)
                }
                .padding(22)
                .foregroundColor(.white)
            }
            .frame(width: cardWidth, height: 380)
            .cornerRadius(18)
        }
    }

    private var artistLine: String {
        let names = player.charts.prefix(6).map { $0.artist }
        return names.isEmpty ? "根据你的口味，每天更新" : names.joined(separator: "、") + " 以及其他"
    }

    // 私人雷达深色卡
    private var radarCard: some View {
        Button {
            let list = player.favorites.isEmpty ? player.charts : player.favorites
            if let first = list.first { player.play(first, from: list) }
        } label: {
            ZStack(alignment: .bottomLeading) {
                if let t = (player.favorites.first ?? player.charts.first) {
                    ArtworkView(track: t, corner: 0)
                        .scaledToFill()
                        .frame(width: cardWidth, height: 380)
                        .clipped()
                        .overlay(Color.black.opacity(0.45))
                } else {
                    Color(white: 0.15)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("专属雷达").font(.subheadline)
                    Text("私人雷达").font(.system(size: 32, weight: .heavy))
                    Text("今天从《\(player.favorites.first?.title ?? player.charts.first?.title ?? "热门歌曲")》开始")
                        .font(.subheadline).lineLimit(2)
                }
                .padding(22)
                .foregroundColor(.white)
            }
            .frame(width: cardWidth, height: 380)
            .cornerRadius(18)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.title3.bold())
            Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundColor(.red)
        }
        .padding(.top, 6)
    }

    private func songRow(_ t: Track, play: @escaping () -> Void) -> some View {
        Button(action: play) {
            HStack(spacing: 12) {
                ArtworkView(track: t, corner: 6).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).font(.body).lineLimit(1)
                    Text("\(t.artist) - \(t.album)").font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer()
                if t.duration > 0 {
                    Text(String(format: "%d:%02d", t.duration / 60, t.duration % 60))
                        .font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .foregroundColor(.primary)
    }
}
