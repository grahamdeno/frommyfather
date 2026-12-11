# From My Father design system (version 2, 11 Dec 2026)

Paper and ink. The app should feel like a notebook, not a dashboard.

## Tokens

| Role | Light | Dark | Contrast on ground |
|---|---|---|---|
| Ground | #F4F1EA | #16151F | |
| Ink (text) | #1F1E3A | #E9E7F2 | 14.3 / 14.8 |
| Muted (labels) | #5F6878 | #9AA2B4 | 5.0 / 7.1 |
| Accent (ink blue, the one action and warning color) | #2E4B7C | #93AEDD | 7.7 / 8.0 |
| Rule (borders) | #D9D4C8 | #2F2E3C | decorative only |

Actions are accent-colored words on the ground: 7.7 light, 8.0 dark. Every pair passes WCAG AA. The accent is never
the only signal: the words say what it means. Ink matches the app icon's background.

- **Type:** New York (system serif) for writing and reading (`.body`, `.title3`, `.largeTitle`), San Francisco for
  labels and actions (`.subheadline`, `.headline`). Dynamic Type styles only.
- **Spacing:** 28 pt page padding; 12 to 28 pt between groups.
- **Corners:** 10 pt.
- **Motion:** none beyond system transitions. One success haptic on Save.

Source: `App/Theme.swift`, `App/Assets.xcassets`.

## Components

- **WordButton:** a plain word, at least 44 pt tall, no box or fill. Prominent words are the accent color, others
  ink. VoiceOver reads the word.
- **ActionRow:** word actions in a row that becomes a column at large text sizes.
- **AudiencePicker:** For them and Private as two words; the chosen one is semibold, underlined in the accent.
- **Tabs:** Today, Notes, Family as words along the bottom; the current one in ink and semibold.
- **NoteText:** each part's label in muted small type, its text in the reading serif; empty parts are not shown.

## Rules

- Actions are words, never icon-only.
- One job per screen.
- No counts, streaks or badges anywhere.
- The accent marks the main actions and problems (a failed or local-only copy). Never color alone: the words say it.

## Icon

The app icon (chosen by Graham, 11 Dec 2026): a frosted glass vertical scroll, like the ones Marcus Aurelius wrote
on, with gold knobs and a warm glow, on the Ink background (#1F1E3A). `App/Assets.xcassets/AppIcon.appiconset` holds
three 1024 px images: the default (no transparency), dark (transparent background, as Apple asks, so the system's
dark background shows through) and tinted (grayscale). iOS applies the corner mask; the images are square and full
bleed.
