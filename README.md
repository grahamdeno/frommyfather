# From My Father

A private notebook you write to yourself, on iPhone, iPad, and Mac, kept for the people who come after you.

Modeled on how Marcus Aurelius wrote the notebook we call *Meditations*: short notes to yourself, a few lines in the
morning and a review at night, and your own past notes coming back to you. Notes marked **For my children** are copied as
plain text to an iCloud Drive folder that a family member can open years from now without the app. Notes marked
**Only me** are sealed with a key in your iCloud Keychain and never leave the app.

No account, no server, no analytics, no cloud AI. Handwritten pages are read on the phone.

## Build

```sh
brew install xcodegen
xcodegen generate
open FromMyFather.xcodeproj
```

Tests for the notebook rules: `swift test --package-path Packages/NotebookCore`.
Privacy guard: `python3 -I scripts/privacy_guard.py --self-test && python3 -I scripts/privacy_guard.py`.

## Docs

- [Product plan](docs/plan.md)
- [Roadmap](docs/roadmap.md)
- [Design system](docs/design-system/README.md)
