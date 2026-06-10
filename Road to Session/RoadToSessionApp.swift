import SwiftData
import SwiftUI

@main
struct RoadToSessionApp: App {
    private let container: ModelContainer = {
        let schema = Schema([Journey.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Unable to create data store: \(error.localizedDescription)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
