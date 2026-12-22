# From My Father roadmap

The running plan for From My Father. It follows Graham's playbook (grahamdeno/playbook, version 1.5.0): the process, roles,
rules and item format live there and aren't repeated here.

**To pick up the work:** read "Where things stand", then "Decision log" (in docs/plan.md), then "Release scope".

## Project and chats

- **Claude project:** "App | From My Father".
- **Standing chats:** From My Father Product (Opus), From My Father Build (Sonnet), From My Father Review (Fable), From My Father Grok.

## Where things stand (9 Dec 2026)

- Not in the store. 1.0 scope frozen. First build written on branch `build/1.0-foundation`; it has not compiled yet
  (no Mac in the writing session). CI on the first PR is the first compile.
- Next: Grok's setup report, then the first PR (Opus), then Fable's review.

## Product specifics

- **Standing rules:** see CLAUDE.md.
- **Core flow (regression list):** first run, enter name, Start; write a morning note For them, Save; write an
  evening note Private, Save; reopen the next day and a past note comes back; open For your family and see
  "Copied to iCloud Drive"; the From My Father folder in Files holds "Read this first.txt" and "Notes [year].txt", and the
  private note's text is in neither.
- **Edge cases always checked in Shape:** iCloud Drive off; iCloud Keychain off; Face ID not set up; largest text;
  a notebook from a newer version; hundreds of notes; a note edited from For them to Private (its text must leave the
  family copy at the next copy).
- **Guard:** `scripts/privacy_guard.py` enforces no network, no cloud database, no SDKs or AI, only the allowed
  entitlements and Face ID.
- **Websites:** none yet. A privacy policy and support page are needed before submission (frommyfather.tangomike.app).
- **Compiled-in dates or values:** none.

## Steps that can't be undone (this product)

- Changing the notebook's stored format (`schemaVersion`) is a data migration: Opus review, Graham's approval.
- Changing the Keychain service or account name in `KeyStore` would orphan every sealed note: never without a
  migration plan approved by Graham.

## Release scope

- **1.0:** planned and frozen 9 Dec 2026. Items, in order:
  1. Write a note with a date and a For them or Private flag.
  2. Morning and evening layouts.
  3. A past note comes back on each visit.
  4. Private notes sealed, unlocked with Face ID or passcode.
  5. Plain-text family copy to iCloud Drive with the last copy's status.
  6. The For your family page.
  7. Epic 2, the writing revision (9 Dec 2026).
  8. Epic 3, the design review fixes (11 Dec 2026), with story 3.9, the app lock (12 Dec 2026).
  9. Epic 4, the 19 Dec 2026 screens and Phase 2, as amended by epic 5. iPhone only.
  10. Epic 5, fixes after the review of PRs 6 and 7 (21 Dec 2026).
- **Purchases approved:** none.
- **Go-aheads:** merge none yet; test build none yet; ship none yet.

## Dated checks

- **9 Jan 2027 (30 days after the first test build reaches the phone):** Graham reviews whether he writes For them
  honestly or for an audience, and whether the default should change. Then Stage 5 audits begin.

## Backlog

### 1. Epic: From My Father 1.0 (approved 9 Dec 2026)

**Goal:** a notebook Graham writes in daily, whose For them notes reach his family as plain files.

**Context:** research brief and Fable's go or no-go of 9 Dec 2026.

#### 1.1 Write a note
As a writer, I want to write a short note and mark it For them or Private so that I decide who may read it one day.
- Given the home screen, when I tap Note, write text and tap Save, then the note is stored with today's date.
- Given a blank note, then Save is disabled.
- Given a new note, then its audience starts as For them.
- Given a note with text, when I swipe the sheet down, then it doesn't close without Cancel.

#### 1.2 Morning and evening layouts
As a writer, I want fixed morning and evening prompts so that writing takes a minute and ends on what I'll do.
- Given Morning, then one prompt shows: "What is ahead of you today, and how do you mean to meet it?"
- Given Evening, then four prompts show in order, the last being "Tomorrow:".
- Given an evening note with only Tomorrow filled, then only that prompt and its text are copied for the family.

#### 1.3 A past note comes back
Superseded on 11 Dec 2026 by story 3.2 (one note a day). The criteria below describe builds 1 to 3.

As a writer, I want one of my past notes to come back each visit so that my own words stay alive.
- Given notes from before today, when the app becomes active after being in the background, then one comes back:
  never-returned first, then the one returned longest ago, ties to the older note.
- Given only notes from today, then the empty line shows.
- Given private notes are locked, then a private note never comes back.
- Given Face ID briefly makes the app inactive, then the note shown does not change.

#### 1.4 Private notes
As a writer, I want private notes sealed so that nobody can read them, my family included.
- Given a Private note, when saved, then its text is stored only in sealed form (AES-GCM, key in synced Keychain).
- Given the key can't be created or read, then the note is not saved and the error says why.
- Given private notes are locked, then rows say "Private note" and Unlock asks for Face ID or the passcode.
- Given the app goes to the background, then private notes lock again.

#### 1.5 Family copy
As a writer, I want For them notes copied as plain text for my family so that they can read them without this app.
- Given any save, then within a few seconds the folder holds "Read this first.txt" and one "Notes [year].txt" per year.
- Given a Private note, then its text is in no exported file (NotebookCore test, including a wrongly unsealed note).
- Given iCloud Drive is off, then the copy goes to the app's folder on the phone and the family page says so in the
  accent color.
- Given a copy fails, then the family page says when and offers Copy now.

#### 1.6 For your family page
As a writer, I want one page explaining how my family gets the notes so that the promise is real.
- Given the page, then it shows the last copy's status, Copy now, where the files are, how to add a Legacy Contact,
  what stays private, and the name on the notes.

**Out of scope:** everything in plan.md "Out of 1.0".

**Steps:**
1. Build (Opus, written 9 Dec 2026 at Graham's request in one chat; normally Sonnet).
2. Independent review (Fable).
3. Test build on Graham's go; 30 days of use (Graham).

### 2. Epic: 1.0 writing revision (approved 9 Dec 2026)

**Goal:** writing that fits how Graham writes (short, long, deep), a cleaner look, and answering past notes.

#### 2.1 A blank page
As a writer, I want to write without prompts so that a note can be a line or several pages.
- Given Today, when I tap "Write to yourself.", then a blank page opens with the cursor in it and no prompts.
- Given three or more paragraphs or 600 characters, then a title field is offered; an empty title saves no title.
- Given an old morning or evening note, when I edit it, then its labelled parts are kept.

#### 2.2 Answer your past self
As a writer, I want to answer an earlier note so that how my thinking changed stays visible.
- Given a note, when I tap Answer and save, then the answer is stored dated under it and the original is unchanged.
- Given a private note, then its answers are always private.
- Given the family copy, then For them answers appear indented under their For them note; others never appear.
- Given a note is deleted, then its answers are deleted with it, and the warning says so.
- Given a note changes from For them to Private, then its answers are sealed in the same save.
- Given an answer, then it can be edited or deleted on its own.
- Answers never come back on their own.

#### 2.3 Keep
As a writer, I want to keep a note so that it comes back more often.
- Given a note marked Keep, then it counts as having come back 14 days earlier than it did.
- Given any visit, then the note that came back last time does not come back again, unless it is the only one.

#### 2.4 Cleaner design
- Actions are plain words; Today, Notes and Family as three words at the bottom; the note that came back is first on Today.

**Out of scope:** Shelf and books, Book One, closing a book, the printed volume (1.1).

### 3. Epic: 1.0 design review fixes (approved 11 Dec 2026)

**Goal:** writing is never lost, the returning note is a daily moment, and the family side is visible.

**Context:** outside design review of 11 Dec 2026 (docs/audit/design-review-1.md), approved by Graham the same day.
Joins the frozen 1.0 scope. Story 3.2 replaces the criteria of story 1.3.

#### 3.1 Protect the writing
As a writer, I want my unsaved words kept so that one tap or an app switch never loses them.
- Given text in a note or answer, when I tap Cancel, then it asks "Discard this note?" (or answer, or changes) first.
- Given the app is closed in the background mid-note, when I reopen it and open the same sheet, then the draft is
  back. A private draft is stored sealed with the private-note key; with no key yet it is kept only while the app is
  open, never in the clear.
- Given a private draft and private notes locked, then the sheet says so and offers Unlock before showing it.
- Given I am writing private text and the app locks, when I come back, then the text is still there behind a cover,
  and Unlock shows it again.
- Drafts are never copied to the family folder and are not part of the notebook file (no format change).
- A draft of text that came from, or answers, a private note is always sealed, whatever the picker says.
- While a private draft waits behind Unlock, a new page can still be written; on Unlock the draft comes back with
  the new text after it, as Private. Cancel or Save never delete the waiting draft.
- The lock cover hides the text from VoiceOver and the keyboard and offers "Close for now", which keeps a sealed
  draft (and asks first when no key exists yet).
- Old morning and evening notes are not drafted (Cancel still asks first). Accepted 12 Dec 2026.

#### 3.2 One note a day
As a writer, I want one past note each day, chosen when I first see Today, so that I actually read it.
- Given a new day, when Today first shows, then one note is chosen and recorded; reopening the app or unlocking
  private notes does not change it that day (NotebookCore `Returns.today`).
- Given a note written on today's date in an earlier year, then it comes first, even if it was the last note to come
  back; 29 February counts as 28 February in other years. Otherwise the existing order applies, including Keep's head start.
- Given a returned note, then one line says "From you, [a year ago today]", with the full date beneath (`Ago`).
- It fades in over 0.6 s; with Reduce Motion on it simply appears.
- No change to the stored format.

#### 3.3 Accent and chosen state
- The accent is #336BCC light, #4B80DD dark: AA on the ground and at least 3:1 against the ink in both modes.
- Chosen states are underlined in the accent: the current place, Kept, and For them or Private.
- Problems are shown in ink, first sentence semibold. The accent marks actions only.
- Increase Contrast versions of Accent, Muted and Rule. In Increase Contrast the accent is darker for contrast on the
  ground and sits closer to the ink; the underline and weight still mark chosen states.

#### 3.4 The family files
- The readme uses the approved text: the name in place of pronouns, what "Answered" lines are, copy the folder
  within three years, private notes as the writer's choice.
- Titles appear as written, not in capitals.
- The Legacy Contact text adds the three-year line.

#### 3.5 Show the family side
- "Read it as they will" opens the readme and this year's file in the system preview.
- The Legacy Contact section is first on Family until "I've added a Legacy Contact" is tapped; stored on the phone
  outside the notebook; no reminders.

#### 3.6 Large text and VoiceOver
- The bottom words are a tab bar to VoiceOver, stop growing at the first accessibility size and show the
  large-content view.
- At accessibility sizes the audience picker moves into the page; the footer holds only Cancel and Save.
- Keep reports its state; every screen has a title or header.

#### 3.7 Reading and finding
- Notes sized by shape, paragraphs spaced, Read on for long notes on Today, no italics, serif place headings, 28 pt
  padding, underlined fields.
- Year and month headings in Notes. "Written today" on Today.
- Each place keeps its state; tapping the current place returns to its top.

#### 3.8 Fit and words
- Writing Tools off in writing fields. Private text covered whenever the app is not active. Soft haptic on Save.
- Save and Cancel in the footer; the page shows its date. Delete set apart from Edit.
- Keep explains itself once. Copy per the design review's table (docs/plan.md copy deck).

#### 3.9 Lock the app (approved 12 Dec 2026)
As a writer, I want the app to open only with Face ID so that nobody who picks up my phone can read my notes.
- The lock is a setting, off for new people: "Lock with Face ID" on Family, and offered once on Welcome. Turning it
  on asks for Face ID first; turning it off needs no check.
- Given the lock is on, when the app opens or comes back from the background, then every screen, sheets included, is
  covered and Face ID is asked for once. Cancelling leaves an Unlock word; it does not ask again until the next return.
- One Face ID opens the app and unlocks private notes. Both lock again as soon as the app leaves the screen.
- Given the phone has no passcode, then the app opens rather than trapping the notes, private notes stay locked, and
  it says why.
- Today's note is not chosen behind the lock.
- Text says Touch ID, Optic ID or passcode on phones without Face ID. No stored-format change: the setting lives on
  the phone, outside the notebook.

**Out of scope:** search, widget, App Intent, age on notes, books, icon redraw, editing only on the day written,
Keep in the family files.

**Steps:** build (Opus, at Graham's request in the Product chat, 12 Dec 2026); independent review (Fable); merge and
one test build on Graham's go of 11 Dec 2026 ("get it all to TestFlight").

### 4. Epic: Phase 2 (approved 19 Dec 2026)

**Goal:** settings that are easy to find, a quiet widget, iPad and Mac reading, a backup ZIP, and calmer first days.

#### 4.1 Settings
As a writer, I want App lock, the name on the notes, and backup in one Settings sheet so that I do not have to hunt inside Family.
- Given Today, Notes, or Family, then a Settings gear sits in the top-right and opens Settings.
- Settings holds App lock, the name on the notes, and Save Backup ZIP.
- Family stays on the family copy, Legacy Contact, and reading or printing.

#### 4.2 Widget
- A WidgetKit extension (`com.grahamdeno.frommyfather.widget`) shows today's returned For my children note on the Home Screen (small and medium) and Lock Screen (rectangular).
- When App lock is on, the widget shows a locked line and no note text. Private note text never appears.

#### 4.3 iPad and Mac (moved out of 1.0 on 21 Dec 2026)
- Not in 1.0. The notebook lives on one device, so an iPad or Mac would open empty. Comes back with a plan for one
  notebook on several devices. The 680 pt column stays in the code.

#### 4.4 Backup and yearly check-in
- Save Backup ZIP writes Read this first, every Notes YYYY file, and the booklet PDF into one dated ZIP, from Family and Settings.
- In January, when notes exist from the year that ended, Today shows a dismissible check-in.

#### 4.5 Notes archive
- When notes span two or more years, Notes shows a year-jump bar.
- Swiping a note offers Return more and Write back. Tapping still opens the note.

#### 4.6 Discard undo and Day 1
- Cancel still asks Discard this note? After Discard, Today offers Undo discard for a short time.
- Welcome does not offer Face ID. After the first saved note, Face ID is offered once. Settings always holds the lock.

#### 4.7 Scan a journal page (built 19 Dec 2026, recorded 21 Dec 2026)
As a writer, I want to photograph a handwritten page and have its text read on the phone so that old journals can join
the notebook.
- Scan page offers Take a photo or Choose from Photos (the system picker; no photo permission).
- A crop screen frames the entry, with Whole page and Rotate; Read text runs Apple Vision on the phone.
- The text lands in the page for the writer to read over before saving. The photo is never saved and is let go as soon
  as it has been read, closed, or the app leaves the screen.

#### 4.8 Date written (recorded 21 Dec 2026; amended by 5.9)
- The writing page's date can be set to the day a note was written, from 1 January 1900 up to today.
- A backdated note goes in its own year's family file and counts as an anniversary on its month and day.

#### 4.9 The booklet (recorded 21 Dec 2026; amended by 5.3 and 5.4)
- Print or Save Book PDF makes a typeset booklet of For my children notes, with Read this first as its preface.
  Private notes never enter it. The same PDF goes into the backup ZIP.

#### 4.10 Delete with undo (recorded 21 Dec 2026; amended by 5.6)
- Delete asks first, then the note leaves the lists at once and Undo stays for ten seconds. Nothing is removed from
  disk until the window ends or the app leaves the screen.

#### 4.11 Search and filters (recorded 21 Dec 2026)
- Notes has search and the filters All, Returning, Answered and Only me. Locked private text is never searched.

#### 4.12 Same-day paging (recorded 21 Dec 2026)
- When more than one past note shares today's date, Today pages through them. Page 1 is always the day's chosen note.

#### 4.13 Keep's head start (recorded 21 Dec 2026)
- Return more moves a note forward by at least 14 days, growing with the notebook's age (one day for every 24 days)
  up to 60 days, so it still matters after several years. Replaces the fixed 14 days decided 9 Dec 2026.

**Out of scope:** App Intents, Watch, purchases.

### 5. Epic: 1.0 fixes after the review of PRs 6 and 7 (approved 21 Dec 2026)

**Goal:** make 1.0 safe and ready for App Review on iPhone. **Context:** independent Fable review of 21 Dec 2026.

- **5.1 iPhone only.** `TARGETED_DEVICE_FAMILY` 1 for the app and widget; Designed for iPad on Mac off.
- **5.2 Scanning under the lock.** The camera, photo picker, crop screen and date sheet close, and the photo is let
  go, when the app lock comes up or the app stops being active. The crop screen is covered in the app switcher.
- **5.3 Share and print.** One protected temporary folder for the PDF and ZIP, removed when the sheet closes, when the
  lock comes up and at launch. Share sheets are anchored. Print or Save PDF is a plain choice.
- **5.4 The booklet never cuts a note.** Long notes flow across pages.
- **5.5 Scanning reliability and permissions.** Text recognition resumes once. A refused camera explains itself and
  opens Settings. No photo library permission; the privacy guard refuses it.
- **5.6 Deleting.** Delete asks first; Undo for deletes and discards lasts ten seconds and is announced to VoiceOver;
  the banners clear the tab bar.
- **5.7 Widget.** The Lock Screen shows "A note came back." and nothing else. Home Screen text is privacy-sensitive.
  A private note shows no date. The widget is refreshed after edits, deletes and undo.
- **5.8 Screenshot demo mode** exists only in Debug builds and writes no drafts, family copy or widget snapshot.
- **5.9 Dates.** Only a different day changes a note's date; its time is kept otherwise. A note moved to another day is
  filed at 12:00 that day, never later than now, never before 1900. A new note on today's date is filed when saved.
  Drafts keep the chosen date.
- **5.10 Undo discard never loses writing.** It reopens the sheet with the text, title, audience and date from memory.
  Edits of saved notes have no Undo discard; Cancel asks first.
- **5.11 Privacy manifests.** App: CA92.1 and 1C8F.1. Widget: 1C8F.1. The guard checks both.
- **5.12 Words and accessibility.** The draft line on Today gives when it was started and its length, or "Only me";
  never text. Return more / Returning everywhere; Write back is the action and Answered the filter. Saved is Ink on
  Slate and announced. Settings is a word. The crop handles have 44 pt targets, VoiceOver adjustments and a Whole page
  action. Read it as they will opens the preview from Settings and the yearly check-in. The Family status mark is ink.
  The year jump follows Reduce Motion. "No notes match." for an empty search.
- **5.13 Docs match the app** (this list, CLAUDE.md, README, design system, copy deck, what-to-test).

**Steps:** built by Opus in the Product chat on Graham's request (21 Dec 2026); Fable reviews; merge and a test
build on Graham's go.

## Small follow-ups

- Logged (review 3 R3-4, review 4 R4-4): a cached iCloud listing races with Keep both and can refuse the new folder until restart (fails closed); repeat Keep both taps can leave empty folders. Not approved for 1.0.

- A note changed from For them to Private, or deleted, leaves the family copy at the next copy (seconds later). The
  copy rewrites every year file, and removes a year file when no For them note of that year remains
  (`FamilyFolder.isYearFile`). Device check in the first test build.

## Shipped

- Nothing yet.
