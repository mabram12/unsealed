# Unsealed

A time capsule for your future self. Write a note, add a photo or a voice message, and seal it. It stays locked until:

- **A date** you pick (1 week to 10+ years, with a live countdown)
- **Your birthday** (next one, or any number of birthdays ahead)
- **A place**: it opens when you come back to a pinned spot *(Plus)*
- **Rough days**: log a daily ☀️ ⛅️ 🌧️ check-in, and it opens after a streak of rough days, so good-day you can talk to bad-day you *(Plus)*

When a capsule unseals you get a notification and a reveal moment: tap the wax seal three times to crack it open.

## Monetization

- Free: up to 3 unopened capsules, text and photo, date and birthday locks.
- **Unsealed Plus** (StoreKit 2 non-consumable `com.mabram12.unsealed.premium`): unlimited capsules, voice notes, place and rough-day locks.
- Sideloaded builds can't buy, so the CI build (`SIDELOAD_BUILD`) shows a **Tester unlock** toggle in Settings. In other builds, tap **Version** 7 times to reveal it.

## Build

XcodeGen (`project.yml`), SwiftUI, iOS 17. The GitHub Actions workflow builds an unsigned `.ipa` and publishes it on the rolling `latest` release for Sideloadly.

```sh
brew install xcodegen
xcodegen generate
open Unsealed.xcodeproj
```

All data stays on device (Documents, with iOS file protection).
