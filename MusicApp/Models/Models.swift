import Foundation

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: Int            // 秒
    let streamURL: URL?          // 在线流地址；本地文件为 fileURL
    let artworkURL: URL?
    var artworkData: Data? = nil   // 本地/音乐库内嵌封面
    var originalURL: URL? = nil    // 原始音质文件地址（部分在线曲目支持）
    var lyrics: [LyricLine]
    var isLocal: Bool
    var jsSource: String? = nil    // JS 音源标识（lx 脚本提供）
    var jsMetaJSON: String? = nil  // JS 音源歌曲元数据（取直链时回传脚本）

    static func == (lhs: Track, rhs: Track) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct LyricLine: Identifiable, Codable, Hashable {
    var id = UUID()
    let time: TimeInterval      // 秒
    let text: String
}

struct ChartGroup: Identifiable {
    let id = UUID()
    let title: String
    var tracks: [Track]
}

/// 自定义音源：用户从文件或公开直链添加的条目（仅支持合法的本地文件 / 公开直链）
struct CustomSource: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let url: URL
    let isFile: Bool       // true=已拷贝进 App 沙盒的本地文件，false=网络直链
    let addedAt: Date

    /// 导出到剪贴板的单行文本：标题｜艺术家｜URL
    func exportLine() -> String { "\(title)|\(artist)|\(url.absoluteString)" }

    static func parseLine(_ s: String) -> CustomSource? {
        let parts = s.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 3, let u = URL(string: parts[2]) else { return nil }
        return CustomSource(id: "custom-\(u.absoluteString)",
                            title: parts[0].isEmpty ? "未命名" : parts[0],
                            artist: parts[1].isEmpty ? "自定义" : parts[1],
                            url: u, isFile: false, addedAt: Date())
    }
}
