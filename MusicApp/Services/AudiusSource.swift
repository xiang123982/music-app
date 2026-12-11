import Foundation

/// 基于 Audius 公开去中心化曲库（独立音乐人，免费可播）的在线音源，无需密钥
enum AudiusSource {
    private static let base = "https://api.audius.co"
    private static let appName = "musicapp"

    enum SourceError: Error { case badURL, decode, empty }

    /// 热门 trending
    static func trending(limit: Int = 30) async throws -> [Track] {
        let url = URL(string: "\(base)/v1/tracks/trending?app_name=\(appName)&limit=\(limit)")!
        return try await fetch(url)
    }

    /// 关键词搜索
    static func search(_ keyword: String, limit: Int = 30) async throws -> [Track] {
        let q = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let url = URL(string: "\(base)/v1/tracks/search?query=\(q)&app_name=\(appName)&limit=\(limit)")!
        return try await fetch(url)
    }

    /// 按主题词搜索（分类胶囊复用）
    static func byQuery(_ query: String, limit: Int = 20) async throws -> [Track] {
        try await search(query, limit: limit)
    }

    private static func fetch(_ url: URL) async throws -> [Track] {
        let (data, resp) = try await URLSession.shared.data(from: url)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { throw SourceError.badURL }
        struct Root: Decodable { let data: [Item] }
        struct Item: Decodable {
            let track_id: Int
            let title: String
            let duration: Int
            let user: User?
            let artwork: Artwork?
            let is_downloadable: Bool?
            struct User: Decodable { let name: String? }
            struct Artwork: Decodable {
                let s150: String?
                let s480: String?
                let s1000: String?
                enum CodingKeys: String, CodingKey {
                    case s150 = "150x150", s480 = "480x480", s1000 = "1000x1000"
                }
            }
        }
        guard let root = try? JSONDecoder().decode(Root.self, from: data) else { throw SourceError.decode }
        return root.data.map { item in
            let tid = String(item.track_id)
            let stream = URL(string: "\(base)/v1/tracks/\(tid)/stream?app_name=\(appName)")
            let cover = URL(string: item.artwork?.s480 ?? item.artwork?.s150 ?? item.artwork?.s1000 ?? "")
            // 可下载曲目提供原始文件地址（原音音质）
            let original: URL? = (item.is_downloadable == true)
                ? URL(string: "\(base)/v1/tracks/\(tid)/download?app_name=\(appName)") : nil
            return Track(id: tid, title: item.title,
                         artist: item.user?.name ?? "Audius 艺人",
                         album: "Audius", duration: item.duration,
                         streamURL: stream, artworkURL: cover,
                         originalURL: original,
                         lyrics: [], isLocal: false)
        }
    }
}
