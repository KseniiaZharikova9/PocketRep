import RealityKit
import SwiftUI

/// The barbell as decoration. It turns into place once and then stays still, which also spares the battery.
struct BarbellView: View {
    private enum Pose {
        static let firstAngleInDegrees: Float = -58
        static let finalAngleInDegrees: Float = -32
        static let turnInSeconds: TimeInterval = 1.8
        static let fieldOfViewInDegrees: Float = 30
        static let cameraPosition = SIMD3<Float>(0, 0.08, 1.25)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var failed = false

    var body: some View {
        Group {
            if failed {
                Image(systemName: Icon.barbell)
                    .resizable()
                    .scaledToFit()
                    .padding(Spacing.section)
                    .foregroundStyle(LinearGradient(colors: [Color.accentColor, Palette.control], startPoint: .top, endPoint: .bottom))
            } else {
                scene
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var scene: some View {
        RealityView { content in
            content.camera = .virtual
            do {
                let light = Entity()
                light.components.set(try await StudioLight.component())
                let barbell = try BarbellModel.make()
                for part in barbell.children {
                    part.components.set(ImageBasedLightReceiverComponent(imageBasedLight: light))
                }
                let camera = PerspectiveCamera()
                camera.camera.fieldOfViewInDegrees = Pose.fieldOfViewInDegrees
                camera.look(at: .zero, from: Pose.cameraPosition, relativeTo: nil)

                barbell.orientation = Self.turn(reduceMotion ? Pose.finalAngleInDegrees : Pose.firstAngleInDegrees)
                [light, barbell, camera].forEach(content.add)
                if !reduceMotion {
                    barbell.move(
                        to: Transform(rotation: Self.turn(Pose.finalAngleInDegrees)), relativeTo: nil,
                        duration: Pose.turnInSeconds, timingFunction: .easeOut)
                }
            } catch {
                failed = true
            }
        }
    }

    private static func turn(_ degrees: Float) -> simd_quatf {
        simd_quatf(angle: Float(Angle(degrees: Double(degrees)).radians), axis: [0, 1, 0])
    }
}
