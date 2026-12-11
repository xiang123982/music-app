import AVFoundation
import Foundation

final class AudioEngine {
    let player = AVPlayer()
    private var timeObserver: Any?

    var onTick: ((TimeInterval) -> Void)?
    /// 播放出错（网络中断/流失效）回调一次，便于上层重试
    var onFailure: (() -> Void)?
    private var failedURL: URL?

    func play(_ url: URL) {
        // 缓冲优化：等待足够数据再播放，减少卡顿
        player.automaticallyWaitsToMinimizeStalling = true
        player.currentItem?.cancelPendingSeeks()
        let item = AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = 12
        failedURL = url
        // 监听播放失败
        NotificationCenter.default.addObserver(
            self, selector: #selector(itemFailed(_:)),
            name: AVPlayerItem.failedToPlayToEndTimeNotification, object: item)
        player.replaceCurrentItem(with: item)
        player.play()
        attachObserver()
    }

    @objc private func itemFailed(_ n: Notification) {
        onFailure?()
    }

    func retry() {
        guard let url = failedURL else { return }
        let item = AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = 12
        player.replaceCurrentItem(with: item)
        player.play()
    }

    func pause() { player.pause() }
    func resume() { player.play() }

    func seek(to seconds: TimeInterval) {
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
    }

    var currentTime: TimeInterval {
        CMTimeGetSeconds(player.currentTime())
    }

    var duration: TimeInterval {
        guard let d = player.currentItem?.duration else { return 0 }
        return CMTimeGetSeconds(d).isFinite ? CMTimeGetSeconds(d) : 0
    }

    /// 0~100 音量
    func setVolume(_ v: Float) { player.volume = max(0, min(1, v / 100)) }

    private func attachObserver() {
        if timeObserver != nil { return }
        let t = CMTime(value: 1, timescale: 10)
        timeObserver = player.addPeriodicTimeObserver(forInterval: t, queue: .main) { [weak self] time in
            guard let self else { return }
            self.onTick?(CMTimeGetSeconds(time))
        }
    }

    deinit {
        if timeObserver != nil { player.removeTimeObserver(timeObserver!) }
    }
}
