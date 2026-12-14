import SwiftUI

@main
struct FloorwrightApp: App {
    @StateObject private var store = ProjectStore()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ProjectListView()
            }
            .environmentObject(store)
        }
    }
}
