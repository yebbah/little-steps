import Foundation
import Testing
@testable import LittleSteps

struct FamilyCalendarTests {
    private func date(_ iso: String) -> LocalDate { LocalDate(iso: iso)! }

    @Test func localDateArithmeticAndWeekdays() {
        #expect(date("1970-01-01").weekday == .thursday)
        #expect(date("2027-01-06").weekday == .wednesday)
        #expect(date("2027-01-31").adding(days: 1).isoString == "2027-02-01")
        #expect(date("2028-02-28").adding(days: 1).isoString == "2028-02-29")
        #expect(LocalDate(iso: "2027-02-30") == nil)
        #expect(LocalDate(iso: "") == nil)
        #expect(LocalDate(iso: "+123-01-01") == nil)
        #expect(LocalDate(iso: "2027-+1-01") == nil)
        #expect(LocalDate(iso: "-027-01-01") == nil)
        #expect(LocalDate(iso: "2027-01-0١") == nil)
        #expect(date("2027-01-04") < date("2027-01-05"))
    }

    @Test func mondayWeeks() {
        let calendar = FamilyCalendar()
        #expect(calendar.weekStart(containing: date("2027-01-06")) == date("2027-01-04"))
        #expect(calendar.week(containing: date("2027-01-10")) == date("2027-01-04")...date("2027-01-10"))
    }

    @Test func sundayRule() {
        let calendar = FamilyCalendar(weekStart: .sunday)
        #expect(calendar.week(containing: date("2027-01-06")) == date("2027-01-03")...date("2027-01-09"))
        #expect(calendar.weekStart(containing: date("2027-01-03")) == date("2027-01-03"))
    }

    @Test func weekStartChangeTakesEffectNextWeek() {
        let effective = FamilyCalendar.effectiveFrom(changingOn: date("2027-01-06"), old: .monday)
        #expect(effective == date("2027-01-11"))
        let calendar = FamilyCalendar(weekStart: .sunday, previousWeekStart: .monday, effectiveFrom: effective)
        #expect(calendar.week(containing: date("2027-01-06")) == date("2027-01-04")...date("2027-01-10"))
        #expect(calendar.week(containing: date("2027-01-11")) == date("2027-01-11")...date("2027-01-16"))
        #expect(calendar.week(containing: date("2027-01-16")) == date("2027-01-11")...date("2027-01-16"))
        #expect(calendar.week(containing: date("2027-01-17")) == date("2027-01-17")...date("2027-01-23"))
    }

    @Test func noTransitionWeekWhenTheNewDayFollowsTheOldWeek() {
        let effective = FamilyCalendar.effectiveFrom(changingOn: date("2027-01-06"), old: .monday)
        let calendar = FamilyCalendar(weekStart: .monday, previousWeekStart: .sunday, effectiveFrom: effective)
        #expect(calendar.week(containing: date("2027-01-12")) == date("2027-01-11")...date("2027-01-17"))
    }

    @Test func aChangeOnTheLastDayOfTheWeekStartsTomorrow() {
        #expect(FamilyCalendar.effectiveFrom(changingOn: date("2027-01-10"), old: .monday) == date("2027-01-11"))
        #expect(FamilyCalendar.effectiveFrom(changingOn: date("2027-01-04"), old: .monday) == date("2027-01-11"))
    }

    @Test func aLateEveningInstantBucketsToItsOwnLocalDate() throws {
        // 2027-01-04T10:30:00Z is 23:30 on 2027-01-04 in Auckland (UTC+13), and 10:30 the same day in GMT.
        let instant = try #require(ISO8601DateFormatter().date(from: "2027-01-04T10:30:00Z"))
        let calendar = FamilyCalendar()
        #expect(calendar.day(of: instant, timeZoneID: "Pacific/Auckland").isoString == "2027-01-04")
        // One hour later it is already 2027-01-05 in Auckland but still 2027-01-04 in GMT.
        let later = instant.addingTimeInterval(3600)
        #expect(calendar.day(of: later, timeZoneID: "Pacific/Auckland").isoString == "2027-01-05")
        #expect(calendar.day(of: later, timeZoneID: "GMT").isoString == "2027-01-04")
    }

    @Test func anUnknownZoneFallsBackToGMT() throws {
        let instant = try #require(ISO8601DateFormatter().date(from: "2027-01-04T23:30:00Z"))
        #expect(FamilyCalendar().day(of: instant, timeZoneID: "Not/AZone").isoString == "2027-01-04")
    }

    @Test func rangeContainment() throws {
        let instant = try #require(ISO8601DateFormatter().date(from: "2027-01-06T12:00:00Z"))
        let calendar = FamilyCalendar()
        let week = calendar.week(of: instant, timeZoneID: "GMT")
        #expect(week == date("2027-01-04")...date("2027-01-10"))
        #expect(calendar.contains(week, instant, timeZoneID: "GMT"))
        #expect(!calendar.contains(date("2027-01-11")...date("2027-01-17"), instant, timeZoneID: "GMT"))
    }

    @Test func epochDayMatchesGregorianCalendarOverTwoCenturies() {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = TimeZone(identifier: "GMT")!
        var day = LocalDate(year: 1900, month: 1, day: 1)
        let last = LocalDate(year: 2100, month: 12, day: 31)
        while day <= last {
            #expect(LocalDate(epochDay: day.epochDay) == day)
            let instant = Date(timeIntervalSince1970: Double(day.epochDay) * 86_400)
            let parts = gregorian.dateComponents([.year, .month, .day, .weekday], from: instant)
            #expect(parts.year == day.year && parts.month == day.month && parts.day == day.day)
            #expect(parts.weekday == day.weekday.number)
            day = day.adding(days: 1)
        }
    }
}
