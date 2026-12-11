# 音乐盒（MusicApp）—— 仿 Apple Music 风格的 iPhone 音乐 App

一个用 SwiftUI 写的 iPhone 音乐播放器，界面风格参照 Apple Music：大标题导航、圆角封面、迷你播放条、全屏播放页、歌词逐行高亮。

## 功能

- **在线听歌**：接入 Jamendo 免费可商用曲库，搜索、热门推荐榜
- **歌词播放**：LRC 解析、逐行高亮、自动滚动居中
- **本地播放**：通过“文件”App 导入 mp3 / m4a 等音频并播放
- **收藏**：心形收藏，持久化保存
- **高级**：深色模式、音量调节、后台音频播放、上一首/下一首/队列

## 怎么拿到 IPA（GitHub 云端编译，无需 Mac）

> 本仓库没有预置 IPA，IPA 由 GitHub Actions 在云端编译生成。

1. 注册/登录 GitHub，点右上角 **New repository** 新建一个公开仓库（例如 `music-app`）。
2. 把本文件夹全部文件上传到仓库（网页端 Add file → Upload files，或用 git push）。
3. 仓库打开 **Actions** 标签，选择 **Build MusicApp IPA (Unsigned)** 工作流，点 **Run workflow**。
4. 等待约 2~5 分钟，绿色对勾后进入该次运行，底部 **Artifacts** 里下载 `MusicApp-unsigned`，解压得到 `MusicApp-unsigned.ipa`。

## 装到 iPhone

未签名 IPA 不能直接点装，需要侧载：

- 电脑装 **Sideloadly** 或 **AltStore**，iPhone 数据线连电脑；
- 用自己的 Apple ID 免费签名后安装；免费证书 7 天有效，到期重签即可。
- 已越狱或 TrollStore 环境可直接安装未签名 IPA。

## 目录结构

```
MusicApp/
├── project.yml                  # XcodeGen 工程定义
├── MusicApp/
│   ├── MusicAppApp.swift        # 入口
│   ├── Info.plist
│   ├── Models/Models.swift
│   ├── Services/
│   │   ├── JamendoSource.swift  # 在线音源
│   │   ├── AudioEngine.swift    # 播放器
│   │   └── LyricsParser.swift   # LRC 歌词
│   ├── ViewModels/PlayerViewModel.swift
│   └── Views/                   # 搜索/榜单/本地/我的/迷你条/全屏播放
└── .github/workflows/build-unsigned.yml
```

## 说明

在线音源为 Jamendo 公开接口（演示 client_id=demo，正式使用建议申请自己的 client_id）。本工程为学习/演示用途，不提供任何受版权保护的音源。
