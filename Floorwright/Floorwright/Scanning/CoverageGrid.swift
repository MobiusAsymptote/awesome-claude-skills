import Foundation
import simd

/// One coverage sample: a grid cell's center in world space and how well it has been seen (0...1).
struct CoverageCell: Equatable {
    let center: SIMD3<Float>
    let coverage: Float
}

/// Counts how many frames each space cell has been seen in, to show where a scan is thin.
///
/// Each frame counts a cell at most once, so a cell reaches full coverage only after the
/// camera has looked at it from several frames, not just by standing still.
struct CoverageGrid {
    let cellSize: Float
    /// Frames a cell must be seen in before it counts as fully covered.
    let framesForFullCoverage: Int
    private(set) var frameCounts: [SIMD3<Int32>: Int] = [:]

    init(cellSize: Float = 0.1, framesForFullCoverage: Int = 12) {
        self.cellSize = cellSize
        self.framesForFullCoverage = framesForFullCoverage
    }

    func cellIndex(for point: SIMD3<Float>) -> SIMD3<Int32> {
        SIMD3(Int32((point.x / cellSize).rounded(.down)),
              Int32((point.y / cellSize).rounded(.down)),
              Int32((point.z / cellSize).rounded(.down)))
    }

    func center(of index: SIMD3<Int32>) -> SIMD3<Float> {
        (SIMD3<Float>(index) + SIMD3(repeating: 0.5)) * cellSize
    }

    /// Records one frame's worth of observed points. Each cell is counted once per call.
    mutating func recordFrame(_ points: [SIMD3<Float>]) {
        let seen = Set(points.map(cellIndex(for:)))
        for index in seen {
            frameCounts[index, default: 0] += 1
        }
    }

    func coverage(of index: SIMD3<Int32>) -> Float {
        let frames = frameCounts[index] ?? 0
        return min(1, Float(frames) / Float(framesForFullCoverage))
    }

    func cells() -> [CoverageCell] {
        frameCounts.keys.map { index in
            CoverageCell(center: center(of: index), coverage: coverage(of: index))
        }
    }

    mutating func reset() {
        frameCounts.removeAll()
    }
}
