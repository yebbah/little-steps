import Foundation
import SwiftData
import Testing
@testable import LittleSteps

/// One container from the versioned schema (spine AD-13) and Debug-only launch options (AD-19).
struct AppContainerTests {
    @Test func theSchemaStartsAtVersionOne() {
        #expect(LittleStepsSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(LittleStepsMigrationPlan.schemas.count == 1)
        #expect(LittleStepsMigrationPlan.stages.isEmpty)
    }

    @Test func anInMemoryContainerOpens() {
        let container = LittleStepsApp.makeContainer(inMemory: true)
        let inMemory = container.configurations.map { $0.isStoredInMemoryOnly }
        #expect(!inMemory.isEmpty && !inMemory.contains(false))
    }

    @Test func launchOptionsReadTheArgumentInDebug() {
        #if DEBUG
        #expect(LaunchOptions(arguments: ["app", "-inMemoryStore"]).inMemoryStore)
        #else
        #expect(!LaunchOptions(arguments: ["app", "-inMemoryStore"]).inMemoryStore)
        #endif
        #expect(!LaunchOptions(arguments: ["app"]).inMemoryStore)
    }
}
