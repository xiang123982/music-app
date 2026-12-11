import Foundation

/// 基于 Jamendo 公开接口（免费可商用曲库）的在线音源
enum JamendoSource {
    private static let clientID = "demo"
    private static let base = "https://api.jamendo.com/v3.0/tracks/"

    enum SourceError: Error { case badURL, decode, empty }

    static func search(_ keyword: String, limit: Int = 30) async throws -> [Track] {
        let q = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let url = URL(string: "\(base)?client_id=\(clientID)&format=json&limit=\(limit)&search=\(q)&audioformat=mp32")!
        return try await fetch(url)
    }

    /// 热门推荐榜
    static func charts(limit: Int = 30) async throws -> [Track] {
        let url = URL(string: "\(base)?client_id=\(clientID)&format=json&limit=\(limit)&order=popularity_total&audioformat=mp32")!
        return try await fetch(url)
    }

    /// 按风格标签取推荐（electronic / rock / jazz / chill / pop / classical）
    static func byTag(_ tag: String, limit: Int = 20) async throws -> [Track] {
        let t = tag.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let url = URL(string: "\(base)?client_id=\(clientID)&format=json&limit=\(limit)&tags=\(t)&order=popularity_total&audioformat=mp32")!
        return try await fetch(url)
    }

    private static func fetch(_ url: URL) async throws -> [Track] {
        let (data, resp) = try await URLSession.shared.data(from: url)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { throw SourceError.badURL }
        struct Root: Decodable { let results: [Item] }
        struct Item: Decodable {
            let id: String; let name: String; let artist_name: String
            let album_name: String; let duration: Int
            let audio: String; let album_image: String?
        }
        guard let root = try? JSONDecoder().decode(Root.self, from: data) else { throw SourceError.decode }
        return root.results.map { item in
            Track(id: item.id, title: item.name, artist: item.artist_name,
                  album: item.album_name, duration: item.duration,
                  streamURL: URL(string: item.audio),
                  artworkURL: URL(string: item.album_image ?? ""),
                  lyrics: [], isLocal: false)
        }
    }
}
