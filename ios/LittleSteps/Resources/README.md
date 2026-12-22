# Resources

Assets (`Assets.xcassets`), curated content (`Content/`, see its README; loaded by `ContentLibrary`) and the String Catalog (`Localizable.xcstrings`). Curated item text lives only in the JSON, never in the catalog.

## Copy: how to add a sentence

Every sentence the app shows comes from `Localizable.xcstrings`; views never hold their own text. English only for now.

1. **Add the key** to the catalog as a `group.name` key (letters and digits, at least one dot, for example `status.reviewSaved`). Give it `"extractionState": "manual"` and an `en` string unit with state `translated`. Edit the catalog by hand or in Xcode; builds never change it (`SWIFT_EMIT_LOC_STRINGS: NO`).
2. **Placeholders** are format specifiers: `%lld` for a count or number, `%@` for text. With two or more, number them (`%1$@`, `%2$lld`). Never write `{name}`.
3. **Counts that change the wording** use plural variations (`one` and `other`), as `status.itemsCovered` does. Two counts in one sentence use substitutions, as `cover.keep` does.
4. **Show it** with `Text("group.name")` when there is no argument, or `Text(Copy.string("group.name", value))` with arguments. An unknown key shows as `[group.name]`, never blank.
5. **Keep the tone.** No streaks, scores, "missed", "failed", exclamation marks or countdowns. `ToneTests` and `CatalogTests` run `Tone` over every value.
6. **Run the tests.** `CopyUsageTests` fails on a literal in `Features/` or `Shared/` that is not a catalog key (the Debug-only `Features/Gallery/` is exempt), and `CatalogTests` checks key format, left-out keys and the standard labels.

### Example entries

A plain entry:

```json
"status.reviewSaved" : {
  "extractionState" : "manual",
  "localizations" : { "en" : { "stringUnit" : { "state" : "translated", "value" : "Review saved." } } }
}
```

A plural entry (`one` and `other`; `one` may spell the number out):

```json
"status.itemsCovered" : {
  "extractionState" : "manual",
  "localizations" : { "en" : { "variations" : { "plural" : {
    "one" : { "stringUnit" : { "state" : "translated", "value" : "1 item covered" } },
    "other" : { "stringUnit" : { "state" : "translated", "value" : "%lld items covered" } }
  } } } }
}
```

A literal percent sign is written `%%`.

If a sentence trips the tone check, reword the sentence. Never weaken the rule or the word list without a spec change.
