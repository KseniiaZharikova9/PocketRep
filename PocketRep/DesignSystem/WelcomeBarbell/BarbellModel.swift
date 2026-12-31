import CoreGraphics
import RealityKit

/// The loaded end of a barbell, built from turned parts. Sizes are in metres, close to real equipment.
enum BarbellModel {
    private struct Plate {
        let radius: Float
        let thickness: Float
    }

    private enum Size {
        static let plates = [
            Plate(radius: 0.225, thickness: 0.052), Plate(radius: 0.225, thickness: 0.044),
            Plate(radius: 0.195, thickness: 0.036), Plate(radius: 0.150, thickness: 0.030),
        ]
        static let gapBetweenPlates: Float = 0.004
        static let hubRadius: Float = 0.040
        static let bevelRadius: Float = 0.007
        static let sleeveRadius: Float = 0.025
        static let sleeveBeyondPlates: Float = 0.13
        static let shaftRadius: Float = 0.014
        static let shaftLength: Float = 4
        static let collarRadius: Float = 0.038
        static let collarWidth: Float = 0.026
        static let clampWidth: Float = 0.034
        static let hubRimShare: Float = 1.35
        static let rimShareOfRadius: Float = 0.80
        static let dishShareOfThickness: Float = 0.45
        static let largestBevelShareOfRod: Float = 1 / 3
        static let segmentsPerRoundedEdge = 8
    }

    @MainActor private enum Finish {
        static let iron = material(white: 0.52, roughness: 0.38)
        static let steel = material(white: 0.90, roughness: 0.24)

        private static func material(white: CGFloat, roughness: Float) -> PhysicallyBasedMaterial {
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: .init(white: white, alpha: 1))
            material.metallic = 1.0
            material.roughness = .init(floatLiteral: roughness)
            return material
        }
    }

    /// The bar lies on the x axis. Its loaded end points to positive x and the plates are around the origin.
    @MainActor
    static func make() throws -> Entity {
        let barbell = Entity()
        let total = Size.plates.reduce(0) { $0 + $1.thickness + Size.gapBetweenPlates }
        var left = -total / 2

        func add(_ profile: [SIMD2<Float>], at x: Float, _ material: PhysicallyBasedMaterial) throws {
            let part = ModelEntity(mesh: try RotatedProfileMesh.generate(profile: profile), materials: [material])
            part.position.x = x
            barbell.addChild(part)
        }

        try add(rod(radius: Size.shaftRadius, length: Size.shaftLength), at: left - Size.shaftLength / 2, Finish.steel)
        try add(rod(radius: Size.collarRadius, length: Size.collarWidth), at: left - Size.collarWidth / 2, Finish.steel)
        try add(
            rod(radius: Size.sleeveRadius, length: total + Size.sleeveBeyondPlates), at: left + (total + Size.sleeveBeyondPlates) / 2,
            Finish.steel)
        for plate in Size.plates {
            try add(disc(plate), at: left + plate.thickness / 2, Finish.iron)
            left += plate.thickness + Size.gapBetweenPlates
        }
        try add(rod(radius: Size.collarRadius, length: Size.clampWidth), at: left + Size.clampWidth / 2, Finish.steel)
        return barbell
    }

    private static func rod(radius: Float, length: Float) -> [SIMD2<Float>] {
        let half = length / 2
        let bevel = min(Size.bevelRadius, radius * Size.largestBevelShareOfRod)
        return [[-half, 0], [-half, radius - bevel]]
            + arc(center: [-half + bevel, radius - bevel], radius: bevel, from: .pi)
            + arc(center: [half - bevel, radius - bevel], radius: bevel, from: .pi / 2)
            + [[half, 0]]
    }

    /// A plate with a raised rim, a dished face and a raised hub.
    private static func disc(_ plate: Plate) -> [SIMD2<Float>] {
        let half = plate.thickness / 2
        let dish = half * Size.dishShareOfThickness
        let rim = plate.radius * Size.rimShareOfRadius
        let hub = Size.hubRadius * Size.hubRimShare
        let face: [SIMD2<Float>] = [
            [half, Size.sleeveRadius], [half, hub], [dish, hub + (half - dish)], [dish, rim - (half - dish)], [half, rim],
        ]
        let left = face.map { SIMD2(-$0.x, $0.y) }
        return left
            + arc(center: [-half + Size.bevelRadius, plate.radius - Size.bevelRadius], radius: Size.bevelRadius, from: .pi)
            + arc(center: [half - Size.bevelRadius, plate.radius - Size.bevelRadius], radius: Size.bevelRadius, from: .pi / 2)
            + face.reversed()
    }

    /// A quarter turn, clockwise, that rounds an outer edge.
    private static func arc(center: SIMD2<Float>, radius: Float, from start: Float) -> [SIMD2<Float>] {
        return (0...Size.segmentsPerRoundedEdge).map { step in
            let angle = start - Float(step) / Float(Size.segmentsPerRoundedEdge) * .pi / 2
            return center + radius * SIMD2(cos(angle), sin(angle))
        }
    }
}
