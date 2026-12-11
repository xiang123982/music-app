import SwiftUI

/// 网盘（WebDAV）音源：连接坚果云 / Alist 等，浏览目录、点歌下载缓存播放
struct WebDAVView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var server = ""
    @State private var user = ""
    @State private var pass = ""
    @State private var connected = false
    @State private var pathStack: [URL] = []
    @State private var entries: [WebDAVEntry] = []
    @State private var loading = false
    @State private var errorText = ""
    @State private var busyName = ""

    var body: some View {
        Form {
            if !connected {
                Section {
                    TextField("服务器地址 https://dav.jianguoyun.com/dav/", text: $server)
                        .textInputAutocapitalization(.never).keyboardType(.URL)
                    TextField("账号（邮箱）", text: $user)
                        .textInputAutocapitalization(.never)
                    SecureField("应用密码（不是登录密码）", text: $pass)
                    Button {
                        Task { await connect() }
                    } label: {
                        if loading { ProgressView() } else { Text("连接") }
                    }
                    .disabled(server.isEmpty || user.isEmpty || pass.isEmpty || loading)
                } header: {
                    Text("连接云盘")
                } footer: {
                    Text("坚果云：网页版 → 安全选项 → 添加应用密码。百度/阿里云盘可先用 Alist 挂载后填 Alist 的 WebDAV 地址。")
                        .font(.caption)
                }
            } else {
                Section {
                    if pathStack.count > 1 {
                        Button {
                            pathStack.removeLast()
                            Task { await refresh() }
                        } label: { Label("返回上级", systemImage: "arrow.uturn.backward") }
                    }
                    if loading {
                        HStack { ProgressView(); Text("加载中…").foregroundColor(.secondary) }
                    }
                    ForEach(entries.filter { $0.isDir || $0.isAudio }) { e in
                        if e.isDir {
                            Button {
                                pathStack.append(e.url)
                                Task { await refresh() }
                            } label: {
                                Label(e.name, systemImage: "folder").foregroundColor(.primary)
                            }
                        } else {
                            Button {
                                Task { await playSong(e) }
                            } label: {
                                HStack {
                                    Label(e.name, systemImage: "music.note").foregroundColor(.primary)
                                    Spacer()
                                    if busyName == e.name { ProgressView() }
                                }
                            }
                        }
                    }
                    if entries.filter({ $0.isDir || $0.isAudio }).isEmpty && !loading {
                        Text("此目录没有音频文件").foregroundColor(.secondary)
                    }
                } header: {
                    Text(pathStack.last?.lastPathComponent ?? "云盘")
                }
                Section {
                    Button("断开连接", role: .destructive) {
                        connected = false; pathStack = []; entries = []
                    }
                }
            }
            if !errorText.isEmpty {
                Section { Text(errorText).foregroundColor(.red).font(.caption) }
            }
        }
        .navigationTitle("云盘 (WebDAV)")
        .onAppear {
            if let c = WebDAVSource.loadConfig() {
                server = c.server; user = c.user; pass = c.pass
            }
        }
    }

    private func config() -> WebDAVConfig {
        var s = server.trimmingCharacters(in: .whitespaces)
        if !s.hasSuffix("/") { s += "/" }
        return WebDAVConfig(server: s, user: user, pass: pass)
    }

    private func connect() async {
        loading = true; errorText = ""
        defer { loading = false }
        let c = config()
        guard let root = URL(string: c.server) else { errorText = "服务器地址格式不正确"; return }
        do {
            entries = try await WebDAVSource.list(root, config: c)
            WebDAVSource.saveConfig(c)
            pathStack = [root]
            connected = true
        } catch {
            errorText = "连接失败：\(error.localizedDescription)（检查地址/账号/应用密码）"
        }
    }

    private func refresh() async {
        guard let cur = pathStack.last else { return }
        loading = true; errorText = ""
        defer { loading = false }
        do { entries = try await WebDAVSource.list(cur, config: config()) }
        catch { errorText = "读取目录失败：\(error.localizedDescription)" }
    }

    private func playSong(_ e: WebDAVEntry) async {
        busyName = e.name
        defer { busyName = "" }
        let ok = await player.playWebDAV(e, config: config())
        if !ok { errorText = "「\(e.name)」下载失败，请重试" }
    }
}
