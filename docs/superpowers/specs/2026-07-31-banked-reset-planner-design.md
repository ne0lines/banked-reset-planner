# Banked Reset Planner Design

Date: 2026-07-31

## Summary

Banked Reset Planner is a native macOS menu bar companion for CodexBar. It reads all configured Codex accounts, forecasts usage from CodexBar history, and presents a rolling calendar for coordinating ordinary weekly limits and banked resets across multiple ChatGPT Plus accounts.

The planner is advisory. It never changes the active account and never redeems a reset. Its first priority is preventing banked resets from expiring unused. Its second priority is keeping aggregate capacity as even as possible over time. Multiple accounts may be available and planned for use on the same dates.

## Goals

- Discover every Codex account already configured in CodexBar.
- Show current usage, ordinary reset time, banked reset count, and individual expiry times.
- Infer historical usage from CodexBar samples without asking the user to enter expected workload.
- Produce a daily forecast that can allocate usage to multiple accounts in parallel.
- Prefer plans that consume banked resets before expiry and then smooth aggregate capacity.
- Show one seven-day history row followed by future calendar rows.
- Allow custom account names and manual, persistent plan adjustments.
- Send actionable macOS notifications without performing the action.
- Continue to show the last valid plan when live data is unavailable.

## Non-goals

- Redeeming banked resets.
- Switching the active CodexBar or Codex account.
- Reading, copying, or storing authentication tokens.
- Managing ChatGPT subscriptions or accounts.
- Synchronizing aliases or overrides to CodexBar.
- Predicting exact hours of work. The planning resolution is one local calendar day.

## Platform and packaging

The first release is a native SwiftUI application targeting macOS 14 or later. It uses `MenuBarExtra` with a window-style popover and no Dock icon by default. The calendar may scroll vertically when the forecast extends beyond the initial four future weeks.

The app is a standalone companion. It does not fork, patch, inject into, or replace CodexBar.

## Architecture

The application is divided into five independently testable units.

### CodexBarDataSource

`CodexBarDataSource` is the only unit aware of CodexBar paths and schemas. It exposes normalized account snapshots and usage samples to the rest of the application.

The implementation uses these sources:

1. CodexBar's bundled CLI for a live snapshot of every Codex account. The baseline command is `CodexBarCLI usage --provider codex --all-accounts --json-only --no-color`.
2. `~/Library/Application Support/CodexBar/codex-account-snapshots.json` as a fast startup cache and live-refresh fallback.
3. `~/Library/Application Support/CodexBar/usage-history.jsonl` for historical usage samples.
4. CodexBar managed-account and workspace-label files only for stable identity matching and initial display labels.

The CLI executable is discovered from the installed `CodexBar.app`; its absolute location is not assumed. The adapter validates the required fields before publishing a snapshot. Unknown fields are ignored so additive CodexBar changes do not break the app.

The data source must not open any `auth.json` file. Raw e-mail addresses may be used in memory for identity matching and shown in Settings, but are not written to logs.

### UsageHistoryAnalyzer

`UsageHistoryAnalyzer` converts CodexBar samples into daily observations per stable account.

- Samples are sorted by account and timestamp.
- Positive `usedPercent` deltas within the same ordinary reset window count as observed consumption.
- Negative deltas, a changed `resetsAt`, or a changed window identity mark a reset boundary and do not count as negative usage.
- Implausible duplicate or out-of-order samples are ignored and reported diagnostically without failing the entire account.
- Several accounts may record positive consumption on the same day.
- Daily demand is the sum of all valid account consumption for that local day.

Future demand is an exponentially weighted daily average of the most recent 14 days, with a seven-day half-life. Days for which CodexBar has no samples are excluded rather than treated as zero-use days. If fewer than three sampled days exist, the analyzer uses the current-window consumption rate as a conservative fallback and labels the forecast as low confidence.

### PlanningEngine

`PlanningEngine` is a pure Swift module. It accepts normalized account state, analyzed daily demand, current time, and user overrides, then returns a deterministic plan.

Each account is modeled independently with:

- current ordinary-window consumption;
- exact ordinary reset timestamp;
- available capacity until that reset;
- individual banked reset credits and expiry timestamps;
- locked user adjustments.

The engine simulates daily demand while retaining exact timestamps for reset validity and notifications. Demand may be allocated across several accounts on the same day. A banked reset is scheduled only after the affected account is forecast to exhaust its current capacity; the engine does not pretend that redeeming early preserves unused capacity.

Candidate plans are ranked lexicographically:

1. Minimize banked reset credits that expire unused.
2. Minimize forecast demand that cannot be served.
3. Minimize variance in remaining capacity across usable accounts and across the planning horizon.
4. Minimize unnecessary account transitions when otherwise equivalent.

If forecast demand is too low to consume every expiring credit, the engine keeps the least-wasteful plan and emits an explicit warning that additional usage would be required. It never claims that expiry can be prevented when the forecast does not support that result.

The default horizon is four future weeks. It extends through the local calendar day containing the latest banked-reset expiry, plus one day for context.

### PlannerStore

`PlannerStore` persists only app-owned state under the app's Application Support directory:

- account aliases keyed by stable CodexBar account identity;
- notification preferences and delivered-notification identifiers;
- manual plan overrides;
- the last valid normalized snapshot and derived plan.

State is encoded with versioned Codable schemas and replaced atomically. Derived plans can always be regenerated from inputs. E-mail addresses and authentication data are not persisted in planner settings.

An override identifies an account, a local start day, a local end day, an intended allocation, and whether the block is locked. Recalculation treats locked blocks as constraints and redistributes only the remaining demand. If a lock becomes impossible because source reset data changed, it remains visible as a conflict and is not silently discarded.

### NotificationCoordinator

`NotificationCoordinator` schedules local notifications for:

- the start of a planned account-use period;
- a planned banked-reset redemption;
- a banked reset approaching expiry;
- a manual override becoming invalid after source data changes.

Notifications use custom account names. They are deduplicated with stable plan-event identifiers and rescheduled when the plan changes. Opening a notification reveals the relevant day and account in the calendar. No notification action performs a reset or switches an account.

## Refresh flow

1. On launch, the app renders its last valid cached plan immediately.
2. It reads CodexBar's local snapshot and history.
3. It runs a live CLI refresh with a bounded timeout.
4. It normalizes and validates the newest complete data.
5. It recalculates history, forecast, plan, and notifications off the main actor.
6. It publishes one coherent view state on the main actor.

File changes trigger a debounced refresh. A periodic five-minute check is the fallback when filesystem events are missed. Manual refresh bypasses the debounce. Concurrent refresh requests collapse into one active refresh followed by at most one pending refresh.

If the CLI fails, the app uses the newest valid local snapshot. If both sources fail, it retains the last valid plan and marks it stale with the last successful update time.

## User interface

### Menu bar status

The menu bar item shows the next meaningful state in compact form: normal, action due, expiry risk, or stale data. The label does not expose an e-mail address.

### Calendar

The primary popover is a rolling calendar rather than a conventional fixed month grid.

- The first row contains exactly the previous seven days of inferred history.
- A clear Today divider separates history from the forecast.
- Subsequent seven-day rows show the future, initially four weeks.
- Every calendar row contains one lane per account.
- Account spans may overlap horizontally, making simultaneous capacity visible.
- Historical use is visually subdued, available capacity is solid, and planned use is outlined or dashed.
- Ordinary resets, planned banked-reset redemptions, and expiry deadlines are separate events aligned to their dates.
- Color is not the only status signal; labels, line styles, and icons carry equivalent meaning.

Selecting an account span opens a detail inspector with the source state, projected consumption, reset rationale, and confidence. For a future planned block, the user can change its start day, end day, and intended allocation, then lock or unlock it. Invalid dates are disabled. The planner recalculates immediately around locked blocks.

### Account names and settings

The default name is CodexBar's workspace label when present, otherwise a short neutral account name. The user can assign a local custom name. Custom names appear everywhere in the calendar, details, menu bar, and notifications. E-mail addresses appear only in Settings to disambiguate accounts.

Settings also provide notification controls, data-source status, forecast confidence, and a read-only summary of discovered accounts.

## Error and stale states

Failures are scoped to the smallest possible unit.

- A malformed history line is skipped without discarding valid lines.
- An account with incomplete current data remains visible but is excluded from planning and labeled unavailable.
- An unknown CodexBar schema displays an actionable compatibility error and preserves the cached plan.
- Missing CodexBar installation displays setup guidance.
- CLI timeout or failure falls back to local data.
- A failed write of app-owned settings leaves the previous atomic file intact.

Every stale or partial state shows its timestamp and reason. The app never replaces valid cached state with an empty or partially parsed result.

## Time handling

Source timestamps are parsed as absolute instants. Planning groups them into days using the user's current system calendar and time zone. Ordinary reset and credit-expiry validity uses the exact source instant, not midnight-rounded dates. A time-zone change triggers recalculation. Daylight-saving transitions must not create duplicate or missing plan days.

## Privacy and security

- The planner is local-only and has no analytics or remote backend.
- Authentication files and tokens are out of scope and must never be opened.
- Logs contain stable redacted account identifiers, not e-mail addresses.
- CLI output is parsed in memory and is not copied to diagnostic files.
- All interaction with CodexBar is read-only.

## Verification strategy

### Unit tests

- Parse valid and additive CodexBar CLI and snapshot schemas.
- Reject incomplete account state without losing other accounts.
- Recover from malformed and out-of-order history lines.
- Compute positive consumption across ordinary reset boundaries.
- Infer simultaneous use on multiple accounts.
- Produce deterministic demand forecasts at normal and low confidence.
- Schedule overlapping account capacity and usage spans.
- Prefer expiring credits, then smooth remaining capacity.
- Report unavoidable expiry honestly.
- Preserve valid locks and surface impossible locks.
- Handle exact expiry instants, time-zone changes, and daylight-saving boundaries.
- Deduplicate and reschedule notifications.

### Integration tests

- Run against a temporary fake CodexBar directory and a stub CLI process.
- Verify startup cache, live refresh, file-change refresh, timeout fallback, and stale-state behavior.
- Verify that no authentication path is opened.
- Verify atomic persistence and migration of aliases and overrides.

### UI tests

- Render one history row and the configured future horizon.
- Render multiple overlapping account lanes on the same dates.
- Distinguish historical, available, planned, reset, expiry, and stale states without relying only on color.
- Edit custom names and confirm their use in calendar and notification content.
- Edit, lock, conflict, and unlock a planned block.
- Validate keyboard navigation, VoiceOver labels, reduced motion, and popover behavior at supported sizes.

### Live acceptance

The release candidate is verified read-only against the user's three configured ChatGPT Plus accounts. Acceptance requires:

- all three accounts are discovered and can be renamed;
- current usage, ordinary resets, and all banked-reset expiries match CodexBar;
- at least one date with overlapping account capacity is visible;
- the first calendar row shows the latest seven days of inferred history;
- future rows extend through the latest credit expiry;
- a manual lock survives refresh and restart;
- test notifications contain custom names;
- stopping CodexBar or forcing a CLI failure produces a correct stale fallback;
- no account is switched and no reset is redeemed.
