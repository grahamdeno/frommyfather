# From My Father design system (version 3, 12 Dec 2026)

Paper and ink. The app should feel like a notebook, not a dashboard.

## Tokens

| Role | Light | Dark | Contrast on ground | Against ink |
|---|---|---|---|---|
| Ground | #F4F1EA | #16151F | | |
| Ink (text) | #1F1E3A | #E9E7F2 | 14.3 / 14.8 | |
| Muted (labels) | #5F6878 | #9AA2B4 | 5.0 / 7.1 | |
| Accent (ink blue, actions and chosen states only) | #336BCC | #4B80DD | 4.5 / 4.7 | 3.2 / 3.2 |
| Rule (borders) | #D9D4C8 | #2F2E3C | decorative only | |

Increase Contrast versions (12 Dec 2026): Accent #24509E / #8FB0EE (6.9 / 8.3), Muted #3F4756 / #C2C8D4
(8.3 / 10.8), Rule #8C8578 / #6A6982 (3.2 / 3.4).

The accent is set apart from the ink by at least 3:1 in both modes (design review of 11 Dec 2026: the earlier
#2E4B7C was 1.85:1 against the ink, so prominent words looked like plain text). It marks actions and chosen states
only. Problems are shown in ink, with their first sentence in semibold, never in the accent. The accent is never the
only signal: the words say what it means, and a chosen state is also underlined.

- **Type:** New York (system serif) for writing and reading, San Francisco for labels and actions. Dynamic Type
  styles only. A short note (one paragraph, up to 280 characters) reads at `.title2` on Today and `.title3`
  elsewhere; a longer one reads at `.body` serif with 12 pt between paragraphs. Place headings (Notes, Family) are
  `.largeTitle` serif in the page, not system navigation titles. No italics.
- **Spacing:** 28 pt page padding everywhere; 12 to 28 pt between groups.
- **Fields:** a single muted underline, never a box.
- **Motion:** the day's returned note fades in over 0.6 s, once; with Reduce Motion on it simply appears. Otherwise
  system transitions only.
- **Haptics:** a soft tap on Save; a selection tap on Keep.

Source: `App/Theme.swift`, `App/Assets.xcassets`.

## Components

- **WordButton:** a plain word, at least 44 pt tall, no box or fill. Prominent words are the accent color, others
  ink; a disabled word turns muted; a chosen word (Kept) is underlined in the accent. VoiceOver reads the word.
- **ActionRow:** word actions in a row that becomes a column at large text sizes.
- **WritingActions:** Cancel and Save at the bottom of a writing sheet, a column at large text sizes.
- **AudiencePicker:** For them and Private as two words; the chosen one is semibold, underlined in the accent. The
  one-line hint under the page says what the chosen one means.
- **Tabs:** Today, Notes, Family as words along the bottom; the current one in ink, semibold and underlined. VoiceOver
  reads them as a tab bar. They stop growing at the first accessibility text size and show the large-content view.
  Tapping the current word goes back to the top of that place.
- **NoteText:** sized by shape (see Type); on Today a long note shows its opening and a Read on word.
- **ProblemText:** a problem in ink, its first sentence semibold.
- **PrivacyCover:** the paper ground over private text whenever the app is not active, and over private writing
  after private notes lock, with Unlock. With the app lock on, it covers every screen until Face ID passes.

## Rules

- Actions are words, never icon-only.
- One job per screen.
- No counts, streaks or badges anywhere.
- Never color alone: the words say it.

## Icon

The app icon (chosen by Graham, 11 Dec 2026): a frosted glass vertical scroll, like the ones Marcus Aurelius wrote
on, with gold knobs and a warm glow, on the Ink background (#1F1E3A). `App/Assets.xcassets/AppIcon.appiconset` holds
three 1024 px images: the default (no transparency), dark (transparent background, as Apple asks, so the system's
dark background shows through) and tinted (grayscale). iOS applies the corner mask; the images are square and full
bleed.
