import Foundation
import Testing
@testable import LittleSteps

/// `Localizable.xcstrings` read from the repository (found from this file's path, like `DesignDoc`), so the
/// tests check the file that ships and not a copy of it.
struct CatalogFile {
    /// Every key with all its texts (a plural or substitution entry has several).
    let entries: [String: [String]]
    /// The raw JSON of each entry, for the structure checks.
    let raw: [String: Any]

    static func url(from filePath: String = #filePath) -> URL {
        URL(fileURLWithPath: filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("LittleSteps/Resources/Localizable.xcstrings")
    }

    static func load() -> CatalogFile? {
        guard let data = try? Data(contentsOf: url()),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let strings = root["strings"] as? [String: Any] else { return nil }
        return CatalogFile(entries: strings.mapValues { values(in: $0) }, raw: strings)
    }

    var keys: Set<String> { Set(entries.keys) }

    /// All `value` texts under a node, including plural variations and substitutions.
    static func values(in node: Any) -> [String] {
        if let dict = node as? [String: Any] {
            var found: [String] = []
            for (key, child) in dict.sorted(by: { $0.key < $1.key }) {
                if key == "value", let text = child as? String { found.append(text) } else { found += values(in: child) }
            }
            return found
        }
        if let array = node as? [Any] { return array.flatMap { values(in: $0) } }
        return []
    }
}

struct CatalogTests {
    private static let keyFormat = #"^[a-z][a-zA-Z0-9]*(\.[a-z][a-zA-Z0-9]*)+$"#

    private static let leftOut = [
        "banner.offline", "error.offlineKept", "state.needsConnection", "error.removedFromFamily",
        "settings.addToHome", "settings.alreadyInstalled", "settings.installUnavailable",
        "nav.label", "nav.skip", "screen.titleFormat", "screen.settings.subject", "settings.back",
        "banner.deletionPending", "confirm.deleteFamily", "confirm.removeCaregiver", "confirm.leaveFamily",
        "invite.send", "invite.sent", "invite.resend", "invite.cancel", "invite.expired",
        "pwa.title", "pwa.body", "pwa.instructions", "pwa.add", "pwa.gotIt",
        "screen.notFound.title", "screen.notFound.subject", "screen.notFound.intro", "screen.notFound.back",
        "security.caregiverLeft", "security.caregiverJoined", "security.deletionRequested", "security.deletionCancelled",
    ]

    /// Every carried key (the web catalog less the left-out keys) with its text, sorted when a plural has several.
    /// The two reworded keys appear here with their 2026-12-22 text. Any removed or reworded key fails.
    private static let carried: [String: [String]] = [
        "banner.closeWithoutReview": ["Close without review"],
        "banner.dismiss": ["Dismiss notice: %@"],
        "banner.region": ["Notices"],
        "banner.reviewIt": ["Review it"],
        "banner.staleSession": ["Earlier practice is still open."],
        "banner.undo": ["Undo"],
        "confirm.deleteOriginal": ["The goals you confirmed stay. The file is removed."],
        "confirm.notNow": ["Not now"],
        "confirm.share": ["Share"],
        "confirm.shareLeaving": ["This will leave your family. Your summary will be shared outside LittleSteps."],
        "confirm.typeDelete": ["Type DELETE to confirm"],
        "consent.notGiven": ["LittleSteps needs your agreement to keep your family's information on this iPhone. You can read the cards again whenever you're ready."],
        "consent.pushDeclined": ["You'll see a gentle nudge in the app instead."],
        "empty.allHidden": ["Everything here is hidden. Show hidden."],
        "empty.favourites": ["No favourites yet — tap the heart on any activity."],
        "empty.firstGoal": ["Let's add your first goal."],
        "empty.goals": ["No goals yet. Add one from your therapist's sheet, or propose your own."],
        "empty.noIdeas": ["No new ideas right now. Try a favourite?"],
        "empty.noObservations": ["Nothing recorded in this period yet."],
        "empty.noPlan": ["Pick a few activities for this week?"],
        "empty.planDone": ["That's this week's plan. Anything extra is a bonus."],
        "empty.summaries": ["Before an appointment, make a summary for your therapist."],
        "error.cameraDenied": ["Camera access is off. You can pick a photo or file instead, or turn the camera on in Settings."],
        "error.cannotReadPage": ["We couldn't read the text on this page"],
        "error.checkThis": ["Please check this"],
        "error.checkThisLeft": ["Please check this (%lld left)"],
        "error.retry": ["Retry"],
        "error.saveRejected": ["Couldn't save just now. Your review is kept — try again."],
        "label.aiSuggested": ["AI-suggested · check with your therapist if unsure."],
        "label.proposedByYou": ["Proposed by you · not yet discussed with the care team."],
        "nav.activities": ["Activities"],
        "nav.family": ["Family"],
        "nav.goals": ["Goals"],
        "nav.share": ["Share"],
        "nav.today": ["Today"],
        "screen.activities.intro": ["Activities to practise will appear here."],
        "screen.activities.subject": ["Ideas to try"],
        "screen.family.intro": ["The people in your family will appear here."],
        "screen.family.subject": ["Your family"],
        "screen.goals.intro": ["Goals from your therapist and your own will appear here."],
        "screen.goals.subject": ["Your goals"],
        "screen.settings.intro": ["Choose how LittleSteps looks on this device."],
        "screen.settings.title": ["Settings"],
        "screen.share.intro": ["Summaries for your therapist will appear here."],
        "screen.share.subject": ["Summaries"],
        "screen.today.intro": ["Your day at a glance will appear here."],
        "screen.today.subject": ["Today's steps"],
        "settings.open": ["Settings"],
        "settings.theme": ["Theme"],
        "settings.theme.dark": ["Dark"],
        "settings.theme.light": ["Light"],
        "settings.theme.system": ["System"],
        "settings.themeChanged": ["Theme set to %@."],
        "state.aiSlow": ["Ideas are taking a moment"],
        "state.fewObservations": ["too few to show a trend"],
        "state.generatingSummary": ["Drafting your summary…"],
        "state.ideasComing": ["More ideas are on the way"],
        "state.limitedData": ["limited data"],
        "state.readingPage": ["Reading the page…"],
        "state.ready": ["Ready when you are."],
        "status.alreadyMarked": ["Already marked"],
        "status.feedbackSaved": ["Feedback saved. New Restrictions apply from the next Plan."],
        "status.ideaAdded": ["1 more idea added"],
        "status.itemsCovered": ["%lld items covered", "1 item covered"],
        "status.markSaved": ["Mark saved: %@ · Undo"],
        "status.notAttempted": ["That's okay — logged as not today · Undo"],
        "status.periodStarted": ["New period started."],
        "status.reviewSaved": ["Review saved."],
        "status.reviewedBy": ["Reviewed by %@"],
        "status.swapped": ["Swapped for %@ · Undo"],
        "status.uncovered": ["Uncovered: %@ · Undo"],
        "stepper.exceedsTried": ["Can't be more than %lld tried"],
        "stepper.maximum": ["%lld, maximum"],
        "stepper.minimum": ["%lld, minimum"],
        "surface.aiSuggested": ["AI-suggested"],
        "surface.close": ["Close"],
        "surface.sourceCareTeam": ["Care Team"],
        "surface.sourceProposed": ["Proposed by you"],
    ]

    /// Added or changed 2026-12-22 copy: key and the text of the single stringUnit (plural keys are checked apart).
    private static let added: [String: String] = [
        "consent.notGiven": "LittleSteps needs your agreement to keep your family's information on this iPhone. You can read the cards again whenever you're ready.",
        "error.cameraDenied": "Camera access is off. You can pick a photo or file instead, or turn the camera on in Settings.",
        "consent.agree": "I agree",
        "consent.back": "Back",
        "consent.card1.title": "What's kept on this phone",
        "consent.card1.body": "LittleSteps keeps your family's goals, plans and notes on this iPhone. Nothing is sent to a server, and there is no account to make. Only what you add is kept.",
        "consent.card2.title": "How on-device AI uses it",
        "consent.card2.body": "On iPhones that support it, some suggestions are made by AI that runs on this iPhone itself. Your information isn't sent anywhere for this. Every suggestion is labelled, and nothing is kept until you choose it.",
        "consent.card3.title": "How sharing a Summary works",
        "consent.card3.body": "You can make a Summary to share with your care team. You see it before it goes, and it's only shared when you choose to send it.",
        "consent.next": "Next",
        "consent.progress": "%1$lld of %2$lld",
        "consent.readCards": "Read the cards",
        "consent.saveFailed": "Couldn't save your agreement just now. Nothing was kept. Try again.",
        "reminder.offer": "Get a gentle reminder on plan days?",
        "reminder.body": "A few minutes of play today? %@ is ready.",
        "cover.title": "Cover before keeping",
        "cover.found": "We found these",
        "cover.everythingElse": "Everything else on the page",
        "cover.keep": "Keep %#@pages@ with %#@items@ covered",
        "backup.now": "Back up now",
        "backup.restore": "Restore from a file",
        "backup.folder": "Backup folder",
        "backup.notEncrypted": "This file is not encrypted. It stays under your control.",
        "confirm.restore": "This replaces everything on this iPhone with the backup from %@.",
        "settings.deleteEverything": "Delete everything",
        "confirm.deleteEverything": "Everything in LittleSteps on this iPhone will be deleted now. Back up first if you may want it again.",
        "state.aiUnavailable": "More ideas need Apple Intelligence, which isn't on this iPhone",
        // Story 26.4: core controls.
        "stepper.fewer": "Fewer %@",
        "stepper.more": "More %@",
        "stepper.trials": "Trials",
        "stepper.succeeded": "Succeeded",
        "stepper.tried": "Tried",
        "toggle.helpful": "Helpful",
        "toggle.favourite": "Favourite",
        "toggle.favouriteOn": "Favourite ✓",
        "toggle.hide": "Hide",
        "toggle.hidden": "Hidden ✓",
        "toggle.helpfulLabel": "Helpful: %@",
        "toggle.favouriteLabel": "Favourite %@",
        "toggle.hideLabel": "Hide %@",
        "control.expanded": "Expanded",
        "control.collapsed": "Collapsed",
        "unit.minutes": "minutes",
        // Story 26.5: surfaces.
        "confirm.cancel": "Cancel",
        // Story 27.4: Guardrail flags.
        "flag.restrictionConflict": "Conflicts with a recorded Restriction — check with your therapist",
        "flag.checkUnavailable": "Couldn't check this against your Restrictions — check with your therapist",
        // Story 27.6: demo mode and the data screen.
        "data.activity": "%1$@: %2$@",
        "data.ageBand": "Age band: %@",
        "data.avoid": "Avoid",
        "data.avoidTerms": "Avoid terms: %@",
        "data.criterion": "%1$lld of %2$lld at the %3$@ level",
        "data.drop": "Dropped",
        "data.empty": "Nothing is stored.",
        "data.goalMeta": "%1$@ · %2$@ · %3$@",
        "data.interests": "Interests: %@",
        "data.keep": "Kept",
        "data.levels": "Prompt Level wording: %@",
        "data.materials": "Materials: %@",
        "data.member": "%1$@, %2$@, %3$@",
        "data.nickname": "Nickname: %@",
        "data.noted": "Noted",
        "data.notes": "Engagement notes: %@",
        "data.prescribed": "Prescribed item %1$@: %2$@",
        "data.review.confirmed": "Confirmed",
        "data.review.discussed": "Discussed",
        "data.review.proposed": "Proposed",
        "data.role.earlyInterventionTeacher": "Early years teacher",
        "data.role.ot": "Occupational therapist",
        "data.role.other": "Other",
        "data.role.slp": "Speech and language therapist",
        "data.scope.family": "Family",
        "data.scope.goal": "Goal: %@",
        "data.section.careTeam": "Care Team",
        "data.section.child": "Child Profile",
        "data.section.goals": "Goals",
        "data.section.guardrail": "Guardrail",
        "data.section.restrictions": "Restrictions",
        "data.section.strategies": "Strategies",
        "data.sensitivity": "%1$@ (%2$@)",
        "data.setting.clinic": "Clinic",
        "data.setting.homeVisit": "Home visit",
        "data.setting.online": "Online",
        "data.setting.school": "School",
        "data.terms": "Status terms: %@",
        "data.unavailable": "Check unavailable",
        "data.title": "Stored records",
        "demo.label": "Demo data",
        // Story 3.2: the Family step and Settings.
        "familyStep.title": "Your name",
        "familyStep.continue": "Continue",
        "familyStep.createFailed": "Couldn't create your family just now. Nothing was kept. Try again.",
        "name.label": "Your name, as your family will see it",
        "name.hint": "A first name, or Mum or Dad, is fine.",
        "name.error.empty": "Add a name to continue.",
        "name.error.tooLong": "Use 40 characters or fewer.",
        "settings.displayName": "Display name",
        "settings.saveName": "Save name",
        "settings.nameSaved": "Name saved.",
        "settings.weekStart": "Week starts on",
        "settings.weekStartChanged": "Your week will start on %@ from next week.",
        "settings.saveFailed": "Couldn't save that just now. Nothing was changed. Try again.",
        "weekday.monday": "Monday", "weekday.tuesday": "Tuesday", "weekday.wednesday": "Wednesday",
        "weekday.thursday": "Thursday", "weekday.friday": "Friday", "weekday.saturday": "Saturday",
        "weekday.sunday": "Sunday",
    ]

    private func catalog() throws -> CatalogFile {
        try #require(CatalogFile.load(), "Localizable.xcstrings was not found at \(CatalogFile.url().path)")
    }

    @Test func theCatalogIsFoundAndIsEnglishOnly() throws {
        let data = try Data(contentsOf: CatalogFile.url())
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(root["sourceLanguage"] as? String == "en")
        let strings = try #require(root["strings"] as? [String: [String: Any]])
        #expect(strings.count > 50)
        for (key, entry) in strings {
            #expect(entry["extractionState"] as? String == "manual", "\(key) is not manual")
            let locs = entry["localizations"] as? [String: Any] ?? [:]
            #expect(Set(locs.keys) == ["en"], "\(key) has languages other than en")
        }
    }

    @Test func everyValuePassesTheToneCheck() throws {
        for (key, texts) in try catalog().entries.sorted(by: { $0.key < $1.key }) {
            for text in texts {
                #expect(Tone.bannedPhrases(in: text).isEmpty, "\(key): \"\(text)\" has \(Tone.bannedPhrases(in: text))")
            }
        }
    }

    @Test func keysHaveTheGroupNameFormat() throws {
        for key in try catalog().keys.sorted() {
            #expect(key.range(of: Self.keyFormat, options: .regularExpression) != nil, "bad key \(key)")
        }
    }

    @Test func valuesAreNotEmptyAndKeepNoBracePlaceholder() throws {
        for (key, texts) in try catalog().entries {
            #expect(!texts.isEmpty, "\(key) has no text")
            for text in texts {
                #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(key) is empty")
                #expect(!text.contains("{") && !text.contains("}"), "\(key) still has a {placeholder}")
            }
        }
    }

    @Test func everyLeftOutKeyIsAbsent() throws {
        let keys = try catalog().keys
        for key in Self.leftOut { #expect(!keys.contains(key), "\(key) must stay out of the catalog") }
        for key in keys {
            #expect(!key.hasPrefix("invite.") && !key.hasPrefix("pwa.") && !key.hasPrefix("security.")
                    && !key.hasPrefix("screen.notFound."), "\(key) is a left-out group")
        }
    }

    @Test func theCatalogHoldsExactlyTheCarriedAndAddedKeys() throws {
        let entries = try catalog().entries
        #expect(Self.carried.count == 78)
        let expected = Set(Self.carried.keys).union(Self.added.keys).union(["banner.backupStale"])
        #expect(expected.count == 185)
        #expect(Set(entries.keys).subtracting(expected).sorted() == [], "keys in the catalog that are neither carried nor added")
        #expect(expected.subtracting(entries.keys).sorted() == [], "carried or added keys missing from the catalog")
        for (key, texts) in Self.carried {
            #expect(entries[key]?.sorted() == texts.sorted(), "\(key) is missing or reworded")
        }
    }

    // MARK: Plural entries and format specifiers

    /// Every `plural` node in an entry: its `one` and `other` texts (nil when absent).
    private func pluralNodes(in node: Any) -> [[String: Any]] {
        guard let dict = node as? [String: Any] else { return [] }
        var found: [[String: Any]] = []
        for (key, child) in dict {
            if key == "plural", let plural = child as? [String: Any] { found.append(plural) }
            found += pluralNodes(in: child)
        }
        return found
    }

    private static let specifier = #"%%|%(?:\d+\$)?(?:@|lld)|%#@\w+@|%arg"#

    private func specifiers(_ text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: Self.specifier) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { Range($0.range, in: text).map { String(text[$0]) } }
            .filter { $0 != "%%" }.sorted()
    }

    @Test func everyPluralHasOneAndOther() throws {
        var plurals = 0
        for (key, node) in try catalog().raw {
            for plural in pluralNodes(in: node) {
                plurals += 1
                #expect(Set(plural.keys) == ["one", "other"], "\(key) needs exactly one and other")
            }
        }
        #expect(plurals == 4, "status.itemsCovered, banner.backupStale and the two cover.keep substitutions")
    }

    @Test func everySpecifierIsWellFormed() throws {
        let leftover = try NSRegularExpression(pattern: Self.specifier)
        for (key, texts) in try catalog().entries {
            for text in texts {
                let stripped = leftover.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
                #expect(!stripped.contains("%"), "\(key): \"\(text)\" has a malformed specifier (a literal percent is %%)")
            }
        }
    }

    @Test func pluralVariantsUseTheSameSpecifiers() throws {
        for (key, node) in try catalog().raw {
            for plural in pluralNodes(in: node) {
                let one = CatalogFile.values(in: plural["one"] as Any).first.map(specifiers) ?? []
                let other = CatalogFile.values(in: plural["other"] as Any).first.map(specifiers) ?? []
                // `one` may spell the number out ("1 item covered"), but never adds or changes a specifier.
                #expect(one.isEmpty || one == other, "\(key): `one` and `other` differ in specifiers")
            }
        }
    }

    @Test func assembledPluralSentencesPassTheToneCheck() throws {
        let keys = try catalog().raw.filter { !pluralNodes(in: $0.value).isEmpty }.map(\.key).sorted()
        #expect(keys == ["banner.backupStale", "cover.keep", "status.itemsCovered"])
        for key in keys {
            let argSets: [[CVarArg]] = key == "cover.keep" ? [[1, 3], [3, 1], [1, 1], [3, 3]] : [[1], [3]]
            for args in argSets {
                let sentence = args.count == 1 ? Copy.string(key, args[0]) : Copy.string(key, args[0], args[1])
                #expect(!sentence.hasPrefix("["), "\(key) did not resolve")
                #expect(Tone.bannedPhrases(in: sentence).isEmpty, "\(key) with \(args): \"\(sentence)\" has \(Tone.bannedPhrases(in: sentence))")
            }
        }
    }

    @Test func everyAddedKeyIsPresentWithItsText() throws {
        let entries = try catalog().entries
        for (key, text) in Self.added {
            #expect(entries[key]?.first == text, "\(key) is missing or reworded")
        }
        #expect(entries["status.itemsCovered"]?.sorted() == ["%lld items covered", "1 item covered"])
        #expect(entries["banner.backupStale"]?.sorted() == ["Your last backup was %lld day ago", "Your last backup was %lld days ago"])
        #expect(Set(entries["cover.keep"] ?? []) == ["Keep %#@pages@ with %#@items@ covered", "%arg page", "%arg pages", "%arg item", "%arg items"])
    }

    @Test func theTwoStandardLabelsAreExact() throws {
        let entries = try catalog().entries
        #expect(entries["label.aiSuggested"] == ["AI-suggested · check with your therapist if unsure."])
        #expect(entries["label.proposedByYou"] == ["Proposed by you · not yet discussed with the care team."])
    }

    // MARK: Copy.string

    @Test func copyReturnsTheText() {
        #expect(Copy.string("status.reviewSaved") == "Review saved.")
        #expect(Copy.string("label.aiSuggested") == "AI-suggested · check with your therapist if unsure.")
    }

    @Test func copyFormatsAPlaceholder() {
        #expect(Copy.string("status.swapped", "Bubbles") == "Swapped for Bubbles · Undo")
        #expect(Copy.string("stepper.minimum", 2) == "2, minimum")
    }

    @Test func copyResolvesPlurals() {
        #expect(Copy.string("status.itemsCovered", 1) == "1 item covered")
        #expect(Copy.string("status.itemsCovered", 3) == "3 items covered")
        #expect(Copy.string("banner.backupStale", 1) == "Your last backup was 1 day ago")
        #expect(Copy.string("banner.backupStale", 9) == "Your last backup was 9 days ago")
    }

    @Test func copyResolvesTwoPluralsInOneSentence() {
        #expect(Copy.string("cover.keep", 1, 3) == "Keep 1 page with 3 items covered")
        #expect(Copy.string("cover.keep", 2, 1) == "Keep 2 pages with 1 item covered")
    }

    @Test func aTextThatNeedsValuesAskedForWithNoneIsVisible() {
        #expect(Copy.string("status.swapped") == "[status.swapped]")
        #expect(Copy.string("status.itemsCovered") == "[status.itemsCovered]")
        #expect(Copy.string("cover.keep") == "[cover.keep]")
    }

    @Test func anUnknownOrEmptyKeyIsVisible() {
        #expect(Copy.string("no.such.key") == "[no.such.key]")
        #expect(Copy.string("") == "[empty key]")
    }
}
