<img src=".github/readme-icon.png" alt="Pock app icon" width="120">

# Pock

**Write spending down. See what's left.**

Pock is a personal finance app for iPhone. Your records stay on your device, with optional iCloud backup.

## Features

- Log transactions, including recurring ones
- Scan receipts and screenshots
- Budgets, goals, accounts and net worth
- Insights and monthly recaps
- Home screen widgets

## Development

Requires Xcode and iOS 18.0 or later.

```bash
git clone git@github.com:caspereus/pock-ios.git
cd pock-ios
cp Config/PockSecrets.xcconfig.example Config/PockSecrets.xcconfig
open Pock.xcodeproj
```

Set your values in `PockSecrets.xcconfig` (see [Config/README.md](Config/README.md)), then run the **Pock** scheme. Never commit that file.

See [ARCHITECTURE.md](ARCHITECTURE.md) for how the code is organised.
