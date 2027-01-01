import RealityKit
import SwiftUI

/// The barbell as decoration. It turns into place once. After that it is a still picture, which costs nothing while the screen scrolls.
struct BarbellView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.scenePhase) private var scenePhase
    @State private var stage: BarbellStage
    @State private var size = CGSize.zero

    init(stage: BarbellStage = BarbellStage()) { _stage = State(initialValue: stage) }

    /// In pixels. Nil while no picture is needed, and in the background, where nothing can be drawn.
    private var pictureSize: CGSize? {
        let pixels = CGSize(width: (size.width * displayScale).rounded(), height: (size.height * displayScale).rounded())
        let canDraw = pixels.width > 0 && pixels.height > 0 && scenePhase != .background
        return canDraw && stage.needsPicture ? pixels : nil
    }

    var body: some View {
        // One view around all stages, so that going from one to the next is not taken for leaving the screen.
        ZStack { content }
            .onGeometryChange(for: CGSize.self) {
                $0.size
            } action: {
                size = $0
            }
            .onChange(of: reduceMotion, initial: true) { if reduceMotion { stage.skipTurn() } }
            .onDisappear { stage.skipTurn() }
            .task(id: pictureSize) { if let pictureSize { await stage.drawPicture(size: pictureSize) } }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    @ViewBuilder private var content: some View {
        switch stage.content {
        case .turningScene:
            if reduceMotion { Color.clear } else { turningScene }
        case .picture(let picture): Image(decorative: picture, scale: displayScale).resizable()
        case .nothingYet: Color.clear
        case .symbol:
            Image(systemName: Icon.barbell)
                .resizable()
                .scaledToFit()
                .padding(Spacing.section)
                .foregroundStyle(LinearGradient(colors: [Color.accentColor, Palette.control], startPoint: .top, endPoint: .bottom))
        }
    }

    private var turningScene: some View {
        RealityView { content in
            content.camera = .virtual
            do {
                let scene = try await BarbellScene(pose: .first)
                scene.entities.forEach(content.add)
                stage.turn(scene) { onEnd in
                    content.subscribe(to: AnimationEvents.PlaybackCompleted.self, on: scene.barbell) { _ in onEnd() }
                }
            } catch {
                stage.sceneFailed()
            }
        }
    }
}
