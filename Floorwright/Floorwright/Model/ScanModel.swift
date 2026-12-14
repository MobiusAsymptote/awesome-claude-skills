import Foundation
import simd

/// Kinds of geometry Floorwright stores. Maps onto RoomPlan's surface and object categories.
enum ElementKind: String, Codable, CaseIterable {
    case wall, door, window, opening, object

    var dxfLayer: String {
        switch self {
        case .wall: return "WALLS"
        case .door: return "DOORS"
        case .window: return "WINDOWS"
        case .opening: return "OPENINGS"
        case .object: return "OBJECTS"
        }
    }
}

/// One scanned element, stored in the RoomPlan local frame (meters, Y up).
/// Stored as plain values so the file format doesn't depend on RoomPlan types.
struct ScanElement: Codable, Identifiable {
    var id = UUID()
    var kind: ElementKind
    var label: String
    /// Local x (length), y (height), z (thickness or depth), in meters.
    var dimensions: [Float]
    /// 4x4 transform, column-major, 16 values.
    var transform: [Float]

    init(kind: ElementKind, label: String, dimensions: SIMD3<Float>, transform: simd_float4x4) {
        self.kind = kind
        self.label = label
        self.dimensions = [dimensions.x, dimensions.y, dimensions.z]
        self.transform = (0..<4).flatMap { c in (0..<4).map { r in transform[c][r] } }
    }

    var matrix: simd_float4x4 {
        func column(_ c: Int) -> SIMD4<Float> {
            SIMD4(transform[c * 4], transform[c * 4 + 1], transform[c * 4 + 2], transform[c * 4 + 3])
        }
        return simd_float4x4(columns: (column(0), column(1), column(2), column(3)))
    }

    var size: SIMD3<Float> {
        SIMD3(dimensions[0], dimensions[1], dimensions[2])
    }
}

struct ScanRoom: Codable, Identifiable {
    var id = UUID()
    var name: String
    var createdAt = Date()
    var elements: [ScanElement]
}

struct ScanProject: Codable, Identifiable {
    var id = UUID()
    var name: String
    var createdAt = Date()
    var updatedAt = Date()
    /// Clockwise angle in degrees from the first scan's forward direction (-Z) to true north.
    /// 0 means "first scan faces north". Not yet captured from the compass; see README.
    var northOffsetDegrees: Double = 0
    var rooms: [ScanRoom] = []
}
