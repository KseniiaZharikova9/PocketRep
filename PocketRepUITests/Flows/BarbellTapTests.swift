import XCTest

/// The still picture takes the place of the live barbell. Nobody should see the change.
@MainActor
final class BarbellTapTests: XCTestCase {
    private struct NoPixels: Error {}

    private static let places = ["today", "welcome"]
    private static let patience: TimeInterval = 60
    private static let bytesPerPixel = 4
    private static let colorsPerPixel = 3
    private static let bitsPerColor = 8
    /// Brighter than the background, from 0 to 255.
    private static let metalBrightness = 40
    /// The bar and the plates take more of the picture than this.
    private static let smallestShareOfMetal = 0.03
    /// On the metal, on average, from 0 to 255. Less is not visible.
    private static let largestDifference = 4.0

    @MainActor private struct Comparison {
        let sceneMetal: Double, pictureMetal: Double, difference: Double
        var isShown: Bool { min(sceneMetal, pictureMetal) >= smallestShareOfMetal }
        var isSame: Bool { isShown && difference <= largestDifference }
    }

    func testTheStillPictureLooksLikeTheScene() throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchEnvironment = [SampleKey.days.rawValue: "3", SampleKey.comparesBarbells.rawValue: "1"]
        app.launch()
        for place in Self.places {
            let scene = app.descendants(matching: .any)[ElementID.barbellScene(at: place).name].firstMatch
            let picture = app.descendants(matching: .any)[ElementID.barbellPicture(at: place).name].firstMatch
            XCTAssert(scene.waitForExistence(timeout: Self.patience) && picture.exists, place)
            // Both need a moment to be drawn.
            let end = Date.now.addingTimeInterval(Self.patience)
            var comparison = try compare(scene.screenshot(), picture.screenshot())
            while !comparison.isSame, Date.now < end { comparison = try compare(scene.screenshot(), picture.screenshot()) }
            XCTContext.runActivity(named: "\(place): \(comparison)") { _ in }
            XCTAssert(comparison.isShown, "\(place): \(comparison)")
            XCTAssertLessThanOrEqual(comparison.difference, Self.largestDifference, place)
        }
        let photo = XCTAttachment(screenshot: app.screenshot())
        photo.name = "barbell-scene-above-picture"
        photo.lifetime = .keepAlways
        add(photo)
    }

    private func compare(_ scene: XCUIScreenshot, _ picture: XCUIScreenshot) throws -> Comparison {
        let scene = try colors(scene), picture = try colors(picture)
        guard scene.count == picture.count, !scene.isEmpty else { throw NoPixels() }
        var sceneMetal = 0, pictureMetal = 0, metal = 0, difference = 0
        for index in scene.indices {
            let isInScene = scene[index] > Self.metalBrightness, isInPicture = picture[index] > Self.metalBrightness
            if isInScene { sceneMetal += 1 }
            if isInPicture { pictureMetal += 1 }
            guard isInScene || isInPicture else { continue }
            metal += 1
            difference += abs(Int(scene[index]) - Int(picture[index]))
        }
        return Comparison(
            sceneMetal: Double(sceneMetal) / Double(scene.count), pictureMetal: Double(pictureMetal) / Double(scene.count),
            difference: Double(difference) / Double(max(metal, 1)))
    }

    /// Red, green and blue of every pixel, one after the other.
    private func colors(_ screenshot: XCUIScreenshot) throws -> [UInt8] {
        guard let image = screenshot.image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw NoPixels() }
        let bytesPerRow = image.width * Self.bytesPerPixel
        var bytes = [UInt8](repeating: 0, count: bytesPerRow * image.height)
        let isDrawn = bytes.withUnsafeMutableBytes { buffer in
            guard
                let context = CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: Self.bitsPerColor,
                    bytesPerRow: bytesPerRow, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        guard isDrawn else { throw NoPixels() }
        return bytes.enumerated().compactMap { $0.offset % Self.bytesPerPixel < Self.colorsPerPixel ? $0.element : nil }
    }
}
