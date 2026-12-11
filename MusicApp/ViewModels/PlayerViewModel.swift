import Foundation
import SwiftUI
import AVFoundation
import UIKit
import MediaPlayer

@MainActor
final class PlayerViewModel: ObservableObject {
    let engine = AudioEngine()
    let library = LocalLibrary.shared

    @Published var queue: [Track] = []
    @Published var current: Track?
    @Published var position: TimeInterval = 0
    @Published var isPlaying = false
    @Published var searchResults: [Track] = []
    @Published var charts: [Track] = []
    @Published var tagTracks: [Track] = []
    @Published var favorites: [Track] = []
    @Published var darkMode = false
    @Published var volume: Float = 80
    @Published var lyricLines: [LyricLine] = []
    @Published var currentLyricIndex = 0
    @Published var localTracks: [Track] = []
    @Published var customSources: [CustomSource] = []
    @Published var musicLibTracks: [Track] = []
    @Published var isLoading = false
    @Published var downloadingIDs = Set<String>()
    @Published var isShuffle = false
    @Published var repeatOne = false

    private var favIDs = Set<String>()
    private let favKey = "favIDs"
    private var downloadedIDs = Set<String>()

    let tags = ["华语", "抖音热歌", "民谣", "粤语", "国风", "电子", "摇滚", "放松"]
    let tagMap: [String: String] = ["华语": "mandopop", "抖音热歌": "抖音", "民谣": "民谣",
                                     "粤语": "cantonese", "国风": "guzheng",
                                     "电子": "electronic", "摇滚": "rock", "放松": "chill"]

    struct Playlist: Identifiable { let id = UUID(); let name: String; let tracks: [Track] }
    @Published var playlists: [Playlist] = []

    /// 音质：false=标准（流媒体转码，省流量）true=原音（原始文件，仅部分曲目支持）
    @Published var qualityOriginal: Bool = UserDefaults.standard.bool(forKey: "qualityOriginal")

    init() {
        if let ids = UserDefaults.standard.array(forKey: favKey) as? [String] {
            favIDs = Set(ids)
        }
        if let dids = UserDefaults.standard.array(forKey: "dlIDs") as? [String] {
            downloadedIDs = Set(dids)
        }
        darkMode = UserDefaults.standard.bool(forKey: "darkMode")
        customSources = library.loadSources()
        // 扫描沙盒里直接放入的音频（爱思“应用文件”等方式）
        let known = Set(customSources.map { $0.url })
        for u in library.scanSandboxAudio(existingURLs: known) {
            let parsed = Self.splitArtistTitle(u.deletingPathExtension().lastPathComponent, fallbackArtist: "本地文件")
            let s = CustomSource(id: "local-\(u.lastPathComponent)",
                                 title: parsed.title,
                                 artist: parsed.artist, url: u, isFile: true, addedAt: Date())
            customSources.append(s)
        }
        library.saveSources(customSources)
        rebuildLocal()
        engine.onTick = { [weak self] t in
            guard let self else { return }
            self.position = t
            self.updateLyricIndex(at: t)
            self.updateNowPlayingElapsed(t)
            let dur = self.engine.duration
            if dur > 0, t >= dur - 0.5 {
                if self.repeatOne { self.seek(to: 0) } else { self.playNext() }
            }
        }
        setupRemoteCommands()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        Task { await loadCharts() }
    }

    // MARK: - 锁屏 / CarPlay 正在播放
    private func setupRemoteCommands() {
        let cc = MPRemoteCommandCenter.shared()
        cc.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlay() }; return .success
        }
        cc.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlay() }; return .success
        }
        cc.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playNext() }; return .success
        }
        cc.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playPrev() }; return .success
        }
        cc.changePlaybackPositionCommand.addTarget { [weak self] ev in
            guard let e = ev as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: e.positionTime) }; return .success
        }
    }

    private func updateNowPlaying(track: Track) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
        let dur = track.duration > 0 ? track.duration : Int(engine.duration)
        if dur > 0 { info[MPMediaItemPropertyPlaybackDuration] = dur }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func updateNowPlayingElapsed(_ t: TimeInterval) {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = t
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - 播放控制
    /// 播放地址：统一使用标准流媒体
    private func preferredURL(for track: Track) -> URL? {
        track.streamURL
    }

    /// 切换音质；在线曲目立即按新音质续播（保持进度）
    func setQuality(original: Bool) {
        qualityOriginal = original
        UserDefaults.standard.set(original, forKey: "qualityOriginal")
        if let t = current, !t.isLocal, t.originalURL != nil {
            let pos = position
            play(t)
            seek(to: pos)
        }
    }

    func play(_ track: Track, from list: [Track]? = nil) {
        if let list = list { queue = list } else if !queue.contains(track) { queue = [track] }
        current = track
        lyricLines = track.lyrics
        currentLyricIndex = 0
        // JS 音源曲目：先经脚本取播放直链，再起播
        if track.streamURL == nil, let src = track.jsSource, let meta = track.jsMetaJSON {
            let tid = track.id
            Task.detached { [weak self] in
                let info = (try? JSONSerialization.jsonObject(with: Data(meta.utf8))) as? [String: Any] ?? [:]
                let urlStr = JSSourceEngine.shared.musicURL(source: src, musicInfo: info)
                await MainActor.run {
                    guard let self, self.current?.id == tid,
                          let s = urlStr, let u = URL(string: s) else { return }
                    self.startPlayback(track: track, url: u)
                }
            }
            return
        }
        guard let url = preferredURL(for: track) else { return }
        startPlayback(track: track, url: url)
    }

    private func startPlayback(track: Track, url: URL) {
        engine.onFailure = { [weak self] in self?.engine.retry() }
        engine.play(url)
        isPlaying = true
        engine.setVolume(volume)
        updateNowPlaying(track: track)
        // 歌词自动在线匹配（本地/无词曲目）
        if track.lyrics.isEmpty {
            let tid = track.id
            let dur = track.duration > 0 ? track.duration : Int(engine.duration)
            Task { [weak self] in
                let lines = await LyricsService.match(title: track.title, artist: track.artist, duration: dur)
                guard let self, !lines.isEmpty, self.current?.id == tid else { return }
                self.lyricLines = lines
                self.currentLyricIndex = 0
                if let i = self.queue.firstIndex(where: { $0.id == tid }) {
                    self.queue[i].lyrics = lines
                }
            }
        }
    }

    func togglePlay() {
        guard current != nil else { return }
        isPlaying ? engine.pause() : engine.resume()
        isPlaying.toggle()
        updateNowPlayingElapsed(position)
    }

    func playNext() {
        guard let cur = current, let idx = queue.firstIndex(of: cur), !queue.isEmpty else { return }
        if isShuffle, queue.count > 1 {
            var r = idx
            while r == idx { r = Int.random(in: 0..<queue.count) }
            play(queue[r])
            return
        }
        let next = (idx + 1) % queue.count   // 列表循环
        play(queue[next])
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
        // 优先使用已加载且支持搜索的 JS 音源
        if JSSourceEngine.shared.hasSearch {
            let raw = await Task.detached { JSSourceEngine.shared.searchRaw(keyword: kw) }.value
            if let tracks = Self.parseJSSearch(raw), !tracks.isEmpty {
                searchResults = tracks
                return
            }
        }
        do { searchResults = try await AudiusSource.search(kw) } catch { searchResults = [] }
    }

    /// 解析 lx 脚本搜索结果（兼容常见字段命名）
    static func parseJSSearch(_ raw: String?) -> [Track]? {
        guard let raw, let d = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
        let list = (obj["list"] as? [[String: Any]]) ?? (obj["musicList"] as? [[String: Any]]) ?? []
        guard !list.isEmpty else { return nil }
        let defaultSrc = JSSourceEngine.shared.declaredSources.first(where: { $0.hasSearch })?.key ?? ""
        return list.enumerated().map { idx, m in
            let title = (m["name"] as? String) ?? (m["title"] as? String) ?? "未知"
            var artist = (m["singer"] as? String) ?? (m["artist"] as? String) ?? ""
            if artist.isEmpty, let arr = m["singer"] as? [[String: Any]] {
                artist = arr.compactMap { $0["name"] as? String }.joined(separator: "/")
            }
            if artist.isEmpty { artist = "未知" }
            let album = (m["albumName"] as? String) ?? (m["album"] as? String) ?? ""
            let dur = (m["interval"] as? Int) ?? Int((m["interval"] as? String) ?? "") ?? 0
            let img = (m["img"] as? String) ?? (m["pic"] as? String)
            let id = "js_" + "\(m["id"] ?? idx)" + "_" + ((m["songmid"] as? String) ?? "")
            let metaJSON = (try? JSONSerialization.data(withJSONObject: m)).flatMap { String(data: $0, encoding: .utf8) }
            let src = (m["source"] as? String) ?? defaultSrc
            return Track(id: id, title: title, artist: artist, album: album, duration: dur,
                         streamURL: nil, artworkURL: img.flatMap { URL(string: $0) },
                         lyrics: [], isLocal: false, jsSource: src, jsMetaJSON: metaJSON)
        }
    }

    func loadCharts() async {
        isLoading = true
        defer { isLoading = false }
        // 中文为主的混合热榜：多路关键词合并去重，提高覆盖面
        var mixed: [Track] = []
        for q in ["mandopop", "抖音", "民谣", "cantonese", "华语", "古风", "翻唱", "伤感"] {
            if let list = try? await AudiusSource.byQuery(q, limit: 12) { mixed += list }
        }
        var seen = Set<String>()
        charts = mixed.filter { seen.insert($0.id).inserted }
        if charts.isEmpty { charts = (try? await AudiusSource.trending()) ?? [] }
    }

    /// 推荐歌单卡片
    func loadPlaylists() async {
        let defs = [("抖音蹦迪神曲", "抖音"), ("热门DJ", "DJ"), ("爆火翻唱", "翻唱"),
                    ("粤语燃曲", "cantonese"), ("华语流行精选", "mandopop"),
                    ("民谣小调", "民谣"), ("国风雅韵", "guzheng"),
                    ("伤感情歌", "伤感"), ("古风新曲", "古风")]
        var result: [Playlist] = []
        for (name, q) in defs {
            if let list = try? await AudiusSource.byQuery(q, limit: 15), !list.isEmpty {
                result.append(Playlist(name: name, tracks: list))
            }
        }
        playlists = result
    }

    func loadTag(_ label: String) async {
        guard let t = tagMap[label] else { return }
        isLoading = true
        defer { isLoading = false }
        do { tagTracks = try await AudiusSource.byQuery(t) } catch { tagTracks = [] }
    }

    /// 听歌模式：按主题词拉一批歌并直接连播
    func playMode(_ query: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let list: [Track]
            if query == "trending" { list = try await AudiusSource.trending() }
            else { list = try await AudiusSource.byQuery(query) }
            guard let first = list.first else { return }
            searchResults = list
            play(first, from: list)
        } catch { }
    }

    let hotSearches = ["留在深秋", "爱我", "独角戏", "晴天", "稻香", "起风了", "周杰伦", "华语流行", "Chill"]
    struct Mode: Identifiable, Hashable { let id = UUID(); let name: String; let query: String; let color: Color }
    let modeList: [Mode] = [
        Mode(name: "默认推荐", query: "trending", color: .green),
        Mode(name: "Chill 放松", query: "chill", color: .mint),
        Mode(name: "驾车", query: "drive", color: .blue),
        Mode(name: "动感", query: "edm", color: .red),
        Mode(name: "华语", query: "mandopop", color: .pink),
        Mode(name: "DJ", query: "remix", color: .purple),
        Mode(name: "起床", query: "morning", color: .orange),
        Mode(name: "国风", query: "guzheng", color: .teal)
    ]

    // MARK: - 自定义音源 / 本地
    private func rebuildLocal() {
        localTracks = customSources.map { s in
            Track(id: s.id, title: s.title, artist: s.artist, album: "自定义",
                  duration: s.isFile ? library.duration(of: s.url) : 0,
                  streamURL: s.url, artworkURL: nil, lyrics: [], isLocal: true)
        } + musicLibTracks
    }

    /// 从系统音乐资料库导入（爱思/iTunes 同步的歌）
    @discardableResult
    func importMusicLibrary() async -> Int {
        let ok = await MusicLibrarySource.requestAuth()
        guard ok else { return -1 }
        musicLibTracks = MusicLibrarySource.songs()
        rebuildLocal()
        return musicLibTracks.count
    }

    /// 网盘歌曲：下载缓存后播放（WebDAV）
    func playWebDAV(_ entry: WebDAVEntry, config: WebDAVConfig) async -> Bool {
        // 已缓存则直接播
        let plainTitle = (entry.name as NSString).deletingPathExtension
        if let hit = customSources.first(where: { $0.title == plainTitle && $0.isFile && $0.artist == "网盘" }) {
            if let t = localTracks.first(where: { $0.id == hit.id }) {
                play(t, from: localTracks)
                return true
            }
        }
        isLoading = true
        defer { isLoading = false }
        var req = URLRequest(url: entry.url)
        req.setValue(WebDAVSource.authHeader(config), forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 120
        do {
            let (tmp, resp) = try await URLSession.shared.download(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { return false }
            let ext = entry.url.pathExtension.isEmpty ? "mp3" : entry.url.pathExtension
            let local = try library.saveDownloaded(tmp: tmp, title: entry.name, ext: ext)
            let title = (entry.name as NSString).deletingPathExtension
            let s = CustomSource(id: "dav-\(local.lastPathComponent)", title: title,
                                 artist: "网盘", url: local, isFile: true, addedAt: Date())
            customSources.insert(s, at: 0)
            persist()
            if let t = localTracks.first(where: { $0.id == s.id }) {
                play(t, from: localTracks)
            }
            return true
        } catch { return false }
    }

    func addImportedFile(_ src: URL, title: String, artist: String) {
        guard let local = try? library.copyImportedFile(from: src) else { return }
        let parsed = Self.splitArtistTitle(title, fallbackArtist: artist)
        let s = CustomSource(id: "local-\(local.lastPathComponent)", title: parsed.title,
                             artist: parsed.artist, url: local, isFile: true, addedAt: Date())
        customSources.insert(s, at: 0)
        persist()
    }

    /// 从“歌手 - 歌名”文件名里拆分歌手与歌名
    static func splitArtistTitle(_ name: String, fallbackArtist: String) -> (title: String, artist: String) {
        let clean = name.replacingOccurrences(of: ".mp3", with: "", options: .caseInsensitive)
                       .replacingOccurrences(of: ".m4a", with: "", options: .caseInsensitive)
        for sep in [" - ", " – ", " — ", "_"] {
            if let r = clean.range(of: sep) {
                let a = String(clean[..<r.lowerBound]).trimmingCharacters(in: .whitespaces)
                let t = String(clean[r.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !a.isEmpty && !t.isEmpty { return (t, a) }
            }
        }
        return (clean, fallbackArtist)
    }

    func addLinkSource(title: String, artist: String, url: URL) {
        let s = CustomSource(id: "custom-\(url.absoluteString)", title: title,
                             artist: artist, url: url, isFile: false, addedAt: Date())
        guard !customSources.contains(where: { $0.url == url }) else { return }
        customSources.insert(s, at: 0)
        persist()
    }

    func removeSource(_ s: CustomSource) {
        if s.isFile { try? FileManager.default.removeItem(at: s.url) }
        customSources.removeAll { $0.id == s.id }
        persist()
    }

    private func persist() {
        library.saveSources(customSources)
        rebuildLocal()
    }

    /// 导出全部自定义音源到剪贴板
    func exportSourcesToClipboard() {
        let text = customSources.map { $0.exportLine() }.joined(separator: "\n")
        UIPasteboard.general.string = text
    }

    /// 从剪贴板导入音源（每行：标题｜艺术家｜URL）
    @discardableResult
    func importSourcesFromClipboard() -> Int {
        guard let text = UIPasteboard.general.string else { return 0 }
        var added = 0
        for line in text.split(separator: "\n").map(String.init) {
            guard let s = CustomSource.parseLine(line) else { continue }
            if !customSources.contains(where: { $0.url == s.url }) {
                customSources.insert(s, at: 0); added += 1
            }
        }
        if added > 0 { persist() }
        return added
    }

    // MARK: - 在线曲目下载到本地
    func isDownloaded(_ t: Track) -> Bool { downloadedIDs.contains(t.id) }

    func download(_ t: Track) async {
        guard let remote = t.streamURL, !isDownloaded(t) else { return }
        downloadingIDs.insert(t.id)
        defer { downloadingIDs.remove(t.id) }
        do {
            let local = try await library.downloadOnline(t)
            let s = CustomSource(id: "dl-\(t.id)", title: t.title, artist: t.artist,
                                 url: local, isFile: true, addedAt: Date())
            if !customSources.contains(where: { $0.id == s.id }) {
                customSources.insert(s, at: 0)
            }
            downloadedIDs.insert(t.id)
            UserDefaults.standard.set(Array(downloadedIDs), forKey: "dlIDs")
            persist()
        } catch {
        }
    }

    private func updateLyricIndex(at t: TimeInterval) {
        guard !lyricLines.isEmpty else { return }
        var idx = 0
        for (i, l) in lyricLines.enumerated() where l.time <= t + 0.3 { idx = i }
        if idx != currentLyricIndex { currentLyricIndex = idx }
    }
}
