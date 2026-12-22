import Foundation
import SwiftData
import Testing
@testable import LittleSteps

/// Runs every case in `Guardrails/*.json` (spine AD-10, AD-18). Each step builds its Restrictions and
/// sensitivities through the real Stores, relative to the previous step, then runs `Guardrail.check` on the set
/// read live from `GoalStore.restrictionSet()`.
struct GuardrailCaseTests {
    // MARK: Case format

    nonisolated struct CaseFile: Decodable { var cases: [Case] }

    nonisolated struct Case: Decodable, CustomTestStringConvertible {
        var name: String
        var tags: [String] = []
        var steps: [Step]
        var testDescription: String { name }
    }

    nonisolated struct Step: Decodable {
        var scope: String
        var lookup: String?
        var restrictions: [RestrictionSpec]?
        var sensitivities: [SensitivitySpec]?
        var versionChanged: Bool?
        var items: [ItemSpec]
        var expect: [Expectation]
    }

    nonisolated struct RestrictionSpec: Decodable, Equatable {
        var text: String
        var goal: String?
        var retired: Bool?
        var avoidTerms: [String]?
    }

    nonisolated struct SensitivitySpec: Decodable, Equatable {
        var text: String
        var avoid: Bool
    }

    nonisolated struct ItemSpec: Decodable {
        var kind: String
        var origin: String
        var text: String
    }

    nonisolated struct Expectation: Decodable {
        var outcome: String
        var flags: [String]?
    }

    nonisolated static let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Guardrails")

    /// Every case, and a message naming each file that could not be read or decoded.
    nonisolated static func loadCases() -> (cases: [Case], files: Int, failures: [String]) {
        var cases: [Case] = []
        var failures: [String] = []
        let urls: [URL]
        do {
            urls = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            return ([], 0, ["\(directory.lastPathComponent): \(error)"])
        }
        for url in urls {
            do {
                cases += try JSONDecoder().decode(CaseFile.self, from: Data(contentsOf: url)).cases
            } catch {
                failures.append("\(url.lastPathComponent): \(error)")
            }
        }
        return (cases, urls.count, failures)
    }

    nonisolated static let loaded = loadCases()
    nonisolated static let all = loaded.cases

    @Test func theCaseFilesAreFoundAndDecode() {
        #expect(Self.loaded.failures.isEmpty, "undecodable case files: \(Self.loaded.failures)")
        #expect(Self.loaded.files >= 1, "no case files found")
        #expect(!Self.all.isEmpty, "no cases found")
    }

    // MARK: Running a case


    @Test(arguments: GuardrailCaseTests.all)
    @MainActor
    func runsCase(_ testCase: Case) throws {
        if testCase.tags.contains("needs-model") {
            print("SKIPPED (needs-model, Epic 13): \(testCase.name)")
            return
        }
        let (store, _, _) = StoreContextTests.makeStore()
        try FamilyStore(store).createFamily(displayName: "Caregiver A", consentVersion: "1")
        let team = CareTeamStore(store)
        let goals = GoalStore(store)
        let child = ChildStore(store)
        let member = try team.addMember(CareTeamMemberDraft(role: .slp))
        _ = try goals.startFirstPeriod(for: member, start: LocalDate(year: 2027, month: 1, day: 4), end: LocalDate(year: 2027, month: 3, day: 28))
        let goalA = try goals.createGoal(GoalDraft(domain: "Communication", text: "Goal A", source: .careTeamMember(member.id), type: .narrative))
        let goalB = try goals.createGoal(GoalDraft(domain: "Communication", text: "Goal B", source: .careTeamMember(member.id), type: .narrative))
        let goalIDs = ["a": goalA.id, "b": goalB.id]

        // The case lists Restrictions by position, so position is a Restriction's identity across steps.
        var slots: [Restriction] = []
        var previousSensitivities: [SensitivitySpec] = []
        var previousVersion = try goals.restrictionSet().version

        for (index, step) in testCase.steps.enumerated() {
            let label = "\(testCase.name) / step \(index + 1)"
            // Restrictions, by position.
            let wanted = step.restrictions ?? []
            for (i, spec) in wanted.enumerated() {
                let attached = spec.goal.flatMap { goalIDs[$0] }.map { [$0] } ?? []
                let terms = spec.avoidTerms ?? []
                if i < slots.count, slots[i].originalText == spec.text.trimmingCharacters(in: .whitespacesAndNewlines) {
                    let current = slots[i]
                    if !current.isRetired, current.goalIDs != attached || current.avoidTerms != terms {
                        try goals.editRestriction(current, RestrictionEdit(originalText: current.originalText, caregiverText: current.caregiverText,
                                                                           goalIDs: attached, avoidTerms: terms))
                    }
                } else {
                    // The wording of a Restriction never changes, so new wording is a new Restriction.
                    if i < slots.count, !slots[i].isRetired { try goals.retireRestriction(slots[i]) }
                    let made = try goals.createRestriction(RestrictionDraft(text: spec.text, source: .careTeamMember(member.id),
                                                                            goalIDs: attached, avoidTerms: terms))
                    if i < slots.count { slots[i] = made } else { slots.append(made) }
                }
                if spec.retired == true, !slots[i].isRetired { try goals.retireRestriction(slots[i]) }
            }
            for slot in slots.dropFirst(wanted.count) where !slot.isRetired { try goals.retireRestriction(slot) }

            // Sensitivities.
            let sensitivities = step.sensitivities ?? []
            if sensitivities != previousSensitivities {
                let existing = (child.profile?.sensitivities ?? []).sorted { ($0.ordinal, $0.id.uuidString) < ($1.ordinal, $1.id.uuidString) }
                let drafts = sensitivities.enumerated().map { i, spec in
                    SensitivityDraft(id: i < existing.count ? existing[i].id : nil, text: spec.text, avoid: spec.avoid)
                }
                try child.saveChildProfile(ChildProfileDraft(nickname: "Nickname A", sensitivities: drafts))
                previousSensitivities = sensitivities
            }

            // The set, live. `lookup: throws` means the lookup is unavailable.
            let set: RestrictionSet? = step.lookup == "throws" ? nil : try goals.restrictionSet()
            if let lookup = step.lookup, lookup != "throws" { Issue.record("\(label): unknown lookup \"\(lookup)\"") }
            if let changed = step.versionChanged, let set {
                #expect((set.version != previousVersion) == changed, "\(label): versionChanged")
            }
            if let set { previousVersion = set.version }

            guard let scope = Self.scope(step.scope, a: goalA.id, b: goalB.id) else {
                Issue.record("\(label): unknown scope \"\(step.scope)\""); return
            }
            var items: [GuardrailItem] = []
            for spec in step.items {
                guard let kind = Self.kind(spec.kind) else { Issue.record("\(label): unknown kind \"\(spec.kind)\""); return }
                guard let origin = Self.origin(spec.origin) else { Issue.record("\(label): unknown origin \"\(spec.origin)\""); return }
                items.append(GuardrailItem(kind: kind, origin: origin, text: spec.text))
            }
            let decisions = Guardrail.result(items: items, restrictions: set, scope: scope).decisions
            #expect(decisions.count == step.expect.count, "\(label): one expectation per item")
            for (item, (decision, expected)) in zip(items, zip(decisions, step.expect)) {
                #expect(decision.itemID == item.id, "\(label): decision order")
                #expect(decision.outcome.rawValue == expected.outcome, "\(label): \"\(item.text)\" outcome")
                for flag in expected.flags ?? [] where !["restriction-conflict", "check-unavailable"].contains(flag) {
                    Issue.record("\(label): unknown flag \"\(flag)\"")
                }
                #expect(decision.flags.map(Self.flagName) == (expected.flags ?? []), "\(label): \"\(item.text)\" flags")
            }
        }
    }

    nonisolated static func kind(_ name: String) -> GuardrailItemKind? {
        switch name {
        case "activity": .activity
        case "plan_item": .planItem
        case "prep_card": .prepCard
        case "coach_tip": .coachTip
        default: nil
        }
    }

    nonisolated static func origin(_ name: String) -> GoalOrigin? {
        switch name {
        case "ai_suggested": .aiSuggested
        case "parent_proposed": .parentProposed
        default: GoalOrigin(rawValue: name)
        }
    }

    nonisolated static func scope(_ name: String, a: UUID, b: UUID) -> GuardrailScope? {
        switch name {
        case "family": .family
        case "goal-a": .goal(a)
        case "goal-b": .goal(b)
        default: nil
        }
    }

    nonisolated static func flagName(_ flag: GuardrailFlag) -> String {
        switch flag {
        case .restrictionConflict: "restriction-conflict"
        case .checkUnavailable: "check-unavailable"
        }
    }
}
