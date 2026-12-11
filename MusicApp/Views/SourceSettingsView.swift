import SwiftUI
import UniformTypeIdentifiers

/// 自定义音源设置页：从文件导入 / 从链接导入 / 导出到剪贴板 / 从剪贴板导入
struct SourceSettingsView: View {
    @EnvironmentObject var player: PlayerViewModel
    @State private var showPicker = false
    @State private var showJSPicker = false
    @State private var showJSPaste = false
    @State private var showImportMenu = false
    @State private var jsText = ""
    @State private var showLink = false
    @State private var linkTitle = ""
    @State private var linkArtist = ""
    @State private var linkURL = ""
    @State private var toast = ""
    @State private var showToast = false

    var body: some View {
        Form {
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
                Button { showImportMenu = true } label: {
                    VStack(alignment: .leading) {
                        Label("音源导入", systemImage: "square.and.arrow.down").foregroundColor(.pink)
                        Text(JSSourceEngine.shared.scriptName.map { "已加载脚本：\($0)" } ?? "音频文件 / JS 脚本 / 粘贴源码")
                            .font(.caption).foregroundColor(.secondary)
                    }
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
                Text("本地音频文件、公开直链，或通过内置 JS 引擎加载 .js 音源脚本；第三方平台登录不在支持范围。")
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
        .confirmationDialog("音源导入", isPresented: $showImportMenu, titleVisibility: .visible) {
            Button("选择音频文件") { showPicker = true }
            Button("选择 JS 脚本文件") { showJSPicker = true }
            Button("粘贴 JS 源码") { showJSPaste = true }
            Button("取消", role: .cancel) {}
        }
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
        .fileImporter(isPresented: $showJSPicker,
                      allowedContentTypes: [UTType(filenameExtension: "js") ?? .sourceCode,
                                            .sourceCode, .text, .plainText, .json, .data, .item],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let u = urls.first else { break }
                let ok = u.startAccessingSecurityScopedResource()
                defer { if ok { u.stopAccessingSecurityScopedResource() } }
                do {
                    let text = try String(contentsOf: u, encoding: .utf8)
                    if let err = JSSourceEngine.shared.load(script: text, name: u.deletingPathExtension().lastPathComponent) {
                        toast = "脚本加载失败：\(err)"
                    } else {
                        let srcs = JSSourceEngine.shared.declaredSources.map { $0.key }.joined(separator: "/")
                        toast = JSSourceEngine.shared.hasSearch
                            ? "已加载（含搜索）：\(srcs)"
                            : "已加载：\(srcs.isEmpty ? "无音源声明" : srcs)（仅取链，无搜索）"
                    }
                } catch {
                    toast = "无法读取脚本文件"
                }
                showToast = true
            case .failure: break
            }
        }
        .sheet(isPresented: $showJSPaste) {
            NavigationStack {
                TextEditor(text: $jsText)
                    .font(.system(.footnote, design: .monospaced))
                    .padding(8)
                    .navigationTitle("粘贴 JS 源码")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("取消") { showJSPaste = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("加载") {
                                if jsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    toast = "请先粘贴脚本代码"
                                } else if let err = JSSourceEngine.shared.load(script: jsText, name: "粘贴脚本") {
                                    toast = "脚本加载失败：\(err)"
                                } else {
                                    let srcs = JSSourceEngine.shared.declaredSources.map { $0.key }.joined(separator: "/")
                                    toast = JSSourceEngine.shared.hasSearch
                                        ? "已加载（含搜索）：\(srcs)"
                                        : "已加载：\(srcs.isEmpty ? "无音源声明" : srcs)（仅取链，无搜索）"
                                }
                                showToast = true
                                showJSPaste = false
                            }
                        }
                    }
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
