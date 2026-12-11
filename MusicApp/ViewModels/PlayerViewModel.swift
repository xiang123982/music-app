import Foundation
import SwiftUI
import AVFoundation

@MainActor
final class PlayerViewModel: ObservableObject {
    let engine = AudioEngine()

    @Published var queue: [Track] = []
    @Published var current: Track?
    @Published var position: TimeInterval = 0
    @Published var isPlaying = false
    @Published var searchResults: [Track] = []
    @Published var charts: [Track] = []
    @Published var favorites: [Track] = []
    @Published var darkMode = false
    @Published var volume: Float = 80
    @Published var lyricLines: [LyricLine] = []
    @Published var currentLyricIndex = 0
    @Published var localTracks: [Track] = []
    @Published var isLoading = false

    private var favIDs = Set<String>()
    private let favKey = "favIDs"

    init() {
        if let ids = UserDefaults.standard.array(forKey: favKey) as? [String] {
            favIDs = Set(ids)
        }
        darkMode = UserDefaults.standard.bool(forKey: "darkMode")
        engine.onTick = { [weak self] t in
            guard let self else { return }
            self.position = t
            self.updateLyricIndex(at: t)
            let dur = self.engine.duration
            if dur > 0, t >= dur - 0.5 {
                self.playNext()
            }
        }
        Task { await loadCharts() }
    }

    // MARK: - 播放控制
    func play(_ track: Track, from list: [Track]? = nil) {
        if let list = list { queue = list } else if !queue.contains(track) { queue = [track] }
        current = track
        lyricLines = track.lyrics
        currentLyricIndex = 0
        guard let url = track.streamURL else { return }
        engine.play(url)
        isPlaying = true
        engine.setVolume(volume)
    }

    func togglePlay() {
        guard current != nil else { return }
        isPlaying ? engine.pause() : engine.resume()
        isPlaying.toggle()
    }

    func playNext() {
        guard let cur = current, let idx = queue.firstIndex(of: cur) else { return }
        let next = min(idx + 1, queue.count - 1)
        if next != idx { play(queue[next]) }
    }

    func playPrev() {
        guard let cur = current, let idx = queue.firstIndex(of: cur), idx > 0 else { return }
        play(queue[idx - 1])
    }

    func seek(to t: TimeInterval) { engine.seek(to: t) }

    func setVolume(_ v: Float) {
        volume = v; engine.setVolume(v)
    }

    func toggleDark() {
        darkMode.toggle()
        UserDefaults.standard.set(darkMode, forKey: "darkMode")
    }

    // MARK: - 收藏
    func isFav(_ t: Track) -> Bool { favIDs.contains(t.id) }
    func toggleFav(_ t: Track) {
        if favIDs.contains(t.id) { favIDs.remove(t.id); favorites.removeAll { $0.id == t.id } }
        else { favIDs.insert(t.id); favorites.append(t) }
        UserDefaults.standard.set(Array(favIDs), forKey: favKey)
    }

    // MARK: - 在线
    func search(_ kw: String) async {
        guard !kw.isEmpty else { searchResults = []; return }
        isLoading = true
        defer { isLoading = false }
        do { searchResults = try await JamendoSource.search(kw) } catch { searchResults = [] }
    }

    func loadCharts() async {
        isLoading = true
        defer { isLoading = false }
        do { charts = try await JamendoSource.charts() } catch { charts = [] }
    }

    // MARK: - 本地导入
    func addLocalTrack(_ url: URL, title: String, artist: String, duration: Int) {
        let t = Track(id: "local-\(url.lastPathComponent)", title: title, artist: artist,
                      album: "本地", duration: duration, streamURL: url,
                      artworkURL: nil, lyrics: [], isLocal: true)
        localTracks.append(t)
    }

    private func updateLyricIndex(at t: TimeInterval) {
        guard !lyricLines.isEmpty else { return }
        var idx = 0
        for (i, l) in lyricLines.enumerated() where l.time <= t + 0.3 { idx = i }
        if idx != currentLyricIndex { currentLyricIndex = idx }
    }
}
