import SwiftUI

struct RootView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var showPlayer = false

    var body: some View {
        VStack(spacing: 0) {
            TabView {
                NavigationStack { HomeView() }
                    .tabItem { Label("推荐", systemImage: "house") }
                NavigationStack { ExploreView() }
                    .tabItem { Label("探索", systemImage: "safari") }
                NavigationStack { LibraryView() }
                    .tabItem { Label("音乐库", systemImage: "music.note") }
            }
            // 迷你播放条独立一行，与标签栏完全分开，避免重叠误触
            if player.current != nil {
                Divider()
                MiniPlayerBar(showPlayer: $showPlayer)
            }
        }
        .sheet(isPresented: $showPlayer) {
            NowPlayingView()
        }
    }
}
