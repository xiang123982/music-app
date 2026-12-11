import Foundation

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: Int            // 秒
    let streamURL: URL?          // 在线流地址；本地文件为 fileURL
    let artworkURL: URL?
    var lyrics: [LyricLine]
    var isLocal: Bool

    static func == (lhs: Track, rhs: Track) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct LyricLine: Identifiable, Codable, Hashable {
    let id = UUID()
    let time: TimeInterval      // 秒
    let text: String
}

struct ChartGroup: Identifiable {
    let id = UUID()
    let title: String
    var tracks: [Track]
}
