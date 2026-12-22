# Curated content

Curated Activities, Cues and Coach Tips ship with the app as JSON files in this folder (spine AD-15, AD-3). `Services/ContentLibrary` reads them once and returns only items that pass `Guardrail.check` against the current Restrictions. Curated content is never stored in SwiftData; Family records refer to an item by its ID and `contentVersion`. Item text lives only here, not in the String Catalog or Swift.

The content is invented and generic: no real people, children, families, places, brands or dates of birth. It is a starting point for families to try, not therapy. A qualified professional reviews it before v1 is used with real routines (issue #244, FR-8).

## Files and format

- `activities.json`: `{ "activities": [ … ] }`. Each Activity has `slug`, `contentVersion` (≥ 1), `title`, `domain` (a Domain name that maps to one of the six tint families: joint attention, communication, motor and imitation, play, regulation, sensory), `goalDomains` (≥ 1), `purpose`, `materials` (≥ 0), `minutes` (2 to 10), `steps` (≥ 2), `variations` (≥ 1), `cues` (2 to 3, each `{ slug, contentVersion, text }`, nested), `coachTipSlugs` (≥ 1, each an existing tip, no repeats), `observe`, and an optional `safetyNote`: a short, calm supervision line (for example "Stay beside your child the whole time."). It is required when the materials mention water, bubbles, a scarf, cloth, small things or cards. `goalDomains` entries must each map to a family and not repeat.
- `coach-tips.json`: `{ "coachTips": [ … ] }`. Each tip has `slug`, `contentVersion`, `text`, `goalDomains` (≥ 1) and `when` (`afterMark`, `ifItGetsHard`, or both).
- An item's `id` is the UUIDv5 of its slug under `ContentNamespace.uuid`. Slugs are lowercase kebab-case and unique across Activities, Cues and tips. Never change a slug once shipped; change the text and raise `contentVersion`.

## Content rules

Play-based, with everyday household materials. No medical, diagnostic or dietary instructions. No food in materials, steps or variations (whole words, so "price" is fine). No hand-over-hand or physical prompting as a step. Plain, warm, short sentences that pass `Tone` (no streaks, scores, "missed", exclamation marks). A Cue is short and memorable (80 characters at most). The library keeps at least 3 Activities per family and 12 Coach Tips.

## How to add an item

1. Add it to the right file, with a new slug and `contentVersion` 1. A new Cue needs its own slug.
2. Link each Activity to existing tips by slug, or add a tip.
3. Run the tests. `ContentValidationTests` checks every rule above on the shipped files and names the item that breaks one.
4. Remember the Guardrail checks an Activity as a whole (title, purpose, materials, steps, variations, Cues, `observe` and `safetyNote`), so a Restriction that names one of its materials drops it.
