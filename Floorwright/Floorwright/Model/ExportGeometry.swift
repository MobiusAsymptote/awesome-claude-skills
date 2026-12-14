import Foundation
import simd

/// Feet per meter. Floorwright exports imperial units.
let feetPerMeter: Float = 1 / 0.3048

/// One element as a box in the project frame (meters, Y up, north = -Z).
struct ExportBox {
    let room: String
    let kind: ElementKind
    let label: String
    /// Corner index bits: bit0 = local x+, bit1 = local y+, bit2 = local z+.
    let corners: [SIMD3<Float>]
    /// Triangles over `corners`, wound so normals point outward.
    let triangles: [(Int, Int, Int)]

    var center: SIMD3<Float> {
        corners.reduce(.zero, +) / Float(corners.count)
    }

    /// Bottom face (local y-), in order around the rectangle. Used for plan drawings.
    var footprint: [SIMD3<Float>] {
        [corners[0], corners[1], corners[5], corners[4]]
    }
}

extension ScanProject {
    func exportBoxes() -> [ExportBox] {
        let angle = Float(northOffsetDegrees * Double.pi / 180)
        return rooms.flatMap { room in
            room.elements.map { ExportBox.make(room: room.name, element: $0, angle: angle) }
        }
    }
}

extension ExportBox {
    static func make(room: String, element: ScanElement, angle: Float) -> ExportBox {
        let h = element.size / 2
        let m = element.matrix
        var corners: [SIMD3<Float>] = []
        for i in 0..<8 {
            let local = SIMD4<Float>(
                (i & 1) != 0 ? h.x : -h.x,
                (i & 2) != 0 ? h.y : -h.y,
                (i & 4) != 0 ? h.z : -h.z,
                1
            )
            let world = m * local
            corners.append(rotateToProjectFrame(SIMD3(world.x, world.y, world.z), angle))
        }

        // Two triangles per face of the box.
        let faces: [(Int, Int, Int)] = [
            (0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 2, 6), (0, 6, 4),
            (1, 5, 7), (1, 7, 3), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6),
        ]
        let center = corners.reduce(.zero, +) / 8
        let triangles: [(Int, Int, Int)] = faces.map { face in
            let (a, b, c) = face
            let normal = simd_cross(corners[b] - corners[a], corners[c] - corners[a])
            let mid = (corners[a] + corners[b] + corners[c]) / 3
            return simd_dot(normal, mid - center) >= 0 ? (a, b, c) : (a, c, b)
        }

        return ExportBox(room: room, kind: element.kind, label: element.label,
                         corners: corners, triangles: triangles)
    }
}

/// Rotates a point about the vertical axis so that true north lies along -Z.
private func rotateToProjectFrame(_ p: SIMD3<Float>, _ angle: Float) -> SIMD3<Float> {
    SIMD3(p.x * cos(angle) + p.z * sin(angle),
          p.y,
          -p.x * sin(angle) + p.z * cos(angle))
}

/// Shared number formatting for text formats.
func formatNumber(_ value: Float) -> String {
    String(format: "%.6f", Double(value))
}
