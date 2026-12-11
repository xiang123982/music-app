import SwiftUI

struct ChartsView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var selectedTag = "热门"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("推荐 · 榜单")
                        .font(.largeTitle.bold())
                        .padding(.horizontal).padding(.top, 8)

                    // 分类胶囊
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            tagChip("热门")
                            ForEach(player.tags, id: \.self) { t in tagChip(t) }
                        }
                        .padding(.horizontal)
                    }

                    let list: [Track] = selectedTag == "热门" ? player.charts : player.tagTracks
                    ForEach(Array(list.prefix(20).enumerated()), id: \.element.id) { idx, t in
                        Button {
                            player.play(t, from: list)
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
                    if list.isEmpty {
                        Text("加载中…").foregroundColor(.secondary).frame(maxWidth: .infinity).padding()
                    }
                }
                .padding(.bottom, 80)
            }
            .navigationTitle("榜单")
            .toolbar {
                Button {
                    Task {
                        if selectedTag == "热门" { await player.loadCharts() }
                        else { await player.loadTag(selectedTag) }
                    }
                } label: { Image(systemName: "arrow.clockwise") }
            }
            .onAppear { if selectedTag == "热门" && player.charts.isEmpty { Task { await player.loadCharts() } } }
        }
    }

    private func tagChip(_ label: String) -> some View {
        Button {
            selectedTag = label
            if label != "热门" { Task { await player.loadTag(label) } }
        } label: {
            Text(label)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(selectedTag == label ? Color.pink : Color.gray.opacity(0.15))
                .foregroundColor(selectedTag == label ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}
