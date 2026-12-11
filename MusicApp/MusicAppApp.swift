import SwiftUI

@main
struct MusicAppApp: App {
    @StateObject var player = PlayerViewModel()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(player)
                .preferredColorScheme(player.darkMode ? .dark : .light)
        }
    }
}
