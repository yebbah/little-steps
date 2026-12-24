import Foundation
import Observation
import SwiftData

/// Who a Goal is from (spine AD-9).
enum GoalSource: Equatable, Sendable {
    case careTeamMember(UUID)
    case caregiver(UUID)

    var kind: SourceKind {
        switch self {
        case .careTeamMember: .careTeamMember
        case .caregiver: .caregiver
        }
    }

    var id: UUID {
        switch self {
        case .careTeamMember(let id), .caregiver(let id): id
        }
    }
}

/// A Criterion in a draft. `outOf` is used by `trials` only. The Prompt Level is optional; its ordinal is
/// copied when the Goal is saved.
struct GoalCriterion: Codable, Equatable, Sendable {
    var kind: CriterionKind
    var target: Int
    var outOf: Int = 0
    var promptLevelID: UUID?
}

/// A new Goal. `periodID` nil means the member's open period (or, in `startPeriod`, the new one).
struct GoalDraft: Equatable {
    var domain: String
    var text: String
    var source: GoalSource
    var type: GoalType
    var parentGoalID: UUID?
    var criterion: GoalCriterion?
    var context: String = ""
    var periodID: UUID?
    var baseline: String = ""
    /// The Care Team Member a Caregiver's Goal is proposed to. Required for a `caregiver` source.
    var proposedTo: UUID?
}

/// The editable fields of an existing Goal. `originalText` must equal the stored one.
struct GoalEdit: Equatable {
    var originalText: String
    var caregiverText: String
    var domain: String
    var type: GoalType
    var parentGoalID: UUID?
    var criterion: GoalCriterion?
    var context: String = ""
    var baseline: String = ""
}

/// The revision snapshot: every field of a Goal except its identity and revision pointer.
struct GoalSnapshot: Codable, Equatable {
    var domain: String
    var originalText: String
    var caregiverText: String
    var sourceKind: String
    var sourceID: UUID
    var origin: String
    var type: String
    var parentGoalID: UUID?
    var criterionKind: String
    var criterionTarget: Int
    var criterionOutOf: Int
    var criterionPromptLevelID: UUID?
    var criterionPromptLevelOrdinal: Int
    var context: String
    var periodID: UUID
    var pastPeriodIDs: [UUID]
    var baseline: String
    var reviewStatus: String
    var revisedFrom: UUID?
    var proposedTo: UUID?
    var lineage: String
    var retired: Bool
    var closedAt: Date?
}

/// What happens to one open Goal when a new Goal Period starts.
enum LineageChoice: Equatable {
    case carriedOver
    case revised(GoalDraft)
    case retired
}

/// The Store for Goal Periods and Goals (spine AD-4, AD-5, AD-9; FR-4, FR-6).
@MainActor
@Observable
final class GoalStore {
    @ObservationIgnored let store: StoreContext

    init(_ store: StoreContext) { self.store = store }

    // MARK: Reads

    /// The member's open Goal Period, if any.
    func openPeriod(for member: CareTeamMember) -> GoalPeriod? {
        ((try? fetchPeriods(memberID: member.id)) ?? []).first { $0.status == .open }
    }

    /// The member's periods, oldest first.
    func periods(for member: CareTeamMember) -> [GoalPeriod] { (try? fetchPeriods(memberID: member.id)) ?? [] }

    /// Every Goal that is or was in the period, closed ones included.
    func goals(in period: GoalPeriod) -> [Goal] { (try? fetchGoals(in: period.id)) ?? [] }

    func goal(id: UUID) -> Goal? { try? fetchGoal(id) }

    /// How many Goals the Family has, of any status.
    var goalCount: Int { (try? store.context.fetchCount(FetchDescriptor<Goal>())) ?? 0 }

    /// The Goal followed back through `revisedFrom`: newest first, the first Goal last.
    func lineage(of goal: Goal) -> [Goal] {
        var chain = [goal]
        var seen: Set<UUID> = [goal.id]
        var current = goal
        while let previous = current.revisedFrom, !seen.contains(previous), let next = try? fetchGoal(previous) {
            chain.append(next)
            seen.insert(next.id)
            current = next
        }
        return chain
    }

    /// The snapshot equal to the Goal's current fields.
    static func snapshot(of goal: Goal) -> GoalSnapshot {
        GoalSnapshot(domain: goal.domain, originalText: goal.originalText, caregiverText: goal.caregiverText,
                     sourceKind: goal.sourceKindRaw, sourceID: goal.sourceID, origin: goal.originRaw, type: goal.typeRaw,
                     parentGoalID: goal.parentGoalID, criterionKind: goal.criterionKindRaw,
                     criterionTarget: goal.criterionTarget, criterionOutOf: goal.criterionOutOf,
                     criterionPromptLevelID: goal.criterionPromptLevelID,
                     criterionPromptLevelOrdinal: goal.criterionPromptLevelOrdinal, context: goal.context,
                     periodID: goal.periodID, pastPeriodIDs: goal.pastPeriodIDs, baseline: goal.baseline,
                     reviewStatus: goal.reviewStatusRaw, revisedFrom: goal.revisedFrom, proposedTo: goal.proposedTo,
                     lineage: goal.lineageRaw, retired: goal.retired, closedAt: goal.closedAt)
    }

    // MARK: Goal Periods

    /// Starts the member's first period. Throws `invalid` if the member already has an open one.
    @discardableResult
    func startFirstPeriod(for member: CareTeamMember, start: LocalDate, end: LocalDate, label: String = "") throws -> GoalPeriod {
        guard end >= start else { throw StoreError.invalid("dates") }
        let family = try requireFamily()
        guard try fetchPeriods(memberID: member.id).allSatisfy({ $0.status != .open }) else { throw StoreError.invalid("open period") }
        return try store.perform { attribution in
            let period = insertPeriod(member: member.id, start: start, end: end, label: label, family: family, attribution: attribution)
            store.audit(.goalPeriodStarted, subjectID: period.id, family: family, attribution: attribution)
            return period
        }
    }

    /// Closes the member's open period and opens a new one, applying one lineage choice per open Goal, plus the
    /// new Goals, in one save. Everything is validated before anything is written.
    @discardableResult
    func startPeriod(for member: CareTeamMember, start: LocalDate, end: LocalDate, label: String = "",
                     choices: [UUID: LineageChoice], newGoals: [GoalDraft]) throws -> GoalPeriod {
        guard end >= start else { throw StoreError.invalid("dates") }
        let family = try requireFamily()
        let periods = try fetchPeriods(memberID: member.id)
        guard let old = periods.first(where: { $0.status == .open }) else { throw StoreError.invalid("no open period") }
        guard let oldStart = old.start, start > oldStart else { throw StoreError.invalid("start") }
        let openGoals = try fetchGoals(in: old.id).filter { $0.periodID == old.id && !$0.isClosed }
        guard Set(choices.keys) == Set(openGoals.map(\.id)) else { throw StoreError.invalid("choices") }
        var preparedRevisions: [UUID: Prepared] = [:]
        for goal in openGoals {
            if case .revised(let draft) = choices[goal.id] {
                preparedRevisions[goal.id] = try prepare(draft, memberID: member.id, periodMustBeNil: true)
            }
        }
        let preparedNew = try newGoals.map { try prepare($0, memberID: member.id, periodMustBeNil: true) }

        return try store.perform { attribution in
            old.status = .closed
            if let oldEnd = old.end, oldEnd >= start { old.endDate = start.adding(days: -1).isoString }
            let period = insertPeriod(member: member.id, start: start, end: end, label: label, family: family, attribution: attribution)
            for goal in openGoals.sorted(by: { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }) {
                switch choices[goal.id] {
                case .carriedOver:
                    goal.pastPeriodIDs.append(old.id)
                    goal.periodID = period.id
                    goal.lineage = .carriedOver
                    try appendRevision(goal, kind: .edited, family: family, attribution: attribution)
                    store.audit(.goalEdited, subjectID: goal.id, family: family, attribution: attribution)
                case .revised:
                    guard let prepared = preparedRevisions[goal.id] else { throw StoreError.invalid("choices") }
                    try close(goal, retired: false, family: family, attribution: attribution)
                    try insertGoal(prepared, periodID: period.id, lineage: .revised, revisedFrom: goal.id,
                                   family: family, attribution: attribution)
                case .retired:
                    try close(goal, retired: true, family: family, attribution: attribution)
                case nil:
                    throw StoreError.invalid("choices")
                }
            }
            for prepared in preparedNew {
                try insertGoal(prepared, periodID: period.id, lineage: .new, revisedFrom: nil, family: family, attribution: attribution)
            }
            store.audit(.goalPeriodStarted, subjectID: period.id, family: family, attribution: attribution)
            return period
        }
    }

    // MARK: Goals

    /// Creates a Goal in an open period of the member it is from. A Care Team Goal is `prescribed` and
    /// `confirmed`; a Caregiver's is `parentProposed` and `proposed`.
    @discardableResult
    func createGoal(_ draft: GoalDraft) throws -> Goal {
        let family = try requireFamily()
        let owner = try ownerID(of: draft)
        let periodID: UUID
        if let given = draft.periodID {
            periodID = given
        } else if let open = try fetchPeriods(memberID: owner).first(where: { $0.status == .open }) {
            periodID = open.id
        } else {
            throw StoreError.invalid("period")
        }
        guard let period = try fetchPeriods(memberID: owner).first(where: { $0.id == periodID }), period.status == .open else {
            throw StoreError.invalid("period")
        }
        let prepared = try prepare(draft, memberID: owner, periodMustBeNil: false)
        return try store.perform { attribution in
            try insertGoal(prepared, periodID: period.id, lineage: .new, revisedFrom: nil, family: family, attribution: attribution)
        }
    }

    /// Edits an open Goal. The Caregiver's wording goes in `caregiverText`; `originalText` never changes.
    func editGoal(_ goal: Goal, _ edit: GoalEdit) throws {
        guard !goal.isClosed else { throw StoreError.invalid("closed") }
        guard edit.originalText.trimmingCharacters(in: .whitespacesAndNewlines) == goal.originalText else { throw StoreError.invalid("originalText") }
        let domain = edit.domain.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !domain.isEmpty else { throw StoreError.invalid("domain") }
        try checkParent(edit.parentGoalID, goalID: goal.id)
        let criterion = try storedCriterion(edit.criterion, type: edit.type, keeping: goal)
        let family = try requireFamily()
        try store.perform { attribution in
            goal.caregiverText = edit.caregiverText.trimmingCharacters(in: .whitespacesAndNewlines)
            goal.domain = domain
            goal.typeRaw = edit.type.rawValue
            goal.parentGoalID = edit.parentGoalID
            criterion.apply(to: goal)
            goal.context = edit.context.trimmingCharacters(in: .whitespacesAndNewlines)
            goal.baseline = edit.baseline.trimmingCharacters(in: .whitespacesAndNewlines)
            try appendRevision(goal, kind: .edited, family: family, attribution: attribution)
            store.audit(.goalEdited, subjectID: goal.id, family: family, attribution: attribution)
        }
    }

    /// Moves a parent-proposed Goal forward in review. Backwards or sideways, or a Care Team Goal, throws `invalid`.
    func setReviewStatus(_ goal: Goal, _ status: ReviewStatus) throws {
        guard !goal.isClosed else { throw StoreError.invalid("closed") }
        guard goal.origin == .parentProposed, let current = goal.reviewStatus, status > current else {
            throw StoreError.invalid("reviewStatus")
        }
        let family = try requireFamily()
        try store.perform { attribution in
            goal.reviewStatusRaw = status.rawValue
            try appendRevision(goal, kind: .edited, family: family, attribution: attribution)
            store.audit(.goalReviewStatusChanged, subjectID: goal.id, family: family, attribution: attribution)
        }
    }

    // MARK: Internals

    /// A draft that passed validation, with its Criterion resolved.
    private struct Prepared {
        let draft: GoalDraft
        let domain: String
        let text: String
        let criterion: StoredCriterion
        let proposedTo: UUID?
    }

    private struct StoredCriterion {
        var kindRaw = ""
        var target = 0
        var outOf = 0
        var levelID: UUID?
        var ordinal = 0

        func apply(to goal: Goal) {
            goal.criterionKindRaw = kindRaw
            goal.criterionTarget = target
            goal.criterionOutOf = outOf
            goal.criterionPromptLevelID = levelID
            goal.criterionPromptLevelOrdinal = ordinal
        }
    }

    private func requireFamily() throws -> Family {
        guard let family = try store.context.fetch(FetchDescriptor<Family>()).first else { throw StoreError.noFamily }
        return family
    }

    private func fetchPeriods(memberID: UUID) throws -> [GoalPeriod] {
        try store.context.fetch(FetchDescriptor<GoalPeriod>()).filter { $0.memberID == memberID }
            .sorted { ($0.startDate, $0.createdAt, $0.id.uuidString) < ($1.startDate, $1.createdAt, $1.id.uuidString) }
    }

    private func fetchGoals(in periodID: UUID) throws -> [Goal] {
        try store.context.fetch(FetchDescriptor<Goal>())
            .filter { $0.periodID == periodID || $0.pastPeriodIDs.contains(periodID) }
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }

    private func fetchGoal(_ id: UUID) throws -> Goal? {
        try store.context.fetch(FetchDescriptor<Goal>()).first { $0.id == id }
    }

    private func memberExists(_ id: UUID) throws -> Bool {
        try store.context.fetch(FetchDescriptor<CareTeamMember>()).contains { $0.id == id }
    }

    /// The Care Team Member whose period the Goal belongs to: its Source member, or `proposedTo`.
    private func ownerID(of draft: GoalDraft) throws -> UUID {
        switch draft.source {
        case .careTeamMember(let id):
            guard try memberExists(id) else { throw StoreError.invalid("source") }
            return id
        case .caregiver(let id):
            guard try store.context.fetch(FetchDescriptor<Caregiver>()).contains(where: { $0.id == id }) else {
                throw StoreError.invalid("source")
            }
            guard let to = draft.proposedTo, try memberExists(to) else { throw StoreError.invalid("proposedTo") }
            return to
        }
    }

    private func prepare(_ draft: GoalDraft, memberID: UUID, periodMustBeNil: Bool) throws -> Prepared {
        if periodMustBeNil && draft.periodID != nil { throw StoreError.invalid("period") }
        guard try ownerID(of: draft) == memberID else { throw StoreError.invalid("member") }
        let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let domain = draft.domain.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw StoreError.invalid("text") }
        guard !domain.isEmpty else { throw StoreError.invalid("domain") }
        try checkParent(draft.parentGoalID, goalID: nil)
        let criterion = try storedCriterion(draft.criterion, type: draft.type, keeping: nil)
        let proposedTo: UUID? = draft.source.kind == .caregiver ? memberID : nil
        return Prepared(draft: draft, domain: domain, text: text, criterion: criterion, proposedTo: proposedTo)
    }

    private func checkParent(_ parentID: UUID?, goalID: UUID?) throws {
        guard let parentID else { return }
        guard try fetchGoal(parentID) != nil else { throw StoreError.invalid("parentGoalID") }
        guard let goalID else { return }
        var seen: Set<UUID> = []
        var next: UUID? = parentID
        while let id = next {
            guard id != goalID else { throw StoreError.invalid("parentGoalID") }
            guard seen.insert(id).inserted else { break }
            next = try fetchGoal(id)?.parentGoalID
        }
    }

    /// Validates a Criterion and copies the Prompt Level ordinal. An unchanged level of the Goal being edited
    /// keeps its stored snapshot even if it was retired since.
    private func storedCriterion(_ criterion: GoalCriterion?, type: GoalType, keeping goal: Goal?) throws -> StoredCriterion {
        guard type == .structured else { return StoredCriterion() }
        guard let criterion, criterion.target > 0 else { throw StoreError.invalid("criterion") }
        var stored = StoredCriterion(kindRaw: criterion.kind.rawValue, target: criterion.target)
        if criterion.kind == .trials {
            guard criterion.outOf >= criterion.target else { throw StoreError.invalid("criterion") }
            stored.outOf = criterion.outOf
        }
        if let levelID = criterion.promptLevelID {
            if let goal, goal.criterionPromptLevelID == levelID {
                stored.levelID = levelID
                stored.ordinal = goal.criterionPromptLevelOrdinal
            } else {
                guard let level = try store.context.fetch(FetchDescriptor<PromptLevel>()).first(where: { $0.id == levelID }),
                      level.retiredAt == nil else { throw StoreError.invalid("promptLevel") }
                stored.levelID = levelID
                stored.ordinal = level.ordinal
            }
        }
        return stored
    }

    private func insertPeriod(member: UUID, start: LocalDate, end: LocalDate, label: String,
                              family: Family, attribution: Attribution) -> GoalPeriod {
        let period = GoalPeriod(familyID: family.id, memberID: member, start: start, end: end,
                                label: label.trimmingCharacters(in: .whitespacesAndNewlines), createdAt: attribution.recordedAt)
        store.context.insert(period)
        period.family = family
        return period
    }

    @discardableResult
    private func insertGoal(_ prepared: Prepared, periodID: UUID, lineage: Lineage, revisedFrom: UUID?,
                            family: Family, attribution: Attribution) throws -> Goal {
        let draft = prepared.draft
        let goal = Goal(familyID: family.id, createdAt: attribution.recordedAt)
        store.context.insert(goal)
        goal.family = family
        goal.domain = prepared.domain
        goal.originalText = prepared.text
        goal.sourceKindRaw = draft.source.kind.rawValue
        goal.sourceID = draft.source.id
        let careTeam = draft.source.kind == .careTeamMember
        goal.originRaw = (careTeam ? GoalOrigin.prescribed : .parentProposed).rawValue
        goal.reviewStatusRaw = (careTeam ? ReviewStatus.confirmed : .proposed).rawValue
        goal.proposedTo = prepared.proposedTo
        goal.typeRaw = draft.type.rawValue
        goal.parentGoalID = draft.parentGoalID
        prepared.criterion.apply(to: goal)
        goal.context = draft.context.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.baseline = draft.baseline.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.periodID = periodID
        goal.lineage = lineage
        goal.revisedFrom = revisedFrom
        try appendRevision(goal, kind: .created, family: family, attribution: attribution)
        store.audit(.goalCreated, subjectID: goal.id, family: family, attribution: attribution)
        return goal
    }

    private func close(_ goal: Goal, retired: Bool, family: Family, attribution: Attribution) throws {
        goal.closedAt = attribution.recordedAt
        goal.retired = retired
        try appendRevision(goal, kind: .edited, family: family, attribution: attribution)
        store.audit(.goalClosed, subjectID: goal.id, family: family, attribution: attribution)
    }

    private func appendRevision(_ goal: Goal, kind: RevisionKind, family: Family, attribution: Attribution) throws {
        let revision = try RevisionLog.append(GoalRevision.self, to: goal, kind: kind, snapshot: Self.snapshot(of: goal),
                                              attribution: attribution, in: store)
        revision.familyID = family.id
        revision.family = family
    }
}

// MARK: - Strategies, Restrictions and the Restriction set (Story 27.4)

/// A new Strategy. A Care Team Member's is `prescribed`; a Caregiver's is `parentProposed`. At least one Goal.
struct StrategyDraft: Equatable {
    var text: String
    var source: GoalSource
    var goalIDs: [UUID]
}

/// The editable fields of an existing Strategy. `originalText` must equal the stored one.
struct StrategyEdit: Equatable {
    var originalText: String
    var caregiverText: String
    var goalIDs: [UUID]
}

/// A new Restriction. Only a Care Team Member can be its Source. No Goals means Family-level.
struct RestrictionDraft: Equatable {
    var text: String
    var source: GoalSource
    var goalIDs: [UUID] = []
    var avoidTerms: [String] = []
}

/// The editable fields of an existing Restriction. `originalText` must equal the stored one.
struct RestrictionEdit: Equatable {
    var originalText: String
    var caregiverText: String
    var goalIDs: [UUID]
    var avoidTerms: [String]
}

/// The revision snapshot of a Strategy.
struct StrategySnapshot: Codable, Equatable {
    var originalText: String
    var caregiverText: String
    var sourceKind: String
    var sourceID: UUID
    var origin: String
    var goalIDs: [UUID]
}

/// The revision snapshot of a Restriction.
struct RestrictionSnapshot: Codable, Equatable {
    var originalText: String
    var caregiverText: String
    var sourceKind: String
    var sourceID: UUID
    var origin: String
    var goalIDs: [UUID]
    var avoidTerms: [String]
    var retiredAt: Date?
}

extension GoalStore {
    // MARK: Reads

    /// The Strategies attached to the Goal, oldest first.
    func strategies(for goal: Goal) throws -> [Strategy] {
        try store.context.fetch(FetchDescriptor<Strategy>()).filter { $0.goalIDs.contains(goal.id) }
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }

    /// The Restrictions attached to the Goal, or the Family-level ones for `nil`, oldest first. Retired ones are
    /// included (`isRetired`); `restrictionSet()` leaves them out.
    func restrictions(for goal: Goal?) throws -> [Restriction] {
        try store.context.fetch(FetchDescriptor<Restriction>())
            .filter { restriction in goal.map { restriction.goalIDs.contains($0.id) } ?? restriction.goalIDs.isEmpty }
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }

    /// The Family's live Restriction set: Restrictions that are not retired and the Child Profile sensitivities
    /// marked "avoid", read now (no copies), with `Family.restrictionSetVersion`. Throws if a fetch fails; the
    /// caller then passes `nil` to the Guardrail.
    func restrictionSet() throws -> RestrictionSet {
        let family = try requireFamily()
        var entries: [RestrictionEntry] = []
        let live = try store.context.fetch(FetchDescriptor<Restriction>()).filter { !$0.isRetired }
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
        for r in live {
            let texts = [r.originalText, r.caregiverText].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            entries.append(RestrictionEntry(id: r.id, kind: .restriction, texts: texts, avoidTerms: r.avoidTerms, goalIDs: r.goalIDs))
        }
        let avoid = try store.context.fetch(FetchDescriptor<Sensitivity>()).filter(\.avoid)
            .sorted { ($0.ordinal, $0.id.uuidString) < ($1.ordinal, $1.id.uuidString) }
        for s in avoid { entries.append(RestrictionEntry(id: s.id, kind: .sensitivity, texts: [s.text])) }
        return RestrictionSet(version: family.restrictionSetVersion, entries: entries)
    }

    static func snapshot(of strategy: Strategy) -> StrategySnapshot {
        StrategySnapshot(originalText: strategy.originalText, caregiverText: strategy.caregiverText,
                         sourceKind: strategy.sourceKindRaw, sourceID: strategy.sourceID, origin: strategy.originRaw,
                         goalIDs: strategy.goalIDs)
    }

    static func snapshot(of restriction: Restriction) -> RestrictionSnapshot {
        RestrictionSnapshot(originalText: restriction.originalText, caregiverText: restriction.caregiverText,
                            sourceKind: restriction.sourceKindRaw, sourceID: restriction.sourceID, origin: restriction.originRaw,
                            goalIDs: restriction.goalIDs, avoidTerms: restriction.avoidTerms, retiredAt: restriction.retiredAt)
    }

    // MARK: Strategies

    /// Creates a Strategy attached to open Goals. A Care Team Member's is `prescribed`, a Caregiver's `parentProposed`.
    @discardableResult
    func createStrategy(_ draft: StrategyDraft) throws -> Strategy {
        let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw StoreError.invalid("text") }
        let goalIDs = Self.unique(draft.goalIDs)
        guard !goalIDs.isEmpty else { throw StoreError.invalid("goals") }
        let family = try requireFamily()
        try checkSource(draft.source)
        try checkAttachable(goalIDs, keeping: [])
        return try store.perform { attribution in
            let strategy = Strategy(familyID: family.id, createdAt: attribution.recordedAt)
            store.context.insert(strategy)
            strategy.family = family
            strategy.originalText = text
            strategy.sourceKindRaw = draft.source.kind.rawValue
            strategy.sourceID = draft.source.id
            strategy.originRaw = (draft.source.kind == .careTeamMember ? GoalOrigin.prescribed : .parentProposed).rawValue
            strategy.goalIDs = goalIDs
            let revision = try RevisionLog.append(StrategyRevision.self, to: strategy, kind: .created,
                                                  snapshot: Self.snapshot(of: strategy), attribution: attribution, in: store)
            revision.familyID = family.id
            revision.family = family
            store.audit(.strategySaved, subjectID: strategy.id, family: family, attribution: attribution)
            return strategy
        }
    }

    /// Edits a Strategy's Caregiver wording or Goals. `originalText` never changes.
    func editStrategy(_ strategy: Strategy, _ edit: StrategyEdit) throws {
        guard edit.originalText.trimmingCharacters(in: .whitespacesAndNewlines) == strategy.originalText else {
            throw StoreError.invalid("originalText")
        }
        let goalIDs = Self.unique(edit.goalIDs)
        guard !goalIDs.isEmpty else { throw StoreError.invalid("goals") }
        let family = try requireFamily()
        try checkAttachable(goalIDs, keeping: strategy.goalIDs)
        try store.perform { attribution in
            strategy.caregiverText = edit.caregiverText.trimmingCharacters(in: .whitespacesAndNewlines)
            strategy.goalIDs = goalIDs
            let revision = try RevisionLog.append(StrategyRevision.self, to: strategy, kind: .edited,
                                                  snapshot: Self.snapshot(of: strategy), attribution: attribution, in: store)
            revision.familyID = family.id
            revision.family = family
            store.audit(.strategySaved, subjectID: strategy.id, family: family, attribution: attribution)
        }
    }

    // MARK: Restrictions

    /// Creates a Restriction from a Care Team Member (`prescribed`). Increments `restrictionSetVersion` by 1.
    @discardableResult
    func createRestriction(_ draft: RestrictionDraft) throws -> Restriction {
        let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw StoreError.invalid("text") }
        guard draft.source.kind == .careTeamMember else { throw StoreError.invalid("source") }
        let goalIDs = Self.unique(draft.goalIDs)
        let family = try requireFamily()
        try checkSource(draft.source)
        try checkAttachable(goalIDs, keeping: [])
        return try store.perform { attribution in
            let restriction = Restriction(familyID: family.id, createdAt: attribution.recordedAt)
            store.context.insert(restriction)
            restriction.family = family
            restriction.originalText = text
            restriction.sourceKindRaw = draft.source.kind.rawValue
            restriction.sourceID = draft.source.id
            restriction.originRaw = GoalOrigin.prescribed.rawValue
            restriction.goalIDs = goalIDs
            restriction.avoidTerms = Self.cleanTerms(draft.avoidTerms)
            try appendRevision(restriction, kind: .created, family: family, attribution: attribution)
            family.restrictionSetVersion += 1
            store.audit(.restrictionSaved, subjectID: restriction.id, family: family, attribution: attribution)
            return restriction
        }
    }

    /// Edits a live Restriction's Caregiver wording, avoid terms or Goals. Increments `restrictionSetVersion` by 1.
    func editRestriction(_ restriction: Restriction, _ edit: RestrictionEdit) throws {
        guard !restriction.isRetired else { throw StoreError.invalid("retired") }
        guard edit.originalText.trimmingCharacters(in: .whitespacesAndNewlines) == restriction.originalText else {
            throw StoreError.invalid("originalText")
        }
        let goalIDs = Self.unique(edit.goalIDs)
        let family = try requireFamily()
        try checkAttachable(goalIDs, keeping: restriction.goalIDs)
        try store.perform { attribution in
            restriction.caregiverText = edit.caregiverText.trimmingCharacters(in: .whitespacesAndNewlines)
            restriction.goalIDs = goalIDs
            restriction.avoidTerms = Self.cleanTerms(edit.avoidTerms)
            try appendRevision(restriction, kind: .edited, family: family, attribution: attribution)
            family.restrictionSetVersion += 1
            store.audit(.restrictionSaved, subjectID: restriction.id, family: family, attribution: attribution)
        }
    }

    /// Retires a Restriction: it stays for history and leaves the set. Increments `restrictionSetVersion` by 1.
    func retireRestriction(_ restriction: Restriction) throws {
        guard !restriction.isRetired else { throw StoreError.invalid("retired") }
        let family = try requireFamily()
        try store.perform { attribution in
            restriction.retiredAt = attribution.recordedAt
            try appendRevision(restriction, kind: .edited, family: family, attribution: attribution)
            family.restrictionSetVersion += 1
            store.audit(.restrictionRetired, subjectID: restriction.id, family: family, attribution: attribution)
        }
    }

    // MARK: Internals

    private static func unique(_ ids: [UUID]) -> [UUID] {
        var seen: Set<UUID> = []
        return ids.filter { seen.insert($0).inserted }
    }

    private static func cleanTerms(_ terms: [String]) -> [String] {
        var seen: Set<String> = []
        return terms.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// The Source must be an existing Care Team Member or Caregiver.
    private func checkSource(_ source: GoalSource) throws {
        switch source {
        case .careTeamMember(let id):
            guard try store.context.fetch(FetchDescriptor<CareTeamMember>()).contains(where: { $0.id == id }) else { throw StoreError.invalid("source") }
        case .caregiver(let id):
            guard try store.context.fetch(FetchDescriptor<Caregiver>()).contains(where: { $0.id == id }) else { throw StoreError.invalid("source") }
        }
    }

    /// Every Goal newly attached must exist and be open. Goals already attached may have closed since.
    private func checkAttachable(_ ids: [UUID], keeping existing: [UUID]) throws {
        let goals = try store.context.fetch(FetchDescriptor<Goal>())
        for id in ids where !existing.contains(id) {
            guard let goal = goals.first(where: { $0.id == id }), !goal.isClosed else { throw StoreError.invalid("goals") }
        }
    }

    private func appendRevision(_ restriction: Restriction, kind: RevisionKind, family: Family, attribution: Attribution) throws {
        let revision = try RevisionLog.append(RestrictionRevision.self, to: restriction, kind: kind,
                                              snapshot: Self.snapshot(of: restriction), attribution: attribution, in: store)
        revision.familyID = family.id
        revision.family = family
    }
}
