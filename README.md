# Banked Reset Planner

Native macOS menu bar planning for ordinary and banked Codex resets across all CodexBar accounts.

## Build

```bash
xcodegen generate
xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test
open BankedResetPlanner.xcodeproj
```

The Release app is built with:

```bash
xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -configuration Release -destination 'platform=macOS' -derivedDataPath .build/DerivedData build
```

## Data and privacy

The app reads CodexBar's bundled usage CLI, managed-account identities, snapshots, and usage history. It never reads `auth.json`, never switches accounts, and never redeems resets. Custom names and locked calendar periods stay local on the Mac.

## Calendar

The first row shows seven days of inferred history. Future rows show each account separately, so overlapping capacity is visible. Click a planned cell to move, resize, or lock that period. Banked resets are prioritized by expiry; notifications remain advisory.
