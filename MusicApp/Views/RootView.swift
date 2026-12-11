import SwiftUI

struct RootView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var showPlayer = false
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $tab) {
                NavigationStack { HomeView() }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(0)
                NavigationStack { ExploreView() }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(1)
                NavigationStack { LibraryView() }
                    .toolbar(.hidden, for: .tabBar)
                    .tag(2)
            }

            // 迷你播放条：悬浮胶囊，位于标签栏上方
            if player.current != nil {
                MiniPlayerBar(showPlayer: $showPlayer)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }

            // 自定义胶囊标签栏
            HStack(spacing: 0) {
                tabButton(0, "推荐", "house.fill")
                tabButton(1, "探索", "safari.fill")
                tabButton(2, "音乐库", "music.note.list")
            }
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.gray.opacity(0.15), lineWidth: 1))
            .padding(.horizontal, 24)
            .padding(.bottom, 6)
        }
        .sheet(isPresented: $showPlayer) {
            NowPlayingView()
        }
    }

    private func tabButton(_ index: Int, _ title: String, _ icon: String) -> some View {
        Button { tab = index } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 20))
                Text(title).font(.caption2)
            }
            .foregroundColor(tab == index ? .pink : .secondary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                Group {
                    if tab == index {
                        Capsule().fill(Color.gray.opacity(0.15)).padding(.horizontal, 6)
                    }
                }
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
