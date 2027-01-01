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

    private final class Drawing {
        let size: CGSize
        var task: Task<Void, Never>?

        init(size: CGSize) { self.size = size }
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
    @ObservationIgnored private var drawing: Drawing?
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

    /// One drawing for each size. Whoever asks for the size that is being drawn waits for it, also after leaving and coming back.
    /// - Parameter size: in pixels. Nil when no picture is needed or can be drawn. What is being drawn then is not used.
    func drawPicture(size: CGSize?) async {
        if drawing?.size != size {
            drawing?.task?.cancel()
            drawing = nil
        }
        guard let size, size != drawnSize else { return }
        let current = drawing ?? start(size)
        await current.task?.value
    }

    private func start(_ size: CGSize) -> Drawing {
        let new = Drawing(size: size)
        drawing = new
        // Not a part of the task that asks, because that one ends whenever the view is out of sight for a moment.
        new.task = Task { await finish(new) }
        return new
    }

    private func finish(_ current: Drawing) async {
        let result: Result<CGImage, any Error>
        do { result = .success(try await draw(current.size)) } catch { result = .failure(error) }
        // Another size may be needed by now.
        guard drawing === current else { return }
        drawing = nil
        switch result {
        case .success(let drawn):
            picture = drawn
            drawnSize = current.size
            skipTurn()
        case .failure:
            // An older picture or the turned scene stays. Without them there is nothing to show but the symbol.
            if picture == nil, !hasScene { hasFailed = true }
        }
    }
}
