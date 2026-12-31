import RealityKit

/// Turns a profile around the x axis, the way a lathe shapes metal.
enum RotatedProfileMesh {
    private static let segments = 128
    /// Neighbouring faces that meet at a smaller angle than this share a smooth normal.
    private static let smoothCosine: Float = 0.8

    /// Each point is a position along the axis (x) and a radius (y), ordered so the outside is on the left.
    @MainActor
    static func generate(profile: [SIMD2<Float>]) throws -> MeshResource {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        let faces = zip(profile, profile.dropFirst()).filter { $0 != $1 }
        let faceNormals = faces.map { start, end in
            let edge = end - start
            return simd_normalize(SIMD2(-edge.y, edge.x))
        }

        for (index, face) in faces.enumerated() {
            let own = faceNormals[index]
            let before = index > 0 ? faceNormals[index - 1] : own
            let after = index + 1 < faces.count ? faceNormals[index + 1] : own
            let base = UInt32(positions.count)
            for (point, neighbour) in [(face.0, before), (face.1, after)] {
                let normal = simd_dot(own, neighbour) > smoothCosine ? simd_normalize(own + neighbour) : own
                for step in 0...segments {
                    let angle = Float(step) / Float(segments) * 2 * .pi
                    let around = SIMD2(cos(angle), sin(angle))
                    positions.append([point.x, point.y * around.x, point.y * around.y])
                    normals.append([normal.x, normal.y * around.x, normal.y * around.y])
                }
            }
            let ring = UInt32(segments + 1)
            for step in 0..<UInt32(segments) {
                let start = base + step
                let end = start + ring
                indices += [start, start + 1, end, start + 1, end + 1, end]
            }
        }

        var descriptor = MeshDescriptor()
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.primitives = .triangles(indices)
        return try .generate(from: [descriptor])
    }
}
