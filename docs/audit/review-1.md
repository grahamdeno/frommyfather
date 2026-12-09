# Kept review 1: build/1.0-foundation at 2f456b9 (9 Dec 2026)

Reviewer: Fable (Kept Review). Scope: every Swift file in App/ and Packages/KeptCore, project.yml, Info.plist,
entitlements, privacy manifest, both workflows, the privacy guard, against roadmap 1.1 to 1.6.

Severity (sonnet-trust.md): 4 blocks, 3 must fix before merge, 2 fix or log, 1 optional.

## How this was checked

- Read by hand. There is no Swift compiler in this session, so nothing here was compiled or run except the guard.
  Compile findings are from reading; "likely fine" items are listed separately so CI can confirm them.
- Ran here: `python3 scripts/privacy_guard.py` (passed, exit 0) and `--self-test` (passed, exit 0: 11 source rules
  caught, 5 allowed samples passed).
- Not run: KeptCore tests, the simulator build, XcodeGen, either workflow.
- Compared with the Rep Bell clone. Rep Bell commits its Xcode project and its package declares no `platforms:`.
  So the XcodeGen steps and the `platforms:` line in Kept have no working precedent.

## Verdict

Not ready to merge. Three findings of severity 4 and five of severity 3.

| Sev | Count | IDs |
|---|---|---|
| 4 | 3 | R1-1, R1-2, R1-3 |
| 3 | 5 | R1-4 to R1-8 |
| 2 | 14 | R1-9 to R1-22 |
| 1 | 11 | R1-23 to R1-33 |

Only R1-1 stops the first compile. R1-2 and R1-3 lose data, but only on a reinstall, a second device or a new
phone. They do not affect a first test build on one phone with no notes yet. They must be fixed before Graham
relies on the app for 30 days, and both are cheaper to fix now because they add fields to the stored format.

---

## 1. Compile and test

### Will fail

| # | Sev | Where | Problem | Fix |
|---|---|---|---|---|
| R1-1 | 4 | Packages/KeptCore/Package.swift:1,6 | `.iOS(.v26)` with `swift-tools-version: 6.0`. `.v26` was added to PackageDescription in 6.2 and is unavailable to a 6.0 manifest. The manifest will not load, so `swift test` fails and the app build fails at package resolution. Every CI job except the guard goes red. | KeptCore uses nothing newer than iOS 13 APIs. Change to `platforms: [.iOS(.v18), .macOS(.v15)]` and keep tools 6.0 (the app target still sets iOS 26). Alternatives: `.iOS("26.0")`, or tools-version 6.2. |

### Read through and expected to compile (confirm in CI)

No other compile error found. These are the spots most worth a look if CI reports anything:

- KeptCoreTests.swift:27. `XCTAssertEqual([String?], [String])` relies on the implicit `[String]` to `[String?]`
  conversion inside an autoclosure. Expected to work. If the compiler objects, write
  `Prompts.evening.map(Optional.some)`.
- NotebookStore.swift:47. `catch NotebookFileError.newerSchema` with the payload left out. Valid.
- HomeView.swift:48. `extension NoteKind: @retroactive Identifiable` with `public var id`. Valid in Swift 5 mode
  on the Xcode 26 compiler.
- FamilyView.swift:65. Private nested `Section` with `@ViewBuilder let content: Content`. The memberwise
  initializer takes a builder closure. It shadows SwiftUI's `Section` inside FamilyView only. Valid; renaming it
  `FamilySection` would remove any doubt.
- WriteView.swift:42. `.lineLimit(parts.count == 1 ? 8... : 2...)`. Valid.
- WriteView.swift:105. `UINotificationFeedbackGenerator` with only `import SwiftUI`. Works on iOS because SwiftUI
  re-exports UIKit.
- NotebookStore.swift:9 to 24. `@MainActor @Observable`, `private(set)` tracked properties, `@ObservationIgnored`
  on `opened`, `exportTask`, `needsReturn`, untracked `let`s. All stored properties have values before `load()` is
  called in `init`. Correct.
- NotebookStore.swift:198. `Task.detached { FamilyFolder.write(files) }.value`. `FamilyFolder.Result` is an
  internal struct of Sendable members, so it is implicitly Sendable. Correct.
- Swift 6 strict concurrency in the package and test target: no global mutable state, no shared non-Sendable
  values, error enums have Sendable payloads. No errors expected.
- project.yml: XcodeGen leaves `Info.plist` and `.entitlements` out of the resources phase by default, so
  `sources: App` with `INFOPLIST_FILE` and `CODE_SIGN_ENTITLEMENTS` set by hand is fine. `PrivacyInfo.xcprivacy`
  and the asset catalog go to resources. The local package and scheme are declared correctly. Do not switch to
  XcodeGen's `info:` key; it rewrites the plist file.

### Tests against the implementation

Checked every expected string by hand. All 17 tests should pass once R1-1 is fixed.

- `testEntryDateFormat`: 9 Dec 2026 is a Wednesday; a fixed `dateFormat` gives a plain space before AM. Matches
  "Wednesday, December 9, 2026, 7:00 AM".
- `testBlankNotesSkippedAndLabelsKept`: output is "...\nEvening\n\nTomorrow:\nCall Dad.\n\n* * *". Matches.
- `testOneFilePerYearOldestFirst`: header "Graham, notes kept in 2026"; neither header nor date lines contain
  "first" or "second". Matches.
- `testReadmeAlwaysPresentAndMentionsPrivate`: the sentence is in `readme()` word for word.
- Round-trip tests pass only because test dates are whole seconds (see R1-23).

---

## 2. Data safety

| # | Sev | Where | Problem | Fix |
|---|---|---|---|---|
| R1-2 | 4 | FamilyFolder.swift:42 to 51; NotebookStore.swift:66, 186 | **A fresh install erases the family copy.** The notebook lives only on the phone (Application Support). The iCloud Drive folder outlives the app. After a delete and reinstall, a new phone set up without a restore, or a second device on the same Apple ID, the notebook is empty. Tapping Start calls `persist()`, and 2 seconds later the export writes only the readme and then removes every "Kept YYYY.txt" it did not write. The first note saved overwrites the current year's file. In the case where the phone was lost, that folder was the only copy left. Two devices also overwrite each other on every save. | Give the folder an owner. Add a `notebookID` to `Notebook` (now, before any data exists) and write it to a small marker file in the folder. Before writing, if year files exist and the marker is missing or names another notebook, do not write or delete; record a failed copy and say so on the family page. Opus and Graham decide what the person is offered then (keep the old files in a dated subfolder, for example). Add a KeptCore-level test for the decision. |
| R1-3 | 4 | KeyStore.swift:19 to 34; NotebookStore.swift:117, 136 | **A new key can be created while sealed notes already exist, orphaning them.** `loadOrCreate()` makes a fresh synced key whenever none is found. On a new phone restored from backup, the notebook arrives before iCloud Keychain does (or Keychain is off). Unlocking and looking at a private note is enough: `parts(of:)` calls `loadOrCreate()` on the read path. The new key has the same service and account as the old one, so when sync catches up one of the two is discarded. Either every older private note or every newer one becomes unreadable for good. There is no way to tell a wrong key from a damaged note. | (a) Reading must never create: add `KeyStore.load()` for `parts(of:)`. (b) Create a key only when the notebook has no sealed note. If sealed notes exist and no key is found, refuse to save a private note and say the key has not arrived from iCloud Keychain. (c) Store a key check in the notebook (a short sealed constant, or a hash of the key) and verify it before sealing with a loaded key. This adds a field, so do it now. Move the rule into KeptCore so it can be tested. |
| R1-4 | 3 | NotebookStore.swift:55 to 64, 79 to 100; WriteView.swift:89 to 99 | **A failed save to disk is reported as success.** `persist()` only sets `saveError`; `add` and `update` still return true, the sheet closes with the success haptic, and the note sits in memory until the app is closed, then it is gone. The message on Home ("That note could not be saved. Try again.") appears below the buttons while the note shows in All notes. | Make `persist()` return a Bool or throw. On failure roll back the in-memory change, return false and keep the sheet open with the error (see R1-5). |
| R1-5 | 3 | WriteView.swift; HomeView.swift:19 | **The sealing error is never seen.** Criterion 1.4: "the note is not saved and the error says why". When sealing fails, `add` returns false and the sheet stays open, but `saveError` is only shown on Home, which is behind the sheet. The person taps Save and nothing happens. | Show `store.saveError` in WriteView next to Save, and clear it when the sheet opens. |
| R1-6 | 3 | FamilyFolder.swift:33 to 39 | **Text taken back can stay readable in the other location.** If copies went to On My iPhone while iCloud Drive was off, and iCloud Drive is later turned on, the copy moves to iCloud and the old local files are never touched again. A note later changed to Private or deleted stays in plain text in On My iPhone > Kept, in Finder file sharing and in device backups. The edge case "iCloud Drive off" and the rule "text the person took back never stays" both apply. | When the copy goes to iCloud Drive, remove Kept's own files (year files and the readme) from the local Documents folder in the same pass. Add the reverse note to the family page copy if iCloud is turned off later (the app cannot reach the iCloud folder then). |
| R1-7 | 3 | NotesListView.swift:93; WriteView.swift:12, 77; NotebookStore.swift:161 | **An open edit sheet keeps a private note readable after the app locks.** Criterion 1.4: "Given the app goes to the background, then private notes lock again." WriteView holds the opened text in `@State`. If the app is backgrounded with the edit sheet open, the store locks but the sheet still shows the text on return, with no Face ID. | When `privateUnlocked` turns false and the note being edited is private, dismiss the sheet (or cover it with the Unlock button). Also in `prepare()`: if `editing` is set and `parts(of:)` returns nil, dismiss instead of opening a blank form titled Edit, which would replace the note on Save. |
| R1-8 | 3 | NotebookStore.swift:111 to 126; NotebookFile.swift:9 | **The sealing step has no test and no backstop.** Criterion 1.4 ("stored only in sealed form") rests on `NotebookStore.seal`, which is in the app target with no test target, and `KeyStore` is static so the store cannot be tested with a fake key. The KeptCore tests cover the export only. `NotebookFile.encode` will write a private note with filled `parts` without complaint. | (a) In `NotebookFile.encode`, throw if any note has `audience == .private` and (`parts` is not empty or `sealed` is nil). Test it. (b) Move "prepare a note for storage" into KeptCore as a pure function that takes a `Sealer`, and test: private gives empty parts plus sealed data; For them gives nil sealed; For them changed to Private leaves no text in the encoded bytes. |
| R1-9 | 2 | NotebookStore.swift:186 to 203; KeptApp.swift:20 | **Two copies can run at once and finish out of order.** `exportNow()` is called by the 2 second timer, by backgrounding and by Copy now, each with its own detached write. An older snapshot finishing last puts back text that a newer snapshot removed, until the next save. | Run copies one at a time: keep one export task and await the previous one, or put `FamilyFolder.write` behind a single actor. |
| R1-10 | 2 | KeptApp.swift:18 to 20 | **The copy on backgrounding may not finish.** There is no background task assertion, so iOS can suspend the app mid-copy. A note saved and the app closed within 2 seconds may not reach the folder until the next visit. | Wrap the background copy in `UIApplication.beginBackgroundTask` / `endBackgroundTask`. |
| R1-11 | 2 | FamilyFolder.swift:44, 50 | Files in the iCloud container are written and removed without `NSFileCoordinator`. Apple asks for coordinated access to ubiquitous items; uncoordinated atomic replaces can produce conflict copies. | Use `NSFileCoordinator` for the write and the removal, or log as a device check for the first test build. |
| R1-12 | 2 | NotebookStore.swift:44 to 52 | **One unreadable file stops the app for good.** A damaged notebook.json gives the error screen on every launch, with no second copy to fall back on. Nothing is overwritten, which is right, but there is no way back either. | Before each save, keep the previous good file as `notebook.previous.json` (copy, then atomic write). On a read failure, try the previous file and say so. Needs Opus review as a stored-data change. |
| R1-13 | 2 | Note.swift; FamilyExport.swift:41 to 47, 22 | **Dates in the family copy shift with the phone's time zone.** Notes store an instant only. The export prints local time in whatever zone the phone is in at copy time, and groups by year the same way. A note written at 9 pm in North Carolina prints as the next day after a trip. | Decide now, while there is no data: store the time zone identifier on each note (optional field) and format with it. At minimum fix the export calendar to Gregorian so file names stay "Kept 2026.txt" on phones set to another calendar. |
| R1-14 | 2 | NotebookStore.swift:142 to 152 | With no passcode set on the phone, `canEvaluatePolicy` fails and Unlock does nothing, with no message. Private notes cannot be opened at all. | Show a line: set a passcode in Settings to unlock private notes. |
| R1-15 | 2 | FamilyExport.swift:83; Copy.swift:66 | The readme says "Notes marked private were never saved here." A note that was For them and later made Private was saved there until the next copy, and may persist in a relative's downloaded copy or a backup. Same for "never copied" on the family page. | Reword to what is true: private notes are not in these files. Opus to shape. |

Checked and found sound:

- A private note's text is written to disk only as AES-GCM sealed data: `seal` clears `parts` before the note joins
  the notebook, and `update` reseals on every edit. The export filters on audience first, so even a private note
  with filled parts is left out (tested).
- Newer schema: `decode` throws, the store sets `loadError`, and `persist()` and `exportNow()` both stop. The file
  is not touched. Writes are atomic.
- Keychain attributes: generic password, `kSecAttrSynchronizable` true, `kSecAttrAccessibleAfterFirstUnlock`
  (a non-ThisDeviceOnly class, as sync requires), read with `kSecAttrSynchronizableAny`, duplicate-add handled.
  The item is stored locally when iCloud Keychain is off and syncs once it is on.
- `isYearFile` only matches "Kept NNNN.txt", so the stale-file removal cannot touch the readme or anything a person
  added to the folder. The removal runs after all writes succeed. Its danger is R1-2, not the pattern.
- notebook.json is in Application Support, not Documents, so file sharing and Files do not expose it.

---

## 3. Acceptance criteria (roadmap 1.1 to 1.6)

| Criterion | Result | Notes |
|---|---|---|
| 1.1 Save stores the note with today's date | Met by reading | See R1-4 for failed saves |
| 1.1 Blank note: Save disabled | Met | `Note.isBlank` |
| 1.1 Audience starts as For them | Met | |
| 1.1 Swipe down doesn't close a note with text | Met | `interactiveDismissDisabled` |
| 1.2 Morning shows one prompt | Met | The prompt shows twice, as label and placeholder (R1-27) |
| 1.2 Evening shows four prompts, Tomorrow last | Met, tested | |
| 1.2 Only Tomorrow filled: only it is copied | Met, tested | |
| 1.3 One note comes back on return from background, in the stated order | Met, order tested | |
| 1.3 Only notes from today: empty line | Met | |
| 1.3 Locked: a private note never comes back | Met | See R1-16 |
| 1.3 Face ID doesn't change the note shown | Met by reading | `needsReturn` only resets on background. No test |
| 1.4 Stored only in sealed form | Met by reading, not tested | R1-8 |
| 1.4 Key unavailable: not saved, error says why | **Not met** | Not saved, but the error is hidden (R1-5) |
| 1.4 Locked rows say "Private note"; Unlock uses Face ID or passcode | Met | R1-14 for no passcode |
| 1.4 Background locks private notes | **Partly** | Edit sheet stays open (R1-7); Home can show stale text (R1-17) |
| 1.5 After a save the folder holds the readme and year files | Met by reading | Device check; R1-9, R1-10 |
| 1.5 Private text in no exported file | Met, tested | |
| 1.5 iCloud Drive off: local copy, said in accent | Met | R1-6 |
| 1.5 Failed copy: says when, offers Copy now | Met | |
| 1.6 Page shows status, Copy now, where, Legacy Contact, private, name | Met | "Where they are" always says iCloud Drive, even when the copy is local (R1-28) |

| # | Sev | Where | Problem | Fix |
|---|---|---|---|---|
| R1-16 | 2 | NotebookStore.swift:167 to 182; Returns.swift:19 | The pick always runs while locked (launch, or after background locks). So a private note never comes back at all, `Copy.Home.privateLocked` is close to unreachable, and someone who writes mostly Private reads "Your notes will start coming back to you tomorrow" every day. | Product decision for Opus: either that is the rule (then change the empty line when only private notes exist, and drop the dead branch), or offer one after unlock. |
| R1-17 | 2 | NotebookStore.swift:12, 180; HomeView.swift:71 to 77 | `returned` is a copy of the note. After the note is edited, Home shows the old text. If it was changed to Private, Home shows its old plain text while private notes are locked, until the app is backgrounded. | Hold the returned note's ID and read the live note, or refresh `returned` in `update`. |
| R1-18 | 2 | No app test target | Gate 2: criteria 1.1, 1.3 (Face ID) and 1.4 have no automated test and the PR has no criterion table yet. | Add the table to the PR with "device, not run yet" where that is the check; R1-8 moves the testable parts into KeptCore. |

---

## 4. Privacy guard and workflows

Guard: passes on this repo. Self-test passes and is real for the eleven source rules (each has a failing sample and
there are allowed samples to catch false alarms), the entitlement allowlist, the usage-key rule and the remote
package rule.

| # | Sev | Where | Problem | Fix |
|---|---|---|---|---|
| R1-19 | 2 | scripts/privacy_guard.py:74 to 98, 130 to 141 | Guard gaps. (a) project.yml is checked for `url:` only; XcodeGen also accepts `github: owner/repo` for a remote package. (b) The project.yml rule and the `NSAppTransportSecurity` rule have no self-test. (c) Only `App` and `Packages/KeptCore/Sources` are scanned, so Swift in a new folder or a second package is not seen, and only KeptCore's Package.swift is read. | (a) Flag any `packages:` entry without `path:`. (b) Move the project.yml check into a function and add both samples to the self-test. (c) Scan every `*.swift` and every `Package.swift` in the repo, tests excluded. |
| R1-20 | 2 | .github/workflows/testflight.yml | Setup the first run depends on, none of which Rep Bell needed: the App ID `com.grahamdeno.kept` must have iCloud turned on with container `iCloud.com.grahamdeno.kept` created and assigned. If Grok's setup has not done this, Archive fails at provisioning. | Put it in Grok's setup prompt and confirm in Grok's report before the test build go. |
| R1-21 | 2 | ci.yml:40, testflight.yml:28 to 30 | `brew install xcodegen` is new here (Rep Bell commits its project) and unpinned. The generated project is unproven until CI runs it. In the upload workflow an unpinned tool builds what goes to TestFlight. | Accept for CI. For the TestFlight workflow, print `xcodegen --version` in the log, and consider pinning once a version is known to work. |
| R1-22 | 2 | testflight.yml | The workflow can be run from any branch, and nothing checks the commit against the one named in Graham's go. | Add an input for the expected commit SHA and fail if `GITHUB_SHA` differs. Log if Rep Bell is left as is for consistency. |

Otherwise the TestFlight workflow matches Rep Bell's step for step (diff checked: only the header comment, the guard
step and the XcodeGen step differ). Manual trigger only. It does not submit for review. CLAUDE.md's upload list
matches the triggers found.

CI: the three jobs are right. The simulator build flags match Rep Bell.

---

## 5. App Store submission

Nothing here blocks a test build. Before submission:

| # | Sev | Where | Problem | Fix |
|---|---|---|---|---|
| R1-23 | 1 | NotebookFile.swift:12, 18 | `.iso8601` drops fractions of a second, so a note's dates change slightly on the first reload. Harmless today; it means memory and disk never quite agree. | Round `createdAt` to the second when the note is made, or log. |
| R1-24 | 1 | AppIcon | Placeholder icon (1024, no alpha, valid). Already on the plan. | Graham picks before submission. |
| R1-25 | 1 | docs/roadmap.md | Privacy policy and support pages are required before submission. Already listed. | No change. |
| R1-26 | 1 | Info.plist:25 | `LSApplicationCategoryType` is a Mac key and has no effect on iPhone. | Remove, or leave. |

Checked and correct: `ITSAppUsesNonExemptEncryption` false (CryptoKit only, which is exempt);
`NSFaceIDUsageDescription` present and matches the plan; `NSUbiquitousContainers` declares the container as a
public document scope named Kept, and the entitlements name the same container with CloudDocuments; the privacy
manifest declares no tracking, no collected data and UserDefaults with reason CA92.1, which is the only
required-reason API used; launch screen, iPhone-only family and portrait orientation are set; the build number
comes from the run number, which iOS needs to change for the Files folder to appear.

---

## Optional (severity 1)

| # | Where | Note |
|---|---|---|
| R1-27 | WriteView.swift:32 to 37 | Morning and evening prompts show as both a label and the field's placeholder. Use an empty placeholder when there is a label. |
| R1-28 | Copy.swift:62 | "Where they are" says iCloud Drive even when the copy is on the phone only. |
| R1-29 | WriteView.swift:48 | The audience picker's accessibility label is "For them". Give it its own label. |
| R1-30 | KeyStore.swift:27 | `kSecAttrAccessibleWhenUnlocked` also syncs and is tighter; the key is only read in the foreground. Changing it later means rewriting the item, so decide now. |
| R1-31 | HomeView.swift:106 | `.textSelection(.enabled)` lets an unlocked private note be copied to the clipboard, which Universal Clipboard shares with other devices. The person's own act; log the decision. |
| R1-32 | testflight.yml | No `permissions:` block. Add `contents: read` as in ci.yml. |
| R1-33 | ci.yml:45 | The simulator picker takes the first iPhone in any iOS runtime. If the runner image carries a runtime older than iOS 26, the build fails on deployment target. Filter on "iOS-26". Also, `paths-ignore` means docs-only PRs get no CI run; fine unless CI becomes a required check. |

---

## Suggested order of work

1. R1-1 (one line), push, and let CI do the first compile. Expect further small compile fixes from that run.
2. Opus shapes R1-2, R1-3, R1-12 and R1-13 together, since each adds to the stored format and that is free only
   until the first note is written. Graham approves the choices.
3. R1-4 to R1-8, then the 2s (fix or log each).
4. Back to Kept Review for a re-check of the always-reviewed files before any test build go.

---

## Disposition (Opus, 9 Dec 2026)

| Finding | Done |
|---|---|
| R1-1 | Package platforms set to iOS 18 and macOS 15; the app target stays iOS 26. |
| R1-2 | `Notebook.notebookID` plus a hidden `.kept-notebook` marker in the family folder. Kept never writes into or removes files from a folder owned by another notebook, or holding year files with no marker; the family page explains. |
| R1-3 | `KeyStore.load()` never creates. A key is created only when the notebook has no `keyFingerprint` and no sealed notes. Reads and writes check the fingerprint; a missing or different key gives a plain error and saves nothing. |
| R1-4 | Saves roll back on failure; the sheet stays open with the writing kept. |
| R1-5 | Errors show inside the write sheet. |
| R1-6 | After a successful iCloud copy, this notebook's files on the phone are removed. |
| R1-7 | An open edit of a private note closes when private notes lock. |
| R1-8 | Sealing moved to `NoteSealing` in KeptCore with tests; `NotebookFile.encode` refuses an unsealed private note (tested). |
| R1-9 | Copies run one at a time through the `FamilyCopier` actor. |
| R1-10 | Background copy wrapped in a background task. |
| R1-11 | iCloud writes and removals use `NSFileCoordinator`. Device check stays in the first test build. |
| R1-12 | Each save keeps the previous good copy; a damaged file falls back to it with a notice. A newer-schema file is never replaced (tested). |
| R1-13 | `Note.timeZoneID`; the family copy uses the Gregorian calendar in the note's own zone (tested). |
| R1-14 | No passcode: the unlock button says to set one. |
| R1-15 | Readme and family page reworded to what is true. |
| R1-16 | Rule kept: only For them notes come back on their own. Home says so when only private notes could; unlocking picks one if none came back. |
| R1-17 | Home reads the returned note live by ID. |
| R1-18 | Criterion table goes in the PR, with device checks marked not run. |
| R1-19 | Guard scans every Swift file outside tests, every Package.swift, and every XcodeGen package; new self-test samples. |
| R1-20 | In Grok's setup prompt (iCloud container on the App ID). Confirm in Grok's report before a test build go. |
| R1-21 | `xcodegen --version` printed in both workflows. |
| R1-22 | TestFlight workflow takes the commit from the go and stops if it differs. |
| R1-23 | Dates kept to the whole second. |
| R1-24, R1-25 | Icon options and the privacy and support pages stay on the plan before submission. |
| R1-26 | Removed. |
| R1-27 | Prompts use "Write here." as the placeholder. |
| R1-28 | "Where they are" says when the copy is on the phone only. |
| R1-29 | Audience picker labelled "Who this note is for". |
| R1-30 | Key accessible when unlocked (decided now, before any key exists). |
| R1-31 | Private notes can't be selected; For them notes can. |
| R1-32 | `permissions: contents: read` added. |
| R1-33 | Simulator picker filters on iOS 26. Docs-only PRs skip CI: accepted. |
