import XCTest
import simd
@testable import Floorwright

final class CoverageGridTests: XCTestCase {
    func testPointsInSameCellShareAnIndex() {
        let grid = CoverageGrid(cellSize: 0.1)
        XCTAssertEqual(grid.cellIndex(for: SIMD3(0.01, 0.01, 0.01)),
                       grid.cellIndex(for: SIMD3(0.09, 0.09, 0.09)))
        XCTAssertNotEqual(grid.cellIndex(for: SIMD3(0.01, 0, 0)),
                          grid.cellIndex(for: SIMD3(0.11, 0, 0)))
    }

    func testNegativeCoordinatesRoundDown() {
        let grid = CoverageGrid(cellSize: 0.1)
        XCTAssertEqual(grid.cellIndex(for: SIMD3(-0.01, 0, 0)).x, -1)
    }

    func testRepeatedPointsInOneFrameCountOnce() {
        var grid = CoverageGrid(cellSize: 0.1, framesForFullCoverage: 4)
        grid.recordFrame([SIMD3(0.01, 0, 0), SIMD3(0.02, 0, 0), SIMD3(0.03, 0, 0)])
        let index = grid.cellIndex(for: SIMD3(0.01, 0, 0))
        XCTAssertEqual(grid.frameCounts[index], 1)
    }

    func testCoverageGrowsWithFramesAndCaps() {
        var grid = CoverageGrid(cellSize: 0.1, framesForFullCoverage: 4)
        let point = SIMD3<Float>(0.05, 0.05, 0.05)
        let index = grid.cellIndex(for: point)
        for _ in 0..<2 { grid.recordFrame([point]) }
        XCTAssertEqual(grid.coverage(of: index), 0.5, accuracy: 0.001)
        for _ in 0..<10 { grid.recordFrame([point]) }
        XCTAssertEqual(grid.coverage(of: index), 1, accuracy: 0.001)
    }

    func testUnseenCellHasZeroCoverage() {
        let grid = CoverageGrid()
        XCTAssertEqual(grid.coverage(of: SIMD3(5, 5, 5)), 0)
    }

    func testCellCentersAreInsideTheCell() {
        let grid = CoverageGrid(cellSize: 0.1)
        let index = grid.cellIndex(for: SIMD3(0.23, 0.0, -0.04))
        let center = grid.center(of: index)
        XCTAssertEqual(grid.cellIndex(for: center), index)
    }
}
