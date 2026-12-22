import Foundation

/// Day, week and range bucketing (spine AD-7). The only code that uses `Calendar`.
///
/// `weekStart` is the rule in force; a change is kept as `previousWeekStart` until `effectiveFrom`. Before
/// `effectiveFrom` the old rule applies. The week that starts at `effectiveFrom` runs to the day before the
/// first new week-start day after it (a shorter transition week, or a normal one if they coincide).
nonisolated struct FamilyCalendar: Equatable, Sendable {
    let weekStart: Weekday
    let previousWeekStart: Weekday?
    let effectiveFrom: LocalDate?

    init(weekStart: Weekday = .monday, previousWeekStart: Weekday? = nil, effectiveFrom: LocalDate? = nil) {
        self.weekStart = weekStart
        self.previousWeekStart = previousWeekStart
        self.effectiveFrom = effectiveFrom
    }

    /// The local date of an instant in the zone stored with it. An unknown identifier means GMT.
    func day(of instant: Date, timeZoneID: String) -> LocalDate {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZoneID) ?? TimeZone(identifier: "GMT") ?? .gmt
        let parts = calendar.dateComponents([.year, .month, .day], from: instant)
        return LocalDate(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// The first day of the week that holds `date`.
    func weekStart(containing date: LocalDate) -> LocalDate {
        if let effectiveFrom, let previousWeekStart {
            if date < effectiveFrom { return Self.start(of: date, rule: previousWeekStart) }
            return max(Self.start(of: date, rule: weekStart), effectiveFrom)
        }
        return Self.start(of: date, rule: weekStart)
    }

    /// The days of the week that holds `date`, first to last.
    func week(containing date: LocalDate) -> ClosedRange<LocalDate> {
        let first = weekStart(containing: date)
        if let effectiveFrom, previousWeekStart != nil, first < effectiveFrom {
            return first...first.adding(days: 6)
        }
        for offset in 1...7 {
            let next = first.adding(days: offset)
            if next.weekday == weekStart { return first...next.adding(days: -1) }
        }
        return first...first.adding(days: 6)
    }

    func week(of instant: Date, timeZoneID: String) -> ClosedRange<LocalDate> {
        week(containing: day(of: instant, timeZoneID: timeZoneID))
    }

    /// Whether the local date of `date` (in `timeZoneID`) falls in `range`.
    func contains(_ range: ClosedRange<LocalDate>, _ date: Date, timeZoneID: String) -> Bool {
        range.contains(day(of: date, timeZoneID: timeZoneID))
    }

    /// The day a week-start change made on `date` takes effect: the day after the old rule's current week ends.
    static func effectiveFrom(changingOn date: LocalDate, old: Weekday) -> LocalDate {
        start(of: date, rule: old).adding(days: 7)
    }

    private static func start(of date: LocalDate, rule: Weekday) -> LocalDate {
        let back = (date.weekday.number - rule.number + 7) % 7
        return date.adding(days: -back)
    }
}
