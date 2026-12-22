import SwiftData
import SwiftUI

@main
struct LittleStepsApp: App {
    /// The only `ModelContainer` in the app (spine AD-13). Stores, previews and tests never make their own
    /// against the on-disk store.
    let container: ModelContainer
    /// The one write path and the Family Store, shared through the environment (spine AD-4).
    let storeContext: StoreContext
    let familyStore: FamilyStore
    let childStore: ChildStore
    let careTeamStore: CareTeamStore
    let goalStore: GoalStore
    /// The curated Activities, Cues and Coach Tips, checked against the live Restriction set on every read.
    let contentLibrary: ContentLibrary
    @AppStorage(Prefs.appearance) private var appearance = Theme.Appearance.system.rawValue

    init() {
        container = LittleStepsApp.makeContainer(inMemory: LaunchOptions.current.inMemoryStore)
        storeContext = StoreContext(container.mainContext)
        familyStore = FamilyStore(storeContext)
        childStore = ChildStore(storeContext)
        careTeamStore = CareTeamStore(storeContext)
        let goalStore = GoalStore(storeContext)
        self.goalStore = goalStore
        contentLibrary = ContentLibrary(restrictions: { try goalStore.restrictionSet() })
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
                .environment(storeContext)
                .environment(familyStore)
                .environment(childStore)
                .environment(careTeamStore)
                .environment(goalStore)
                .environment(contentLibrary)
                .preferredColorScheme(Theme.Appearance(stored: appearance).colorScheme)
        }
        .modelContainer(container)
    }
}
