import AVFoundation
import SwiftUI

/// One clip that repeats without a gap and without sound.
@MainActor
final class LoopingVideoPlayer {
    let player = AVQueuePlayer()
    private let looper: AVPlayerLooper
    private let asset: AVURLAsset

    init(url: URL) {
        asset = AVURLAsset(url: url)
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(asset: asset))
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        // Ambient sound mixes with other apps, so the user's music goes on. Failing here only risks a pause in it.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
    }

    var isPlaying: Bool {
        get { player.rate > 0 }
        set { newValue ? player.play() : player.pause() }
    }

    /// True when the file cannot be shown.
    func fails() async -> Bool {
        do {
            return try await !asset.load(.isPlayable)
        } catch {
            return !(error is CancellationError)
        }
    }

    func stop() {
        looper.disableLooping()
        player.pause()
        player.removeAllItems()
    }
}
