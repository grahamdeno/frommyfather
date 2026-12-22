# From My Father design system (version 5, 19 Dec 2026)

Paper and ink. The app should feel like a notebook, not a dashboard.

## Tokens

| Role | Light | Dark | Contrast on ground | Against ink |
|---|---|---|---|---|
| Ground | #F4F1EA | #16151F | | |
| Paper elevated (sheets, returned-note cards) | #FAF8F3 | #1F1E2A | | |
| Ink (text) | #1F1E3A | #E9E7F2 | 14.3 / 14.8 | |
| Muted (labels) | #5F6878 | #9AA2B4 | 5.0 / 7.1 | |
| Accent (Prussian, actions and chosen states) | #2B5EA8 | #5C8FE6 | 5.7 / 5.6 | 2.5 / 2.6 |
| Danger (Delete, Discard) | #9E3B33 | #E07A72 | 6.0 / 6.2 | |
| Slate (Only me tint, quiet fills) | #E4E8EE | #2A313D | background | |
| Rule (borders) | #D9D4C8 | #2F2E3C | decorative only | |

Increase Contrast versions: Accent #1E4582 / #8FB0EE, Muted #3F4756 / #C2C8D4, Rule #8C8578 / #6A6982.

Text on the raised surfaces (checked 21 Dec 2026, light / dark):

| Text | On Paper elevated | On Slate |
|---|---|---|
| Ink | 15.2 / 13.4 | 13.1 / 10.7 |
| Muted | 5.3 / 6.4 | 4.6 / 5.1 |
| Accent | 6.1 / 5.1 | 5.2 / 4.1 (fails in dark: no accent text on Slate) |
| Danger | 6.3 / 5.6 | not used |

The accent sits 2.5:1 against the ink, so it is never the only thing that marks an action or a chosen state: a
filled shape, an underline or the word itself always does too.

The accent marks actions and chosen states. Filled buttons use white text in light mode and dark ground text in dark
mode, so the label meets AA on the accent. Problems stay in ink, with their first sentence in semibold. Delete uses
the archival crimson, and the word Delete is always shown.

- **Type:** New York (system serif) for writing and reading, San Francisco for labels and actions. Dynamic Type
  styles only. A short note reads at `.title2` on Today and `.title3` elsewhere; a longer one, and the writing
  sheet once a note runs long, reads at `.body` serif. Time-voice lines ("From you, a year ago today", answer dates)
  use New York italic. Place headings (Notes, Family) are `.largeTitle` serif in the page.
- **Spacing:** 28 pt page padding; 20 pt at accessibility Dynamic Type sizes. 12 to 28 pt between groups. Screens
  under the tab bar keep 96 pt of bottom scroll space so the last line clears the floating tab bar. Undo banners
  sit 64 pt (scaled with text size) above the bottom edge. 1.0 is iPhone only; the 680 pt reading column stays in
  the code for later.
- **Fields:** the writing sheet sits on elevated paper. Other fields may keep a muted underline.
- **Motion:** the day's returned note fades in over 0.6 s, once; with Reduce Motion on it simply appears. The title
  field on a long note eases in; Reduce Motion shows it at once. Buttons use a short press fade and a small scale,
  without the scale when Reduce Motion is on.
- **Haptics:** a soft tap on Save; a selection tap on tab switches, the audience switch, and Return more.

Source: `App/Theme.swift`, `App/Assets.xcassets`.

## Components

- **WordButton:** a word, at least 44 pt tall. Prominent words are the accent; Delete is the danger color. Press
  uses `InkButtonStyle`.
- **FilledButton / SoftButton:** the day's main actions (Write a new note, Write back, Print or Save Book PDF) and
  quieter companions (Return more, Read it as they will).
- **ActionRow:** word actions in a row that becomes a column at large text sizes.
- **AudiencePicker:** For my children and Only me as a two-part switch. Only me uses the slate tint and a lock.
- **Tabs:** a native tab bar: Today, Notes, Family, each with a simple symbol. VoiceOver reads the words.
- **Settings:** a gear (`gearshape`) in each tab's navigation bar, VoiceOver reads Settings. The sheet holds
  App lock as a native toggle, the name on the notes, and Backup and export.
- **Year jump:** on Notes, when notes span two or more years, a quiet row of year words jumps to that year.
- **Widget:** paper ground, ink text, New York for the returned note. When the app lock is on, the widget shows
  a locked line and no note text. Private notes never appear as text.
- **NoteText:** sized by shape; on Today a long note shows its opening and a Read on word.
- **ProblemText:** a problem in ink, its first sentence semibold.
- **PrivacyCover:** the paper ground over private text whenever the app is not active, and over private writing
  after private notes lock, with Unlock. With the app lock on, it covers every screen until Face ID passes.
  Unlocking private notes always asks for Face ID or the passcode, even when the app lock is off.
- **PaperCard:** elevated paper for the returned note, the writing page, and the family status card.

## Rules

- Actions are words. A symbol may sit beside a word; it is never the only label. Settings is the word Settings.
- One job per screen.
- No streaks, mood scores, or guilt copy.
- Never color alone: the words say it.

## Icon

The app icon (chosen by Graham, 11 Dec 2026): a frosted glass vertical scroll, like the ones Marcus Aurelius wrote
on, with gold knobs and a warm glow, on the Ink background (#1F1E3A). `App/Assets.xcassets/AppIcon.appiconset` holds
three 1024 px images: the default (no transparency), dark (transparent background, as Apple asks, so the system's
dark background shows through) and tinted (grayscale). iOS applies the corner mask; the images are square and full
bleed.
