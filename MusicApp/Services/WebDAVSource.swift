import Foundation

struct WebDAVConfig: Codable {
    var server: String   // 例 https://dav.jianguoyun.com/dav/
    var user: String
    var pass: String     // 应用密码（非登录密码）
}

struct WebDAVEntry: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let url: URL
    let isDir: Bool
    var isAudio: Bool {
        ["mp3", "m4a", "aac", "wav", "flac", "aiff"].contains(url.pathExtension.lowercased())
    }
}

/// WebDAV 网盘音源（坚果云 / Alist 挂载的百度、阿里云盘等）
enum WebDAVSource {
    private static let key = "webdavConfig"

    static func loadConfig() -> WebDAVConfig? {
        guard let d = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WebDAVConfig.self, from: d)
    }

    static func saveConfig(_ c: WebDAVConfig) {
        if let d = try? JSONEncoder().encode(c) { UserDefaults.standard.set(d, forKey: key) }
    }

    static func authHeader(_ c: WebDAVConfig) -> String {
        let raw = "\(c.user):\(c.pass)".data(using: .utf8)?.base64EncodedString() ?? ""
        return "Basic \(raw)"
    }

    /// 列出目录（PROPFIND Depth 1）
    static func list(_ dirURL: URL, config: WebDAVConfig) async throws -> [WebDAVEntry] {
        var req = URLRequest(url: dirURL)
        req.httpMethod = "PROPFIND"
        req.setValue(authHeader(config), forHTTPHeaderField: "Authorization")
        req.setValue("1", forHTTPHeaderField: "Depth")
        req.setValue("application/xml", forHTTPHeaderField: "Content-Type")
        req.httpBody = "<?xml version=\"1.0\"?><propfind xmlns=\"DAV:\"><prop><resourcetype/><displayname/></prop></propfind>".data(using: .utf8)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) || http.statusCode == 207 else {
            throw NSError(domain: "WebDAV", code: http.statusCode)
        }
        let parser = PropfindParser(base: dirURL)
        return parser.parse(data)
    }
}

/// 极简 multistatus 解析
private final class PropfindParser: NSObject, XMLParserDelegate {
    private let base: URL
    private var entries: [WebDAVEntry] = []
    private var href = ""
    private var name = ""
    private var isDir = false
    private var inHref = false
    private var inName = false
    private var inCollection = false

    init(base: URL) { self.base = base }

    func parse(_ data: Data) -> [WebDAVEntry] {
        let p = XMLParser(data: data)
        p.delegate = self
        p.parse()
        return entries
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let e = elementName.lowercased()
        if e == "response" { href = ""; name = ""; isDir = false }
        if e == "href" { inHref = true }
        if e == "displayname" { inName = true }
        if e == "collection" { inCollection = true; isDir = true }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inHref { href += string }
        if inName { name += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        let e = elementName.lowercased()
        if e == "href" { inHref = false }
        if e == "displayname" { inName = false }
        if e == "collection" { inCollection = false }
        if e == "response" {
            let decoded = href.removingPercentEncoding ?? href
            guard let u = URL(string: decoded, relativeTo: base)?.absoluteURL else { return }
            // 跳过目录自身
            let selfPath = base.path.hasSuffix("/") ? base.path : base.path + "/"
            if u.path == selfPath || u.path == base.path { return }
            let title = name.isEmpty ? u.lastPathComponent : name
            entries.append(WebDAVEntry(name: title, url: u, isDir: isDir))
        }
    }
}
