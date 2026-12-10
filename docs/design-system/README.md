# From My Father design system (version 1, 9 Dec 2026)

Paper and ink. The app should feel like a notebook, not a dashboard.

## Tokens

| Role | Light | Dark | Contrast on ground |
|---|---|---|---|
| Ground | #F4EFE6 | #1C1A17 | |
| Ink (text) | #2A2622 | #ECE6DA | 13.1 / 14.0 |
| Muted (labels) | #6B6359 | #A89F91 | 5.2 / 6.6 |
| Accent (oxblood, the one warning and action color) | #7A2E2A | #D28A82 | 8.1 / 6.4 |
| Rule (borders) | #D9D0C1 | #3A3631 | decorative only |

Text on accent buttons uses Ground: 8.1 light, 6.4 dark. Every pair passes WCAG AA.

- **Type:** New York (system serif) for writing and reading (`.body`, `.title3`, `.largeTitle`), San Francisco for
  labels and actions (`.subheadline`, `.headline`). Dynamic Type styles only.
- **Spacing:** 20 pt page padding; 12 to 28 pt between groups.
- **Corners:** 10 pt.
- **Motion:** none beyond system transitions. One success haptic on Save.

Source: `App/Theme.swift`, `App/Assets.xcassets`.

## Components

- **WordButton:** a plain word, at least 44 pt tall, no box or fill. Prominent words are the accent color, others
  ink. VoiceOver reads the word.
- **AudiencePicker:** For them and Private as two words; the chosen one is semibold, underlined in the accent.
- **Tabs:** Today, Notes, Family as words along the bottom; the current one in ink and semibold.
- **LinkRow:** a word and a chevron, 44 pt tall, for moving to another screen. The chevron is hidden from VoiceOver.
- **NoteText:** each part's label in muted small type, its text in the reading serif; empty parts are not shown.

## Rules

- Actions are words, never icon-only.
- One job per screen.
- No counts, streaks or badges anywhere.
- The accent marks the main actions and problems (a failed or local-only copy). Never color alone: the words say it.

## Icon

Version 1 placeholder: a cream notebook with a gold ribbon on oxblood (`App/Assets.xcassets/AppIcon.appiconset`).
Options go on the design canvas before 1.0 ships; Graham picks.
