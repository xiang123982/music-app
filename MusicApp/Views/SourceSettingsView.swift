import SwiftUI
import UniformTypeIdentifiers

/// 自定义音源设置页：从文件导入 / 从链接导入 / 导出到剪贴板 / 从剪贴板导入
struct SourceSettingsView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var showPicker = false
    @State private var showLink = false
    @State private var linkTitle = ""
    @State private var linkArtist = ""
    @State private var linkURL = ""
    @State private var toast = ""
    @State private var showToast = false

    var body: some View {
        Form {
            Section("音质选择") {
                Picker("在线播放音质", selection: Binding(
                    get: { player.qualityOriginal },
                    set: { player.setQuality(original: $0) })) {
                    Text("标准音质").tag(false)
                    Text("原音音质").tag(true)
                }
                .pickerStyle(.segmented)
                Text(player.qualityOriginal
                     ? "原音：优先播放原始文件（仅部分曲目支持，不支持时自动回落标准），更耗流量"
                     : "标准：流媒体转码，加载快、省流量")
                    .font(.caption).foregroundColor(.secondary)
            }
            Section {
                NavigationLink { WebDAVView() } label: {
                    Label("云盘 (WebDAV)", systemImage: "externaldrive.connected.to.line.below").foregroundColor(.pink)
                }
                Button {
                    Task {
                        let n = await player.importMusicLibrary()
                        if n < 0 { toast = "请在系统弹窗中允许访问媒体资料库" }
                        else { toast = "已导入音乐库 \(n) 首（DRM 曲目除外）" }
                        showToast = true
                    }
                } label: {
                    Label("从系统音乐库导入", systemImage: "music.note.house").foregroundColor(.pink)
                }
                Button { showPicker = true } label: {
                    Label("从文件导入", systemImage: "doc.badge.plus").foregroundColor(.pink)
                }
                Button { showLink = true } label: {
                    Label("从链接导入", systemImage: "link.badge.plus").foregroundColor(.pink)
                }
                Button {
                    player.exportSourcesToClipboard()
                    toast = "已导出 \(player.customSources.count) 条到剪贴板"
                    showToast = true
                } label: {
                    Label("导出音源到剪贴板", systemImage: "square.and.arrow.up")
                }
                Button {
                    let n = player.importSourcesFromClipboard()
                    toast = n > 0 ? "已导入 \(n) 条音源" : "剪贴板里没有可识别的音源"
                    showToast = true
                } label: {
                    Label("从剪贴板导入音源", systemImage: "square.and.arrow.down.on.clipboard").foregroundColor(.pink)
                }
            } header: {
                Text("自定义音源")
            } footer: {
                Text("仅支持你自己的本地音频文件或公开可直链访问的音频地址。脚本类音源及第三方平台登录不在支持范围。")
                    .font(.caption)
            }

            Section("已添加的音源（\(player.customSources.count)）") {
                if player.customSources.isEmpty {
                    Text("还没有添加自定义音源").foregroundColor(.secondary)
                }
                ForEach(player.customSources) { s in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.title).font(.body)
                        Text("\(s.artist) · \(s.isFile ? "本地文件" : "网络直链")")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .swipeActions {
                        Button(role: .destructive) { player.removeSource(s) } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }

            Section("杂项") {
                Toggle("深色模式", isOn: Binding(get: { player.darkMode }, set: { _ in player.toggleDark() }))
                HStack {
                    Image(systemName: "speaker.fill")
                    Slider(value: Binding(get: { player.volume }, set: { player.setVolume($0) }), in: 0...100)
                    Image(systemName: "speaker.wave.3.fill")
                }
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showPicker, allowedContentTypes: [.audio],
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                for u in urls {
                    let ok = u.startAccessingSecurityScopedResource()
                    defer { if ok { u.stopAccessingSecurityScopedResource() } }
                    player.addImportedFile(u, title: u.deletingPathExtension().lastPathComponent,
                                           artist: "本地文件")
                }
                toast = "已导入 \(urls.count) 个文件"
                showToast = true
            case .failure: break
            }
        }
        .alert("从链接导入", isPresented: $showLink) {
            TextField("歌曲标题", text: $linkTitle)
            TextField("艺术家（可选）", text: $linkArtist)
            TextField("音频直链 https://…", text: $linkURL)
            Button("取消", role: .cancel) {}
            Button("添加") {
                guard let u = URL(string: linkURL), (u.scheme == "https" || u.scheme == "http") else {
                    toast = "链接格式不正确"; showToast = true; return
                }
                player.addLinkSource(title: linkTitle.isEmpty ? "未命名" : linkTitle,
                                     artist: linkArtist.isEmpty ? "自定义" : linkArtist, url: u)
                linkTitle = ""; linkArtist = ""; linkURL = ""
                toast = "已添加"; showToast = true
            }
        } message: {
            Text("粘贴公开可直接播放的音频直链（mp3 / m4a）。")
        }
        .overlay(alignment: .bottom) {
            if showToast {
                Text(toast)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.ultraThinMaterial).clipShape(Capsule())
                    .padding(.bottom, 24)
                    .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { showToast = false } }
            }
        }
    }
}
