import AVFoundation
import Foundation

final class AudioEngine {
    let player = AVPlayer()
    private var timeObserver: Any?

    var onTick: ((TimeInterval) -> Void)?

    func play(_ url: URL) {
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        player.play()
        attachObserver()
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
