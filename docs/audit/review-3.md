# From My Father review 3: re-check of review 2 fixes at a0cadc7 and the rename at 3ec9da9 (9 Dec 2026)

Reviewer: Fable (From My Father Review). Scope: branch build/1.0-foundation at 3ec9da9. Every Swift file in App/ and
Packages/NotebookCore, the tests, project.yml, Info.plist, entitlements, both workflows, the guard, Copy.swift,
plan.md, roadmap.md and what-to-test.md read in full, against review 2 and Opus's disposition.

Severity (sonnet-trust.md): 4 blocks, 3 must fix before merge, 2 fix or log, 1 optional.

## How this was checked

- Read by hand. No Swift compiler here. Nothing was compiled and no Swift test was run. CI on PR #1 is the compile.
- Ran here, from the repo root:
  - `python3 -I scripts/privacy_guard.py --self-test`: exit 0. "Self-test passed: 11 source rules caught, 5 allowed
    samples passed, entitlement, permission and package checks hold."
  - `python3 -I scripts/privacy_guard.py`: exit 0. "Privacy guard passed."
- Probed the guard with 13 extra samples (results in R3-8).
- Not checked: anything on a device. iCloud Drive listing, iCloud Keychain timing and Files behavior are reasoned
  from how the APIs are documented, not tested.
- Not checked online: I was told not to contact anything external, so the Apple documentation point in R3-2 is
  from memory and should be confirmed when it is fixed.
- Not verifiable from the repo: the PR text (criterion table, Graham's approval of the stored-format change) and
  Grok's setup for the new identifiers.

## Verdict

**Not ready for a merge go yet. Two severity 3 findings, both small.** No severity 4. No certain compile error.

- R3-1: after the app recovers from a damaged notebook file, the main file is missing until the next save. If no
  save happens in that visit, the next launch opens an empty notebook and the first save overwrites the good copy.
- R3-2: the iCloud listing runs before the app has opened its iCloud container in that launch. Apple requires the
  reverse order. In the bad case the listing comes back empty and the folder is claimed, which is R2-1 again.

Both are a few lines each plus one test. Once they are fixed and CI is green, a re-check of only those two diffs
is enough for a merge go.

**First internal TestFlight build:** yes after those two fixes, CI green, and Grok's report that the App ID
`com.grahamdeno.frommyfather` and container `iCloud.com.grahamdeno.frommyfather` exist with iCloud turned on
(the rename changed both; the archive fails at provisioning otherwise). The severity 2 items can be fixed or
logged, but R3-9 (the device checks) should go into what-to-test before the build, because three fixes rest on them.

| Sev | Count | IDs |
|---|---|---|
| 4 | 0 | |
| 3 | 2 | R3-1, R3-2 |
| 2 | 7 | R3-3 to R3-9 |
| 1 | 15 | R3-10 to R3-24 |

---

## 1. Review 2 findings against the disposition

| Finding | Result | Notes |
|---|---|---|
| R2-1 | Partly | Listing, placeholder names and the tested rule are in place. The listing runs before the container is opened (R3-2). The cached listing is not tied to a folder (R3-4). A restored phone can be read as an earlier notebook (R3-5). The reinstall device check is not in what-to-test (R3-9). Marker conflict versions are still not checked (R3-20) |
| R2-2 | Partly | Keep both works for the first reinstall and leaves the earlier files alone. A second reinstall in the same month gets the same folder name and is stuck (R3-3). Home shows the line for "earlier notebook" and failed copies, not for phone-only copies or a check that never ends (R3-7) |
| R2-3 | Partly | Case 1 (all private notes deleted) fixed and tested. Case 2 (new phone, iCloud Keychain never used) still blocks private notes for good, because a private note that can't be opened can't be deleted either (R3-6). The waiting message still says "It can take a few minutes to arrive", which the disposition says was removed |
| R2-4 | Fixed | Account is `sealing-key-v1-<notebookID>`. One leftover case logged as R3-10 |
| R2-5 | Partly | The reason shows on the note screen and on Home. It does not show in All notes once unlocked (the message sits in the locked branch only), and one message covers both "key not here" and "different key" (R3-14) |
| R2-6 | Fixed, with R3-1 | Version read first, tested. Damaged file moved aside, tested. The move opens R3-1 |
| R2-7 | Partly | Inline, indented, commented and `include:` forms are caught. Quoted keys and `.package(name:url:)` pass (R3-8) |
| R2-8 | Fixed | Delete returns Bool; the screen stays and shows the error |
| R2-9 | Fixed | `FolderOwnership` and `KeyRule` in NotebookCore with tests. A few rows missing (R3-17) |
| R2-10 | Fixed | |
| R2-11 | Fixed | Tested |
| R2-12 | Fixed | `dismiss()` is called from `onAppear`; confirm on device that the sheet closes |
| R2-13 | Not changed | Accepted by Opus. Not in the plan's log; add a line |
| R2-14 | Fixed | See compile notes on `BackgroundTime` |
| R2-15 | Changed | Both copies now hold the latest state. Taken-back text leaves both at once. Side effects in R3-11 and R3-12 |
| R2-16 | Fixed | Chain reads correctly |

Stored format: `familyFolderName` was added without a `schemaVersion` bump. That is right while no notebook exists
and plan.md logs it. CLAUDE.md asks for Graham's approval of stored-format changes; confirm it is in the PR.

---

## 2. Compile and tests

### No certain compile error found

| Where | Result |
|---|---|
| `ICloudListing.names` (FamilyFolder.swift:151 to 190) | Valid in Swift 5 mode. The continuation body is a non-escaping closure on the main actor. The notification block is `@Sendable` and captures only `gate`, which is `@unchecked Sendable`; `query` is passed as `object:`, not captured. `T` is fixed to `Bool` by the annotation. `query.start()` returns Bool. `for case let item as NSMetadataItem in query.results` is valid |
| `OnceGate` (FamilyFolder.swift:193 to 212) | Valid. `onFinish` is a plain closure set once before any `finish` can run, and every caller of `finish` is on the main thread. A file-private class used inside an internal function body is allowed |
| `BackgroundTime` (FromMyFatherApp.swift:65 to 80) | Valid. `id` has a default, so `self` is fully set before the closure captures it. `MainActor.assumeIsolated` compiles whether or not the SDK marks the handler `@MainActor`, and the handler is called on the main thread. **Watch:** the closure returns `Void?`, so CI may warn that the result of `assumeIsolated` is unused. A warning only. If it is an error, write `MainActor.assumeIsolated { self?.end(); return }` |
| `.onChange` in the App (FromMyFatherApp.swift:14 to 29) | Valid. The closure is on the main actor, so `BackgroundTime(name:)` can be called directly, and the Task inherits it |
| `exportNow` (NotebookStore.swift:314 to 322) | Valid. `{ @MainActor [weak self] in` is the right order (attribute, then capture list). A multi-statement closure with no `return` gives `Task<Void, Never>`, which matches `copyChain`. `await previous?.value` and `await self?.runCopy()` are optional chains of `Void` and do not warn |
| `sealerForWriting` (NotebookStore.swift:197 to 219) | Valid. `loaded.map(Sealer.fingerprint(of:))`, the switch over `KeyRule.Decision` (exhaustive; the package is not built for library evolution) and `case .use(let adopt)` all hold. `sealerForWriting(&notebook)` inside a `try` argument is fine |
| `FamilyFolder.write` (FamilyFolder.swift:64 to 93) | Valid. `place == .onThisPhone ? local : iCloudNames.map { $0.union(local) }` types as `Set<String>?` with the annotation. Switch over `FolderOwnership.Decision` is exhaustive. `try? fm.startDownloadingUbiquitousItem` does not warn. Lines 123, 124, 137, 138 now use the form suggested in review 2 |
| `NoteDetailView` (NotesListView.swift:65 to 114) | Valid. `if let note {` works on a computed property. The sheet's `if let note { WriteView(...) }` is a valid view builder. The sheet and dialog now hang off the ScrollView, which is the right place |
| `FamilyView`, `HomeView` | Valid. `case nil` closes the switch on `Problem?`. `problem != .checking` is fine for a raw-value enum |
| NotebookCore in Swift 6 mode | No new global mutable state. `FolderOwnership.markerName` is a `static let String`. `names.contains(where: isYearFile)` and `names.map(realName)` are valid references to static functions. `loadWithFallback` returns an unlabeled tuple into a labeled one, which converts |

If CI reports something, the likeliest places are the `assumeIsolated` line and anything the SDK for iOS 26 marks
differently around `beginBackgroundTask`. Send the errors and I will fold them in.

### Tests

33 test functions (counted). Every expected value checked by hand against the renamed sources; all should pass.

- "Notes 2026.txt" and "Notes 2027.txt": `FamilyExport.files` builds `"Notes \(year).txt"`. The five tests that
  index by file name match. The header is still "Graham, notes kept in 2026", which the prefix test expects.
  Neither the header nor a date line contains "first" or "second".
- `testFolderOwnership`, all nine rows: match. `"..frommyfather-notebook.icloud"` becomes
  `".frommyfather-notebook"` after dropping one leading dot and the `.icloud` ending. `[]` converts to
  `Set<String>?`.
- `testYearFileNames`: the pattern is anchored at both ends, so "my Notes 2026.txt" and "Notes 2026 extra.txt" fail
  as expected.
- `testKeyRule`, all seven rows: match. `nil == "b"` is false, so the last row adopts.
- `testSaveKeepsASecondCopyAndFallbackRecoversAndKeepsTheDamagedFile`: "damaged" fails the version read and the
  full decode with a `DecodingError`, the second copy loads, and the file moves to
  `notebook.damaged-1800000000.json`. Matches. Note that its last line asserts the main file is gone, which is the
  state R3-1 is about.
- `testNewerSchemaThatCannotParseIsStillReportedAsNewer`: the one-field read gives 7, so `newerSchema(7)`. Matches.
- `testPrivateNoteWithoutSealedTextIsNeverWritten`, `testDeletedNoteLeavesBothCopies`, the two newer-schema tests,
  9 Dec 2026 as a Wednesday and 31 Dec 2026 as a Thursday: match.

---

## 3. Rename

**Identifiers: complete.** Nothing in the code, project, workflows or guard still points at the old name.

| Item | Value now |
|---|---|
| Bundle ID | `com.grahamdeno.frommyfather` (project.yml, testflight.yml, CLAUDE.md) |
| iCloud container | `iCloud.com.grahamdeno.frommyfather` (Info.plist, entitlements, FamilyFolder.swift:17, guard allowlist) |
| Keychain service | `com.grahamdeno.frommyfather.private-notes` |
| Key fingerprint salt | `frommyfather-key-check` |
| Folder marker | `.frommyfather-notebook` |
| Project, target, scheme, product | `FromMyFather` (project.yml, both workflows, .gitignore) |
| Package and module | `NotebookCore`, tests `NotebookCoreTests` (ci.yml runs `Packages/NotebookCore`) |
| Entitlements file | `App/FromMyFather.entitlements` (project.yml, guard) |
| App group | None exists, before or after |

The only remaining "Kept" is in review-1.md and review-2.md, which docs/audit/README.md explains. The word "kept"
elsewhere is ordinary English.

Two things outside the repo follow from the rename and are not verifiable here: the App ID, the iCloud container
and the App Store Connect record must exist under the new identifiers (Grok), and the Keychain service, the
fingerprint salt and the marker name become permanent the moment the first build writes a note. Now is the last
free moment to change any of them.

**Copy with the long name: reads naturally in most places.** "the folder named From My Father", "From My Father
could not read your notebook" and the Face ID line are fine. Three places to look at (all severity 1, R3-21):

- `Copy.Family.folderName`: "This notebook is copied into the folder Notebook from December 2026, inside From My
  Father." Two unquoted names in one sentence are hard to parse. Put the folder name on its own line or in quotes.
- The home screen label. `CFBundleDisplayName` is 14 characters. iOS may shorten it under the icon. Check on the
  phone; if it is cut, set a shorter display name (the App Store name is separate).
- plan.md decision log: "Name: From My Father; bundle `com.grahamdeno.frommyfather` (From My Father was not
  available)". The find-and-replace turned the old reason into nonsense, and the rename itself has no row.

---

## 4. New findings

### Severity 3

**R3-1. After a recovery, a missing main file is read as a brand-new notebook, and the next save overwrites the
good copy.** NotebookFile.swift:33 to 36, 53 to 65; NotebookStore.swift:71 to 81, 290 to 299.

`loadWithFallback` moves the damaged `notebook.json` aside and returns the second copy. Nothing writes a new
`notebook.json` until the next save. At launch the only automatic save is in `chooseReturn`, and only when a note
can come back. If none can (every note is from today, or the older notes are all private and locked), and the
person closes the app without writing, then on the next launch:

1. `load(from:)` sees no `notebook.json` and returns an empty `Notebook()`. It never looks at the second copy.
2. The app shows the Welcome screen as if nothing had ever been written.
3. Tapping Start saves. `save` writes the second copy first, so the only good copy is replaced by the empty one.

Private notes are then gone for good, and the family folder belongs to "an earlier notebook". The same happens if
the save in step 1 of a recovery fails. Before this commit the damaged file stayed in place, so every launch fell
back again; the move is what opened this.

Fix, all three:
- In `loadWithFallback`, if the main file is missing and the second copy exists, load the second copy and report
  `recovered`.
- In the store, save straight after a recovery so both files exist again.
- Test: save, delete the main file, `loadWithFallback` returns the saved notebook, not an empty one.

**R3-2. The iCloud listing runs before the app opens its iCloud container.** NotebookStore.swift:324 to 331;
FamilyFolder.swift:51, 153 to 158.

`runCopy` calls `ICloudListing.names` first and `copier.write` second. `url(forUbiquityContainerIdentifier:)`, the
call that sets the container up for the app, is only made inside `write`. Apple's documentation for that method
says that on iOS it must be called at least once before searching the container for cloud files. On the first copy
of every launch the search comes first. Two outcomes, neither tested on a device:

- The search never finishes. After 20 seconds the status is "Checking", and the first copy does not happen until
  the second try. Step 4 of what-to-test ("within a few seconds") fails.
- The search finishes with no results because the container is not set up. The folder then looks empty and is
  claimed. After a reinstall that is R2-1: the earlier family copy can be overwritten.

Fix: make the container call first, off the main thread (a `FamilyCopier` method that returns whether the
container exists), then list, then write. Confirm the documentation point when fixing. Keep the reinstall device
check (R3-9) as the proof.

### Severity 2

**R3-3. Keep both a second time in the same month is stuck.** NotebookStore.swift:339 to 349.

The folder name is "Notebook from [month year]" at the moment of the tap. After a second reinstall in the same
month, the top folder and "Notebook from December 2026" both belong to earlier notebooks. Keep both sets the same
name again, the copy is refused again, and the button comes back. Nothing is copied until the month changes.
Graham is likely to reinstall more than once while testing. Fix: if the name is taken by another notebook, try
"… (2)", "(3)" and so on, using the listing.

**R3-4. The cached listing is not tied to the folder it describes.** NotebookStore.swift:30, 326 to 330, 341 to 342.

`iCloudNames` is one set with no record of which folder it lists. If a copy is waiting on the listing of the top
folder when Keep both is tapped, the result arrives after `keepBothFolders` cleared the cache, is stored, and is
then applied to the new subfolder for the rest of the launch. It fails closed (the subfolder is refused or stays
at "Checking" until the app is restarted), so no files are at risk, but the person sees Keep both not work. Fix:
store the listing with its folder name and ignore it when the name differs.

**R3-5. A restored phone can be told its own folder belongs to an earlier notebook.** Rules.swift:34 to 46;
FamilyFolder.swift:73 to 81.

On a new phone restored from a backup the notebook keeps its ID, and the folder in iCloud is its own. Until the
marker file is on the phone, ownership rests on the marker's name appearing in a listing. The marker is a hidden
dot-file, and whether the metadata query lists hidden files is not confirmed. If it does not, the listing shows
year files and no marker, the answer is "earlier notebook", Home shows the warning and the family page offers Keep
both for a folder that is the person's own. Nothing starts the marker's download in that branch, so it may not
correct itself. Fix: when year files are listed and no marker could be read, start the marker's download and
answer "Checking" once before settling on "earlier notebook". Device check: confirm the listing includes the
marker. If it does not, a visible marker name is the simpler answer, and it is free to change only until the
first build writes one.

**R3-6. On a phone that never gets the key, private notes are still blocked for good.** NotesListView.swift:81 to
95; Rules.swift:61 to 67.

This is the second case of R2-3. `KeyRule` allows a new key once no private note remains, which is right. But the
Delete button only shows when a note's text can be opened, so the unreadable private notes cannot be removed and
that state is never reached. The message says the key "can take a few minutes to arrive" when it may never come,
and the family page still says the key "is kept in your iCloud Keychain" without saying iCloud Keychain must be
on. Opus to decide and Graham to approve: either allow Delete on a private note that cannot be opened after a
successful unlock (with a plain warning), or log this as accepted for 1.0 with the copy corrected.

**R3-7. Home stays quiet in two states where the family is not getting the notes.** HomeView.swift:19 to 26.

The Home line shows for "earlier notebook" and for a failed copy. It does not show when copies go only to the
phone because iCloud Drive is off (`problem` is nil there), which is the most likely way the promise fails
unnoticed, or when the status stays at "Checking" across visits. Fix or log: show the line for phone-only copies,
and for "Checking" once it has lasted past one visit.

**R3-8. Privacy guard: two forms still pass.** scripts/privacy_guard.py:76, 83 to 84.

Both runs pass and the self-test covers what the disposition lists. Probed with 13 more samples:

- Pass and should not: project.yml with quoted keys (`"url": …`, `'github': …`, and the inline
  `{"url": "…", "from": "…"}`), the YAML `? url` key form, and Package.swift's `.package(name: "X", url: "…")`,
  where `url:` is not the first argument. A comment between `.package(` and `url:` also passes.
- Caught: inline `{ github: x/y }`, a line break before `url:`.
- Not covered by any rule: a second `sources` path or a `framework:` dependency in project.yml. Lower risk, since
  Swift files anywhere are scanned.

Fix: allow an optional quote around the key in `REMOTE_PROJECT_KEYS`, and in Package.swift fail on any `.package(`
that is not `.package(path:`, as review 2 asked. Add the samples to the self-test.

**R3-9. The device checks the fixes rely on are not in what-to-test.** docs/testflight/what-to-test.md.

The disposition says R2-1 gets a device check in the first test build. The file still lists only the first-run
flow. Add, before the build:

1. Write For them notes, delete the app, reinstall, tap Start at once. The earlier files must be untouched and the
   family page must say "earlier notebook". Try it on Wi-Fi and again in airplane mode.
2. Tap Keep both. A new folder appears inside From My Father; the earlier files are unchanged.
3. Reinstall again in the same month (R3-3).
4. With a Mac or second device signed in, confirm the marker file reaches iCloud and is listed (R3-5).
5. Turn iCloud Drive off for the app, write, turn it on: the phone-only copy clears.


A damaged notebook file cannot be produced on a phone, so R3-1 rests on its NotebookCore test, not a device check.

### Severity 1

| # | Where | Note |
|---|---|---|
| R3-10 | Rules.swift:62 to 64 | `create` with a stored fingerprint, no private notes and no key on the phone (a new phone whose Keychain has not synced yet) makes a second key under the same name. If the old key then arrives and wins, the notes written in between cannot be opened. Narrow, and the price of fixing R2-3. Log as accepted |
| R3-11 | Copy.swift:99 | "opened the copy saved just before it. The most recent change may be missing" is no longer accurate: the second copy is the same as the main file at the last save. Reword |
| R3-12 | NotebookFile.swift:70 to 76 | If the second copy is written and the main write then fails, the person is told the change was not saved, but the second copy holds it. It only matters if the main file is later unreadable. Log |
| R3-13 | NotebookFile.swift:45 to 49, 62 | Damaged files are never removed and may hold text the person later deletes or makes Private. They stay in the app's own storage and its backups. Log, and decide when they are cleared |
| R3-14 | NotesListView.swift:11 to 20; NotebookStore.swift:250, 271 | After an unlock that cannot open the notes, All notes shows Lock and "Private note" rows with no reason. `unlockMessage` is also not cleared on lock |
| R3-15 | NotesListView.swift:90 to 92 | A save error from the edit sheet can show under the note after Cancel ("Try Save again" with no Save in sight). Clear it when the sheet closes |
| R3-16 | NotebookStore.swift:343 to 347 | If the save in `keepBothFolders` fails, `saveError` is set but the family page never shows it |
| R3-17 | NotebookCoreTests.swift:248 to 279 | Missing rows: `KeyRule` (nil, sealed, nil) waiting; (nil, sealed, "b") mismatch; ("a", none, "a") use. `FolderOwnership`: marker and a year file both listed gives checking |
| R3-18 | FamilyFolder.swift:102 to 111 | After Keep both, `clearLocalCopy` looks in the subfolder on the phone. A phone-only copy written earlier at the top of On My iPhone stays in plain text. Needs a reinstall with iCloud off first; log |
| R3-19 | FamilyFolder.swift:83 to 85 | Writing a year file that exists in iCloud but is not yet on the phone (restored phone) may leave a duplicate such as "Notes 2026 2.txt". Device check |
| R3-20 | FamilyFolder.swift:95 to 99 | Review 2 asked to stop when the marker has unresolved conflict versions. Not done. Less likely now; log |
| R3-21 | Copy.swift:88; Info.plist:8; plan.md decision log | The three copy and naming points in section 3 |
| R3-22 | KeyStore.swift:10 to 14 | The header still says `create()` is called only with no fingerprint. It is now called whenever no sealed note exists. This file is always reviewed; keep its rules true |
| R3-23 | docs/roadmap.md | "Where things stand" and the follow-up naming `FamilyFolder.isYearFile` are out of date |
| R3-24 | FromMyFatherApp.swift:71 | Possible unused-result warning on `assumeIsolated` (see compile notes) |

---

## 5. Answers to the data-safety questions

- **Two-copy save.** Sound for what it now claims: both files hold the latest state, and a deleted or newly
  private note leaves both at once. It protects against one file going bad later, not against a wrong save, since
  both are written from the same bytes. The gap is on the load side (R3-1).
- **Moving a damaged file aside.** The move itself is safe: it happens only after the second copy has decoded, a
  newer-version file is never moved, and a failed move stops the app from saving. What follows the move is R3-1.
- **Keep both.** The earlier folder is never written to or removed from. The parent-folder match in
  `ICloudListing` compares only the last folder name, so it can pick up a same-named folder elsewhere in the
  container; that adds names and can only make the app more cautious. Top-level files are matched under
  "Documents" and subfolder files are not counted there, which is right. On My iPhone uses the same subfolder.
  Gaps: the same-month name (R3-3), the cache (R3-4), the old phone-only copy (R3-18).
- **KeyRule adopt.** Safe. Adopting happens only when no private note exists, so no sealed note depends on the
  old fingerprint. If the save then fails, the fingerprint rolls back and the next try adopts again.
- **KeyRule create.** Safe within one phone: `KeyStore.create` returns an existing key rather than replace it.
  One narrow two-device timing case (R3-10). For them notes never touch the key path.

## Suggested order

1. Let CI finish. Send me any errors.
2. Opus fixes R3-1 and R3-2 with the test, and R3-3, R3-4, R3-5 and R3-8 while in the same files. Opus decides
   R3-6 and R3-7 with Graham. R3-9 goes into what-to-test.
3. Back to From My Father Review for the diff of NotebookFile, NotebookStore, FamilyFolder and the guard.
4. Merge go. Then Grok's report on the new identifiers, then the test build go naming the commit.

---

## Disposition (Opus, 9 Dec 2026)

| Finding | Done |
|---|---|
| R3-1 | A missing main file with a second copy loads the second copy (tested), and a recovered notebook is written back at once. |
| R3-2 | The container is opened off the main thread (`FamilyCopier.openContainer`) before the listing; no listing when iCloud Drive is off. |
| R3-3 | Keep both again in the same month takes the next free name ("... 2"). |
| R3-4 | Logged, fails closed; restart clears it. |
| R3-5 | Year files with no known marker now mean "checking" (marker download started), not another notebook (tested). Keep both is offered while checking persists. |
| R3-6 | An unreadable private note can be deleted after unlocking. Copy no longer promises minutes. |
| R3-7 | Home shows the line when copies go only to the phone. |
| R3-8 | Guard catches quoted keys, the `?` key form and `.package(name:, url:)`; self-test covers each and a local package. |
| R3-9 | Device checks 7 to 9 added to docs/testflight/what-to-test.md. |
| Severity 1 | folderName sentence quoted; plan.md decision log fixed; home-screen label is device check 7. |
