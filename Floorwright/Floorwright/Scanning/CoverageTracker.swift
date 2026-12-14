import ARKit
import Foundation
import simd

/// Samples the LiDAR mesh a few times a second and records which parts of the room
/// the camera can currently see. Read-only: it never sets itself as the session delegate,
/// since RoomPlan owns that.
@MainActor
final class CoverageTracker: ObservableObject {
    @Published private(set) var cells: [CoverageCell] = []
    @Published private(set) var camera: ARCamera?

    private var grid = CoverageGrid()
    private var timer: Timer?
    private weak var session: ARSession?

    /// Sampling interval in seconds.
    private let interval: TimeInterval = 0.25
    /// Mesh vertices further than this from the camera are ignored.
    private let maxDistance: Float = 5
    /// Cosine of the half-angle of the view cone used to decide "visible".
    private let coneCosine: Float = 0.707

    func start(session: ARSession) {
        self.session = session
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        session = nil
    }

    func reset() {
        grid.reset()
        cells = []
    }

    private func tick() {
        guard let frame = session?.currentFrame else { return }
        let camera = frame.camera
        self.camera = camera

        let meshAnchors = frame.anchors.compactMap { $0 as? ARMeshAnchor }
        let points = visiblePoints(in: meshAnchors, from: camera)
        guard !points.isEmpty else { return }

        grid.recordFrame(points)
        cells = grid.cells()
    }

    /// World-space mesh vertices that are in front of the camera, within range, and inside the view cone.
    private func visiblePoints(in anchors: [ARMeshAnchor], from camera: ARCamera) -> [SIMD3<Float>] {
        let position = SIMD3<Float>(camera.transform.columns.3.x,
                                    camera.transform.columns.3.y,
                                    camera.transform.columns.3.z)
        // The camera looks down its local -Z axis.
        let forward = -SIMD3<Float>(camera.transform.columns.2.x,
                                    camera.transform.columns.2.y,
                                    camera.transform.columns.2.z)

        var result: [SIMD3<Float>] = []
        for anchor in anchors {
            let vertices = anchor.geometry.vertices
            // Sample at most ~2000 vertices per anchor per tick to keep the main thread responsive.
            let step = max(1, vertices.count / 2000)
            for i in stride(from: 0, to: vertices.count, by: step) {
                let pointer = vertices.buffer.contents()
                    .advanced(by: vertices.offset + vertices.stride * i)
                let local = pointer.assumingMemoryBound(to: SIMD3<Float>.self).pointee
                let world4 = anchor.transform * SIMD4<Float>(local.x, local.y, local.z, 1)
                let world = SIMD3<Float>(world4.x, world4.y, world4.z)

                let offset = world - position
                let distance = simd_length(offset)
                guard distance > 0.05, distance < maxDistance else { continue }
                if simd_dot(offset / distance, forward) >= coneCosine {
                    result.append(world)
                }
            }
        }
        return result
    }
}
