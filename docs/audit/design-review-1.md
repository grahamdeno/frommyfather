# From My Father: design review

Reviewed 11 Dec 2026 from the SwiftUI source, the design system, the plan and roadmap, the icon files and the HTML mockups. The app was not run. Every screen below is reconstructed from code. Points that depend on how it renders on a device are marked **(device check)**.

## Verdict

This is a principled app with a clear idea and an unusually consistent voice. The restraint is real: no prompts, no streaks, words for actions, plain files for the family. The idea of a legacy that needs no account, no server and no company is the innovation, and the family readme is the best piece of writing in the product.

It is not yet at award level. Three things hold it back:

1. **The writing is not protected.** Pages of text can be lost by one tap on Cancel or by switching apps while editing a private note.
2. **The signature moment, a note coming back, is underdesigned.** It fires on every foregrounding, can be spent unseen, arrives with no ceremony and carries a vague date line.
3. **The family side is described but never shown.** The writer never sees what the children will get, the app cannot tell whether the one outside step (Legacy Contact) was done, and the readme leaves out a fact the family must know.

The visual system is calm and mostly sound, with one real flaw: the accent and the ink are almost the same color in light mode, so "prominent" and "problem" carry no visible signal.

---

## 1. First impression and the journey

### First run (`App/WelcomeView.swift`)

One scrolling page: the app name in large serif, a lead line, a muted paragraph, a name field in a rounded box, and the word Start.

- It is honest and short. It also undersells the product. The core loop (your notes come back) is not mentioned. The page explains storage before it explains the practice.
- "Your name, as your family should see it" is the right first question. It sets the stakes in one line. Keep it.
- The boxed text field (10 pt corner, `Theme.rule` stroke) is the only boxed control in an app whose rule is "never boxed". The stroke is 1.3:1 against the ground, so the field boundary is close to invisible. Use a single underline in `Theme.muted` instead.
- Padding is `Theme.pad` (20) here and in `FamilyView`, 28 everywhere else. The design system says 28.
- After Start, the person lands on Today, where the first thing they read is "Your notes will start coming back to you tomorrow." A promise about tomorrow sits above the thing they can do now. On day one, put the writing line first, or open the blank page directly.

### The first note (`App/WriteView.swift`)

A sheet with an inline title "New note", Cancel and Save in the toolbar, a blank serif field with the cursor in it, and a footer with For them / Private.

- The blank page is right. Nothing to choose before writing.
- After Save the sheet closes and Today looks exactly as it did. The note has gone to another tab. There is one success haptic and no visible sign the note exists. A notebook shows what you wrote today. Add a quiet "Written today" group under the writing line on Today (`HomeView`), listing today's notes as rows. This also gives the first-day screen some life.
- The mockup titles the page with the date ("Wednesday, December 9"). The code uses "New note". The date is better: a dated page is what makes it a notebook.

### Day 2: a note comes back (`ReturnedNote` in `App/HomeView.swift`, `Returns.swift`, `NotebookStore.becameActive`)

This should be the first emotional high point. What actually renders: a small uppercase "CAME BACK TODAY", a muted "From you, yesterday", the note in 22 pt serif, then Answer and Keep.

Problems, in order of weight:

- **A note is spent whether or not it was read.** `becameActive` picks and stamps `lastReturnedAt` on every return from the background, whichever tab is showing and even while a writing sheet is open. Someone who opens the app eight times in a day burns through eight notes. In the first weeks the whole notebook cycles in a day.
- **It changes under you.** Leave the app mid-thought to check something, come back, and the note you were about to answer has been replaced.
- **No arrival.** The note is simply there. The design system says "Motion: none". For this one moment, that is a missed chance.
- **Two labels say the same thing.** The eyebrow and the "From you" line are both muted metadata. The eyebrow is used exactly once in the app and is the most dashboard-like element in it.
- **The date line is crude.** `Dates.relative` gives "13 months ago" and "24 months ago" where a person would say "a year ago" and "two years ago". It is hard-coded English and will not localize.

Recommendation: one note per calendar day, chosen at first sight of Today and stamped only when Today is actually on screen. Prefer a note written on this date in an earlier year when one exists ("A year ago today" is the single strongest line this app can show). Replace the two labels with one: "From you, a year ago" on the first line and the full date beneath. This changes acceptance criterion 1.3, so it is a product decision.

### Week 4

- Today is the same screen every day. That is correct, but the permanent hint "A line, or a few pages. It finds its own shape." becomes noise by week two. Show it only until a handful of notes exist.
- Keep has no visible explanation. "Kept notes come back more often." exists only as a VoiceOver hint (`.accessibilityHint(Copy.Home.keptHint)`). A sighted person never learns what Keep does. The state change is one letter (Keep to Kept) in the same color.
- The Notes tab is one flat list, newest first, with a full weekday date on every row. It works at 30 notes.

### A year in

- 300 or more notes in one undivided scroll with no search, no year or month headings and no way to see only kept notes. This is the main scale gap in 1.0. The 1.1 Shelf helps, but search and date headings are needed regardless.
- The second high point lives here: answering a note from a year ago and seeing the dated answers stack. The Answer sheet does this well. The accent bar beside the new answer and the grey bar beside older ones is the best visual detail in the app. See section 7 for how to make it a signature.
- The return rule is pure rotation (longest unseen first). It never notices anniversaries. A year in is exactly when "on this day" starts to pay.

### The family receives the files (`FamilyExport.swift`, `App/FamilyView.swift`)

This is the true high point of the whole product, and the writer never witnesses it. What the family gets: a folder with "Read this first.txt" and "Notes 2026.txt" files. Each entry has a date and time line, an uppercase title if any, the text, indented answers, and "* * *".

- The readme is good. It also has an ambiguous sentence, leaves out how answers are shown, and omits a time limit the family must know about (section 4).
- The Family page is five paragraphs of instructions. It tells; it does not show. Add "Read it as they will": a plain preview of the readme and the current year's file, opened in the system document preview. Seeing the real artifact is what makes the promise believable.
- The whole legacy depends on a step outside the app that the app cannot detect: adding a Legacy Contact. Right now that step is the third paragraph on the third tab. Make it the first item on the Family page until the person marks it done ("I've added a Legacy Contact"), stored as a simple local setting. No reminders, no badge.
- Keep is not carried into the files. Which notes the writer kept returning to is something a child would value. Consider a plain marker line ("Kept.") under the date. This is a product decision for Graham.

**Where is the emotional high point?** For the writer: an old note returning on the right day, and answering it. For the family: opening the first file. The design delivers the mechanics of both and the feeling of neither yet.

---

## 2. Visual design and the design system

### Palette

| Pair | Light | Dark |
|---|---|---|
| Ink on ground | 14.3 | 14.8 |
| Muted on ground | 4.98 | 7.06 |
| Accent on ground | 7.7 | 8.0 |
| **Accent against ink** | **1.85** | **1.84** |

- Warm paper with indigo ink is a good, calm pairing, and dark mode is a proper design (indigo-black, lavender-white) and not an inversion.
- **The accent does not work as an accent in light mode.** `#2E4B7C` beside `#1F1E3A` is two dark blues at 1.85:1. Answer (accent) and Keep (ink) will look the same to most people. The family status in accent looks the same as normal text. The design system says the accent is "never the only signal". In light mode it is barely a signal at all. **(device check, but the numbers are clear)**
- Fix in `App/Assets.xcassets/AccentColor.colorset`: a lighter, more saturated blue that still passes AA on the ground. Around `#2F62C0` gives 5.1:1 on ground and 2.8:1 against ink, with a clearly different hue. Tune on a device.
- The accent has two jobs: "tap this" and "something is wrong". Those should not share a signal. Mark problems with position and weight: a semibold lead phrase ("Not copied.") in ink at the top of the page. Keep the accent for actions only.
- Muted at 4.98:1 passes AA with nothing to spare, and it carries footnote-size text. There are no Increase Contrast variants in the color sets. Add high-contrast appearances for Muted, Accent and Rule.

### Type

- New York for writing and reading, San Francisco for labels and actions. Correct choice, and using `Font.system(design: .serif)` gets Apple's optical sizes for free.
- **One reading size for every note is wrong.** The returned note is always `.title2` (22 pt) and detail text is `.title3` (20 pt). On a 393 pt phone with 28 pt padding that is roughly 35 to 40 characters per line. That suits a one-line saying. A three-page note at 22 pt on Today is a long scroll with short lines, and it pushes the writing line far off screen. Size by shape, as the Notes list already does: short notes large, long notes in `.body` serif (about 50 characters per line), and on Today show the first screenful of a long note with a "Read on" word.
- **Paragraphs have no spacing.** `NoteText.line` renders the whole note as one `Text` with 4 pt line spacing. Multi-paragraph notes will look like one dense block. Split on blank lines or use paragraph spacing. The Volume mockup gets this right.
- **Italic for every short note** in the list (`NoteRow`, `.title3` italic) will turn the list into a wall of italic, since most notes are short. Today shows the same note upright. Drop the italic.
- **Large titles break the type system.** `NotesListView` and `FamilyView` use `navigationTitle` with the default large style, which renders bold San Francisco. Welcome uses large serif for the same role. Today has no title. Use inline titles, or a serif heading in the content (`Theme.heading`) for all three places.
- `Theme` has seven font tokens and `.title2` serif appears three times under three names. The Today placeholder is the same size as the returned note, so two 22 pt blocks compete. Make the placeholder `.title3`.
- Line spacing is a fixed 4 pt and does not scale with text size. Minor.
- No maximum line width. Portrait only today, so this is fine. Set `maxWidth` around 560 before any iPad or landscape work.

### Layout and components

- **WordButton, ActionRow:** the right idea and the app's visual signature. `ViewThatFits` falling to a column at large sizes is well done. Disabled words (`Copy now` while copying) keep full ink color because the foreground is set explicitly, so disabled looks enabled. **(device check)**
- **AudiencePicker:** two words, the chosen one semibold with an accent underline. Good, and the underline is a second signal beyond color. Use the same underline for every "chosen" state in the app: the current tab and Kept. One signal, used three times, becomes a system.
- **Bottom words (Today, Notes, Family):** characterful and appropriate. Selection is shown only by ink versus muted and semibold versus medium at subheadline size, which is subtle. Add the underline. Behaviour and accessibility gaps are in sections 3 and 5.
- **Rule:** fine as decoration.
- **Eyebrow:** used once. Remove the component.
- **NoteDetailView:** Answer, Keep, Edit, Delete as four equal words in a row. Delete sits one slip from Edit. Move Edit and Delete behind a "More" word menu, or set Delete apart on its own line.
- **FamilyView:** San Francisco body under San Francisco headlines. It reads as a settings page inside a notebook. The lead is serif; the rest could be too.
- **System bars versus the paper look.** Sheets use the system toolbar for Cancel and Save. On iOS 26 toolbar buttons are drawn on glass capsules, so the app's most used actions will be boxed, against the stated rule, while the bottom bar stays flat. **(device check)** For coherence and reach, move Save and Cancel into the footer as WordButtons next to the audience picker and hide the navigation bar in the writing sheets.

### The icon

Viewed at 1024 px and in the home screen preview.

- It is cleanly made and reads as a scroll at small size.
- It does not belong to this app. The app is flat paper, ink and words. The icon is a glossy glass render with gold knobs, periwinkle rollers and an orange glow. None of those colors or materials appear anywhere inside. The only link is the navy background, and the app opens onto cream.
- A scroll on rods reads as a proclamation or a game item more than a private notebook. The ruled lines on the parchment disappear at home screen size.
- For iOS 26, icons are meant to be layered in Icon Composer so the system supplies the glass, highlights and the clear and tinted modes. A bitmap with baked highlights, glow and shadow will sit awkwardly under the system's own lighting. **(device check)**
- Recommendation: keep the scroll idea, since it is decided, but redraw it flat in the app's own palette (ground paper, ink line work, one accent) as two or three layers in Icon Composer. If the concept is open, the app's own mark is stronger: a line of text with an indented answer and the accent bar beside it. That is the one image nobody else has.

---

## 3. Interaction and mechanics

### Writing

- **Cancel discards without asking.** `WriteView` and `AnswerView` block swipe-to-dismiss when there is text, then `Cancel` calls `dismiss()` directly. Add a confirmation ("Discard this note?") when there is text.
- **No draft.** If iOS ends the app in the background mid-note, the text is gone. Keep one draft per sheet on disk (sealed when the audience is Private) and restore it.
- **Private edits are thrown away on backgrounding.** `onChange(of: store.privateUnlocked)` dismisses an open edit of a private note, and an answer to a private note, when the app locks. Switching apps for ten seconds loses the work. Keep the sheet and its text in memory behind a lock cover, and ask for Face ID on return.
- **The title offer shifts the page.** When the note crosses three paragraphs or 600 characters, a label, a title field and a rule appear above the text with no animation, so the text jumps down under the cursor mid-sentence. **(device check)** Offer the title in the footer as a word ("Add a title") or at Save.
- **Long text in a vertical `TextField` inside a `ScrollView`.** Fine for a paragraph. For several pages, caret tracking above the keyboard and the bottom inset needs testing with a 2,000 word note. **(device check)** `TextEditor` may behave better.
- **Writing Tools.** iOS offers Apple Intelligence rewriting in text fields by default. For a product whose promise is "no AI" and "honest rather than polished", set `.writingToolsBehavior(.disabled)` on the writing and answer fields. This is a deliberate platform feature to refuse.
- Save and Cancel sit at the top of a tall phone while the audience choice sits at the bottom. Moving Save to the footer fixes reach.

### Returning notes, Answer, Keep

- Return mechanics: see section 1.
- Answer is the strongest interaction. The live label reads "Answered now" (`Copy.Answer.answered(Copy.Answer.now)`); the mockup's "Answering now" is right.
- "The first note never changes" is not true: Edit exists on every note and the export does not mark edits. Either reword the hint or make it true. A firm option worth considering: a note can be edited on the day it was written, and after that only answered. That would make Answer the way thinking changes, which is the whole idea. Product decision.
- Keep needs feedback: a selection haptic, the underline, and a one-time visible line the first time it is used ("Kept notes come back more often.").

### Private unlock

- Clear and correct. The reveal is instant; a short fade of the text would help.
- **App switcher.** Private notes lock on `.background`. Check whether private text is still visible in the app switcher card, which is captured around `.inactive`. **(device check)** If so, cover private text on `.inactive`.

### Haptics and motion

- One haptic, the notification success pattern, on Save. That pattern is the strongest one iOS has. A soft impact suits the tone better. Use `.sensoryFeedback` on the view.
- "No motion" is a fair default but leaves every state change abrupt: tabs swap with no transition, the title field pops in, the returned note is just there.
- Add three, all subtle and all honoring Reduce Motion with a plain crossfade:
  1. The returned note settles in: opacity with a slight blur clearing over about half a second, once per day.
  2. The writing line becomes the page: a zoom transition (`matchedTransitionSource` and `.navigationTransition(.zoom)`) from "Write to yourself." into the sheet.
  3. A saved answer slides into the stack under the note.

### Navigation

- `MainView` swaps views with a `switch`, so each tab is rebuilt on every visit. Scroll position in Notes and the open note are lost when you look at Family and come back. Keep the three places alive (a `ZStack` with opacity, or a system `TabView` with the bar hidden).
- Tapping the current word should scroll to the top or pop to the list, as every system tab bar does.
- Note detail has no title, so the bar is a lone back button. Put the note's date there.

### Platform features

Use:
- **A widget** (Home Screen, Lock Screen, StandBy) showing today's returned note, For them notes only. This is the most natural extension of the idea and makes "it comes back" true without opening the app.
- **An App Intent** "Write a note" for the Action button, a Control Center control and Shortcuts.
- **Document preview and print** for the family files, and later the PDF volume.
- **String Catalog and system date formatting** in place of `Dates.relative`.
- **Icon Composer** for the icon.

Avoid on purpose, and say so in the listing:
- Writing Tools and any Apple Intelligence summary of notes.
- Journaling Suggestions, notifications and Live Activities.
- Spotlight indexing of note text.
- Liquid Glass on content. Let the system draw its own bars and leave the page as paper.

---

## 4. Text and voice

The voice is plain, adult and consistent. Error messages are a model: they say what happened, that nothing was lost, and what to do. The changes below are refinements, plus two that matter (the Answer hint and the readme).

### `App/Copy.swift`

| Where | Now | Change to | Why |
|---|---|---|---|
| `Welcome.body` | "Notes marked For them are saved as plain text in your iCloud Drive, so the people who come after you can read them one day. Private notes stay locked on this phone." | "What you write comes back to you, one note a day. Notes marked For them are also kept as plain text in your iCloud Drive, so your family can read them one day. Private notes stay locked." | The loop is missing from the only introduction. |
| `Home.emptyReturn` | "Your notes will start coming back to you tomorrow." | "What you write today starts coming back tomorrow." | True before any note exists, and points at the action. |
| `Home.cameBack` + `returnedHeading` | "Came back today" / "From you, 3 years ago" | One line: "From you, three years ago" with the full date under it | Two labels for one idea. |
| `Home.privateWaiting` | "Only notes For them come back on their own. Unlock to have a private one come back." | "Your private notes are locked. Unlock them and one can come back." | The current line explains a rule before saying what is going on. |
| `Home.writeHint` | "A line, or a few pages. It finds its own shape." | Keep, but show only for the first few notes | Good line, wrong to show forever. |
| `Home.keptHint` | VoiceOver only | Show once, visibly, on first Keep | Sighted people never see it. |
| `Home.familyProblem` | "...Open For your family to see why." | "...Open Family to see why." | The word at the bottom says Family. |
| `Write.newTitle` | "New note" | Today's date | The page should be dated. |
| `Write.titleOffer` | "This one is getting long. Give it a title?" | "Give this one a title, if you like." | "Getting long" can read as a mild judgement. |
| `Write.audienceHint` | "For them is saved for your family. Private stays locked on this phone." | Show only the chosen one: "Saved for your family." or "Stays locked on this phone." | Shorter, and the line now confirms the choice. |
| `Answer.hint` | "The first note never changes. Answers stack under it, dated." | "Your answer goes under the note, with today's date." | The first claim is false while Edit exists. |
| `Answer.now` | "Answered now" | "Answering now" | Tense. |
| `Family.statusHeading` + `copied` | "Last copied" / "Copied to iCloud Drive 2 minutes ago." | Heading "The family copy" | The heading and the sentence repeat each other. |
| `Family.legacyBody` | ends "...Keep a copy of the access key with your will or estate papers." | Add: "Access lasts three years once Apple approves it, so tell that person to save the folder somewhere of their own." | See the note below. |
| `Errors.cannotRead` | "...contact support." | Name where: the support address or page | There is no way to contact anyone in the app. |

Housekeeping: `Home.morning`, `Home.evening`, `Home.note`, `Home.allNotes`, `Home.family` and the `Write` morning and evening titles are no longer used. The copy deck in `docs/plan.md` and the regression list in `docs/roadmap.md` still describe morning and evening prompts.

### The family readme (`FamilyExport.readme`)

Now:

> These are notes written by [name] in an app called From My Father.
> They were written to themselves, not to you, so they are honest rather than polished. They were kept here so that you could read them one day.
> Each file holds one year, oldest note first. They are plain text and open in any app that reads text.
> Notes marked private are not in these files. They stayed locked on the phone.

Issues:

- "They were written to themselves" reads as the notes writing to the notes. The no-pronoun rule causes this. Repeat the name instead.
- It does not explain the indented "Answered" lines, which are the most interesting thing in the files.
- **It does not tell the family the access is temporary.** Apple's support page says a Legacy Contact has access for three years from approval, after which the account is permanently deleted ([Apple Support 102678](https://support.apple.com/102678)). A family that leaves the files where they found them will lose them. This is the most important missing sentence in the product.
- "They stayed locked on the phone" invites a grieving person to go looking for a way into the phone. Say it was a choice and leave it there.

Suggested text (with a name; fall back to "the writer" without one):

> These are notes written by [name] in an app called From My Father.
>
> [name] wrote them to think things through, not to be read. That is why they are honest rather than polished. They were kept here so that you could read them one day.
>
> Each file holds one year, oldest note first. Where a note has indented lines beginning "Answered", [name] came back to it later and wrote again.
>
> Please copy this folder somewhere of your own. If you reached it through an Apple Legacy Contact account, that account closes three years after it was opened, and these files go with it. They are plain text and will open on any computer.
>
> Some notes were kept private and are not here. That was [name]'s choice.

Also in the export:
- Titles are uppercased (`title.uppercased()`). That shouts. Keep the title as written on its own line with a blank line after.
- The date line includes the time ("9:14 PM"). Keep it; a child will care that it was written at night.
- "Answered Wednesday, December 9, 2026, 9:14 PM:" is long. If a birth date is added (section 6), "Answered at 43:" from the Volume mockup is far better.

---

## 5. Accessibility and inclusivity

What is right: Dynamic Type styles throughout, 44 pt targets, `ViewThatFits` for action rows, headers marked, decorative rules hidden, selected traits on the picker and tabs, no color-only meaning in principle, no motion to reduce.

What needs work:

- **The bottom words are not a tab bar to VoiceOver.** No tab bar container trait, so no "tab, 1 of 3". Add `.accessibilityElement(children: .contain)` with the `.isTabBar` trait on the `HStack` in `MainView`.
- **The bottom words at the largest sizes.** Three subheadline words in one `HStack` with 36 pt side padding will not fit at accessibility sizes. System tab bars cap their size and offer the Large Content Viewer. Do the same: cap with `.dynamicTypeSize(...DynamicTypeSize.accessibility1)` and add `.accessibilityShowsLargeContentViewer()`. **(device check)**
- **The writing footers at the largest sizes.** In `AnswerView` the pinned footer holds the picker, a two-line hint and another two-line hint. With the keyboard up at AX sizes it can cover most of the space, hiding the field being typed in. Move hints into the scroll content, or drop them at accessibility sizes. **(device check, high priority)**
- **Keep has no state for VoiceOver** beyond the word changing. Add `.isSelected` or an accessibility value.
- **Note detail has no screen title** for VoiceOver to announce.
- **Accent versus ink** (section 2): people with low vision or color-vision differences get no prominence signal. The underline fixes this.
- **Increase Contrast:** no high-contrast color variants.
- **Field border** in Welcome and Family is 1.3:1, below the 3:1 expected for input boundaries.
- **Language:** strings are Swift constants, relative dates are hand-built English, and the export is fixed to `en_US`. Fine for the owner. A blocker for anyone else's family language.
- **The name.** "From My Father" is exact for the owner and it is a good title for what the children receive. On the App Store it tells mothers, grandparents and anyone who is not a father that this is not for them, and the readme will say "an app called From My Father" on a mother's notes. The in-app copy is already neutral ("For them", "your family"). The name is decided and suits the first user. Before a wide release, consider letting the writer choose the family folder's name, so the files at least carry the right words.

---

## 6. The 1.1 ideas (mockups)

Ranked, strongest first.

1. **Age on every note ("age 38", "Answered at 43").** The best single idea in the mockups and nearly free. A child reading at 41 what a parent wrote at 41 is the point of the whole product. It needs one question (birth date) and one stored field, so it is a format change needing approval. Bring it forward as early as that allows, and put it in the family files, not only on screen. Skip the place label unless it is simply the book's name; do not ask for location.
2. **Closing a book.** "What was this season of your life?" with a title, one line of context "for whoever reads it later" and the ages. This is the ceremony the app lacks, and it produces the thing the family will actually read. Keep it to one page as drawn. Drop "164 for them, 23 private" from the form or move it to the volume's last page as a plain fact; it is the only place a count is defensible.
3. **The printed-style volume.** The page mockup is the most beautiful thing in the set: running head, date with age, paragraph spacing, "Answered at 43:", a page number. Make it available as a preview at any time ("See this book as it will print"), not only on closing. Check the license terms before embedding New York in a PDF that leaves the device.
4. **Book One, "What I owe".** A direct echo of Meditations Book 1, and it solves the blank-page problem for new users without bringing prompts back, because it is opt-in and finite. The entries read "From my mother", which echoes the app's own name; that is a lovely detail and worth protecting. Remove pre-listed empty slots such as "From my children: Not written yet." An empty slot is guilt copy. Let "Add someone" be the only invitation. Drop "9 people".
5. **Shelf.** Right structure: Today, Shelf, Family, with Shelf replacing Notes. Remove note counts from the rows ("212 notes") to stay inside the no-counts rule; ages are enough. "Close Book III..." belongs inside the open book, at its end, not on the Shelf where it can be tapped by accident. Search must live here.
6. **Reading view.** Fine. Cut "Long · 3 paragraphs" as metadata; the title already says it is long. Keep "1 answer".
7. **Pick a size (WriteSize).** Cut. The mockup's own caption says so and it is right.

Integration without clutter: three words at the bottom, always. Book One is the first book on the Shelf. The volume preview and closing live inside a book. The Family page gains one sentence about PDFs. Nothing new on Today except the age in the date line.

---

## 7. What would make it award-worthy

Two signature moments, both already latent in the product.

**1. A conversation with yourself across years.** The returned note arrives once a day, on its anniversary when it can, and says "From you at 38, three years ago today." Under it the answers stack with their ages: "Answered at 39", "Answering now, at 41", each with its bar, the newest in the accent. The same thread appears, unchanged in form, on the widget, in the text files and on the printed page. No other journaling app has this, and it is the Meditations idea made visible. It needs the age field, the daily return rule and a small amount of motion.

**2. The handover you can hold.** "Read it as they will" on the Family page from day one, then closing a book into a properly typeset volume that can be previewed, printed and found in the folder next to the plain text. The innovation is a digital legacy with no account and no company in the middle. Today the app explains that. An award-level version lets the writer see and hold it.

Supporting details that judges notice: the writing line zooming into the page, Writing Tools deliberately off with a sentence in the listing about why, an icon drawn from the app's own answer mark, and flawless behaviour at the largest text size with VoiceOver.

---

## Top 10 changes, ranked

| # | Change | Where | Effort |
|---|---|---|---|
| 1 | Protect the writing: confirm on Cancel when there is text, keep a draft on disk (sealed if Private), and stop dismissing private edits and answers when the app locks | `WriteView.swift`, `AnswerView.swift`, `NotebookStore.swift` | Medium |
| 2 | Make the return a once-a-day moment: stamp it only when Today is on screen, hold it for the day, prefer "on this day", one clear date line with proper wording, a quiet arrival | `NotebookStore.becameActive`, `Returns.swift`, `HomeView.swift`, `Theme.Dates` (changes criterion 1.3) | Medium |
| 3 | Fix the accent so it is visibly different from ink, add the underline for every chosen state, and stop using the accent for problems | `AccentColor.colorset`, `Theme.swift`, `MainView`, `FamilyView` | Small |
| 4 | Rewrite the family readme (name in place of pronouns, explain answers, the three-year limit, private as a choice) and stop uppercasing titles | `FamilyExport.swift`, `Copy.Family.legacyBody` | Small |
| 5 | Fix large-text and VoiceOver gaps: tab bar trait and size cap, footers that cannot cover the field, Keep state, screen titles, high-contrast colors | `HomeView.swift`, `AnswerView.swift`, `WriteView.swift`, color sets | Medium |
| 6 | Show the family side: "Read it as they will" preview, and a Legacy Contact item the person marks done | `FamilyView.swift` | Medium |
| 7 | Typography by shape: long notes in body serif with paragraph spacing and "Read on" on Today, no italic rows, serif headings in place of system large titles, 28 pt padding everywhere, underline in place of boxed fields | `HomeView.NoteText`, `NotesListView.swift`, `WelcomeView.swift`, `FamilyView.swift` | Small |
| 8 | Notes at scale and after saving: search, year and month headings, "Written today" on Today, tabs that keep their state | `NotesListView.swift`, `HomeView.swift`, `MainView` | Medium |
| 9 | Feedback and platform fit: Keep explained visibly with a haptic, softer save haptic, zoom from the writing line, Save in the footer, Writing Tools off, private text covered in the app switcher | `HomeView.swift`, `WriteView.swift`, `FromMyFatherApp.swift` | Small |
| 10 | The 1.1 centerpiece: age on every note, closing a book and the printed-style volume, plus a widget and a flat icon redrawn in the app's palette with Icon Composer | New work; format change needs approval | Large |

Items 1, 3, 4, 5 and 9 fit inside the frozen 1.0 as fixes. Items 2, 6, 7 and 8 change behaviour or add surface and need Graham's decision on whether they are 1.0 or 1.1. Item 10 is 1.1.
