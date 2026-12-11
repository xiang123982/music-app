import SwiftUI

/// 推荐页（汽水风格）：专属精选大卡片 + 听歌模式网格 + 热门推荐
struct HomeView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var loadingMode = ""

    private let columns = [GridItem(.flexible(), spacing: 14),
                           GridItem(.flexible(), spacing: 14),
                           GridItem(.flexible(), spacing: 14),
                           GridItem(.flexible(), spacing: 14)]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("推荐").font(.system(size: 36, weight: .heavy))
                Text("专属精选推荐").font(.title3.weight(.medium)).foregroundColor(.secondary)

                // 大推荐卡片
                Button {
                    Task {
                        if player.charts.isEmpty { await player.loadCharts() }
                        if let first = player.charts.first { player.play(first, from: player.charts) }
                    }
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(colors: [.green, .teal, .green.opacity(0.7)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack { Image(systemName: "music.note"); Text("汽水") }
                                .font(.subheadline.bold())
                            Text("汽水推荐").font(.system(size: 44, weight: .heavy))
                            Spacer()
                            Text("连续推荐\n根据你的口味，一首接一首").font(.subheadline)
                        }
                        .padding(24)
                        .foregroundColor(.white)
                    }
                    .frame(height: 340)
                    .cornerRadius(24)
                    .shadow(radius: 8)
                }

                // 听歌模式
                Text("听歌模式").font(.title2.bold())
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(player.modeList, id: \.name) { m in
                        Button {
                            loadingMode = m.name
                            Task { await player.playMode(m.query); loadingMode = "" }
                        } label: {
                            VStack(alignment: .leading) {
                                Spacer()
                                if loadingMode == m.name { ProgressView().tint(.white) }
                                else { Image(systemName: "music.note").font(.title2) }
                                Text(m.name).font(.subheadline.bold())
                            }
                            .frame(maxWidth: .infinity, minHeight: 86, alignment: .bottomLeading)
                            .padding(10)
                            .foregroundColor(.white)
                            .background(LinearGradient(colors: [m.color.opacity(0.9), m.color.opacity(0.6)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing))
                            .cornerRadius(14)
                        }
                    }
                }

                // 热门推荐
                Text("热门推荐").font(.title2.bold()).padding(.top, 8)
                ForEach(player.charts.prefix(12)) { t in
                    TrackRow(track: t) { player.play(t, from: player.charts) }
                }
                if player.charts.isEmpty {
                    Text("加载中…").foregroundColor(.secondary).frame(maxWidth: .infinity).padding()
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 90)
        }
        .onAppear { if player.charts.isEmpty { Task { await player.loadCharts() } } }
    }
}
