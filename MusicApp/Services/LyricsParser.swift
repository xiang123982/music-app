import Foundation

enum LyricsParser {
    /// 解析 LRC 文本为按时间排序的歌词行
    static func parse(_ lrc: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        for raw in lrc.components(separatedBy: .newlines) {
            // 形如 [00:12.34] 歌词
            let matches = raw.matches(of: #/\[(\d+):(\d+)(?:[.:](\d+))?\](.*)/#)
            for m in matches {
                let min = Double(m.1) ?? 0
                let sec = Double(m.2) ?? 0
                let frac = Double(m.3 ?? "0") ?? 0
                let time = min * 60 + sec + frac / (m.3?.count == 3 ? 1000 : 100)
                let text = String(m.4).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty { lines.append(LyricLine(time: time, text: text)) }
            }
        }
        return lines.sorted { $0.time < $1.time }
    }
}

private extension String {
    func matches(of regex: Regex<Substring>) -> [Regex<Substring>.Match] {
        (try? self.matches(of: regex)) ?? []
    }
}
