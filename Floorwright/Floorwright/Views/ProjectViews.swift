import ARKit
import RoomPlan
import SwiftUI
import UIKit

struct ProjectListView: View {
    @EnvironmentObject private var store: ProjectStore
    @State private var showingNew = false
    @State private var newName = ""

    var body: some View {
        List {
            ForEach(store.projects) { project in
                NavigationLink(value: project.id) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(project.name).font(.headline)
                        Text("\(project.rooms.count) rooms")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { offsets in
                for index in offsets {
                    store.delete(store.projects[index].id)
                }
            }
        }
        .overlay {
            if store.projects.isEmpty {
                Text("Tap + to create a project, then scan its rooms.")
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
        .safeAreaInset(edge: .bottom) {
            Text(store.storageDescription)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.vertical, 6)
        }
        .navigationTitle("Floorwright")
        .navigationDestination(for: UUID.self) { id in
            ProjectDetailView(projectID: id)
        }
        .toolbar {
            Button {
                showingNew = true
            } label: {
                Image(systemName: "plus")
            }
        }
        .alert("New project", isPresented: $showingNew) {
            TextField("Project name", text: $newName)
            Button("Create") {
                store.create(named: newName.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled" : newName)
                newName = ""
            }
            Button("Cancel", role: .cancel) { newName = "" }
        }
    }
}

struct ProjectDetailView: View {
    let projectID: UUID

    @EnvironmentObject private var store: ProjectStore
    @State private var showingScan = false
    @State private var exportedFile: ExportedFile?
    @State private var errorMessage: String?

    private var project: ScanProject? {
        store.projects.first { $0.id == projectID }
    }

    var body: some View {
        Group {
            if let project {
                List {
                    Section("Rooms") {
                        if project.rooms.isEmpty {
                            Text("No rooms yet. Tap Scan Room to start.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(project.rooms) { room in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(room.name).font(.headline)
                                Text("\(room.elements.count) elements")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .onDelete { offsets in
                            store.update(projectID) { $0.rooms.remove(atOffsets: offsets) }
                        }
                    }

                    Section {
                        ForEach(ExportFormat.allCases) { format in
                            Button(format.title) { export(project, as: format) }
                                .disabled(project.rooms.isEmpty)
                        }
                    } header: {
                        Text("Export")
                    } footer: {
                        Text("Revit: export IFC, then File > Open in Revit. Exports use feet and true north.")
                    }
                }
            } else {
                Text("Project not found")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(project?.name ?? "Project")
        .toolbar {
            Button("Scan Room") { showingScan = true }
        }
        .fullScreenCover(isPresented: $showingScan) {
            ScanRoomSheet(projectID: projectID)
        }
        .sheet(item: $exportedFile) { file in
            ShareSheet(url: file.url)
        }
        .alert("Export failed", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func export(_ project: ScanProject, as format: ExportFormat) {
        do {
            let url = try ExportService.write(project, format: format)
            exportedFile = ExportedFile(url: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ExportedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
