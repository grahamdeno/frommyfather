# From My Father review 4: diff-only re-check of the review 3 fixes at 6d600f5 (9 Dec 2026)

Reviewer: Fable (From My Father Review). Scope: commit 6d600f5 on build/1.0-foundation only, against review 3 and
Opus's disposition. Files read in full for context: NotebookFile.swift, Rules.swift, NotebookStore.swift,
FamilyFolder.swift, FamilyView.swift, HomeView.swift, NotesListView.swift, the changed tests, the guard changes,
what-to-test.md. Nothing was modified, pushed or posted.

Severity (sonnet-trust.md): 4 blocks, 3 must fix before merge, 2 fix or log, 1 optional.

## How this was checked

- Read by hand. No Swift compiler here. Nothing was compiled and no Swift test was run. CI is the compile and the
  test run.
- Ran here, from the repo root:
  - `python3 -I scripts/privacy_guard.py --self-test`: exit 0. "Self-test passed: 11 source rules caught, 5 allowed
    samples passed, entitlement, permission and package checks hold."
  - `python3 -I scripts/privacy_guard.py`: exit 0. "Privacy guard passed: no network, no cloud database, no SDKs,
    only the allowed entitlements and Face ID."
- Probed the guard with 22 extra samples (results under R3-8).
- Not checked: anything on a device. iCloud behavior is reasoned from the code.
- Not checked online: I was told not to contact anything external, so the Apple documentation point behind R3-2
  (open the container before searching it) is still from memory.
- Not verifiable from the repo: Graham's approval of the R3-6 decision, CI status, Grok's identifier setup.

## Verdict

**Yes. Both severity 3 findings are cleared. Merge go once CI is green.** No new severity 4 or 3. No certain
compile error in the diff.

**First internal TestFlight build:** yes after the merge, with the same two conditions as review 3: Grok's report
that App ID `com.grahamdeno.frommyfather` and container `iCloud.com.grahamdeno.frommyfather` exist with iCloud on,
and the missing device checks in R4-3 added to what-to-test (a docs-only change, no re-review needed).

| Sev | Count | IDs |
|---|---|---|
| 4 | 0 | |
| 3 | 0 | |
| 2 | 3 | R4-1, R4-2, R4-3 |
| 1 | 6 | R4-4 to R4-9 |

## 1. Review 3 findings against the disposition

| Finding | Result | Notes |
|---|---|---|
| R3-1 | Fixed | All three parts done. See section 2 |
| R3-2 | Fixed in code | Container opened off the main thread before the listing. Proof is device check 9. See section 3 |
| R3-3 | Fixed, clumsy | Not stuck any more, but it takes one extra tap per earlier folder (R4-4) |
| R3-4 | Not changed | Disposition says logged. It is in the disposition table only, not in plan.md or roadmap.md (R4-9) |
| R3-5 | Fixed as claimed | Year files with no readable or listed marker now answer "checking", the marker download is started, and both test rows were updated. No new way to claim a folder. See section 4 |
| R3-6 | Fixed, one gap | Delete is offered on a private note that cannot be opened after unlocking. The warning is incomplete (R4-2). "A few minutes" is gone from both messages |
| R3-7 | Half done | Home shows the line for phone-only copies. "Checking" that lasts is still quiet, and this commit makes that state more common (R4-1) |
| R3-8 | Fixed as claimed | Quoted keys, the `?` key form and `.package(name:, url:)` are caught and are in the self-test, with a local-package sample. Two narrow forms remain (R4-6) |
| R3-9 | Partly | Checks 7 to 9 added. Three of the five checks review 3 listed are missing (R4-3) |
| Severity 1 | As claimed | Folder name is quoted, the plan.md row reads correctly again, the home-screen label is check 7. The rest of R3-10 to R3-24 are untouched and stay open as severity 1 |

## 2. R3-1 in detail

**`loadWithFallback` (NotebookFile.swift:53 to 71).** Correct.

| State on disk | Result |
|---|---|
| Neither file | Empty notebook, not recovered (first run) |
| Main missing, second copy good | Second copy loaded, recovered = true |
| Main missing, second copy unreadable | Throws; the app shows the error screen and never saves. Before this commit it started an empty notebook |
| Main missing, second copy from a newer version | Throws `newerSchema`; nothing saved |
| Main damaged, second copy good | As before: second copy loaded, damaged file moved aside |

A crash between the two writes of the very first save now loads the second copy (the newest state) instead of an
empty notebook, which is also an improvement.

**The test `testMissingMainFileLoadsTheSecondCopy`.** Reads correctly and should pass: `save` writes both files,
the main file is removed, the second copy decodes to an equal `Notebook` (whole-second date, same shape as the
neighboring test that already passes this comparison). It covers the core function. Test count is 34, as the
commit says.

**The write-back in `NotebookStore.load` (line 78).** Correct. `(try? NotebookFile.save(...)) == nil` compiles (a
`Void?` compared with nil). `save` writes the second copy first, atomically, from the notebook just read from it,
so the only good copy is never at risk during the write-back.

**If the write-back fails.** `loadError` is set, so the error screen shows and `persist()` refuses every save.
Nothing can overwrite the second copy. On the next launch the main file is missing or absent, the second copy is
loaded again and the write-back is tried again. This is the right behavior. The screen text says "could not read
your notebook" when the real trouble is a failed write, which is close enough for a state this rare (R4-5).

The write-back itself has no test, because the store is in the app target. The NotebookCore test plus the new
branch make it safe even if the write-back never succeeds.

## 3. R3-2 in detail

`runCopy` now calls `copier.openContainer()` (on the `FamilyCopier` actor, so off the main thread), and only lists
when it returns true. Checked each path:

| Case | Result |
|---|---|
| iCloud Drive off | No listing. `write` goes to the phone folder, where the local listing is complete |
| Container opens, listing arrives | Listing cached and used |
| Container opens, listing times out | `iCloudNames` stays nil, the answer is "checking", the next copy tries again |
| Container not there at the check but there at the write | iCloud write with no listing: "checking". Fails closed |

`if await copier.openContainer() {` is valid. Remaining risk, not new: after a reinstall the search could finish
with an empty result before iCloud has caught up, and an empty folder is claimed. Code reading cannot settle that.
Device check 9 is the proof, and its wording ("the earlier Notes 2026.txt must be unchanged") tests the right thing.

## 4. The FolderOwnership change (R3-5) and Keep both

**Can a genuinely foreign folder now be claimed? No.** The change turns one answer from "earlier notebook" into
"checking". The set of cases that answer "write" is exactly what it was: marker names this notebook, or the
listing is complete and shows no marker and no year files. A readable marker naming another notebook still
answers "earlier notebook". Nothing that gates removal (`clearLocalCopy`, the stale year-file loop) is reached from
"checking".

**Can a user be stuck? Does Keep both always get them out?**

- Year files with a marker that arrives: the next copy settles to "write" (own folder) or "earlier notebook".
- Year files and no marker ever (marker removed, or files put there by hand): "checking" for good on that folder.
  Keep both is now offered in that state and moves the notebook to a new, empty subfolder, which is written. Out.
- Second reinstall in the same month: first tap picks "Notebook from December 2026", which belongs to the middle
  notebook; the button stays; the second tap picks "... 2", which is empty and is written. Out, in two taps.
- The one case Keep both does not solve: the iCloud listing itself never arrives (every listing times out). Every
  folder then answers "checking", including new ones. That is the intended fail-closed state, the notes stay safe
  in the app, and it was the same before this commit. A restart or a working connection clears it.

So: out in every case where iCloud answers at all. Side effects of offering Keep both during "checking" are in R4-4.

## 5. New findings

### Severity 2

**R4-1. Home stays quiet in a "checking" state that can now last for good.** HomeView.swift:19 to 20; Rules.swift:46.
Before this commit, year files without a marker showed the Home line as "earlier notebook". They now answer
"checking", which Home deliberately hides. If the marker never arrives, the family copy is stopped and Home says
nothing; only the For your family page shows it. This is the second half of R3-7, and the R3-5 fix widens it. Fix
or log: show the Home line when the saved result has been "checking" across more than one visit (for example when
`lastExport.date` is older than this launch).

**R4-2. Deleting a private note that cannot be opened: the warning leaves out that the key may still arrive.**
Copy.swift:56; NotesListView.swift:93 to 99. The screen says "Its key isn't here" and the confirmation says "It
can't be brought back". On a new phone the key can arrive later from iCloud Keychain, and the note would then open.
A person who deletes in the first hour loses a note they could have read. Add one sentence, for example: "If
iCloud Keychain is still catching up, it may open later. Deleting it is permanent." Review 3 also asked for
Graham's approval of this choice; I can't see that from the repo. The For your family page still says the key
"is kept in your iCloud Keychain" without saying iCloud Keychain must be on (rest of R3-6, severity 1).

**R4-3. Three device checks from R3-9 are still missing.** docs/testflight/what-to-test.md. Add before the build:

1. Repeat check 9 in airplane mode right after the reinstall (the late-listing case R3-2 is about).
2. Reinstall a second time in the same month. Expect Keep both to need two taps, and say so in the step, or it
   will be reported as a fault.
3. With a Mac or second device, confirm the hidden marker file reaches iCloud Drive, and after a reinstall that
   "Checking" turns into "earlier notebook" on the next Copy now (this shows the marker is listed or downloaded).

### Severity 1

| # | Where | Note |
|---|---|---|
| R4-4 | NotebookStore.swift:346 to 352; FamilyFolder.swift:68 | Keep both picks the next name from this notebook's own folder name, not from the listing, so it takes one tap per earlier folder. Each tap that lands on a taken or unlisted folder leaves an empty folder behind in iCloud Drive (the folder is created before the ownership check). Because the button now shows during "checking", a person on a restored phone can tap it while their own folder is still settling: the notebook then moves to a subfolder for good, the top folder keeps a stale copy, and there is no way back. No notes are lost (the subfolder gets the whole notebook). Log, or show the button only when "checking" has survived one Copy now |
| R4-5 | Copy.swift:93, 100 | The "recovered" notice now also shows when the main file was only missing, and still says the most recent change may be missing (R3-11, still open). A failed write-back shows "could not read your notebook" |
| R4-6 | scripts/privacy_guard.py:76, 83 | Package.swift: a `)` inside a string or comment before `url:` still passes (`.package(name: "a)", url: …)` and a line comment containing a bracket). Review 2 and 3 asked for "fail on any `.package(` that is not `path:`"; that rule would close it. project.yml: a line whose value ends in a bare key word ("… copied from") is now a false alarm; it fails closed. A second `sources` path and a `framework:` dependency are still not covered |
| R4-7 | FamilyCopier.openContainer | The Apple documentation point (container call before the search) is still unconfirmed. Have Opus confirm and note it in the code comment |
| R4-8 | NotebookCoreTests | R3-17's missing rows were not added (marker and a year file both listed; three `KeyRule` rows) |
| R4-9 | docs/plan.md, docs/roadmap.md | R3-4 is "logged" only in the disposition table. Add it to the roadmap follow-ups so it is not lost when the audit file is no longer read |

## 6. Compile notes for the diff

| Where | Result |
|---|---|
| NotebookFile.swift:58 to 60 | Valid. `return (try decode(Data(contentsOf: previous)), true)` covers both throwing calls; the unlabeled tuple converts to the labeled return type |
| NotebookStore.swift:78 | Valid. `try?` on a `Void` function gives `Void?`, which can be compared with nil |
| NotebookStore.swift:332 | Valid. `if await` on an actor method returning `Bool` |
| NotebookStore.swift:347 to 351 | Valid. `dropFirst` gives a `Substring`; `trimmingCharacters(in:)` returns a `String`; `Int(String)` |
| HomeView.swift:19 to 20 | Valid. An optional binding followed by a Boolean clause; `Problem?` compares with `.checking` |
| NotesListView.swift:93 | Valid. `if let … else if … else` in a view builder |
| FamilyView.swift:45 | Valid. Same comparison form as the line it extends |
| Copy.swift:89 | Valid. `\u{201C}` and `\u{201D}` inside an interpolated string |
| Tests | 34 functions. The two changed `FolderOwnership` rows match the new rule; the new test matches `save` and `loadWithFallback` |

If CI reports anything, send the errors.

## Suggested order

1. CI green on 6d600f5.
2. Merge go (Graham says ship; Opus merges).
3. Opus adds the three device checks (R4-3) and the one warning sentence (R4-2) with Graham's approval of the
   R3-6 choice. R4-1 fixed or logged.
4. Grok's report on the new identifiers, then the test build go naming the commit.

---

## Disposition (Opus, 9 Dec 2026)

R4-1: Home shows the line for every copy problem, Checking included. R4-2: warning sentence added; awaiting Graham. R4-3: device checks 10 to 12 added. R4-5: notice reworded. R4-9: logged in roadmap Small follow-ups. R4-4, R4-6, R4-7, R4-8: logged for 1.1.
