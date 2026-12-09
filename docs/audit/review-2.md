# Kept review 2: re-check of review 1 fixes at 86fa75d (9 Dec 2026)

Reviewer: Fable (Kept Review). Scope: commit 86fa75d on build/1.0-foundation, every changed file read in full,
against review 1 and Opus's disposition table.

Severity (sonnet-trust.md): 4 blocks, 3 must fix before merge, 2 fix or log, 1 optional.

## How this was checked

- Read by hand. No Swift compiler here, so nothing was compiled and no test was run. CI is still the first compile.
- Ran here: `python3 -I scripts/privacy_guard.py --self-test` (exit 0: 11 source rules caught, 5 allowed samples
  passed, entitlement, permission and package checks hold) and `python3 -I scripts/privacy_guard.py` (exit 0).
- Probed the guard's new project.yml and Package.swift checks with extra samples (results in R2-7).
- Not checked: iCloud Drive and iCloud Keychain timing on a device. R2-1 and R2-4 rest on documented behavior,
  not on a test.
- Not verifiable from the repo: R1-18 (PR table, no PR yet) and R1-20 (Grok's setup prompt).

## Verdict

**Ready to open the first PR and run CI.** No certain compile error found and no severity 4.

**Not ready to merge yet.** One severity 3 (R2-1) reopens part of R1-2. Eight severity 2 items, fix or log.
R2-3 and R2-4 touch what the Keychain item is called and when a key may be made, so they are cheapest now,
before any key exists.

| Sev | Count | IDs |
|---|---|---|
| 4 | 0 | |
| 3 | 1 | R2-1 |
| 2 | 8 | R2-2 to R2-9 |
| 1 | 7 | R2-10 to R2-16 |

---

## 1. Review 1 findings against the disposition

| Finding | Result | Notes |
|---|---|---|
| R1-1 | Fixed | `.iOS(.v18), .macOS(.v15)` with tools 6.0 |
| R1-2 | Partly | Marker and refusal are in place. Hole on the first copy after a reinstall (R2-1). No way out for the person (R2-2). The decision has no test (R2-9) |
| R1-3 | Partly | Reads never create; create only with no fingerprint and no sealed notes; fingerprint checked on read and write. Left over: permanent block states (R2-3), shared Keychain name across notebooks (R2-4), no message on the read side (R2-5), rule not in KeptCore (R2-9) |
| R1-4 | Fixed | add and update roll back. Delete rolls back but the error is never seen (R2-8) |
| R1-5 | Fixed | Error shown in the sheet, cleared on open |
| R1-6 | Partly | Local copy cleared after a good iCloud copy. The reverse note (iCloud turned off later, old iCloud copy stays) is not in the copy (R2-13) |
| R1-7 | Fixed | Edit sheet closes on lock. The nil branch in `prepare()` still opens a blank Edit form (R2-12, not reachable today) |
| R1-8 | Partly | `NoteSealing` in KeptCore with tests. The encode backstop checks filled `parts` only, not a missing `sealed` (R2-11). No test for a For them note changed to Private |
| R1-9 | Fixed | One actor, synchronous write |
| R1-10 | Fixed | No expiration handler (R2-14) |
| R1-11 | Fixed by reading | Marker read and folder listing are not coordinated. Device check stays |
| R1-12 | Fixed, with R2-6 | Tests read correctly |
| R1-13 | Fixed | Tested |
| R1-14 to R1-17 | Fixed | |
| R1-18 | Not verifiable | PR not opened yet |
| R1-19 | Partly | Block-style YAML caught; other forms pass (R2-7) |
| R1-20 | Not verifiable | Outside the repo |
| R1-21 to R1-23 | Fixed | `expected_sha` is passed through `env`, which is the safe way |
| R1-24, R1-25 | Open by plan | |
| R1-26 to R1-33 | Fixed | |

Also noted: `notebookID`, `keyFingerprint` and `timeZoneID` were added without a `schemaVersion` bump. That is
right while no notebook exists, and docs/plan.md logs it. CLAUDE.md asks for Graham's approval of stored-format
changes; confirm that is recorded in the PR.

---

## 2. Compile and tests

### No certain compile error found

Each spot named in the request, read against the signatures:

| Where | Result |
|---|---|
| NotebookStore.swift:118, 132, 153 `commit(text:_:)` and its trailing closures | Valid. The closure type `(inout Notebook) throws -> UUID` comes from the parameter, `id` is assigned on every path that continues, `&notebook` passes the closure's inout on, and `catch KeyProblem.waitingForKeychain` is a valid pattern. No exclusivity conflict: the closure works on the local `next`, not `self.notebook` |
| NotebookStore.swift:177 `opened[id] = cond ? text : nil` | Valid |
| NotebookStore.swift:208 `guard let key = try? KeyStore.load()` | Valid. `try?` flattens `Data?` in Swift 5 mode, so `key` is `Data`. A Keychain error and a missing key both give nil, which is right for reading |
| FamilyFolder.swift:67 to 76 switch on `owner(of:)` | Valid: `.some(let id) where`, `.none where`, `default` |
| FamilyFolder.swift:137 to 141 `FamilyCopier` | Valid. `FamilyFolder.Result` is an internal struct of Sendable members; arguments are Sendable. project.yml sets no default actor isolation, so `FamilyFolder` is nonisolated |
| FamilyFolder.swift:115 to 120, 128 to 133 `NSFileCoordinator` closures | Valid. The accessor is non-escaping, so capturing and assigning a local `var` is allowed |
| FamilyFolder.swift:120, 133 `coordinationError ?? writeError` | **Watch.** Mixes `NSError?` and `Error?`. Expected to compile (the left side converts to `Error?`). If CI objects, replace with `if let coordinationError { throw coordinationError }` then `if let writeError { throw writeError }` |
| KeptApp.swift:21, 24 `UIApplication` with only `import SwiftUI` | Valid on iOS (SwiftUI re-exports UIKit; same as `UINotificationFeedbackGenerator` in WriteView). `expirationHandler` defaults to nil |
| FamilyView.swift:12 to 16 switch on `Problem?` | Valid and exhaustive |
| KeptCore in Swift 6 mode | No new global state, no non-Sendable value crossing. `TimeZone.init(identifier:)` as a function reference is unambiguous |

### Tests

28 test functions, 10 of them in the new section. Every expected value checked by hand; all should pass.

- Time-zone test: 31 Dec 2026 is a Thursday. 9 pm New York is 2 am UTC on 1 Jan 2027, so the fallback zone would
  give 2027 and the note's own zone gives 2026. "Thursday, December 31, 2026, 9:00 PM" matches.
- `testSaveKeepsPreviousCopyAndFallbackRecovers`: first save writes no previous copy; second save copies `first`;
  "damaged" throws a `DecodingError`, which is not a `NotebookFileError`, so the fallback runs. Matches.
- `testDamagedFileDoesNotReplaceThePreviousCopy`: the damaged file does not decode, so the previous copy is left
  alone. Matches.
- `testNewerSchemaIsNotReplacedByThePreviousCopy`: `newerSchema(99)` is rethrown before the fallback. Matches.
- `testUnsealedPrivateNoteIsNeverWritten`, fingerprint (64 hex characters), `wholeSecond`, round trip: match.
- Older tests that build private notes with filled `parts` never encode them, so the new backstop does not
  break them.

---

## 3. New findings

### Severity 3

**R2-1. The first copy after a reinstall can still take over the earlier family folder.**
FamilyFolder.swift:67 to 76, 89 to 97; NotebookStore.swift:278 to 285.

The ownership check looks at what is in the local folder at that moment. After a delete and reinstall, or on a new
phone without a restore, iOS has not yet brought the folder's contents down when the first copy runs, 2 seconds
after Start. Two ways it goes wrong:

1. The folder looks empty. Kept writes its own marker and readme. When iCloud catches up, there are two markers
   and one wins. If the new one wins, the next save overwrites the earlier "Kept 2026.txt" and removes the other
   years, which is R1-2 again.
2. Files not yet downloaded can appear under placeholder names (".Kept 2026.txt.icloud"). `isYearFile` and the
   marker read both miss those, so the folder again looks unowned.

Not tested on a device; this follows from how iCloud Drive delivers files. It needs a fix and a device check.

Fix: do not claim an unmarked iCloud folder until iCloud has reported what is in it. Run an `NSMetadataQuery` on
the ubiquitous documents scope and wait for its first full result; claim only if it shows no marker and no year
file. Treat placeholder names as present. If there is no answer yet (offline), report "not copied yet" and try
again later. Once the marker is this notebook's, later copies need no wait. Also stop if the marker has unresolved
conflict versions.

### Severity 2

**R2-2. Someone who reinstalls has no way out of "earlier notebook", and only the family page says so.**
Copy.swift:82; FamilyFolder.swift:20.

The refusal is correct and the message is honest about what is happening. But the marker is a hidden file, so even
if the person removes the old year files in the Files app, the folder stays owned by the old notebook and nothing
is ever copied again. "Contact support" is the only path, and support can only tell them to delete the app's
iCloud data in Settings. Home shows nothing, so a person who never opens the family page has a notebook that is
quietly not being copied. For an app whose promise is the family copy, that is the failure to avoid.

Fix (Opus to shape, Graham to approve): one action on the family page, "Keep the earlier notes and use this folder
for this notebook", which moves the old year files and readme into a dated subfolder and then writes the new
marker. Show a line on Home whenever the last copy has a problem.

**R2-3. Private notes can be blocked for good when nothing is at risk.** NotebookStore.swift:189 to 204.

For them notes are never blocked: they do not touch the key path. Private notes are blocked permanently in two
cases where no sealed note could be orphaned:

- All private notes were deleted, but `keyFingerprint` is still set and the Keychain holds no key or a different
  one. Line 193 or line 200 throws on every save from then on.
- A new phone restored without iCloud Keychain (the person does not use it). The key will never arrive. The
  message says "try again in a few minutes" indefinitely, and the old private notes cannot be opened by anyone.

Fix: if the notebook has no private notes, clear the fingerprint and adopt or create a key. For the second case
Opus decides whether to offer "start a new key; the older private notes stay locked", and the waiting message
should say the key may not be coming if iCloud Keychain was off on the old phone. The family page says the key
"is kept in your iCloud Keychain", which is only true when iCloud Keychain is on; say so.

**R2-4. Two notebooks on one Apple Account share one Keychain entry.** KeyStore.swift:19 to 20, 43 to 56.

Within one notebook a second key cannot be made; that part of R1-3 holds. But the entry's name is fixed
("sealing-key-v1"), so a second phone, or a new phone set up without a restore, can create its own key under the
same name before iCloud Keychain has synced. Sync then keeps one. The other phone's private notes are unreadable
for good, and its fingerprint check then blocks new private notes (R2-3).

Fix: name the entry per notebook (account "sealing-key-v1-" plus the notebookID). A restored notebook keeps its
ID, so it still finds its key; a different notebook never collides. The name can never change once a key exists,
so decide now.

**R2-5. With the key missing, Unlock passes Face ID and nothing changes.** NotebookStore.swift:207 to 225;
NotesListView.swift:90 to 92; HomeView.swift:82 to 84.

`parts(of:)` returns nil for "locked", "key not here" and "wrong key" alike. After a successful unlock the note
detail still shows the Unlock button and rows still say "Private note", with no reason given.

Fix: let the store report why (locked, key waiting, key mismatch) and show the matching line from `Copy.Errors`
in place of the Unlock button.

**R2-6. The fallback can replace a file from a newer version, and the unreadable file is overwritten at launch.**
NotebookFile.swift:21 to 29, 43 to 53, 60 to 63; NotebookStore.swift:265 to 274.

- `decode` reads the whole notebook before it checks `schemaVersion`. If a later version adds, say, a new note
  kind, an older build fails with a decoding error, not `newerSchema`. `loadWithFallback` then opens the previous
  copy, and the next save writes over the newer file. Before this commit that case stopped the app from saving.
  This weakens the CLAUDE.md rule "never overwrite a notebook this version can't read".
- After a recovery, `chooseReturn` saves within the first second of launch, so the unreadable file is gone before
  anyone could look at it.

Fix: in `decode`, read `schemaVersion` alone first (a one-field struct) and throw `newerSchema` before decoding the
rest. On recovery, move the unreadable file aside (for example `notebook.unreadable.json`) and do not overwrite
it. Add a test: a version 2 file with an unknown note kind gives `newerSchema`, not the previous copy.

**R2-7. Privacy guard: the new package checks only catch one way of writing YAML.**
scripts/privacy_guard.py:74 to 104, 18.

Both runs pass and the self-test is real for what it covers. Probed with extra samples; these all pass the guard
and should not:

- project.yml inline form: `Lib: {url: https://github.com/x/y, from: 1.0.0}` and `Lib: { github: x/y }`.
- project.yml with 4-space indentation, a comment after the package name, a quoted `"packages"` key, or an
  `include:` of another file.
- Package.swift: `.package(id: ...)` (registry) and `.binaryTarget(url: ...)`. Package.swift is also skipped by
  the source rules, so the web-address rule does not see it.
- Any folder named `Tests` or `build` is skipped anywhere, including under `App/`, where XcodeGen would compile
  it into the app.

Fix: in project.yml, also fail on any `url:`, `github:` or `include:` anywhere in the file, and on a `packages:`
block whose entries cannot all be read as `path:` entries. In Package.swift, fail on any `.package(` that is not
`.package(path:` and on `binaryTarget`. Skip `Tests` only under `Packages/*/`. Add each sample to the self-test.

**R2-8. A failed delete is silent.** NotebookStore.swift:139 to 149; NotesListView.swift:103 to 106.

The roll-back is right, but `saveError` is only shown inside the write sheet, and the detail screen closes whether
or not the delete worked. The note is back in the list with no explanation, and the next write sheet clears the
error.

Fix: `delete` returns Bool; on failure the detail screen stays and shows the error.

**R2-9. The two new safety rules have no test.** FamilyFolder.swift:67 to 76; NotebookStore.swift:189 to 211.

Review 1 asked for the folder-owner decision and the key rule to be in KeptCore with tests. Both are in the app
target, which has no tests, and both are on the always-reviewed list. R2-1 and R2-3 are the kind of case a table
of tests would have shown.

Fix: two pure functions in KeptCore. One takes (marker ID or none, year files present, this notebook's ID) and
returns write or refuse. One takes (fingerprint, has private notes, loaded key's fingerprint or none) and returns
use, adopt, create, waiting or mismatch. Test every row.

### Severity 1

| # | Where | Note |
|---|---|---|
| R2-10 | NotebookFile.swift:38 | `appendingPathExtension("previous.json")` relies on Foundation accepting a dot inside an extension. Tests pass either way. Clearer: `url.deletingLastPathComponent().appendingPathComponent("notebook.previous.json")` |
| R2-11 | NotebookFile.swift:12 | Backstop does not refuse a private note with `sealed == nil` (the disposition says it does). No leak, but such a note is empty for good. Add the check and a test |
| R2-12 | WriteView.swift:92 to 97 | If `editing` is set and its text cannot be opened, the sheet opens blank with the title Edit, and Save would replace the note. Not reachable today (Edit only shows when the text opened). Dismiss in that branch |
| R2-13 | Copy.swift:72, 80 | "A note you change to Private leaves it at the next copy" is not true of an iCloud copy the app can no longer reach after iCloud Drive is turned off. Add a line to `copiedLocal` |
| R2-14 | KeptApp.swift:21 to 25 | No expiration handler on the background task. If iCloud is slow past the allowed time, iOS ends the app. Pass a handler that calls `endBackgroundTask` |
| R2-15 | NotebookFile.swift:60 to 62 | The previous copy holds the text of a note just deleted or just made Private until the next save (usually the next time the app opens). It stays inside the app's own storage and its backups. Log as accepted. It also means the previous copy guards against an unreadable file only, not against a bad save |
| R2-16 | NotebookStore.swift:291 | Swift actors run jobs in order in practice but do not promise it. Fine for 1.0; log |

---

## 4. Answers to the specific questions

- **Can the key logic block For them notes?** No. `prepare` returns before any key code for a For them note.
- **Can it create a second key?** Not within one notebook. Across two notebooks on one Apple Account, yes, because
  the Keychain name is shared (R2-4).
- **Can it block private notes for good?** Yes, in the two cases in R2-3.
- **Marker rule: can a legitimate person get stuck, and is the message honest?** Yes, after any reinstall, with no
  way out in the app (R2-2). The message is honest about what is happening. It is shown only on the family page.
- **Previous copy in `NotebookFile.save`:** sound for a damaged file. One gap with newer-format files and one with
  the damaged file being overwritten (R2-6).
- **`clearLocalCopy`:** sound. It only runs after a good iCloud copy, only when the local marker is this
  notebook's, and only removes year files, the readme and the marker.
- **Privacy guard:** passes, self-test passes, changes are sound for block-style YAML. Gaps in R2-7.

## Suggested order

1. Open the PR and let CI do the first compile. Fix whatever it reports (watch FamilyFolder.swift:120 and 133).
2. Opus shapes R2-1, R2-2, R2-3 and R2-4 together (what the person is offered, and the Keychain name). Graham
   approves. R2-9 goes with them so the rules land with tests.
3. R2-5 to R2-8, then log or fix the 1s.
4. Back to Kept Review for the always-reviewed files before the merge go.

---

## Disposition (Opus, 9 Dec 2026)

| Finding | Done |
|---|---|
| R2-1 | An unmarked iCloud folder is claimed only after an `NSMetadataQuery` listing of it this launch (`ICloudListing`), including not-yet-downloaded placeholders. A marker iCloud knows about but hasn't downloaded means wait (download started, status "Checking"). Rule in KeptCore `FolderOwnership`, tested. Device check in the first test build. |
| R2-2 | "Keep both": the earlier folder stays untouched and this notebook copies into "Kept from [month year]" inside Kept (`Notebook.familyFolderName`). Home shows a line linking to the family page whenever copies aren't reaching the folder. |
| R2-3 | KeptCore `KeyRule`: with no sealed notes left, a missing or different key is replaced or adopted. The waiting message no longer promises minutes; it says where to turn iCloud Keychain on. |
| R2-4 | One Keychain entry per notebook (`sealing-key-v1-<notebookID>`). Decided before any key exists. |
| R2-5 | After unlocking, if private notes can't be opened with this phone's key, the reason shows. |
| R2-6 | `decode` reads `schemaVersion` first. An unreadable file is moved aside as `notebook.damaged-<seconds>.json`, never overwritten. Tested. |
| R2-7 | Guard: project.yml refuses remote keys and `include:` in any YAML form; Package.swift refuses `.package(id:)` and `.binaryTarget`; only `Packages/<name>/Tests` is skipped. Self-test covers each form. |
| R2-8 | A failed delete keeps the note, says so, and the screen stays open. |
| R2-9 | Folder-owner and key decisions moved to KeptCore (`FolderOwnership`, `KeyRule`) with tests. |
| R2-10 | `previousURL` built from the file stem. |
| R2-11 | Backstop also refuses a private note with no sealed text. Tested. |
| R2-12 | Edit of an unopenable private note closes instead of opening blank. |
| R2-13 | Not changed: the family page already says when copies go only to the phone. |
| R2-14 | Background task ends exactly once, including on expiry (`BackgroundTime`). |
| R2-15 | Both copies are now written with the latest notebook every save, so deleted or newly private text leaves both at once. A later fault in either file still leaves the other. Tested. |
| R2-16 | Copies chain: each waits for the previous and writes the notebook as it is when it runs. |
