import ARKit
import SwiftUI

/// Draws coverage cells over the live camera view: red where the scan is thin, green where it's solid.
struct CoverageOverlay: View {
    let cells: [CoverageCell]
    let camera: ARCamera?

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                guard let camera else { return }
                for cell in cells {
                    guard let point = project(cell.center, camera: camera, size: size) else { continue }
                    let radius: CGFloat = 9
                    let rect = CGRect(x: point.x - radius, y: point.y - radius,
                                      width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(color(for: cell.coverage).opacity(0.55)))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .allowsHitTesting(false)
    }

    /// Projects a world point to the screen, or nil if it's behind the camera or off screen.
    private func project(_ point: SIMD3<Float>, camera: ARCamera, size: CGSize) -> CGPoint? {
        let cameraPosition = SIMD3<Float>(camera.transform.columns.3.x,
                                          camera.transform.columns.3.y,
                                          camera.transform.columns.3.z)
        let forward = -SIMD3<Float>(camera.transform.columns.2.x,
                                    camera.transform.columns.2.y,
                                    camera.transform.columns.2.z)
        if simd_dot(point - cameraPosition, forward) <= 0 { return nil }

        let screen = camera.projectPoint(point, orientation: .portrait, viewportSize: size)
        guard screen.x >= 0, screen.x <= size.width, screen.y >= 0, screen.y <= size.height else {
            return nil
        }
        return screen
    }

    /// 0 is red, 1 is green, passing through yellow.
    private func color(for coverage: Float) -> Color {
        Color(hue: Double(0.33 * min(max(coverage, 0), 1)), saturation: 0.9, brightness: 1)
    }
}
