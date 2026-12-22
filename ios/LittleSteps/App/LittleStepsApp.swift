import SwiftData
import SwiftUI

@main
struct LittleStepsApp: App {
    /// The only `ModelContainer` in the app (spine AD-13). Stores, previews and tests never make their own
    /// against the on-disk store.
    let container: ModelContainer

    init() {
        container = LittleStepsApp.makeContainer(inMemory: LaunchOptions.current.inMemoryStore)
        Log.app.info("LittleSteps started")
    }

    /// Builds the container from the current versioned schema and its migration plan.
    static func makeContainer(inMemory: Bool) -> ModelContainer {
        let schema = Schema(versionedSchema: LittleStepsSchemaV1.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, migrationPlan: LittleStepsMigrationPlan.self, configurations: [config])
        } catch {
            Log.data.fault("The data store could not be opened: \(error.localizedDescription)")
            fatalError("The data store could not be opened")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
