import CoreGraphics
import Metal
import RealityKit

/// Draws the barbell once, in its final place. A live scene would be worked out for every frame, even while nothing in it moves.
@MainActor
enum BarbellPicture {
    struct NoPicture: Error {}

    private static let bytesPerPixel = 4
    private static let bitsPerColorComponent = 8

    /// - Parameter size: in pixels.
    static func draw(size: CGSize) async throws -> CGImage {
        let scene = try await BarbellScene(pose: .final)
        let texture = try makeTexture(size: size)
        let renderer = try RealityRenderer()
        renderer.entities.append(contentsOf: scene.entities)
        renderer.activeCamera = scene.camera
        renderer.cameraSettings.colorBackground = .outputTexture()
        renderer.cameraSettings.antialiasing = .multisample4X
        let output = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: texture))
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            do {
                try renderer.updateAndRender(deltaTime: 0, cameraOutput: output, onComplete: { _ in continuation.resume() })
            } catch {
                continuation.resume(throwing: error)
            }
        }
        return try image(of: texture)
    }

    private static func makeTexture(size: CGSize) throws -> any MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm_srgb, width: Int(size.width), height: Int(size.height), mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = MTLCreateSystemDefaultDevice()?.makeTexture(descriptor: descriptor) else { throw NoPicture() }
        return texture
    }

    private static func image(of texture: any MTLTexture) throws -> CGImage {
        let bytesPerRow = texture.width * bytesPerPixel
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: texture.width, height: texture.height, bitsPerComponent: bitsPerColorComponent, bytesPerRow: bytesPerRow,
                space: space, bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue),
            let pixels = context.data
        else { throw NoPicture() }
        texture.getBytes(pixels, bytesPerRow: bytesPerRow, from: MTLRegionMake2D(0, 0, texture.width, texture.height), mipmapLevel: 0)
        guard let image = context.makeImage() else { throw NoPicture() }
        return image
    }
}
