import ARKit
import Combine
import RoomPlan
import SwiftUI

/// Runs one RoomPlan capture session and hands back the finished room.
final class RoomScanController: NSObject, ObservableObject, RoomCaptureSessionDelegate {
    let captureView: RoomCaptureView

    @Published var status = "Ready"
    @Published var isScanning = false
    var onRoomCaptured: ((CapturedRoom) -> Void)?

    override init() {
        captureView = RoomCaptureView(frame: .zero)
        super.init()
        captureView.captureSession.delegate = self
    }

    /// The ARKit session RoomPlan runs on. Read-only use: don't set its delegate.
    var arSession: ARSession { captureView.captureSession.arSession }

    func start() {
        status = "Walk slowly around the room"
        isScanning = true
        captureView.captureSession.run(configuration: RoomCaptureSession.Configuration())
    }

    func finish() {
        status = "Processing…"
        captureView.captureSession.stop()
    }

    // RoomCaptureSessionDelegate
    func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: Error?) {
        if let error {
            Task { @MainActor in
                self.isScanning = false
                self.status = "Scan failed: \(error.localizedDescription)"
            }
            return
        }
        Task {
            do {
                let room = try await RoomBuilder(options: [.beautifyObjects]).capturedRoom(from: data)
                await MainActor.run {
                    self.isScanning = false
                    self.onRoomCaptured?(room)
                }
            } catch {
                await MainActor.run {
                    self.isScanning = false
                    self.status = "Processing failed: \(error.localizedDescription)"
                }
            }
        }
    }
}

/// Hosts RoomPlan's own camera view inside SwiftUI.
struct RoomCaptureContainer: UIViewRepresentable {
    let view: RoomCaptureView

    func makeUIView(context: Context) -> RoomCaptureView { view }
    func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
}

extension ScanElement {
    /// Converts RoomPlan's result into Floorwright's stored form.
    static func elements(from room: CapturedRoom) -> [ScanElement] {
        var result: [ScanElement] = []
        result += room.walls.map {
            ScanElement(kind: .wall, label: "Wall", dimensions: $0.dimensions, transform: $0.transform)
        }
        result += room.doors.map {
            ScanElement(kind: .door, label: "Door", dimensions: $0.dimensions, transform: $0.transform)
        }
        result += room.windows.map {
            ScanElement(kind: .window, label: "Window", dimensions: $0.dimensions, transform: $0.transform)
        }
        result += room.openings.map {
            ScanElement(kind: .opening, label: "Opening", dimensions: $0.dimensions, transform: $0.transform)
        }
        result += room.objects.map {
            ScanElement(kind: .object, label: String(describing: $0.category),
                        dimensions: $0.dimensions, transform: $0.transform)
        }
        return result
    }
}
