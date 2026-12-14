import ARKit
import RoomPlan
import SwiftUI

/// Full-screen scan of one room. On finish, asks for a name and saves the room to the project.
struct ScanRoomSheet: View {
    let projectID: UUID

    @EnvironmentObject private var store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var scanner = RoomScanController()
    @StateObject private var coverage = CoverageTracker()

    @State private var showHeatmap = true
    @State private var captured: CapturedRoom?
    @State private var showingName = false
    @State private var roomName = ""

    /// RoomPlan needs a LiDAR scanner; this is the check ARKit exposes for it.
    private let lidarAvailable = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)

    var body: some View {
        NavigationStack {
            Group {
                if lidarAvailable {
                    ZStack(alignment: .bottom) {
                        RoomCaptureContainer(view: scanner.captureView)
                            .ignoresSafeArea()

                        if showHeatmap {
                            CoverageOverlay(cells: coverage.cells, camera: coverage.camera)
                                .ignoresSafeArea()
                        }

                        VStack(spacing: 12) {
                            Text(scanner.status)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(.ultraThinMaterial, in: Capsule())

                            Toggle("Coverage heatmap", isOn: $showHeatmap)
                                .toggleStyle(.button)
                                .tint(.green)

                            Button {
                                scanner.finish()
                            } label: {
                                Label("Finish room", systemImage: "checkmark.circle.fill")
                                    .font(.headline)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 12)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!scanner.isScanning)
                        }
                        .padding(.bottom, 32)
                    }
                } else {
                    ContentUnavailableView(
                        "LiDAR required",
                        systemImage: "sensor",
                        description: Text("Room scanning needs an iPhone 12 Pro or later, or an iPad Pro with LiDAR.")
                    )
                }
            }
            .navigationTitle("Scan Room")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                guard lidarAvailable else { return }
                scanner.onRoomCaptured = { room in
                    captured = room
                    roomName = ""
                    showingName = true
                }
                scanner.start()
                coverage.start(session: scanner.arSession)
            }
            .onDisappear {
                coverage.stop()
            }
            .alert("Name this room", isPresented: $showingName) {
                TextField("e.g. Kitchen", text: $roomName)
                Button("Save") { saveRoom() }
                Button("Discard", role: .destructive) { dismiss() }
            } message: {
                Text("Leave blank to use a default name.")
            }
        }
    }

    private func saveRoom() {
        guard let captured else {
            dismiss()
            return
        }
        let elements = ScanElement.elements(from: captured)
        let typedName = roomName.trimmingCharacters(in: .whitespacesAndNewlines)
        store.update(projectID) { project in
            let name = typedName.isEmpty ? "Room \(project.rooms.count + 1)" : typedName
            project.rooms.append(ScanRoom(name: name, elements: elements))
        }
        dismiss()
    }
}
