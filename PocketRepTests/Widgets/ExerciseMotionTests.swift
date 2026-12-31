import CoreText
import SwiftUI
import Testing
@testable import PocketRep

/// The moving pictures of the Lock Screen.
@MainActor
struct ExerciseMotionTests {
    private struct NoScene: Error {}

    private static let resources = ProjectFolder.widgets.appending(path: "Resources")

    private func motion(_ id: String) -> ExerciseMotion? {
        ExerciseMotion(contentsOf: Self.resources.appending(path: "ExerciseMotion/\(id).\(ExerciseMotion.fileExtension)"))
    }

    @Test func everyClipHasItsFrames() throws {
        for id in try ExerciseCatalog.test().exercises.map(\.id) where BundledExerciseDemos().demo(for: id) != nil {
            #expect(motion(id)?.frames.count == ExerciseMotion.frameCount, "Run Tools/make-exercise-motion.sh for \(id)")
        }
    }

    /// Draws the view every tenth of a second and compares it with the frames.
    @Test func theFramesFollowEachOther() async throws {
        CTFontManagerRegisterFontsForURL(Self.resources.appending(path: "MotionWindow.ttf") as CFURL, .process, nil)
        let motion = try #require(motion("bench-press"))
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { throw NoScene() }
        let window = UIWindow(windowScene: scene), size = CGSize(width: 111, height: 74)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = UIHostingController(rootView: ExerciseMotionView(motion: motion, isMoving: true).ignoresSafeArea())
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(1))
        let frames = motion.frames.map { pixels(UIImage(cgImage: $0), size) }
        var seen: [Int] = []
        for _ in 0..<70 {
            let picture = UIGraphicsImageRenderer(size: size).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
            }
            let shown = pixels(picture, size)
            let nearest = frames.indices.min { distance(frames[$0], shown) < distance(frames[$1], shown) }
            seen.append(try #require(nearest))
            try await Task.sleep(for: .milliseconds(100))
        }
        print("MOTION", seen)
        #expect(Set(seen).count >= ExerciseMotion.frameCount / 2, "\(seen)")
    }

    private func pixels(_ image: UIImage, _ size: CGSize) -> [UInt8] {
        let width = Int(size.width), height = Int(size.height)
        var bytes = [UInt8](repeating: 0, count: width * height)
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            if let image = image.cgImage { context?.draw(image, in: CGRect(origin: .zero, size: size)) }
        }
        return bytes
    }

    private func distance(_ one: [UInt8], _ other: [UInt8]) -> Int { zip(one, other).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) } }
}
