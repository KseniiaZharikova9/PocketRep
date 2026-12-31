import CoreGraphics
import RealityKit

/// A dark studio with one large softbox at the side and a thin rim light, drawn as a panorama.
/// Metal shows only what it reflects, so this picture is what shapes the barbell.
enum StudioLight {
    struct NoImage: Error {}

    private struct Softbox {
        /// Fractions of the panorama's width and height.
        let center: CGPoint
        let size: CGSize
        let brightness: CGFloat
    }

    private static let imageWidth = 1024
    private static let imageHeight = 512
    private static let bitsPerColorComponent = 8
    /// How far the light stays full before it fades.
    private static let evenlyLitShareOfSoftbox: CGFloat = 0.35
    private static let ambient: CGFloat = 0.012
    private static let exposure: Float = 2.6
    private static let softboxes = [
        Softbox(center: CGPoint(x: 0.80, y: 0.58), size: CGSize(width: 0.20, height: 0.80), brightness: 1),
        Softbox(center: CGPoint(x: 0.60, y: 0.62), size: CGSize(width: 0.10, height: 0.60), brightness: 0.35),
        Softbox(center: CGPoint(x: 0.28, y: 0.60), size: CGSize(width: 0.06, height: 0.80), brightness: 0.8),
        Softbox(center: CGPoint(x: 0.50, y: 0.92), size: CGSize(width: 0.70, height: 0.20), brightness: 0.5),
    ]

    @MainActor
    static func component() async throws -> ImageBasedLightComponent {
        let environment = try await EnvironmentResource(equirectangular: panorama())
        return ImageBasedLightComponent(source: .single(environment), intensityExponent: exposure)
    }

    private static func panorama() throws -> CGImage {
        let space = CGColorSpaceCreateDeviceGray()
        guard
            let context = CGContext(
                data: nil, width: imageWidth, height: imageHeight, bitsPerComponent: bitsPerColorComponent, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { throw NoImage() }
        let canvas = CGSize(width: imageWidth, height: imageHeight)
        context.setFillColor(gray: ambient, alpha: 1)
        context.fill(CGRect(origin: .zero, size: canvas))
        for box in softboxes {
            let colors = [CGColor(gray: box.brightness, alpha: 1), CGColor(gray: box.brightness, alpha: 0)] as CFArray
            guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [evenlyLitShareOfSoftbox, 1]) else {
                throw NoImage()
            }
            context.saveGState()
            context.translateBy(x: box.center.x * canvas.width, y: box.center.y * canvas.height)
            context.scaleBy(x: box.size.width * canvas.width / 2, y: box.size.height * canvas.height / 2)
            context.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
            context.restoreGState()
        }
        guard let image = context.makeImage() else { throw NoImage() }
        return image
    }
}
