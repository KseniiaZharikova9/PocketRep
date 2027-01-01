import XCTest

/// The still picture takes the place of the live barbell. Nobody should see the change.
@MainActor
final class BarbellTapTests: XCTestCase {
    private struct NoPixels: Error {}

    private static let placesOnOnePage = ["today", "welcomeLargestText"]
    private static let largePlace = "welcome"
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
        var isStill: Bool { isShown && difference == 0 }
        var isSame: Bool { isShown && difference <= largestDifference }
    }

    func testTheStillPictureLooksLikeTheScene() throws {
        continueAfterFailure = true
        let app = open(.sceneAbovePicture)
        for place in Self.placesOnOnePage {
            let scene = element(.barbellScene(at: place), in: app), picture = element(.barbellPicture(at: place), in: app)
            try expectSame(place) { try compare(scene.screenshot(), picture.screenshot()) }
        }
        keep(app.screenshot(), "barbell-scene-above-picture")
    }

    /// The height of Welcome at the usual text sizes.
    func testTheLargeStillPictureLooksLikeTheScene() throws {
        continueAfterFailure = true
        let scene = try shownBarbell(.largeScene, .barbellScene(at: Self.largePlace))
        keep(scene, "barbell-large-scene")
        let app = open(.largePicture), picture = element(.barbellPicture(at: Self.largePlace), in: app)
        try expectSame(Self.largePlace) { try compare(scene, picture.screenshot()) }
        keep(picture.screenshot(), "barbell-large-picture")
    }

    private func open(_ page: BarbellPage) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = [SampleKey.days.rawValue: "3", SampleKey.comparesBarbells.rawValue: page.rawValue]
        app.launch()
        return app
    }

    private func element(_ id: ElementID, in app: XCUIApplication) -> XCUIElement {
        let element = app.descendants(matching: .any)[id.name].firstMatch
        XCTAssert(element.waitForExistence(timeout: Self.patience), id.name)
        return element
    }

    /// Waits until the barbell is there and two pictures in a row are the same.
    private func shownBarbell(_ page: BarbellPage, _ id: ElementID) throws -> XCUIScreenshot {
        let barbell = element(id, in: open(page)), end = Date.now.addingTimeInterval(Self.patience)
        var before = barbell.screenshot(), now = barbell.screenshot()
        while try !compare(before, now).isStill, Date.now < end { (before, now) = (now, barbell.screenshot()) }
        XCTAssert(try compare(before, now).isStill, id.name)
        return now
    }

    /// The barbells need a moment to be drawn.
    private func expectSame(_ place: String, _ compare: () throws -> Comparison) throws {
        let end = Date.now.addingTimeInterval(Self.patience)
        var comparison = try compare()
        while !comparison.isSame, Date.now < end { comparison = try compare() }
        XCTContext.runActivity(named: "\(place): \(comparison)") { _ in }
        XCTAssert(comparison.isShown, "\(place): \(comparison)")
        XCTAssertLessThanOrEqual(comparison.difference, Self.largestDifference, place)
    }

    private func keep(_ screenshot: XCUIScreenshot, _ name: String) {
        let photo = XCTAttachment(screenshot: screenshot)
        photo.name = name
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
