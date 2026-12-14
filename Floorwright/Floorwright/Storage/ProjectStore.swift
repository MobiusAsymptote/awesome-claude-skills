import Foundation

/// Saves each project as a JSON file in the iCloud Drive container, falling back to
/// the app's local Documents folder when iCloud isn't available.
@MainActor
final class ProjectStore: ObservableObject {
    @Published private(set) var projects: [ScanProject] = []
    @Published private(set) var storageDescription = "Loading storage…"

    private var root: URL

    init() {
        root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        storageDescription = "Stored on this device"
        load()

        // The iCloud container lookup can block, so it runs off the main thread.
        Task.detached(priority: .utility) {
            let ubiquity = FileManager.default
                .url(forUbiquityContainerIdentifier: nil)?
                .appendingPathComponent("Documents", isDirectory: true)
            await MainActor.run { self.adoptRoot(ubiquity) }
        }
    }

    func create(named name: String) {
        let project = ScanProject(name: name)
        projects.insert(project, at: 0)
        persist(project)
    }

    func update(_ id: UUID, _ mutate: (inout ScanProject) -> Void) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        mutate(&projects[index])
        projects[index].updatedAt = Date()
        persist(projects[index])
    }

    func delete(_ id: UUID) {
        projects.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: fileURL(for: id))
    }

    // MARK: - Private

    private func adoptRoot(_ url: URL?) {
        if let url {
            root = url
            storageDescription = "Synced with iCloud Drive (Floorwright folder)"
        } else {
            storageDescription = "Stored on this device. Sign in to iCloud to sync."
        }
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        load()
    }

    private func fileURL(for id: UUID) -> URL {
        root.appendingPathComponent("\(id.uuidString).json")
    }

    private func load() {
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        projects = files
            .filter { $0.pathExtension == "json" }
            .compactMap { url -> ScanProject? in
                guard let data = try? Data(contentsOf: url) else { return nil }
                return try? decoder.decode(ScanProject.self, from: data)
            }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    private func persist(_ project: ScanProject) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(project) else { return }
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try? data.write(to: fileURL(for: project.id), options: .atomic)
    }
}
