import CoreGraphics
import Foundation
import ImageIO

/// The frames of one exercise, cut from one picture that holds all of them.
/// `Tools/make-exercise-motion.sh` makes these pictures from the clips of the app.
struct ExerciseMotion {
    static let frameCount = 20
    static let framesPerRow = 5
    static let fileExtension = "heic"

    let frames: [CGImage]

    /// Nil when there is no picture for this exercise.
    init?(exerciseID: String) {
        guard let url = Bundle.main.url(forResource: exerciseID, withExtension: Self.fileExtension) else { return nil }
        self.init(contentsOf: url)
    }

    init?(contentsOf url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let width = sheet.width / Self.framesPerRow, height = sheet.height / (Self.frameCount / Self.framesPerRow)
        frames = (0..<Self.frameCount).compactMap { frame in
            let (row, column) = frame.quotientAndRemainder(dividingBy: Self.framesPerRow)
            return sheet.cropping(to: CGRect(x: column * width, y: row * height, width: width, height: height))
        }
        guard frames.count == Self.frameCount else { return nil }
    }
}
