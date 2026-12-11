import SwiftUI

struct SearchView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var keyword = ""

    var body: some View {
        NavigationStack {
            List {
                if player.isLoading {
                    ProgressView().frame(maxWidth: .infinity)
                }
                ForEach(player.searchResults) { t in
                    TrackRow(track: t) { player.play(t, from: player.searchResults) }
                }
            }
            .navigationTitle("搜索")
            .searchable(text: $keyword, prompt: "搜索歌曲、艺人")
            .onSubmit(of: .search) { Task { await player.search(keyword) } }
            .onChange(of: keyword) { _, v in
                if v.isEmpty { player.searchResults = [] }
            }
        }
    }
}
