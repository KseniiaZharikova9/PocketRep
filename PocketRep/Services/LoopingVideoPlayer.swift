import AVFoundation
import SwiftUI

/// One clip that repeats without a gap and without sound.
@MainActor
final class LoopingVideoPlayer {
    struct NotPlayable: Error {}

    let player = AVQueuePlayer()
    private let looper: AVPlayerLooper

    private init(asset: AVURLAsset) {
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(asset: asset))
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
    }

    /// The file is read and the sound is set up away from the main actor, so a screen that opens does not wait for its clips.
    static func load(_ url: URL) async throws -> LoopingVideoPlayer { LoopingVideoPlayer(asset: try await playableAsset(at: url)) }

    @concurrent private static func playableAsset(at url: URL) async throws -> AVURLAsset {
        let asset = AVURLAsset(url: url)
        let (isPlayable, _, _) = try await asset.load(.isPlayable, .duration, .tracks)
        guard isPlayable else { throw NotPlayable() }
        // Ambient sound mixes with other apps, so the user's music goes on. Failing here only risks a pause in it.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        return asset
    }

    var isPlaying: Bool {
        get { player.rate > 0 }
        set { newValue ? player.play() : player.pause() }
    }

    func stop() {
        looper.disableLooping()
        player.pause()
        player.removeAllItems()
    }
}
