# From My Father: product plan

## Start here

- **What it is:** a private iPhone notebook you write to yourself, kept as plain text for your family.
- **Where things stand:** Stage 4, first build written, 9 Dec 2026. Waiting on Grok's setup and the first CI run.
- **Claude project:** "App | From My Father". Chats: From My Father Product, From My Father Build, From My Father Review, From My Father Grok.
- **Read next:** Decision log, then Next steps.

## Concept

- **Problem:** a person wants to think clearly day to day, and wants the people who come after them to understand
  how they thought at different times of life. Diaries record events. Memories fade. Thinking is rarely written down.
- **Who:** Graham first, a parent who wants five children to have his thinking. Then parents in midlife who want to
  leave thinking rather than photos, then Stoic readers who find wellness journals too much.
- **Today they:** keep nothing, or use a general diary (Day One, Apple Journal) or a wellness journal (stoic.).
- **What exists:** stoic. (wellness bundle, subscriptions), Day One (general diary, subscription), Apple Journal
  (events and memories, streaks), legacy apps such as Airloom Journal, From, Mama, My Heartspace and AfterLife (about
  the child's life, or need an account, a server and someone to confirm a death).
  **From My Father's difference:** principles written to yourself and reread, handed on in plain files that need no app,
  account or company.
- **Core loop:** open the app, and today's past note is waiting; write on a blank page; mark it For them or
  Private; the family copy updates itself. (Revised 9 and 11 Dec 2026: no prompts; one note a day.)

## User journey

1. **First run:** one screen explains For them and Private, asks for the name the family should see, and Start.
2. **First useful moment:** the first morning or evening note, saved in under a minute.
3. **Everyday:** one past note a day, chosen the first time Today shows; a note from this date in an earlier year
   comes first. Write, or close the app.
4. **After time away:** nothing to catch up on, no counts. The note that comes back is the one longest unseen.
5. **For the family:** one page says where the files are, how a Legacy Contact reaches them, what stays private, and
   when the last copy succeeded.

## 1.0 scope (frozen 9 Dec 2026)

| In 1.0 | Why |
|---|---|
| 1. Write a note with a date and a For them or Private flag | The record itself |
| 2. Morning and evening layouts (fixed prompts; evening ends with Tomorrow) | The Stoic practice, short and distanced |
| 3. A past note comes back on each visit | Rereading is the point of the notebook |
| 4. Private notes sealed, unlocked with Face ID or passcode | Honesty needs a private place |
| 5. For them notes copied as plain text to the app's iCloud Drive folder, with the last copy's status shown | The legacy promise |
| 6. One page on how the family gets the notes | A legacy nobody can find is no legacy |

| Out of 1.0 | Why |
|---|---|
| Books, Book One | 1.1. The data format already holds `bookID` |
| HTML book | 1.1 or later; plain text first. A typeset PDF booklet can be printed or saved from Family |
| Letters to one child | One shared folder means every child could read them; needs its own design |
| Widget, Watch, iPad, voice notes, AI | Not needed to prove the practice |

## Platform check

- **Apple features:** iCloud Drive (iCloud Documents) container `iCloud.com.grahamdeno.frommyfather`; Keychain with
  iCloud sync; LocalAuthentication; CryptoKit; Vision text recognition on the phone; camera and Photos for a journal
  page. **Permissions:** Face ID, camera, and a chosen photo.
- **Leaves the phone:** only the family copy (For them notes as plain text) in the person's own iCloud Drive, and the
  private-note key in their iCloud Keychain. No server of ours. **Running costs:** none at any number of users.
- **Review risks:** 5.1.1 (privacy): no data collected, App Privacy "Data Not Collected". 2.1 (completeness): the
  reviewer needs no account. 4.2 (minimum functionality): the family copy and returns make it more than a text box.
- **Open technical question:** whether `url(forUbiquityContainerIdentifier:)` shows the From My Father folder in Files on first
  install without a restart. Checked on device in the first test build.

## Copy deck

The full deck is `App/Copy.swift`. Key strings:

| Where | Text |
|---|---|
| App Store name | From My Father |
| Welcome lead | A notebook you write to yourself. |
| Audience | For my children / Only me |
| Welcome body | What you write comes back to you, one note a day. Notes marked For my children are copied as plain text to your iCloud Drive, so your family can read them one day, without this app. Notes marked Only me stay locked on your devices. Nobody else can read them, including your family. |
| Who sees what | You see every note. Your family sees only notes marked For my children, as files in iCloud Drive. Notes marked Only me never leave this app in readable form. |
| Audience hint | Saved to your family folder in iCloud Drive. / Kept out of the family folder. Only you can open it. |
| Returned note | From you, [a year ago today], with the full date beneath |
| Empty return | What you write today starts coming back tomorrow. |
| Today write | Write a new note |
| Returned actions | Write back / Return more |
| Scan | Scan page / Scan again. Text from your scan added. Read it over before you save. |
| Private waiting | Your private notes are locked. Unlock them and one can come back. |
| Title offer | Give this one a title, if you like. |
| Answer hint | Your answer goes under the note, with today's date. |
| Discard | Discard this note? / Discard this answer? / Discard your changes? |
| Return more, once | Notes marked Return more come back more often. |
| App lock | From My Father is locked. / Unlock / Lock with Face ID / The lock is on. / Turn off the lock |
| Settings | Settings (a word in each tab's bar) / App lock / Your name on the notes / Backup and export / Save Backup ZIP |
| Year check-in | [year] is complete. Read it as they will, or save a backup copy for your papers. |
| Discard undo | Note discarded / Undo discard (ten seconds) |
| Unfinished note | Continue your unfinished note. Last written [today, 9:14 PM] · [N] words / Only me · last written [when] |
| Delete | Delete this note? You can undo it for ten seconds. / Note deleted / Undo |
| Notes filters | All / Returning / Answered / Only me. Empty search: No notes match. |
| Book | Print or Save Book PDF, then Print / Save PDF |
| Scan crop | Crop to entry / Whole page / Rotate / Read text |
| Camera refused | From My Father needs the camera to photograph a journal page. You can turn the camera on in the Settings app. / Open Settings |
| Lock Screen widget | A note came back. |
| Legacy Contact | ...Access lasts three years once Apple approves it, so tell that person to save the folder somewhere of their own. |
| Copy failed | The last copy failed [when]. Your notes are safe in the app. Tap Copy now to try again. |

## Approved defaults

| Setting | Default | Why |
|---|---|---|
| New note audience | For them | A private default leaves the legacy empty unless every note is changed. Revisit after 30 days |
| Private key | Synced iCloud Keychain | Survives a new phone; closed to Legacy Contacts |
| Reminders | None | No pull, no guilt |
| Family copy | After every save (2 s later) and when the app goes to the background | The copy can't fall behind |

## Decision log

| Date | Decision | Why |
|---|---|---|
| 21 Dec 2026 | Epic 5 joins 1.0: iPhone only; Delete asks first with a ten-second Undo; the Lock Screen widget shows no note text; a note moved to another day is filed at noon and otherwise keeps its time; the 19 Dec design relaxations stand, except that Settings is a word and every colour pair meets AA | Independent review of PRs 6 and 7; Graham approved the recommendations |
| 19 Dec 2026 | Phase 2: Settings gear for App lock, name, and backup; Home Screen and Lock Screen widget; iPad and Designed for iPad; backup ZIP and yearly check-in; Notes year jump and swipe actions; discard undo; Face ID offered after the first saved note, not on Welcome | Approved Phase 2 of 19 Dec 2026 |
| 19 Dec 2026 | Approved mockups: native tab bar, clearer Today and writing sheet, Notes search and filters, Family status card and booklet PDF, handwritten-journal scan with on-device text reading, backdated creation dates, private unlock always asks for Face ID or the passcode | Approved mockups of 19 Dec 2026 |
| 12 Dec 2026 | Story 3.9, an app lock, joins 1.0: a setting off for new people, offered on Welcome; one Face ID opens the app and private notes; relocks on leaving | Graham's request, 12 Dec 2026 |
| 11 Dec 2026 | Epic 3 (design review fixes) joins the frozen 1.0. One note a day replaces one per visit, preferring a note from this date in an earlier year. Accent #336BCC / #4B80DD, set apart from the ink. Drafts kept on the phone, sealed when private. Family readme rewritten with the three-year Legacy Contact limit. The scroll icon and Edit stay | Outside design review of 11 Dec 2026 (docs/audit/design-review-1.md), approved by Graham |
| 11 Dec 2026 | Ink palette (indigo ink, ink-blue accent) in place of oxblood, and the scroll app icon | Graham's choice; the icon's background is the palette's Ink |
| 9 Dec 2026 | 1.0 scope revised: no prompts (a blank page; long notes are offered a title), Answer (dated answers under the original, never changing it), Keep (kept notes come back more often), the cleaned-up design (plain word actions, three tabs: Today, Notes, Family). Shelf and books, Book One, closing a book and the printed volume move to 1.1 | Graham found the prompts got in the way of how he writes; mockups of 9 Dec 2026 |
| 9 Dec 2026 | Stored format version 2: optional `title` and `kept`, and answers. Version 1 files still read; build 1 refuses a version 2 file instead of dropping fields | Needed for long-note titles, Keep and answers (Fable review 5) |
| 9 Dec 2026 | Keep: a 14-day head start, and the same note never comes back twice in a row | Fable review 5: 30 days made a kept note return on almost every visit in a small notebook |
| 9 Dec 2026 | Each answer can be edited or deleted on its own | Fable review 5 |
| 9 Dec 2026 | An unreadable private note (key never arrived) can be deleted after unlocking, with a warning that the key may still arrive | Graham's go on Opus's recommendation |
| 9 Dec 2026 | Private-note key stored per notebook in the Keychain; "Keep both" copies a new notebook into its own folder when the family folder belongs to an earlier one (`familyFolderName`) | Fable review 2: two notebooks on one Apple Account can't collide; a reinstall is never stuck |
| 9 Dec 2026 | Stored format adds `notebookID`, `keyFingerprint` and each note's `timeZoneID`, before any note exists | Fable review 1: protects the family copy after a reinstall, prevents a second key, keeps the writer's own dates |
| 9 Dec 2026 | Only For them notes come back on their own; a private note can come back after unlocking | Private text never shows unasked |
| 9 Dec 2026 | Private notes can't be selected or copied; For them notes can | Universal Clipboard would carry private text to other devices |
| 9 Dec 2026 | Submit to the App Store only after 30 days of Graham's own use | Tests the legacy promise and the habit before others rely on it |
| 9 Dec 2026 | Build now, before Scales 1.0 is out | Graham's call; Fable leaned toward after Scales |
| 9 Dec 2026 | Private notes: key in synced iCloud Keychain, unlocked with Face ID or passcode | Survives a phone upgrade; Legacy Contacts can't reach iCloud Keychain |
| 9 Dec 2026 | 1.0 frozen at Fable's six items | Smallest version that keeps the legacy promise |
| 9 Dec 2026 | Free 1.0, no purchases, no Product IDs | No running costs; Product IDs are permanent |
| 9 Dec 2026 | Repo public | No server or personal data in the repo; free Mac minutes |
| 9 Dec 2026 | Name: From My Father; bundle `com.grahamdeno.frommyfather` (Kept was not available) | Says who the notebook is from and who it is for |
| 9 Dec 2026 | Fable go or no-go: go, with a smaller 1.0 | Stage 0 review |
| 9 Dec 2026 | A separate app from Scales | Scales weighs one thought; From My Father is the record of thinking |

## Next steps

- [ ] Grok: name check, repo, identifiers, App Store Connect record, secrets (Grok).
- [ ] Push the first branch and open the PR; CI compiles and tests on a Mac for the first time (Opus).
- [ ] Independent review of the build, focused on sealing, export and data safety (Fable).
- [x] App icon: the frosted glass vertical scroll, chosen by Graham 11 Dec 2026.
- [ ] First test build on Graham's test build go (Graham, then Opus starts the workflow).
- [ ] 30 days of real use, then Stages 5 and 6 (Graham, Opus).
