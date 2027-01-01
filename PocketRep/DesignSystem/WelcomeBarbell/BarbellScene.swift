import RealityKit
import SwiftUI

/// The barbell in its light, with the camera in front of it. The moving view and the still picture both show this scene.
@MainActor
struct BarbellScene {
    /// How far the barbell is turned away from the camera.
    enum Pose: Double {
        case first = -58
        case final = -32

        fileprivate var rotation: simd_quatf { simd_quatf(angle: Float(Angle(degrees: rawValue).radians), axis: [0, 1, 0]) }
    }

    private enum Camera {
        static let fieldOfViewInDegrees: Float = 30
        static let position = SIMD3<Float>(0, 0.08, 1.25)
    }

    private static let turnInSeconds: TimeInterval = 1.8

    let barbell: Entity
    let camera: PerspectiveCamera
    private let light: Entity

    var entities: [Entity] { [light, barbell, camera] }

    init(pose: Pose) async throws {
        light = Entity()
        light.components.set(try await StudioLight.component())
        barbell = try BarbellModel.make()
        for part in barbell.children { part.components.set(ImageBasedLightReceiverComponent(imageBasedLight: light)) }
        barbell.orientation = pose.rotation
        camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = Camera.fieldOfViewInDegrees
        camera.look(at: .zero, from: Camera.position, relativeTo: nil)
    }

    /// The scene has to be on screen already.
    func turnIntoPlace() {
        barbell.move(to: Transform(rotation: Pose.final.rotation), relativeTo: nil, duration: Self.turnInSeconds, timingFunction: .easeOut)
    }
}
