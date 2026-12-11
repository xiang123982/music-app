import Foundation
import AVFoundation

/// 本地音源仓库：管理拷贝进沙盒的文件、在线曲目下载缓存，以及自定义音源记录的持久化
final class LocalLibrary {
    static let shared = LocalLibrary()

    private let fm = FileManager.default
    private let sourcesKey = "customSources"

    private var docs: URL { fm.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    var importedDir: URL { docs.appendingPathComponent("Imported", isDirectory: true) }
    var downloadsDir: URL { docs.appendingPathComponent("Downloads", isDirectory: true) }

    private init() {
        for d in [importedDir, downloadsDir] {
            try? fm.createDirectory(at: d, withIntermediateDirectories: true)
        }
    }

    // MARK: - 持久化自定义音源
    func loadSources() -> [CustomSource] {
        guard let data = UserDefaults.standard.data(forKey: sourcesKey),
              let arr = try? JSONDecoder().decode([CustomSource].self, from: data) else { return [] }
        return arr.filter { !$0.isFile || fm.fileExists(atPath: $0.url.path) }
    }

    func saveSources(_ sources: [CustomSource]) {
        if let data = try? JSONEncoder().encode(sources) {
            UserDefaults.standard.set(data, forKey: sourcesKey)
        }
    }

    // MARK: - 拷贝用户导入的安全作用域文件
    func copyImportedFile(from src: URL) throws -> URL {
        let ext = src.pathExtension
        let name = src.deletingPathExtension().lastPathComponent
        let target = importedDir.appendingPathComponent("\(name)-\(UUID().uuidString.prefix(6)).\(ext)")
        try fm.copyItem(at: src, to: target)
        return target
    }

    /// 扫描沙盒文档目录（含爱思/文件共享直接放入的音频），返回尚未登记的本地文件
    func scanSandboxAudio(existingURLs: Set<URL>) -> [URL] {
        let audioExts: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "aiff", "m4b"]
        var found: [URL] = []
        let dirs = [docs, importedDir, downloadsDir]
        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil,
                                                          options: [.skipsHiddenFiles]) else { continue }
            for u in items where audioExts.contains(u.pathExtension.lowercased()) {
                if !existingURLs.contains(u) { found.append(u) }
            }
        }
        return found
    }

    // MARK: - 下载在线曲目到本地
    func downloadOnline(_ track: Track) async throws -> URL {
        guard let remote = track.streamURL else { throw NSError(domain: "LocalLibrary", code: 1) }
        let (tmp, _) = try await URLSession.shared.download(from: remote)
        let ext = remote.pathExtension.isEmpty ? "mp3" : remote.pathExtension
        let safe = track.title.components(separatedBy: CharacterSet.alphanumerics.inverted).joined()
        let base = safe.isEmpty ? "track" : String(safe.prefix(30))
        let target = downloadsDir.appendingPathComponent("\(base)-\(UUID().uuidString.prefix(6)).\(ext)")
        try fm.moveItem(at: tmp, to: target)
        return target
    }

    func duration(of url: URL) -> Int {
        let asset = AVURLAsset(url: url)
        let d = asset.duration
        return d.isIndefinite ? 0 : Int(CMTimeGetSeconds(d))
    }

    /// 把已下载的临时文件收进 Downloads 目录
    func saveDownloaded(tmp: URL, title: String, ext: String) throws -> URL {
        let safe = title.components(separatedBy: CharacterSet.alphanumerics.inverted).joined()
        let base = safe.isEmpty ? "track" : String(safe.prefix(30))
        let target = downloadsDir.appendingPathComponent("\(base)-\(UUID().uuidString.prefix(6)).\(ext)")
        try fm.moveItem(at: tmp, to: target)
        return target
    }
}
