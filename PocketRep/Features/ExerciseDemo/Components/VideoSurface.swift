import AVFoundation
import SwiftUI

/// The whole picture, never cropped.
struct VideoSurface: UIViewRepresentable {
    let player: AVPlayer?

    final class PlayerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
    }

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.isUserInteractionEnabled = false
        update(view)
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) { update(view) }

    private func update(_ view: PlayerView) {
        guard let layer = view.layer as? AVPlayerLayer else { return }
        layer.videoGravity = .resizeAspect
        layer.player = player
    }
}
