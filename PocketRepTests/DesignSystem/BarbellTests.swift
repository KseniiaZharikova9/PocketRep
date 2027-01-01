import RealityKit
import SwiftUI
import Testing
@testable import PocketRep

extension OneAtATime {
    /// The barbell on a real screen: when the scene goes, and when a picture is drawn.
    @MainActor
    struct BarbellTests {
        private struct NoScene: Error {}
        private struct CannotDraw: Error {}

        /// Counts the pictures and draws them for real.
        @MainActor private final class CountingArtist {
            private(set) var sizes: [CGSize] = []

            func draw(_ size: CGSize) async throws -> CGImage {
                sizes.append(size)
                return try await BarbellPicture.draw(size: size)
            }
        }

        /// Draws nothing until the test says so.
        @MainActor private final class WaitingArtist {
            private(set) var sizes: [CGSize] = []
            private var drawings: [CheckedContinuation<CGImage, Never>] = []

            func draw(_ size: CGSize) async throws -> CGImage {
                sizes.append(size)
                return await withCheckedContinuation { drawings.append($0) }
            }

            /// - Parameter number: in the order of the sizes.
            func finish(_ number: Int, with picture: CGImage) { drawings[number].resume(returning: picture) }
        }

        private static let size = CGSize(width: 300, height: 130)
        private static let otherSize = CGSize(width: 300, height: 200)
        /// A busy computer needs long for the first picture.
        private static let patience = Duration.seconds(60)
        private static let pause = Duration.milliseconds(20)
        private static let pixelsPerPoint: CGFloat = 2

        private func wait(until isTrue: () -> Bool, _ what: Comment) async throws {
            let end = ContinuousClock.now + Self.patience
            while !isTrue(), ContinuousClock.now < end { try await Task.sleep(for: Self.pause) }
            try #require(isTrue(), what)
        }

        private func barbell(_ stage: BarbellStage, size: CGSize = Self.size, reducesMotion: Bool = false) -> AnyView {
            AnyView(
                BarbellView(stage: stage).frame(width: size.width, height: size.height)
                    .environment(\.scenePhase, .active).environment(\.displayScale, Self.pixelsPerPoint)
                    .environment(\._accessibilityReduceMotion, reducesMotion))
        }

        private func emptyPicture() throws -> CGImage {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return try #require(UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1), format: format).image { _ in }.cgImage)
        }

        /// Returns when the stage knows the size, not when the picture is drawn.
        private func ask(_ stage: BarbellStage, for size: CGSize?) async throws -> Task<Void, Never> {
            var isAsked = false
            let task = Task {
                isAsked = true
                await stage.drawPicture(size: size)
            }
            try await wait(until: { isAsked }, "the stage is asked")
            return task
        }

        /// Shows the view on the phone for as long as `look` takes.
        private func show(_ view: AnyView, _ look: (UIHostingController<AnyView>) async throws -> Void) async throws {
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { throw NoScene() }
            let window = UIWindow(windowScene: scene), host = UIHostingController(rootView: view)
            window.rootViewController = host
            window.makeKeyAndVisible()
            defer { window.isHidden = true }
            try await look(host)
        }

        @Test func afterTheTurnTheSceneIsGone() async throws {
            let artist = CountingArtist(), stage = BarbellStage(draw: artist.draw)
            try await show(barbell(stage)) { _ in
                try await wait(until: { stage.turningBarbell != nil }, "the turn starts")
                #expect(stage.picture == nil && artist.sizes.isEmpty)
                try await wait(until: { stage.picture != nil }, "the picture comes")
                #expect(stage.hasTurned && !stage.hasScene)
                try await wait(until: { stage.turningBarbell == nil }, "the scene goes")
                #expect(artist.sizes.count == 1, "drawn: \(artist.sizes)")
            }
        }

        @Test func withReducedMotionNothingTurns() async throws {
            let stage = BarbellStage()
            try await show(barbell(stage, reducesMotion: true)) { _ in
                try await wait(until: { stage.picture != nil }, "the picture comes")
                #expect(stage.turningBarbell == nil && !stage.hasTurned && !stage.hasScene)
            }
        }

        @Test func leavingDuringTheTurnEndsIt() async throws {
            let artist = CountingArtist(), stage = BarbellStage(draw: artist.draw)
            try await show(barbell(stage)) { host in
                try await wait(until: { stage.turningBarbell != nil }, "the turn starts")
                host.rootView = AnyView(Color.clear)
                try await wait(until: { stage.turningBarbell == nil }, "the scene goes")
                #expect(!stage.hasScene && artist.sizes.isEmpty)
                host.rootView = barbell(stage)
                try await wait(until: { stage.picture != nil }, "the picture comes")
                #expect(stage.turningBarbell == nil)
                #expect(artist.sizes.count == 1, "drawn: \(artist.sizes)")
            }
        }

        @Test func thePictureIsDrawnAgainOnlyForAnotherSize() async throws {
            let artist = CountingArtist(), stage = BarbellStage(hasScene: false, draw: artist.draw)
            let first = CGSize(width: Self.size.width * Self.pixelsPerPoint, height: Self.size.height * Self.pixelsPerPoint)
            let second = CGSize(width: Self.otherSize.width * Self.pixelsPerPoint, height: Self.otherSize.height * Self.pixelsPerPoint)
            await stage.drawPicture(size: first)
            await stage.drawPicture(size: first)
            #expect(artist.sizes == [first], "drawn: \(artist.sizes)")
            try await show(barbell(stage, size: Self.otherSize)) { _ in
                try await wait(until: { stage.picture?.height == Int(second.height) }, "a picture of the new size comes")
                #expect(artist.sizes == [first, second], "drawn: \(artist.sizes)")
            }
        }

        @Test func comingBackDuringTheDrawingStartsNoOther() async throws {
            let artist = WaitingArtist(), stage = BarbellStage(hasScene: false, draw: artist.draw), picture = try emptyPicture()
            let left = try await ask(stage, for: Self.size)
            try await wait(until: { artist.sizes.count == 1 }, "the drawing starts")
            left.cancel()
            let back = try await ask(stage, for: Self.size)
            artist.finish(0, with: picture)
            await back.value
            #expect(stage.picture === picture)
            #expect(artist.sizes == [Self.size], "drawn: \(artist.sizes)")
        }

        @Test func aPictureOfAnOldSizeIsNotShown() async throws {
            let artist = WaitingArtist(), stage = BarbellStage(hasScene: false, draw: artist.draw)
            let old = try emptyPicture(), new = try emptyPicture()
            let before = try await ask(stage, for: Self.size)
            try await wait(until: { artist.sizes.count == 1 }, "the first drawing starts")
            let after = try await ask(stage, for: Self.otherSize)
            try await wait(until: { artist.sizes.count == 2 }, "the second drawing starts")
            artist.finish(1, with: new)
            await after.value
            #expect(stage.picture === new)
            artist.finish(0, with: old)
            await before.value
            #expect(stage.picture === new)
            #expect(artist.sizes == [Self.size, Self.otherSize], "drawn: \(artist.sizes)")
        }

        /// In the background the phone draws nothing, so what was begun there may be empty.
        @Test func aPictureBegunBeforeTheBackgroundIsDrawnAgain() async throws {
            let artist = WaitingArtist(), stage = BarbellStage(hasScene: false, draw: artist.draw)
            let begun = try emptyPicture(), whole = try emptyPicture()
            let before = try await ask(stage, for: Self.size)
            try await wait(until: { artist.sizes.count == 1 }, "the first drawing starts")
            await stage.drawPicture(size: nil)
            artist.finish(0, with: begun)
            await before.value
            #expect(stage.picture == nil && !stage.hasFailed)
            let after = try await ask(stage, for: Self.size)
            try await wait(until: { artist.sizes.count == 2 }, "the second drawing starts")
            artist.finish(1, with: whole)
            await after.value
            #expect(stage.picture === whole)
        }

        @Test func thePictureShowsTheBarbellAndNothingBehindIt() async throws {
            let picture = try await BarbellPicture.draw(size: Self.size)
            let data = try #require(picture.dataProvider?.data as Data?)
            // Blue, green, red and opacity.
            func opacity(x: Int, y: Int) -> UInt8 { data[y * picture.bytesPerRow + x * 4 + 3] }
            #expect(opacity(x: 0, y: 0) == 0 && opacity(x: picture.width - 1, y: picture.height - 1) == 0)
            #expect(opacity(x: picture.width / 2, y: picture.height / 2) == .max)
        }

        @Test func withoutAPictureTheTurnedSceneStays() async {
            let stage = BarbellStage { _ in throw CannotDraw() }
            await stage.drawPicture(size: Self.size)
            #expect(stage.hasScene && !stage.hasFailed)
        }

        @Test func withoutAPictureAndASceneThereIsTheSymbol() async {
            let stage = BarbellStage(hasScene: false) { _ in throw CannotDraw() }
            await stage.drawPicture(size: Self.size)
            #expect(stage.hasFailed)
            let broken = BarbellStage()
            broken.sceneFailed()
            #expect(broken.hasFailed)
        }

        @Test func aSceneThatWasLeftHasNotFailed() {
            let stage = BarbellStage()
            stage.skipTurn()
            stage.sceneFailed()
            #expect(!stage.hasFailed)
        }
    }
}
