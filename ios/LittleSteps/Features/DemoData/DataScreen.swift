#if DEBUG
import SwiftUI

/// The Debug-only data screen (Story 27.6, opened with `-screen data`): the stored records and what the
/// Guardrail does with the curated Activities and one sample prescribed item. It reads through the Stores and
/// `ContentLibrary`, the same paths real screens will use. Strings come from the catalog; record text comes
/// from the data.
struct DataScreen: View {
    let onClose: () -> Void

    @Environment(FamilyStore.self) private var familyStore
    @Environment(ChildStore.self) private var childStore
    @Environment(CareTeamStore.self) private var careTeamStore
    @Environment(GoalStore.self) private var goalStore
    @Environment(ContentLibrary.self) private var library

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing.s5) {
                ScreenTitle(textKey: "data.title", area: "data")
                Button(action: onClose) { Text(Copy.string("surface.close")) }
                    .buttonStyle(.lsSecondary)
                    .accessibilityIdentifier("data.close")
                if familyStore.family == nil {
                    DataText(Copy.string("data.empty"))
                        .accessibilityIdentifier("data.empty")
                } else {
                    childSection
                    careTeamSection
                    goalsSection
                    strategiesSection
                    restrictionsSection
                    guardrailSection
                }
            }
            .padding(.horizontal, Theme.spacing.marginMobile)
            .padding(.vertical, Theme.spacing.s4)
        }
        .background(Theme.color(.floor))
    }

    // MARK: Records

    @ViewBuilder
    private var childSection: some View {
        DataSection("data.section.child") {
            if let profile = childStore.profile {
                DataRow(id: "data.child.nickname", Copy.string("data.nickname", profile.nickname))
                DataRow(id: "data.child.ageBand", Copy.string("data.ageBand", profile.ageBand))
                DataRow(id: "data.child.interests", Copy.string("data.interests", list(profile.interests)))
                DataRow(id: "data.child.materials", Copy.string("data.materials", list(profile.materials)))
                DataRow(id: "data.child.notes", Copy.string("data.notes", profile.engagementNotes))
                let sensitivities = profile.sensitivities.sorted { ($0.ordinal, $0.id.uuidString) < ($1.ordinal, $1.id.uuidString) }
                ForEach(Array(sensitivities.enumerated()), id: \.element.id) { index, item in
                    DataRow(id: "data.child.sensitivity.\(index)",
                            Copy.string("data.sensitivity", item.text, text(item.avoid ? .avoid : .noted)))
                }
            }
        }
    }

    @ViewBuilder
    private var careTeamSection: some View {
        DataSection("data.section.careTeam") {
            ForEach(Array(careTeamStore.members.enumerated()), id: \.element.id) { index, member in
                let terms = list(careTeamStore.terms(for: member, includeRetired: false).map(\.label))
                let levels = list(careTeamStore.promptLevelChoices().compactMap { level -> String? in
                    let own = careTeamStore.label(of: level, for: member)
                    return own == level.label ? nil : "\(level.label): \(own)"
                })
                DataRow(id: "data.member.\(index)",
                        Copy.string("data.member", roleName(member.role), settingName(member.careSetting), member.displayLabel),
                        Copy.string("data.terms", terms),
                        levels.isEmpty ? nil : Copy.string("data.levels", levels))
            }
        }
    }

    @ViewBuilder
    private var goalsSection: some View {
        DataSection("data.section.goals") {
            ForEach(Array(allGoals.enumerated()), id: \.element.id) { index, goal in
                DataRow(id: "data.goal.\(index)",
                        goal.displayText,
                        Copy.string("data.goalMeta", goal.domain, sourceName(goal.sourceKind), reviewName(goal.reviewStatus)),
                        criterionLine(goal))
            }
        }
    }

    @ViewBuilder
    private var strategiesSection: some View {
        DataSection("data.section.strategies") {
            ForEach(Array(allGoals.flatMap { (try? goalStore.strategies(for: $0)) ?? [] }.uniqued().enumerated()), id: \.element.id) { index, strategy in
                DataRow(id: "data.strategy.\(index)", strategy.displayText)
            }
        }
    }

    @ViewBuilder
    private var restrictionsSection: some View {
        DataSection("data.section.restrictions") {
            let family = (try? goalStore.restrictions(for: nil)) ?? []
            let perGoal = allGoals.flatMap { goal in ((try? goalStore.restrictions(for: goal)) ?? []).map { (goal, $0) } }
            ForEach(Array(family.enumerated()), id: \.element.id) { index, restriction in
                DataRow(id: "data.restriction.family.\(index)", restriction.displayText,
                        Copy.string("data.scope.family"), avoidLine(restriction))
            }
            ForEach(Array(perGoal.enumerated()), id: \.element.1.id) { index, pair in
                DataRow(id: "data.restriction.goal.\(index)", pair.1.displayText,
                        Copy.string("data.scope.goal", pair.0.domain), avoidLine(pair.1))
            }
        }
    }

    // MARK: Guardrail

    @ViewBuilder
    private var guardrailSection: some View {
        DataSection("data.section.guardrail") {
            guardrailBlock(key: "family", title: Copy.string("data.scope.family"), scope: .family)
            ForEach(allGoals, id: \.id) { goal in
                guardrailBlock(key: "goal-\(Self.kebab(goal.domain))-\(goal.id.uuidString.prefix(6).lowercased())", title: Copy.string("data.scope.goal", goal.domain), scope: .goal(goal.id))
            }
        }
    }

    /// One scope: every curated Activity with keep or drop, then the sample prescribed item.
    @ViewBuilder
    private func guardrailBlock(key: String, title: String, scope: GuardrailScope) -> some View {
        let checkable = (try? goalStore.restrictionSet()) != nil
        let kept = Set(library.activities(scope: scope).map(\.slug))
        VStack(alignment: .leading, spacing: Theme.spacing.s2) {
            Text(title)
                .themeFont(.label)
                .foregroundStyle(Theme.color(.ink))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("data.guardrail.\(key)")
            if checkable {
                ForEach(library.unfilteredContent.activities, id: \.slug) { activity in
                    let outcome = outcomeText(kept: kept.contains(activity.slug))
                    DataRow(id: "data.guardrail.\(key).\(activity.slug)", Copy.string("data.activity", activity.title, outcome))
                }
                DataRow(id: "data.guardrail.\(key).prescribed", sampleLine(scope: scope))
            } else {
                // The Restriction set could not be read: say so, rather than show every item as dropped.
                DataRow(id: "data.guardrail.\(key).unavailable", Copy.string("data.unavailable"))
            }
        }
    }

    private func sampleLine(scope: GuardrailScope) -> String {
        let set = try? goalStore.restrictionSet()
        let decision = Guardrail.check([DemoData.prescribedSample], restrictions: set, scope: scope).first
        let outcome = outcomeText(kept: decision?.outcome == .keep)
        let flags = (decision?.flags ?? []).map(\.text).joined(separator: " ")
        let base = Copy.string("data.prescribed", DemoData.prescribedSample.text, outcome)
        return flags.isEmpty ? base : "\(base) \(flags)"
    }

    // MARK: Helpers

    private var allGoals: [Goal] {
        careTeamStore.members.flatMap { member in
            goalStore.periods(for: member).flatMap { goalStore.goals(in: $0) }
        }
    }

    private func criterionLine(_ goal: Goal) -> String? {
        guard goal.type == .structured, goal.criterionKind == .trials else { return nil }
        let level = goal.criterionPromptLevelID.flatMap { careTeamStore.promptLevel(id: $0)?.label } ?? ""
        return Copy.string("data.criterion", goal.criterionTarget, goal.criterionOutOf, level)
    }

    private func avoidLine(_ restriction: Restriction) -> String? {
        restriction.avoidTerms.isEmpty ? nil : Copy.string("data.avoidTerms", list(restriction.avoidTerms))
    }

    private func list(_ items: [String]) -> String { items.joined(separator: ", ") }

    private enum Word: String { case avoid = "data.avoid", noted = "data.noted", keep = "data.keep", drop = "data.drop" }
    private func text(_ word: Word) -> String { Copy.string(word.rawValue) }
    private func outcomeText(kept: Bool) -> String { text(kept ? .keep : .drop) }

    private func roleName(_ role: CareRole?) -> String { Copy.string((role ?? .other).dataKey) }
    private func settingName(_ setting: CareSetting?) -> String { Copy.string((setting ?? .clinic).dataKey) }
    private func reviewName(_ status: ReviewStatus?) -> String { Copy.string((status ?? .proposed).dataKey) }
    private func sourceName(_ kind: SourceKind?) -> String {
        let source: SurfaceKey = kind == .caregiver ? .proposed : .careTeam
        return Copy.string(source.rawValue)
    }

    private enum SurfaceKey: String { case proposed = "surface.sourceProposed", careTeam = "surface.sourceCareTeam" }

    private static func kebab(_ text: String) -> String {
        text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
    }
}

/// The catalog key of each case, written out so the copy scan can read them.
private extension CareRole {
    var dataKey: String {
        switch self {
        case .slp: "data.role.slp"
        case .ot: "data.role.ot"
        case .earlyInterventionTeacher: "data.role.earlyInterventionTeacher"
        case .other: "data.role.other"
        }
    }
}

private extension CareSetting {
    var dataKey: String {
        switch self {
        case .clinic: "data.setting.clinic"
        case .school: "data.setting.school"
        case .homeVisit: "data.setting.homeVisit"
        case .online: "data.setting.online"
        }
    }
}

private extension ReviewStatus {
    var dataKey: String {
        switch self {
        case .proposed: "data.review.proposed"
        case .discussed: "data.review.discussed"
        case .confirmed: "data.review.confirmed"
        }
    }
}

private extension Array where Element: Identifiable {
    /// The elements in order, without a second one with the same ID.
    func uniqued() -> [Element] {
        var seen = Set<Element.ID>()
        return filter { seen.insert($0.id).inserted }
    }
}

/// A heading and its rows.
private struct DataSection<Content: View>: View {
    let titleKey: String
    @ViewBuilder let content: Content

    init(_ titleKey: String, @ViewBuilder content: () -> Content) {
        self.titleKey = titleKey
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s2) {
            Text(Copy.string(titleKey))
                .themeFont(.heading)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(titleKey)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One record as one accessibility element with a stable identifier. The first line is the record, the others
/// are its details.
private struct DataRow: View {
    let id: String
    let lines: [String]

    init(id: String, _ first: String, _ rest: String?...) {
        self.id = id
        self.lines = [first] + rest.compactMap { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s1) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                Text(verbatim: line)
                    .themeFont(index == 0 ? .body : .bodySm)
                    .foregroundStyle(Theme.color(index == 0 ? .ink : .inkSoft))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.spacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.color(.card), in: RoundedRectangle(cornerRadius: Theme.radius.sm))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius.sm).stroke(Theme.color(.outline), lineWidth: Theme.line.outline) }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}

/// A plain line of text.
private struct DataText: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(verbatim: text)
            .themeFont(.body)
            .foregroundStyle(Theme.color(.ink))
            .fixedSize(horizontal: false, vertical: true)
    }
}
#endif
