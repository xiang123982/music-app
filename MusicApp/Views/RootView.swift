import SwiftUI

struct RootView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var showPlayer = false

    var body: some View {
        TabView {
            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
            ChartsView()
                .tabItem { Label("榜单", systemImage: "chart.line.uptrend.xyaxis") }
            LocalView()
                .tabItem { Label("本地", systemImage: "folder") }
            MeView()
                .tabItem { Label("我的", systemImage: "person.crop.circle") }
        }
        .safeAreaInset(edge: .bottom) {
            MiniPlayerBar(showPlayer: $showPlayer)
        }
        .sheet(isPresented: $showPlayer) {
            NowPlayingView()
        }
    }
}
