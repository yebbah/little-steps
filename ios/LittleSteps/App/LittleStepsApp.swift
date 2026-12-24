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
        let options = LaunchOptions.current
        // Demo mode (Debug only): an in-memory container and a throwaway defaults suite, so the on-disk store
        // and the real `localCaregiverID` are never touched.
        #if DEBUG
        let demo = options.demoData
        let (inMemory, defaults) = DemoData.environment(for: options)
        #else
        let demo = false
        let inMemory = options.inMemoryStore
        let defaults = UserDefaults.standard
        #endif
        container = LittleStepsApp.makeContainer(inMemory: inMemory)
        storeContext = StoreContext(container.mainContext, defaults: defaults)
        familyStore = FamilyStore(storeContext)
        childStore = ChildStore(storeContext)
        careTeamStore = CareTeamStore(storeContext)
        let goalStore = GoalStore(storeContext)
        self.goalStore = goalStore
        contentLibrary = ContentLibrary(restrictions: { try goalStore.restrictionSet() })
        #if DEBUG
        if demo {
            do {
                try DemoData.load(family: familyStore, child: childStore, careTeam: careTeamStore, goals: goalStore)
            } catch {
                // Never log the error text: it can name a field of the record being written.
                Log.data.fault("The demo data could not be loaded")
            }
        }
        #endif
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
