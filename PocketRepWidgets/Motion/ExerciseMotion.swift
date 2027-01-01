import CoreGraphics
import Foundation
import ImageIO

/// The frames of one exercise, cut from one picture that holds all of them.
/// `Tools/make-exercise-motion.sh` makes these pictures from the clips of the app.
struct ExerciseMotion {
    static let frameCount = 20
    static let framesPerRow = 5
    /// Not HEIC: it needs the video decoder, which an iPhone denies to widgets. The card then stays empty, but not in the simulator.
    static let fileExtension = "jpg"

    private static let bitsPerPixel = 8
    /// The Lock Screen and the Dynamic Island show the same exercise, so they share its frames.
    @MainActor private static var latest: (exerciseID: String, motion: ExerciseMotion)?

    let frames: [CGImage]

    /// Nil when there is no picture for this exercise.
    @MainActor static func of(_ exerciseID: String) -> ExerciseMotion? {
        if let latest, latest.exerciseID == exerciseID { return latest.motion }
        // First, so two exercises are never in memory together.
        latest = nil
        guard let motion = ExerciseMotion(exerciseID: exerciseID) else { return nil }
        latest = (exerciseID, motion)
        return motion
    }

    private init?(exerciseID: String) {
        guard let url = Bundle.main.url(forResource: exerciseID, withExtension: Self.fileExtension) else { return nil }
        self.init(contentsOf: url)
    }

    /// Opens the picture once and in grey, because iOS gives a widget little memory.
    /// The device grey keeps the values of the clip, so the picture stays as dark as the card.
    init?(contentsOf url: URL) {
        let withoutCache = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, withoutCache),
            let picture = CGImageSourceCreateImageAtIndex(source, 0, withoutCache),
            let canvas = CGContext(
                data: nil, width: picture.width, height: picture.height, bitsPerComponent: Self.bitsPerPixel, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        canvas.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        guard let sheet = canvas.makeImage() else { return nil }
        let width = sheet.width / Self.framesPerRow, height = sheet.height / (Self.frameCount / Self.framesPerRow)
        frames = (0..<Self.frameCount).compactMap { frame in
            let (row, column) = frame.quotientAndRemainder(dividingBy: Self.framesPerRow)
            return sheet.cropping(to: CGRect(x: column * width, y: row * height, width: width, height: height))
        }
        guard frames.count == Self.frameCount else { return nil }
    }
}
