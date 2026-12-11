import SwiftUI

struct ChartsView: View {
    @EnvironmentObject var player: PlayerViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("热门推荐")
                        .font(.largeTitle.bold())
                        .padding(.horizontal)
                        .padding(.top, 8)

                    ForEach(Array(player.charts.prefix(15).enumerated()), id: \.element.id) { idx, t in
                        Button {
                            player.play(t, from: player.charts)
                        } label: {
                            HStack(spacing: 14) {
                                Text("\(idx + 1)").font(.title2.bold())
                                    .foregroundStyle(.secondary).frame(width: 32)
                                AsyncImage(url: t.artworkURL) { img in
                                    img.resizable().scaledToFill()
                                } placeholder: { Color.gray.opacity(0.3) }
                                .frame(width: 52, height: 52).cornerRadius(8).clipped()
                                VStack(alignment: .leading) {
                                    Text(t.title).font(.headline).lineLimit(1)
                                    Text(t.artist).font(.subheadline).foregroundColor(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "play.fill").foregroundStyle(.pink)
                            }
                            .padding(.horizontal)
                        }
                        .foregroundColor(.primary)
                    }
                }
                .padding(.bottom, 80)
            }
            .navigationTitle("榜单")
            .toolbar {
                Button { Task { await player.loadCharts() } } label: { Image(systemName: "arrow.clockwise") }
            }
        }
    }
}
