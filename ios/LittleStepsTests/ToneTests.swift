import Foundation
import Testing
@testable import LittleSteps

/// The tone check (ported from the web `tone.ts` and its tests, extended for the iPhone).
struct ToneTests {
    @Test(arguments: [
        ("Missed", "You Missed a day"),
        ("Session failed", "Session failed."),
        ("Insufficient data", "insufficient data to show a trend"),
        ("No progress", "NO PROGRESS this week"),
        ("Network error", "Network error, try later"),
        ("Error 500", "Error 500"),
        ("Something went wrong", "Something   went wrong"),
        ("Great job", "Great job, well done"),
        ("Great job", "Great\u{00A0}job"),
        ("Missed", "You \u{2018}Missed\u{2019} it"),
        ("/10", "Score: 8/10"),
        ("/10", "Rated /10"),
        ("x out of 10", "You got 8 out of 10"),
        // New rules
        ("streak", "3 day streak"),
        ("streak", "Keep your Streaks going"),
        ("failed", "Upload failed"),
        ("score", "Your score"),
        ("score", "Top scores"),
        ("!", "Welcome back!"),
        ("countdown", "Only 2 days left"),
        ("countdown", "%lld hours remaining"),
        ("countdown", "3 minute(s) left"),
        ("countdown", "%1$lld days remaining"),
        ("countdown", "Only a little time left"),
        ("Missed", "You missed a day"),
        ("failed", "Upload failure"),
        ("failed", "It fails"),
        ("failed", "Still failing"),
        ("failed", "Do not fail"),
        ("score", "You scored 5"),
        ("score", "Scoring is off"),
        ("countdown", "%arg days left"),
        ("countdown", "%@ days left"),
        ("countdown", "two days left"),
        ("countdown", "A day left"),
        ("countdown", "30 seconds left"),
        ("countdown", "3 weeks remaining"),
        ("countdown", "Only a few months remaining"),
        ("countdown", "several hours remaining"),
    ])
    func flags(label: String, text: String) {
        #expect(Tone.bannedPhrases(in: text).contains(label), "\"\(text)\" should be flagged as \(label)")
    }

    @Test(arguments: [
        "The notice was dismissed.",
        "Reading with Sam. 4 observations so far, too few to show a trend.",
        "Page 1/100",
        "Updated 2026/10",
        "Updated 2026/10/05",
        "Errors 5000 are not a thing",
        "A good start.",
        "remaining activities",
        "That's okay — logged as not today · Undo",
        "%lld items covered",
        "Please check this (%lld left)",
        "Your last backup was %lld days ago",
        "Scoreboard",
        "Failedover",
        "A day at the park",
        "Days and weeks go by",
        "Time left is up to you",
        "%arg day",
    ])
    func accepts(text: String) {
        #expect(Tone.bannedPhrases(in: text).isEmpty, "\"\(text)\" should pass, got \(Tone.bannedPhrases(in: text))")
    }

    /// One planted example per rule label: a rule that never matches (a bad pattern) would fail here.
    private static let examples: [String: [String]] = [
        "Missed": ["Missed"], "Session failed": ["Session failed"], "Insufficient data": ["Insufficient data"],
        "No progress": ["No progress"], "Network error": ["Network error"], "Error 500": ["Error 500"],
        "Something went wrong": ["Something went wrong"], "Great job": ["Great job"],
        "/10": ["8/10"], "x out of 10": ["8 out of 10"], "streak": ["streak"], "failed": ["failed"],
        "score": ["score"], "!": ["!"], "countdown": ["2 days left", "Only a little left"],
    ]

    @Test func everyRuleHasAPlantedExampleItFlags() {
        #expect(Set(Tone.labels) == Set(Self.examples.keys), "a rule has no planted example")
        for (label, texts) in Self.examples {
            for text in texts { #expect(Tone.bannedPhrases(in: text).contains(label), "\"\(text)\" should be flagged as \(label)") }
        }
        #expect(Tone.labels.count == 16, "a rule was added or removed")
    }

    @Test func aTextWithSeveralPhrasesListsEachOnce() {
        #expect(Tone.bannedPhrases(in: "Failed! Failed!") == ["failed", "!"])
    }
}
