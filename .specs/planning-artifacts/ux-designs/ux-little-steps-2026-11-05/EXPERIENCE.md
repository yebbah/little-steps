---
name: LittleSteps
status: final
created: 2026-11-05
updated: 2026-12-22
sources:
  - ../../prds/prd-little-steps-2026-11-05/prd.md
  - ../../prds/prd-little-steps-2026-11-05/addendum.md
---

# LittleSteps: Experience Spine

> Built from the final PRD. It uses the PRD glossary (§3) verbatim. FR and UJ IDs refer to the PRD. Visual specs live in `DESIGN.md`, under the same component names. Spines win on conflict with any mock; mock header comments are historical.

> **Changed 2026-12-22** by the [sprint change proposal 2026-12-22](../../sprint-change-proposal-2026-12-22.md) (§4.4): LittleSteps is a native iPhone app with all data on the phone and one Caregiver per Family. Changed: Foundation, navigation (tab bar), onboarding, offline and sync states (removed), sign-in and invites (removed, sharing is Epic 28), notifications (local), the Accessibility Floor (VoiceOver and Dynamic Type instead of web semantics), Platform, Privacy surfaces and the flows. The flows, tone, component intent and tokens stay. The HTML mockups are visual references only.

## Foundation

- **Form factor:** a native iPhone app (SwiftUI, iOS 27), portrait. iPhone only in v1.
- **Stack:** SwiftUI with system controls (sheets, `TabView`, `NavigationStack`, `ShareLink`), styled with DESIGN.md tokens. Architecture: the iPhone spine. This spine specifies behaviour only.
- **Theme:** follows the device's light or dark setting, with a manual override in Settings.
- **Core posture:** **Prep → Activity → Review.**
  - The app is busy before and after practice, and nearly invisible during it. The default flow needs no screen interaction between Prep and Review (FR-10).
  - Caregivers should be able to start an Activity in 30 seconds or less and log a typical Review in about 20 seconds.

## Information Architecture

> Composition references: [Today](mockups/key-today.html), [Prep](mockups/key-prep.html), [Practice and Coach Tips](mockups/key-practice.html), [Review and Review saved](mockups/key-review.html).

Navigation is the system tab bar, with five tabs: **Today · Goals · Activities · Share · Family** (approved by the product owner).

| Surface | Reached from | Purpose | PRD |
|---|---|---|---|
| First launch | Opening the app for the first time | Consent → Family and your display name → Child Profile → first Care Team Member → first Goal → reminders (optional) | UJ-0, FR-1–4, FR-13 |
| **Today** (home) | App open, nav | The next Plan Activity (Today card), the **Log a moment** button, the Plan strip ("This week"), and the Nudge | FR-13, FR-14 |
| Plan (this week) | Today → "See plan" | Plan editor: accept or edit the suggested Plan | FR-13 |
| Prep | Today card, Plan row, Activity detail | The Prep card. Start the optional timer, or go straight to Log review | FR-11, FR-10 |
| Practice | Prep → Start | Marks (2×2), optional timer, Practice options, and Done. Coach Tip sheet on Mark | FR-10, FR-12 |
| Review | Practice → Done, Prep → Log review | The quick Observation, pre-filled; one section per Activity | FR-14 |
| Log a moment | Today button (sheet) | A spontaneous Observation linked to a Goal or an Inventory list | FR-14, FR-15 |
| **Goals** | Nav | Goals grouped by Care Team Member, then parent-proposed. Filter by Goal Period | FR-3, FR-4, FR-6 |
| Goal detail | Goals row | Description and original wording, Criterion, Strategies and Restrictions, lineage, Observations with history, and the Progress view | FR-4, FR-6, FR-7, FR-14, FR-16 |
| Add a Goal | Goals → "+" | Goal form (manual), or import (P2): photo, file, or paste → **cover review** → draft review → confirm | FR-4, FR-5, FR-7 |
| Add a Strategy, Restriction or prescribed Activity | Goal detail → "+ Add", Care Team Member page | Strategy/Restriction form | FR-7 |
| Care Team Member page | Goals → group heading, Family → Care Team Members | Role, discipline and Care Setting (Care Team Member form); that member's Goals, Strategies and Restrictions; their Status Vocabulary and Prompt Level terms; "New period" | FR-3, FR-6, FR-7 |
| Originals | Goal detail → "Source document", Family → Settings → Privacy | View or delete uploaded originals | FR-5 |
| New Goal Period | Care Team Member page → "New period" | New Goal Period screen: period dates, lineage for each current Goal (carried over, revised, retired), new Goals; import (P2) as an optional start | FR-6, UJ-2 |
| **Activities** | Nav | The library by Goal: favourites, hidden, and "Get new ideas" (AI, P2) | FR-8, FR-9 |
| Activity detail | Library, Plan | Purpose, steps, variations, Cues, Coach Tips, and what to observe. Add to Plan | FR-8 |
| Get new ideas (P2) | Activities → "Get new ideas" | AI Activity ideas for a Goal, with optional filters | FR-9 |
| **Share** | Nav | Summaries list (each recent row has an "After the appointment" button), Summary builder and preview, and Appointment Feedback | FR-17, FR-18 |
| Summary builder | Share → "New summary" | Pick Care Team Member, then a Goal Period **or a date range** → draft → edit → confirm → export or share | FR-17, UJ-4 |
| Appointment Feedback | Share → Summary row → "After the appointment" | Goal statuses, Review Status changes, and new Strategies and Restrictions | FR-18 |
| **Family** | Nav | Child Profile, Care Team Members, Inventory lists, and Settings | FR-1–3, FR-15 |
| Child Profile | Family → Child Profile | Child Profile form | FR-2 |
| Settings | Family → Settings | Reminders, theme, Family defaults for the Prompt Level list and Status Vocabulary (copied to each new Care Team Member; per-member edits live on the Care Team Member page), your display name, and privacy: back up and restore, iCloud Drive backup folder, audit log, originals, delete everything | FR-1, FR-3, FR-13, §5 |

Rules:
- Modal stacks are at most one level deep. Sheets are used for quick actions (Log a moment, Coach Tips, Practice options) and full screens for flows (Prep, Review, forms, import).
- Reach:
  - Every nav destination is one tap from anywhere.
  - Today's Activity Prep and Log a moment are one tap from Today (FR-13); Practice and Review are reached from Prep.
  - Every other surface is at most two taps below its nav destination (three from Today). Exceptions: Settings › Privacy sub-pages and later steps inside a flow (import, Summary builder), which follow the flow.

## Voice and Tone

These rules cover microcopy. Brand posture lives in `DESIGN.md` under Brand & Style.

Principles:
- **Warm.** Write the way a friend who knows the subject would speak.
- **Short.** Use plain words. Keep the therapist's own terms, with a plain gloss where they are clinical.
- **Honest about data.** Say what was recorded and how much.
- **Never judge the caregiver or the child.**

| Do | Don't |
|---|---|
| "Ready when you are." | "Time to practise!" / "You haven't practised today." |
| "That's okay — logged as not today." | "Session failed" / "Missed" |
| "4 observations so far — too few to show a trend." | "Insufficient data" / "No progress" |
| "AI-suggested · check with your therapist if unsure." | "Recommended treatment" |
| "Proposed by you · not yet discussed with the care team." | "Unverified goal" |
| "This will leave your family. Your summary will be shared outside LittleSteps." | "Export complete!" |
| "Couldn't save just now. Your review is kept — try again." | "Error" / "Something went wrong" |
| Use the child's nickname from the Child Profile ("Reading with Bean") | Use "your child" coldly, or praise/score the child ("Great job, 8/10!") |

Reminder copy invites practice and never counts what was missed, e.g. "A few minutes of play today? Storybook together is ready."

## Component Patterns

These are behavioural rules. Visual specs live in `DESIGN.md` under Components, with the same names.

### Core loop

| Component | Use | Behavioural rules |
|---|---|---|
| Domain tint | Every Activity surface | An Activity takes its Domain family's tint (mapping rule in DESIGN.md › Colors; unmapped → `domain-other`) on the Today band, Prep hero, Cue tiles, and Plan row square. When an Activity serves several Goals, it uses the first linked Goal's Domain. The Domain's text label always appears with the tint. |
| Today card | Today | Shows one Activity, the next one in the Plan. Prep is its one primary button; the card itself is not a tap target. "Not this one" swaps it for the next Plan item and shows "Swapped for Bubble play · Undo". Nothing piles up. |
| Plan strip | Today | The week's Plan items as Plan rows. Each row is one button that opens its Prep card; its accessible name includes day, Activity, Domain and status. The next item says "Next" in text. "See plan" opens the Plan editor. Review status is text only. |
| Prep card | Prep | Readable in under a minute. Shows 2–3 Cues and the Care Team Strategy. "If it gets hard" starts collapsed. Opens without starting a Practice Session and can be reopened from Practice. A quiet "Add another Activity" adds one more Plan item to this Practice Session (max two, FR-10). |
| Practice screen | Practice | Four Marks, the optional timer, a quiet "Prep card" link, a quiet "Pause or change" button, and the primary button. The screen may sleep. Reopening the app, even after iOS closed it, returns to Practice while a Practice Session is open, unless it has been open over 12 hours (then Today opens with the stale-session prompt; see State Patterns). Guided mode (P2) adds one step per screen and keeps the screen awake. |
| Practice options sheet | Practice → "Pause or change" | **Pause:** stops the timer; the screen shows "Paused" and "Resume"; the Practice Session stays open. **Try a variation:** lists the Activity's variations; choosing one updates the Prep card and is recorded on the Practice Session. **Skip this Activity:** moves to the next Activity, or to the Review if none; the skipped Activity's Review section is pre-set to "Not attempted / child not available" (changeable). **Stop and review:** goes to the Review, never framed as failure. |
| Two-Activity Practice Session | Practice, Review | Before the second Activity the primary reads "Next: <Activity>" and opens its Prep card, then Practice continues in the same Practice Session; "Activity 1 of 2" shows in text. **One Review per Practice Session** (PRD §3, FR-14), with one section per Activity whose fields follow that Activity's Goal Criterion. One Save stores one Observation per Activity, each linked to the shared Practice Session. The second section pre-fills Where from the first. The header "Not attempted / child not available" covers the whole Practice Session; each section also has its own, for that Activity only. |
| Mark button | Practice | One tap saves a Mark with a time and opens the Coach Tip sheet. Tapping the same Mark again within 10 seconds does not duplicate it, and the sheet says "Already marked". |
| Coach Tip sheet | After a Mark | Opens with "Mark saved: <Mark> · Undo" (Undo removes the Mark). Close at the top and "Back to practice" at the bottom, so swiping isn't the only way out. Up to 3 tips. Curated tips appear instantly. AI tips appear below them when ready, labelled, in space held by a "More ideas are on the way" line so the layout doesn't shift; their arrival is announced politely ("1 more idea added"). Each tip has a Helpful toggle. Closing returns to Practice. |
| Timer | Practice | Optional. Starts on tap and reads "Time so far 3:42", without emphasis. No target, no countdown, never announced live. Its value pre-fills Attention (minutes) in the Review. |
| Review form | Review | Titled "How did it go?". Fields: see Review fields. On phones it scrolls, with Save pinned. Fields pre-filled from last time (Prompt Level, Where) collapse into one row, e.g. "Model · Reading · One-to-one — Change", announced as "pre-filled from last time", so a typical Review is the Measure plus Save (just Save when the timer filled it). "Not attempted / child not available" saves in one tap and shows "That's okay — logged as not today · Undo". |
| Stepper | Review, Log a moment sheet, Plan editor | Two modes: **paired** "X of Y" (legend "Trials", inputs "Succeeded" and "Tried") for trials, and **single** for minutes or counts. −/+ buttons and direct number entry. Values clamp at 0; at 0 the "−" does nothing and keeps focus (it reads "0, minimum"); Succeeded can't exceed Tried, with inline text "Can't be more than 5 tried". |
| Choice chips | Review, Plan, Goals, forms | Single-select for Prompt Level, who modelled, each Where row, and engagement. Multi-select for "Which cue or tip helped?". Where adds "Other…". |
| Helpful toggle | Coach Tip sheet, Review | Toggles on or off. Tips marked helpful appear first next time (FR-12). |
| Log a moment sheet | Today | A bottom sheet in this order: **for which Goal or list** (chips: active Goals by short description, then Inventory lists in P2), **what you saw** (options follow that Goal's Criterion, below), **Where** (pre-filled from last time, collapsed with "Change"). Saves in 3 taps (Goal, what you saw, Save) plus optional text. |
| Status line | After Save, Share, Not attempted, swap | Confirms in text ("Review saved."), announced to screen readers, with an Undo where the action is one tap. It survives the navigation its own action caused, then clears on the next user action or navigation (no timed fade). Announcement order: Accessibility Floor › Status messages. |
| Banner | Today, Settings | Persistent notices, such as "Your last backup was 9 days ago" when the backup folder can't be reached. At most one action each. Banners stack newest first and never block the screen. |
| Nudge | Today | A single line on Plan days. It disappears for the day once an Observation is logged. No badge on the app icon. |

**Review fields**

| Field | Control | Options | Pre-fill / default | Required |
|---|---|---|---|---|
| Marks | Selected chips (removable) | Marks from Practice | From Practice | No |
| Elapsed time | `meta` text | — | From Practice | — |
| Measure | Stepper (paired or single, per Criterion) | Trials (X of Y), count, or frequency. For a duration Criterion the Measure *is* Attention (minutes), shown once | Empty; duration: from the timer | **Yes** for a Structured Goal, unless Not attempted |
| Attention (minutes) | Single stepper | — | From the timer. Shown whenever the timer ran; otherwise behind a quiet "+ Add attention time" | No |
| Prompt Level | Single-select chips, each with a plain gloss | The Goal's Care Team Member's terms (their Prompt Level mapping, if set) over the Family's Prompt Level list. Default list from PRD §3: full physical ("you guided their body"), partial physical ("a light touch to start"), model ("you showed how"), gestural ("you pointed or nodded"), verbal ("you said a word or hint"), independent ("on their own") | Last used | No |
| Who modelled it | Single-select chips | You · Another caregiver · Other adult · Sibling | You | No |
| Where | Two single-select rows | Routine: Meal · Bath · Reading · Play · Outdoors · Other…; with whom: One-to-one · With a sibling · In a group | Last used | No |
| Engagement | Single-select chips | A bit hard · OK · Good | None | No |
| Which cue or tip helped? | Multi-select chips | This Activity's Cues and the tips shown | Tips marked Helpful | No |
| Note | Text field (dictation allowed) | — | Empty | No |

Save stays enabled. With a required Measure missing, it moves focus to the Measure and says "Add how many, or choose Not attempted". A Narrative Goal has no required field.

**Log a moment: "what you saw"**

| Goal's Criterion | Options | Then |
|---|---|---|
| Trials | Did it on their own · Did it with help · Tried, not yet | Saves as 1 of 1 or 0 of 1; "with help" adds the Prompt Level chips (optional) |
| Duration | Stayed with it | Single stepper, minutes (optional) |
| Count of new items | Something new | Single stepper, default 1, and "What was it?" text (optional) |
| Frequency | It happened | Single stepper, default 1 |
| Narrative Goal | Something I noticed | Note field |
| Inventory list (P2) | — | Inventory entry |

### Goals, Observations and sources

| Component | Use | Behavioural rules |
|---|---|---|
| Goal row | Goals | Grouped by Care Team Member, then "Proposed by you". Shows the Goal description, Domain label, Source badge, and for parent-proposed Goals the Review Status. Retired Goals collapse under "Earlier goals". Each group heading opens that Care Team Member page. |
| Goal form | Add a Goal, Goal detail → Edit | Fields per FR-4, in order: Domain (chips seeded with the Domain family names in DESIGN.md › Colors plus the Family's existing Domains, + "Other…" free text), description, Source (Care Team Member or "Proposed by you"), type (Structured / Narrative), optional long-term Goal, Criterion (if Structured: type, then target, Prompt Level, Context), Context, Goal Period, optional baseline. **Observable-behaviour prompt:** after the description loses focus, a tip offers a rewrite as an observable behaviour ("says more words" → "names 5 familiar objects when asked") with "Use this" and "Keep mine"; ignoring it is fine. A Caregiver-entered Goal saves as parent-proposed, *proposed*. Editing a Care Team Goal keeps the original wording visible above the edit and labels the Goal "Edited by a caregiver". |
| Strategy/Restriction form | Goal detail, Care Team Member page, Appointment Feedback form | Pick the kind (Strategy, Restriction, prescribed Activity), enter text exactly as given, pick the Source (a Care Team Member, or "Proposed by you" for a Strategy), attach to one or more Goals. A Restriction applies from the next Plan and suggestion (FR-18). A prescribed Activity is saved verbatim with its Source and is never rewritten. A Child Profile sensitivity marked "avoid" appears here as a Restriction with the Source "From Child Profile", edited only from the Child Profile (FR-2). |
| Child Profile form | Onboarding, Family → Child Profile | Nickname (required, the only identifier), optional age band chips, interests, materials and toys at home (each added as a removable chip), sensitivities (text, each with an "Avoid" checkbox; checked → Restriction), engagement notes (what helps or hinders). Never asks for a real name or date of birth. |
| Care Team Member form | Onboarding, Family → Care Team Members → "+" | Role (chips: SLP, OT, Early-intervention teacher, Other…), discipline, Care Setting (Clinic · School · Home visit · Online). Saves with the Family default Status Vocabulary and Prompt Level list copied in. No name field is required; the role is the display label. |
| Care Team Member page | Goals group heading, Family | Shows the Care Team Member form fields (Edit), the member's Goals by Goal Period, Strategies and Restrictions, and "New period". **Status Vocabulary** for this member: editable list of terms, starting from the Family default (FR-3). **Prompt Level terms** (optional mapping): relabel each level of the Family's list in this member's words, same order; blank keeps the default. Used by Review, the Appointment Feedback form and Summaries for this member's Goals. |
| New Goal Period | Care Team Member page → "New period" | 1. Period: start and end dates (end defaults to start + 3 months), optional label ("Spring term"). 2. Each current Goal of this member as a card with single-select lineage chips: **Carried over** (pre-selected; keeps its Observations), **Revised** (opens the Goal form pre-filled from the Goal; saving creates a new Goal linked to its predecessor and the card shows the change, e.g. "5 → 10 minutes"), **Retired** (closes, read-only). 3. "+ New goal" opens the Goal form with this Source and the new period; these show under "New this period" with lineage *new*. Optional (P2): "Start from a document" runs import, whose confirmed Goals land here as *new* or matched for revision. **Start new period** closes the old period: revised predecessors and retired Goals close, carried-over Goals move. The draft is kept until started or discarded. Status line: "New period started." |
| Observation history | Goal detail, Progress view | Each Observation shows who logged it (the Caregiver's display name), when, and its Context. "Edit" reopens the Review form; saving keeps the earlier version. An edited Observation shows "Edited" and a "History" link listing earlier versions with editor and date. |
| Original file | Goal detail → "Source document", Settings → Privacy → Originals | Shows the file name, upload date, and "Kept until <date>" (12 months, PRD §10.2). "View" opens it. "Delete" uses the plain Destructive confirm ("The goals you confirmed stay. The file is removed.") and is logged in the audit log. |
| Progress view | Goal detail | See below. |
| Source badge | Goals, Goal detail, Prep, Summary | Always a text label. Parent-proposed Goals also show their Review Status. |
| AI label | Suggestions, tips, Summary text, Progress descriptions | On every AI-generated item. Never hidden. |

**Progress view (FR-16)**

| Aspect | Rule |
|---|---|
| Structure | Three separate cards in fixed order: Practice consistency (Practice Sessions per week), Performance, Generalisation (Contexts observed). Never combined into a score. |
| Performance per Criterion | Trials: each Observation as "X of Y" points. Duration: minutes per Observation. Count of new items: running count. Frequency: count per Practice Session. Plus a Prompt Level chart on the Prompt Level list's own order, and attention duration only where recorded, never with a target line. |
| Narrative Goal | No charts. A list of Observations, notes, and Contexts. |
| Data notes | The Observation count heads the view. Below 5 Observations in the Goal Period: points only, no trend, "too few to show a trend". Trends are P2. |
| Attribution | Each point and table or list row names who logged it. Tapping a point opens that Observation (pointer shortcut only). "Show as table" is how keyboard and screen-reader users open an Observation: each row's date links to it. |
| Lineage | A revised Goal shows earlier periods behind a labelled divider ("Revised 12 Aug: 5 → 10 minutes"), back through each predecessor (FR-6). |
| AI descriptions | Labelled AI, describe only what was recorded, and cite their Observations ("Based on 6 observations" expands the list). No clinical conclusions. |
| Never | Traffic-light colours, percentages, scores, targets, or Domain tints in charts. |
| Accessible alternative | Each card starts with a one-sentence text summary in the honest-data voice. "Show as table" swaps the chart for a table (date, value in Criterion units, Prompt Level, Context, logged by). Series differ by label and marker shape, never hue alone. |

### Import, sharing and planning

| Component | Use | Behavioural rules |
|---|---|---|
| Cover review | Import (P2) | Shown after the text is read on the phone and before the photo or file is kept. Nothing is sent anywhere, so covering is optional, but likely identifiers (names, dates of birth, addresses, clinic and ID numbers) come pre-checked. Shows the page with covers **and** a list of **every text line on the page** (reading order) as toggle rows, under "Cover before keeping"; on = covered. Detected identifiers come first under "We found these"; all other lines follow under "Everything else on the page". **Cover more:** tap a line to cover it, or tap two corners to draw a box; every manual cover joins the list as its own row. Tap a cover or turn off its row to uncover, with "Uncovered: <line> · Undo". Changes announce the total ("3 items covered"). The primary button says what happens ("Keep 1 page with 3 items covered"). If no text can be read, it says so ("We couldn't read the text on this page") and offers Paste or the Goal form instead. |
| Draft review | Import (P2) | Each extracted item with Confirm, Edit, Discard. Original wording sits next to any simplification. Uncertain fields say "Please check this". Each flagged field must be touched before its item confirms: Confirm stays enabled, and pressing it with unchecked fields moves focus to the first one and says "Please check this (2 left)". |
| Plan editor | Plan | Accept the suggested Plan in one tap, or edit: number of items (default 3–5), add, remove, or swap Activities, set an optional day and Context per item, weekly availability, and week start (Monday by default). Each week starts fresh; nothing rolls over. |
| Activity row | Activities | Name (opens Activity detail), Domain label, time needed, Source (prescribed) or AI label. Favourite and Hide are separate toggle buttons beside the name, never inside it. Hidden Activities move under "Hidden" and can be restored. |
| Get new ideas | Activities (P2) | Pick a Goal, optionally filter by time available, materials or Where, then "Show ideas". Results are AI-labelled and Restriction-checked before display. For a Goal with Review Status *proposed*, each idea also says "This goal hasn't been discussed with your care team yet." "Add to Plan" or Favourite on each. |
| Summary builder | Share | Step 1: Care Team Member. Step 2: "Goal Period" (default: current) or "Date range" (two date fields). Then the Summary preview: the standard document (DESIGN.md › Summary preview and document), one section per Goal, parent-proposed Goals under "For discussion", AI-suggested questions labelled. Each AI sentence shows "Based on N observations", which expands the list. Every section is editable; Confirm-to-share, then export (PDF) or share. |
| Appointment Feedback form | Share → Summary → "After the appointment" | Per Goal: status from that Care Team Member's Status Vocabulary (chips), Review Status change for parent-proposed Goals (*discussed* / *confirmed*), "Was the summary useful?" (Yes / Not really, for SM-3), and "+ Strategy or Restriction" (opens the Strategy/Restriction form). Saves with "Feedback saved. New Restrictions apply from the next Plan." |
| Inventory entry | Log a moment sheet, Family → Inventory (P2) | Pick the list (new words, new gestures, scripts heard), enter the item, tag it (function, understood/used, or Context and intent); first-seen date and Context default to now and last Where. |
| Consent cards | First launch | Three plain-language cards (what's kept on this phone, how on-device AI uses it, how sharing a Summary works), each readable on its own; "I agree" at the end; no pre-ticked boxes. |
| Confirm-to-share | Summary | A sheet saying the Summary is leaving the Family, with "Share" and "Not now". |
| Destructive confirm | Delete everything, restore a backup, delete original | Variant per action, below. In the typed variant the Danger button stays tappable; pressing it before the text matches moves focus to the field and shows the instruction ("Type DELETE to confirm") inline. Cancel closes with nothing changed. |

**Destructive confirm variants**

| Action | Confirmation | Undo | Copy |
|---|---|---|---|
| Delete everything | Typed ("DELETE") | None. A backup file is the way back | "Everything in LittleSteps on this iPhone will be deleted now. Back up first if you may want it again." |
| Restore a backup | Plain confirm | None | "This replaces everything on this iPhone with the backup from <date>." |
| Delete an original file | Plain confirm | None | "The goals you confirmed stay. The file is removed." |

## State Patterns

| State | Surface | Treatment |
|---|---|---|
| Loading (cold open) | Today, Prep, Goal detail | Layout placeholders in the card shapes, no spinner. Curated content (Prep card, starter tips) loads from the device first, so it never looks like it waits on AI. |
| Generating | Summary draft, import extraction | A `meta` line ("Drafting your summary…", "Reading the page…") with the rest of the screen usable; Cancel available. |
| First run, no Goals | Today | "Let's add your first goal." Links to Goals → Add. The Today card shows a starter Activity for the chosen Domain. |
| No Goals | Goals | "No goals yet. Add one from your therapist's sheet, or propose your own." Add button. |
| No favourites / all hidden | Activities | "No favourites yet — tap the heart on any activity." / "Everything here is hidden. Show hidden." |
| All suggestions blocked | Activities → Get new ideas | "No new ideas right now. Try a favourite?" Never says a Restriction blocked them. |
| No Summaries | Share | "Before an appointment, make a summary for your therapist." New summary button. |
| Summary with no Observations | Summary builder | "Nothing recorded in this period yet." The draft still lists Goals and the questions section. |
| No Plan this week | Today | "Pick a few activities for this week?" Offers the suggested Plan, accepted with one tap. |
| Plan done early | Today | "That's this week's plan. Anything extra is a bonus." Offers a favourite. No celebration. |
| Not attempted | Review | Saved as a neutral entry, with Undo. The Today card moves to the next item. Nothing carries over. |
| Stale open Practice Session | Today, next open after 12 hours | Takes precedence over returning to Practice: the app opens to Today with "Earlier practice is still open.", "Review it" and "Close without review" (saves nothing, no message about missing it). |
| Save failed | Review, forms, import | Inline: "Couldn't save just now. Your review is kept — try again." with Retry. The draft is never lost. |
| Camera permission denied | Import → Photo | "Camera access is off. You can pick a photo or file instead, or turn the camera on in Settings." Photo library, Files and Paste stay available. |
| Notifications declined | Settings → Reminders | Accepted silently; "You'll see a gentle nudge in the app instead." No re-ask unless the Caregiver opens Settings → Reminders. |
| Consent not given | First launch | "LittleSteps needs your agreement to keep your family's information on this iPhone. You can read the cards again whenever you're ready." Nothing else opens until consent (FR-1). |
| AI slow or unavailable | Coach Tips, suggestions, import, Summary | Curated content shows first. Where Apple Intelligence isn't available on this iPhone, AI areas say so once in plain words ("More ideas need Apple Intelligence, which isn't on this iPhone") and the rest works without it. Slow AI falls back silently. Import keeps the manual-entry route open. |
| Suggestion blocked by a Restriction | Suggestions, tips | The suggestion is not shown. No message, so the Restriction is never undermined. Logged for evaluation. |
| Uncertain extraction | Draft review | "Please check this" tag on the field; see Draft review. |
| Limited data | Goal detail, Summary | Fewer than 5 Observations: points are shown with "too few to show a trend" (Goal detail) or "limited data" (Summary). |
| Narrative Goal | Goal detail | No charts; see Progress view. |
| Retired Goal | Goals | Collapsed under "Earlier goals", read-only, with its history intact. |

## Interaction Primitives

- **Tap first.** Every action is a visible tap target of at least 48pt (`target-min`). Marks are 72pt.
- **Sheets:** swipe down or use the visible Close.
- **Gestures are never the only way to act.** No long-press, no swipe-only or drag-only actions (masking included).
- **Undo over confirm** for one-tap actions: Not attempted, Mark, and "Not this one" each offer Undo in place (Helpful simply toggles back); it lasts until the next action, with no time limit. Destructive, multi-item actions (delete everything, restore) use a confirm instead.
- **Back:** the navigation back button and the edge swipe always work and never discard an unsaved Review. A draft Review is kept and reappears. Back restores scroll and focus position.
- **Banned:**
  - streaks, scores, and badges
  - confetti or celebration animations
  - visible countdowns or target timers
  - unread counters on the app icon
  - autoplay media
  - nags after dismissal

## Accessibility Floor

These are behavioural rules. Visual contrast and focus geometry live in `DESIGN.md`.

- **Standard:** WCAG 2.1 AA as it applies to native apps (PRD §6).
- **VoiceOver:** every control has a label, a trait and a value or state, per the table below. Decorative images are hidden.
- **Dynamic Type:** all text uses the type tokens mapped to Dynamic Type text styles (DESIGN.md › Typography) and scales up to the largest accessibility size with no truncation; layouts stack vertically at accessibility sizes. Test at the default size and at AX5.
- **Reduce Motion:** sheets and state changes appear without sliding or fading when it is on.
- **Voice Control and Full Keyboard Access:** every control is reachable and named by its visible label.
- **One-handed reach:** the primary action and the Marks sit in the lower half of the screen.
- **Never colour alone:** Source, AI, status, selection, the selected tab, the next Plan row, and Marks always carry text or a shape.
- **Focus:** after navigation, VoiceOver focus lands on the screen title. Done → Review focuses "How did it go?". Sheets focus their heading and return focus to the control that opened them.
- **Status messages:** confirmations are posted as VoiceOver announcements after the screen title is focused, so they are heard in order. The visible status line sits under the title.
- **Time limits:** none. The Practice Session never times out.
- **Dictation:** every text field accepts dictation. The app records no audio itself.

| Component | Required semantics |
|---|---|
| Mark button | Button, label = Mark name. The Coach Tip sheet opens with "Mark saved: Losing attention" announced; Undo is the first control after the heading. |
| Removable Mark chip (Review) | Button labelled "Remove Losing attention". |
| Pre-filled row (Review) | Button labelled "Change pre-filled answers: Model, Reading, One-to-one", with the expanded state as its value. |
| Single-select chips | A group labelled by its legend; each chip has the button trait, and the selected one adds the selected trait. |
| Multi-select chips | Toggles in a labelled group. |
| Helpful toggle, Favourite, Hide | Toggles; the on state also shows in text. Labels include the tip or Activity ("Favourite Storybook together"). |
| Stepper | A labelled adjustable element (swipe up or down to change), plus "−"/"+" buttons named by the field ("Fewer minutes"); at the limit "−" reads "0, minimum" and does nothing. Paired mode is a group ("Trials") with "Succeeded" and "Tried". |
| Text field | Visible label; placeholder is never the label. |
| Disclosure row ("If it gets hard", "Earlier goals", "Hidden") | Button with expanded or collapsed as its value. |
| Sheets and dialogs | Modal; heading is the first element; Close is a labelled button. |
| Timer | Static text labelled "Time so far", never announced as it changes. |
| Plan row | One button; label includes day, Activity, Domain and status ("Thursday, Storybook together, Joint attention, next up"). |
| Today card | A container with a heading. Prep and "Not this one" are separate buttons; the card itself is not a button. |
| Activity row | The name opens the Activity; Favourite and Hide are separate toggles. |
| Tab bar | System tab bar; the selected tab has the selected trait. |
| Cover list | Toggles in two groups ("We found these", "Everything else on the page"); the cover count and "Uncovered … · Undo" are announced. |
| Destructive confirm | The Danger button's hint is the instruction until the typed text matches. |
| Charts | One element with the text summary as its label. "Show as table" shows a list whose rows open each Observation. Swift Charts audio graphs may be offered. |

## Platform

- **iPhone only**, portrait. Sheets use the system detents. The Practice screen fills the screen.
- **Reminders:** local notifications, offered when the Caregiver turns reminders on (first launch or Settings), never as a system prompt on first open. The in-app nudge is the default (FR-13).
- **Import (P2):** Camera, Photo library, Files and Paste. Receiving content from other apps through the share sheet is not in v1.
- **Share:** the system share sheet, with the Summary PDF made on the phone.
- **Apple Intelligence:** used where the iPhone supports it and it is turned on; everything works without it.
- **Reinstall:** with a free Apple account the app is reinstalled every 7 days; data stays.

## Notifications

- **Default:** an in-app nudge on Today on Plan days, at the time picked during first launch (early evening by default).
- **Opt-in local reminder:** at most one per Plan day, at the chosen time. Tapping it opens Today. Never sent on non-Plan days, and never more than once a day. No badge on the app icon.
- **Never:**
  - "you missed" messages
  - streak or score references

## Privacy & Consent Surfaces

- **Consent** comes first at first launch, as the Consent cards (see Component Patterns). No pre-ticked boxes. Declining is covered in State Patterns.
- **Cover review** is offered in every import before a photo or file is kept (FR-5).
- **Confirm before** every Summary export or share.
- **Settings → Privacy** contains:
  - Back up now (a file through the share sheet or Files) and Restore from a file
  - Backup folder: pick an iCloud Drive folder once for a daily backup file, with the last backup date. The screen says the file is not encrypted and is under your control.
  - the audit log, a readable list of exports, shares, restores, and deletions
  - Originals: view or delete kept files, each showing its retention date
  - Delete everything, with typed confirmation

## Inspiration & Anti-patterns

The product owner gave no references. These anti-patterns come from the PRD's guardrails.

- **Rejected: streaks and habit gamification.** They make missed days a source of guilt. Missed days never accumulate.
- **Rejected: an on-screen coach during play.** It makes play clinical and draws the caregiver's attention from the child. Guidance happens before and after.
- **Rejected: traffic-light progress and percentages.** These imply clinical judgement the app must not make (PRD §5).
- **Rejected: an AI chat interface.** LittleSteps is not a chatbot giving therapy advice (PRD §1.2). AI appears only as labelled suggestions inside structured surfaces.

## Key Flows

The protagonists are illustrative composites, per the privacy rule. Flows mirror the PRD's UJ names.

### Flow 0: Setup to first Practice Session (a working parent, on an iPhone) (UJ-0)
1. Opens LittleSteps for the first time.
2. Reads three consent cards and taps "I agree".
3. Creates the Family with their display name. Enters the child's nickname, interests (songs, cars), and materials at home.
4. Adds the SLP as a Care Team Member, then adds one Goal with the Goal form (accepting the observable-behaviour rewrite), or pastes a message from the early-intervention teacher.
5. Is offered "Get a gentle reminder on plan days?" and skips it for now.
6. **Climax:** Today shows "Reading with [nickname]," with a Prep button. The parent knows what to do tonight.

Failure: no goal sheet yet. The parent adds a parent-proposed Goal, labelled "Proposed by you," and continues.

### Flow 1: Prep, play, review (a working parent, evening, with a toddler) (UJ-1)
1. Taps Prep on the Today card. Reads the objective, the Care Team Strategy, and three Cues in about 40 seconds.
2. Taps "Start", which starts the optional timer, and puts the phone face-down.
3. Reads with the child. The child flips pages, and the parent uses a Cue.
4. Picks up the phone and taps **Losing attention**. Glances at the tips, tries a familiar song, and the phone goes back down. **Climax (UJ-1):** the child settles for a few pages and points at a picture; the parent had a workable next step.
5. Taps **Done**. The Review is pre-filled with 6 minutes elapsed and the Mark; Attention (minutes) starts at 6 from the timer, and the parent lowers it to 4.
6. Picks "model" as the Prompt Level and "OK" for engagement, marks the song tip as helpful, and taps Save.
7. **Resolution:** "Review saved." Today now shows tomorrow's Activity. Logging took 20 seconds.

Failure: the child is tired. The parent taps "Not attempted / child not available" on the Review and sees "That's okay — logged as not today · Undo."
Alternative: the child loses interest in the book, so the parent opens "Pause or change" → "Try a variation" (a picture walk), or skips to a second queued Activity; one Review covers both. Guided mode (P2) keeps each step on screen instead.

### Flow 2: New Goal Period from a paper sheet (a parent, on a phone) (UJ-2)
1. Goals → SLP → "New period", enters the dates → "Start from a document" → Photo.
2. The text is read on the phone. On the cover review, the child's name and the clinic letterhead are covered and listed under "We found these". The parent covers one more line under "Everything else on the page" and taps "Keep 1 page with 3 items covered."
3. The draft review lists 6 Goals. Two fields say "Please check this", and the parent fixes them.
4. Marks each Goal: 3 carried over, 1 revised (5 → 10 minutes), 2 new. Retires one Goal.
5. Taps "Start new period".
6. **Climax:** the Goals tab shows the new period, and the original is kept under "Source document". Tapping the revised Goal shows its Progress view, back to the previous quarter.

Alternative (P1, before import ships): on the New Goal Period screen the parent enters the new sheet by hand: keeps 3 Goals as Carried over, taps Revised on one and changes 5 → 10 minutes in the pre-filled Goal form, retires one, adds 2 with "+ New goal", and taps "Start new period".
Failure: an OT report with broad goals → those Goals are saved as Narrative Goals. Unreadable photo, camera denied, or AI unavailable → Photo library, Files, Paste and the Goal form stay open.

### Flow 3: The co-caregiver's weekend session (UJ-3)

*Deferred to Epic 28 (sharing a Family, P2, parked) by the [sprint change proposal 2026-12-22](../../sprint-change-proposal-2026-12-22.md). Kept as the target flow for sharing.*

1. Joins the shared Family on their own iPhone and gives their own consent.
2. Today shows the early-intervention teacher's prescribed movement Activity, labelled with its Source.
3. Runs it, then completes the Review.
4. **Climax:** the first caregiver opens the Goal detail and sees the Observation in the Progress view, attributed to the co-caregiver.


### Flow 4: Before and after the appointment (a parent, on an iPhone) (UJ-4)
1. Share → New summary → SLP → current Goal Period (or a date range).
2. The preview shows each Goal's three measures, Observation counts, "limited data" labels, Contexts, and new words. Parent-proposed Goals are listed under "For discussion".
3. Edits a question, taps Share, confirms "This will leave your family," and sends the PDF from the share sheet.
4. After the appointment: Share → this Summary's "After the appointment." Records "Achieved in some Contexts" for one Goal and marks a parent-proposed Goal as discussed. Adds a Restriction: "no hand-over-hand."
5. **Climax:** next week's Plan and Coach Tips already respect the new Restriction.

Failure: a Goal with under 5 Observations is labelled "limited data".
