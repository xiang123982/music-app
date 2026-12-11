import Foundation

/// 在线歌词匹配：LRCLIB 公开歌词库（免费开放接口，带时间轴）
enum LyricsService {
    private static let base = "https://lrclib.net/api"
    private static var cache: [String: [LyricLine]] = [:]

    /// 按歌名+歌手匹配，返回带时间轴歌词；无结果返回空
    static func match(title: String, artist: String, duration: Int) async -> [LyricLine] {
        // 占位歌手（本地导入等）只按歌名搜；文件名形如“歌手 - 歌名”时拆开
        var realTitle = title.trimmingCharacters(in: .whitespaces)
        var realArtist = artist
        let generic: Set<String> = ["本地文件", "自定义", "网盘", "未知歌手", "Audius 艺人", ""]
        if generic.contains(artist) {
            if let r = title.range(of: " - ") {
                realArtist = String(title[..<r.lowerBound]).trimmingCharacters(in: .whitespaces)
                realTitle = String(title[r.upperBound...]).trimmingCharacters(in: .whitespaces)
            } else {
                realArtist = ""
            }
        }
        let key = "\(realTitle)|\(realArtist)"
        if let hit = cache[key] { return hit }

        var lrc: String? = nil
        let t = realTitle.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let a = realArtist.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if !realArtist.isEmpty,
           let url = URL(string: "\(base)/get?track_name=\(t)&artist_name=\(a)&duration=\(duration)") {
            struct GetResp: Decodable { let syncedLyrics: String?; let plainLyrics: String? }
            if let (data, resp) = try? await URLSession.shared.data(from: url),
               let http = resp as? HTTPURLResponse, http.statusCode == 200,
               let r = try? JSONDecoder().decode(GetResp.self, from: data) {
                lrc = r.syncedLyrics ?? r.plainLyrics
            }
        }
        if lrc == nil {
            let q = realArtist.isEmpty ? "track_name=\(t)" : "track_name=\(t)&artist_name=\(a)"
            if let url = URL(string: "\(base)/search?\(q)") {
                struct SearchItem: Decodable { let syncedLyrics: String?; let plainLyrics: String? }
                if let (data, resp) = try? await URLSession.shared.data(from: url),
                   let http = resp as? HTTPURLResponse, http.statusCode == 200,
                   let arr = try? JSONDecoder().decode([SearchItem].self, from: data) {
                    lrc = arr.first(where: { $0.syncedLyrics != nil })?.syncedLyrics ?? arr.first?.plainLyrics
                }
            }
        }
        guard let text = lrc, !text.isEmpty else { cache[key] = []; return [] }
        var lines = LyricsParser.parse(text)
        if lines.isEmpty {
            // 纯文本歌词：无时间轴，按行铺开
            lines = text.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .enumerated()
                .map { LyricLine(time: TimeInterval($0.offset) * 4, text: $0.element) }
        }
        cache[key] = lines
        return lines
    }
}
