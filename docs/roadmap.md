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

## Small follow-ups

- Logged (review 3 R3-4, review 4 R4-4): a cached iCloud listing races with Keep both and can refuse the new folder until restart (fails closed); repeat Keep both taps can leave empty folders. Not approved for 1.0.

- A note changed from For them to Private, or deleted, leaves the family copy at the next copy (seconds later). The
  copy rewrites every year file, and removes a year file when no For them note of that year remains
  (`FamilyFolder.isYearFile`). Device check in the first test build.

## Shipped

- Nothing yet.
