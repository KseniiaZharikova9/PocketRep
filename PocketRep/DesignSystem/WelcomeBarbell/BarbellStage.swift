import CoreGraphics
import Observation
import RealityKit

/// Decides what the barbell is at the moment: a scene that turns, a still picture of it, or a symbol when neither can be drawn.
@MainActor
@Observable
final class BarbellStage {
    typealias Draw = @MainActor (CGSize) async throws -> CGImage

    enum Content {
        case turningScene
        case picture(CGImage)
        /// The picture is being drawn and there is no scene to look at meanwhile.
        case nothingYet
        case symbol
    }

    private(set) var picture: CGImage?
    /// The scene stays until the picture takes its place. Once it was left, it does not come back.
    private(set) var hasScene: Bool
    private(set) var hasTurned = false
    private(set) var hasFailed = false
    /// Nil as soon as the scene is gone.
    @ObservationIgnored private(set) weak var turningBarbell: Entity?
    @ObservationIgnored private var turnEnd: EventSubscription?
    @ObservationIgnored private var drawnSize: CGSize?
    @ObservationIgnored private let draw: Draw

    init(hasScene: Bool = true, draw: @escaping Draw = BarbellPicture.draw) {
        self.hasScene = hasScene
        self.draw = draw
    }

    var needsPicture: Bool { hasTurned || !hasScene }

    var content: Content {
        if hasFailed { return .symbol }
        if let picture { return .picture(picture) }
        return hasScene ? .turningScene : .nothingYet
    }

    func turn(_ scene: BarbellScene, subscribe: (_ onEnd: @escaping @MainActor () -> Void) -> EventSubscription) {
        // It can be left while it loads.
        guard hasScene else { return }
        turningBarbell = scene.barbell
        turnEnd = subscribe { [weak self] in self?.hasTurned = true }
        scene.turnIntoPlace()
    }

    /// A scene that was left while it loaded has not failed.
    func sceneFailed() {
        if hasScene, picture == nil { hasFailed = true }
    }

    /// Nobody sees the turn any more, or nobody wants to. What comes next is the picture.
    func skipTurn() {
        hasScene = false
        turnEnd = nil
    }

    /// - Parameter size: in pixels.
    func drawPicture(size: CGSize) async {
        guard size != drawnSize else { return }
        do {
            let drawn = try await draw(size)
            guard !Task.isCancelled else { return }
            picture = drawn
            drawnSize = size
            skipTurn()
        } catch {
            // An older picture or the turned scene stays. Without them there is nothing to show but the symbol.
            if !Task.isCancelled, picture == nil, !hasScene { hasFailed = true }
        }
    }
}
