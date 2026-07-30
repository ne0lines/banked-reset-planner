# Banked Reset Planner Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` to implement this plan task-by-task. Subagents are prohibited by this repository's `AGENTS.md` instructions. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS menu bar app that reads three or more CodexBar accounts, forecasts their combined usage, and displays an adjustable rolling calendar for ordinary and banked resets.

**Architecture:** A read-only CodexBar adapter normalizes live CLI output, cached snapshots, managed-account identity, and JSONL history. Pure Swift analysis and planning modules derive daily demand and overlapping account allocations; an observable app model coordinates persistence, refreshes, notifications, and SwiftUI views. App-owned settings and cached plans use versioned atomic JSON files.

**Tech Stack:** Swift 6, SwiftUI, Foundation, UserNotifications, XCTest/XCUITest, Xcode 27, XcodeGen, macOS 14+

---

## File map

- `project.yml` — XcodeGen targets, build settings, and schemes.
- `BankedResetPlanner/App/BankedResetPlannerApp.swift` — app entry point and menu bar scene.
- `BankedResetPlanner/App/AppModel.swift` — observable orchestration and UI state.
- `BankedResetPlanner/Domain/Models.swift` — normalized source, history, forecast, plan, and override value types.
- `BankedResetPlanner/Data/CodexBarDTOs.swift` — external JSON schemas only.
- `BankedResetPlanner/Data/CodexBarDataSource.swift` — CLI discovery/execution, local fallback, and normalization.
- `BankedResetPlanner/Data/UsageHistoryReader.swift` — streaming JSONL decoding and account-key normalization.
- `BankedResetPlanner/Data/PlannerStore.swift` — versioned atomic app-owned persistence.
- `BankedResetPlanner/Planning/UsageHistoryAnalyzer.swift` — historical deltas and demand forecast.
- `BankedResetPlanner/Planning/PlanningEngine.swift` — daily parallel allocation, reset scheduling, and warnings.
- `BankedResetPlanner/Refresh/RefreshCoordinator.swift` — startup, debounced, periodic, and fallback refresh flow.
- `BankedResetPlanner/Notifications/NotificationCoordinator.swift` — permission, scheduling, and deduplication.
- `BankedResetPlanner/UI/PlannerPopoverView.swift` — top-level popover, status, and empty/stale states.
- `BankedResetPlanner/UI/RollingCalendarView.swift` — one history row plus future week rows.
- `BankedResetPlanner/UI/WeekRowView.swift` — day grid and parallel account lanes.
- `BankedResetPlanner/UI/PlanInspectorView.swift` — rationale and manual override editor.
- `BankedResetPlanner/UI/SettingsView.swift` — aliases, notification settings, and data-source health.
- `BankedResetPlannerTests/Fixtures/` — fully synthetic CodexBar CLI, snapshot, managed-account, and JSONL data.
- `BankedResetPlannerTests/Support/FixtureCodexBarSource.swift` — fixture loading and recording file/command doubles.
- `BankedResetPlannerTests/` — unit and integration tests colocated by component name.
- `BankedResetPlannerUITests/PlannerUITests.swift` — launch and accessibility smoke tests.
- `README.md` — local build, permissions, privacy, and verification commands.

### Task 1: Scaffold the native menu bar application

**Files:**
- Create: `project.yml`
- Create: `BankedResetPlanner/App/BankedResetPlannerApp.swift`
- Create: `BankedResetPlannerTests/AppSmokeTests.swift`
- Create: `BankedResetPlannerUITests/AppLaunchUITests.swift`

- [ ] **Step 1: Add the XcodeGen project definition**

```yaml
name: BankedResetPlanner
options:
  bundleIdPrefix: se.davidhermansson
  deploymentTarget:
    macOS: "14.0"
settings:
  base:
    SWIFT_VERSION: "6.0"
    SWIFT_STRICT_CONCURRENCY: complete
    ENABLE_USER_SCRIPT_SANDBOXING: YES
targets:
  BankedResetPlanner:
    type: application
    platform: macOS
    sources:
      - path: BankedResetPlanner
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: se.davidhermansson.BankedResetPlanner
        GENERATE_INFOPLIST_FILE: YES
        INFOPLIST_KEY_LSUIElement: YES
        CODE_SIGN_ENTITLEMENTS: ""
        ENABLE_APP_SANDBOX: NO
  BankedResetPlannerTests:
    type: bundle.unit-test
    platform: macOS
    sources:
      - path: BankedResetPlannerTests
        excludes:
          - Fixtures
      - path: BankedResetPlannerTests/Fixtures
        type: folder
        buildPhase: resources
    dependencies:
      - target: BankedResetPlanner
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: se.davidhermansson.BankedResetPlannerTests
  BankedResetPlannerUITests:
    type: bundle.ui-testing
    platform: macOS
    sources:
      - path: BankedResetPlannerUITests
    dependencies:
      - target: BankedResetPlanner
schemes:
  BankedResetPlanner:
    build:
      targets:
        BankedResetPlanner: all
        BankedResetPlannerTests: [test]
        BankedResetPlannerUITests: [test]
    test:
      targets:
        - BankedResetPlannerTests
        - BankedResetPlannerUITests
```

- [ ] **Step 2: Add the minimal menu bar scene**

```swift
import SwiftUI

@main
struct BankedResetPlannerApp: App {
    var body: some Scene {
        MenuBarExtra("Reset Planner", systemImage: "calendar.badge.clock") {
            Text("Reset Planner")
                .padding()
                .accessibilityIdentifier("planner-root")
        }
        .menuBarExtraStyle(.window)
    }
}
```

- [ ] **Step 3: Add a smoke test and generate the project**

```swift
import XCTest
@testable import BankedResetPlanner

final class AppSmokeTests: XCTestCase {
    func testTestBundleLoadsApplicationModule() {
        XCTAssertEqual(String(describing: BankedResetPlannerApp.self), "BankedResetPlannerApp")
    }
}
```

```swift
import XCTest

final class AppLaunchUITests: XCTestCase {
    func testApplicationLaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
    }
}
```

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/AppSmokeTests`

Expected: `** TEST SUCCEEDED **`.

- [ ] **Step 4: Commit the scaffold**

```bash
git add project.yml BankedResetPlanner BankedResetPlannerTests BankedResetPlanner.xcodeproj
git commit -m "build: scaffold menu bar app"
```

### Task 2: Define stable domain and calendar types

**Files:**
- Create: `BankedResetPlanner/Domain/Models.swift`
- Create: `BankedResetPlannerTests/DomainModelsTests.swift`

- [ ] **Step 1: Write failing tests for local-day stability and account identity**

```swift
import XCTest
@testable import BankedResetPlanner

final class DomainModelsTests: XCTestCase {
    func testLocalDayRoundTripsAcrossDST() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        let day = LocalDay(year: 2026, month: 10, day: 25)
        XCTAssertEqual(LocalDay(date: day.start(in: calendar), calendar: calendar), day)
        XCTAssertEqual(day.adding(days: 1, calendar: calendar), LocalDay(year: 2026, month: 10, day: 26))
    }

    func testAccountIDUsesProviderAccountID() {
        XCTAssertEqual(AccountID(providerAccountID: "abc").rawValue, "abc")
    }
}
```

- [ ] **Step 2: Run the tests to verify missing types**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/DomainModelsTests`

Expected: FAIL because `LocalDay` and `AccountID` are undefined.

- [ ] **Step 3: Add the complete value model**

```swift
import Foundation

struct AccountID: RawRepresentable, Codable, Hashable, Comparable, Sendable {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }
    init(providerAccountID: String) { rawValue = providerAccountID }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct LocalDay: Codable, Hashable, Comparable, Sendable {
    let year: Int
    let month: Int
    let day: Int
    init(year: Int, month: Int, day: Int) { self.year = year; self.month = month; self.day = day }
    init(date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year!; month = parts.month!; day = parts.day!
    }
    func start(in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
    func adding(days: Int, calendar: Calendar) -> Self {
        Self(date: calendar.date(byAdding: .day, value: days, to: start(in: calendar))!, calendar: calendar)
    }
    static func < (lhs: Self, rhs: Self) -> Bool { (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day) }
}

enum ForecastConfidence: String, Codable, Sendable { case exact, normal, low }
enum PlanEventKind: String, Codable, Sendable { case ordinaryReset, redeemBankedReset, creditExpiry, overrideConflict }
enum PlanWarningKind: String, Codable, Sendable { case unavoidableExpiry, unmetDemand, staleData, invalidOverride }

struct ResetCredit: Codable, Hashable, Sendable { let id: String; let expiresAt: Date; let grantedAt: Date? }
struct AccountSnapshot: Codable, Hashable, Sendable {
    let id: AccountID; let sourceLabel: String; let email: String?; let usedPercent: Double
    let ordinaryResetsAt: Date; let windowMinutes: Int; let resetCredits: [ResetCredit]
    let updatedAt: Date; let confidence: ForecastConfidence
}
struct UsageSample: Codable, Hashable, Sendable {
    let accountID: AccountID; let sampledAt: Date; let resetsAt: Date
    let usedPercent: Double; let windowMinutes: Int
}
struct DailyObservation: Codable, Hashable, Sendable { let day: LocalDay; let accountID: AccountID; let consumedPercent: Double }
struct DemandForecast: Codable, Hashable, Sendable { let dailyPercent: Double; let confidence: ForecastConfidence }
struct DayAllocation: Codable, Hashable, Sendable { let day: LocalDay; let accountID: AccountID; let plannedPercent: Double; let availablePercent: Double }
struct PlanEvent: Codable, Hashable, Identifiable, Sendable { let id: String; let day: LocalDay; let instant: Date; let accountID: AccountID; let kind: PlanEventKind; let creditID: String? }
struct PlanWarning: Codable, Hashable, Identifiable, Sendable { let id: String; let day: LocalDay; let accountID: AccountID?; let kind: PlanWarningKind; let message: String }
struct PlanOverride: Codable, Hashable, Identifiable, Sendable { let id: UUID; let accountID: AccountID; let startDay: LocalDay; let endDay: LocalDay; let dailyPercent: Double; let isLocked: Bool }
struct ResetPlan: Codable, Hashable, Sendable {
    let generatedAt: Date; let horizonEnd: LocalDay; let history: [DailyObservation]
    let allocations: [DayAllocation]; let events: [PlanEvent]; let warnings: [PlanWarning]
}

extension JSONDecoder {
    static var codex: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

extension JSONEncoder {
    static var codex: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}
```

- [ ] **Step 4: Regenerate and run the tests**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/DomainModelsTests`

Expected: `** TEST SUCCEEDED **`.

- [ ] **Step 5: Commit domain types**

```bash
git add BankedResetPlanner/Domain BankedResetPlannerTests/DomainModelsTests.swift BankedResetPlanner.xcodeproj
git commit -m "feat: add planner domain models"
```

### Task 3: Normalize CodexBar live and cached account data

**Files:**
- Create: `BankedResetPlanner/Data/CodexBarDTOs.swift`
- Create: `BankedResetPlanner/Data/CodexBarDataSource.swift`
- Create: `BankedResetPlannerTests/CodexBarDataSourceTests.swift`
- Create: `BankedResetPlannerTests/Support/FixtureCodexBarSource.swift`
- Create: `BankedResetPlannerTests/Fixtures/cli-accounts.json`
- Create: `BankedResetPlannerTests/Fixtures/managed-accounts.json`
- Create: `BankedResetPlannerTests/Fixtures/account-snapshots.json`

- [ ] **Step 1: Add synthetic fixtures with two accounts, distinct resets, and three credits**

Use `providerAccountID` values `account-a` and `account-b`, e-mails `a@example.test` and `b@example.test`, weekly usage of 100 and 25 percent, and credit expiries `2026-08-11T21:08:33Z`, `2026-08-12T17:34:12Z`, and `2026-08-12T18:10:38Z`. Mirror the key paths recorded in the design: CLI entries contain `account`, `provider`, `source`, and `usage`; managed accounts contain `providerAccountID`, `email`, and `workspaceLabel`; cached snapshot records contain `accountIdentity` and `snapshot`.

`managed-accounts.json`:

```json
{"accounts":[{"email":"a@example.test","providerAccountID":"account-a","workspaceLabel":"Jobb"},{"email":"b@example.test","providerAccountID":"account-b","workspaceLabel":"Reserv"}],"version":1}
```

`cli-accounts.json`:

```json
[
  {"account":"Jobb","provider":"codex","source":"oauth","usage":{"accountEmail":"a@example.test","updatedAt":"2026-07-31T08:00:00Z","dataConfidence":"exact","secondary":{"resetsAt":"2026-08-06T11:08:28Z","usedPercent":100,"windowMinutes":10080},"codexResetCredits":{"availableCount":1,"credits":[{"id":"credit-a","expires_at":"2026-08-12T18:10:38Z","granted_at":"2026-07-13T18:10:38Z","status":"available"}]}}},
  {"account":"Reserv","provider":"codex","source":"oauth","usage":{"accountEmail":"b@example.test","updatedAt":"2026-07-31T08:00:00Z","dataConfidence":"exact","secondary":{"resetsAt":"2026-08-05T12:37:17Z","usedPercent":25,"windowMinutes":10080},"codexResetCredits":{"availableCount":2,"credits":[{"id":"credit-early","expires_at":"2026-08-11T21:08:33Z","granted_at":"2026-07-12T21:08:33Z","status":"available"},{"id":"credit-late","expires_at":"2026-08-12T17:34:12Z","granted_at":"2026-07-13T17:34:12Z","status":"available"}]}}}
]
```

`account-snapshots.json` repeats the normalized fallback shape:

```json
{"version":1,"records":[{"accountIdentity":{"storedAccountID":"account-a","workspaceAccountID":"account-a","normalizedEmail":"a@example.test"},"snapshot":{"accountEmail":"a@example.test","updatedAt":"2026-07-31T08:00:00Z","dataConfidence":"exact","secondary":{"resetsAt":"2026-08-06T11:08:28Z","usedPercent":100,"windowMinutes":10080},"codexResetCredits":{"availableCount":1,"credits":[{"id":"credit-a","expires_at":"2026-08-12T18:10:38Z","granted_at":"2026-07-13T18:10:38Z","status":"available"}]}}}]}
```

- [ ] **Step 2: Write failing normalization and privacy-boundary tests**

```swift
func testLoadsEveryManagedAccountAndSortsCreditsByExpiry() async throws {
    let source = try FixtureCodexBarSource.make()
    let accounts = try await source.loadAccounts()
    XCTAssertEqual(accounts.map(\.id.rawValue), ["account-a", "account-b"])
    XCTAssertEqual(accounts[1].resetCredits.map(\.id), ["credit-early", "credit-late"])
}

func testNeverRequestsAuthenticationFiles() async throws {
    let recorder = RecordingFileAccess(fixtures: try FixtureCodexBarSource.fixtureMap())
    _ = try await FixtureCodexBarSource.make(files: recorder).loadAccounts()
    XCTAssertFalse(recorder.requestedURLs.contains { $0.lastPathComponent == "auth.json" })
}
```

- [ ] **Step 3: Run the tests and verify they fail**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/CodexBarDataSourceTests`

Expected: FAIL because `CodexBarDataSource` and fixture helpers do not exist.

- [ ] **Step 4: Implement DTO decoding and normalization**

Define private Codable DTOs matching every fixture field and expose these boundaries:

```swift
struct CLIAccountDTO: Decodable {
    let account: String
    let provider: String
    let source: String
    let usage: UsageDTO
}
struct UsageDTO: Decodable {
    let accountEmail: String
    let updatedAt: Date
    let dataConfidence: String
    let secondary: WindowDTO
    let codexResetCredits: ResetCreditsDTO
}
struct WindowDTO: Decodable { let resetsAt: Date; let usedPercent: Double; let windowMinutes: Int }
struct ResetCreditsDTO: Decodable { let availableCount: Int; let credits: [ResetCreditDTO] }
struct ResetCreditDTO: Decodable {
    let id: String; let expiresAt: Date; let grantedAt: Date?; let status: String
    enum CodingKeys: String, CodingKey { case id, status; case expiresAt = "expires_at"; case grantedAt = "granted_at" }
}
struct ManagedAccountsFileDTO: Decodable { let accounts: [ManagedAccountDTO] }
struct ManagedAccountDTO: Decodable { let email: String; let providerAccountID: String; let workspaceLabel: String? }
struct SnapshotFileDTO: Decodable { let records: [SnapshotRecordDTO] }
struct SnapshotRecordDTO: Decodable { let accountIdentity: SnapshotIdentityDTO; let snapshot: SnapshotUsageDTO }
struct SnapshotIdentityDTO: Decodable { let storedAccountID: String?; let workspaceAccountID: String?; let normalizedEmail: String? }
struct SnapshotUsageDTO: Decodable {
    let accountEmail: String?; let updatedAt: Date; let dataConfidence: String
    let secondary: WindowDTO; let codexResetCredits: ResetCreditsDTO
}

protocol FileAccessing: Sendable { func data(at url: URL) throws -> Data }
protocol CommandRunning: Sendable { func run(executable: URL, arguments: [String], timeout: Duration) async throws -> Data }
protocol CodexBarReading: Sendable {
    func loadAccounts() async throws -> [AccountSnapshot]
    func loadHistory() async throws -> [UsageSample]
}

struct CodexBarPaths: Sendable {
    let applicationSupport: URL
    let applicationURL: URL
    var snapshots: URL { applicationSupport.appending(path: "codex-account-snapshots.json") }
    var managedAccounts: URL { applicationSupport.appending(path: "managed-codex-accounts.json") }
    var history: URL { applicationSupport.appending(path: "usage-history.jsonl") }
    var cli: URL { applicationURL.appending(path: "Contents/Helpers/CodexBarCLI") }
}
```

`CodexBarDataSource.loadAccounts()` must run the CLI with exactly `usage --provider codex --all-accounts --json-only --no-color`, join CLI e-mails to managed accounts, use `providerAccountID` as `AccountID`, clamp usage to `0...100`, discard non-available credits, and sort credits by expiry. On CLI failure it decodes the snapshot file through the same normalized initializer. If neither source yields a complete account, throw `CodexBarDataError.noValidAccounts`.

- [ ] **Step 5: Run focused and full tests**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/CodexBarDataSourceTests`

Expected: `** TEST SUCCEEDED **` with two accounts and no `auth.json` access.

- [ ] **Step 6: Commit the adapter**

```bash
git add BankedResetPlanner/Data BankedResetPlannerTests/CodexBarDataSourceTests.swift BankedResetPlannerTests/Fixtures BankedResetPlanner.xcodeproj
git commit -m "feat: read CodexBar account data"
```

### Task 4: Stream history and infer daily demand

**Files:**
- Create: `BankedResetPlanner/Data/UsageHistoryReader.swift`
- Create: `BankedResetPlanner/Planning/UsageHistoryAnalyzer.swift`
- Create: `BankedResetPlannerTests/Fixtures/usage-history.jsonl`
- Create: `BankedResetPlannerTests/UsageHistoryAnalyzerTests.swift`

- [ ] **Step 1: Add JSONL covering two accounts, a reset boundary, and one malformed line**

```jsonl
{"accountKey":"codex:v1:provider-account:account-a","provider":"codex","sampledAt":"2026-07-29T08:00:00Z","resetsAt":"2026-08-05T08:00:00Z","usedPercent":10,"windowMinutes":10080}
{"accountKey":"codex:v1:provider-account:account-a","provider":"codex","sampledAt":"2026-07-29T12:00:00Z","resetsAt":"2026-08-05T08:00:00Z","usedPercent":30,"windowMinutes":10080}
{malformed-line}
{"accountKey":"codex:v1:provider-account:account-b","provider":"codex","sampledAt":"2026-07-29T09:00:00Z","resetsAt":"2026-08-05T09:00:00Z","usedPercent":5,"windowMinutes":10080}
{"accountKey":"codex:v1:provider-account:account-b","provider":"codex","sampledAt":"2026-07-29T13:00:00Z","resetsAt":"2026-08-05T09:00:00Z","usedPercent":30,"windowMinutes":10080}
{"accountKey":"codex:v1:provider-account:account-a","provider":"codex","sampledAt":"2026-08-05T08:01:00Z","resetsAt":"2026-08-12T08:00:00Z","usedPercent":0,"windowMinutes":10080}
```

- [ ] **Step 2: Write failing tests for resets, malformed lines, and simultaneous use**

```swift
func testAnalyzerCountsOnlyPositiveDeltasWithinAWindow() throws {
    let result = analyzer.analyze(samples: samplesAcrossReset, now: now, calendar: stockholm)
    XCTAssertEqual(result.observations.reduce(0) { $0 + $1.consumedPercent }, 45, accuracy: 0.001)
}

func testAnalyzerKeepsTwoAccountsOnTheSameDay() throws {
    let result = analyzer.analyze(samples: parallelSamples, now: now, calendar: stockholm)
    XCTAssertEqual(Set(result.observations.map(\.accountID)), Set([AccountID(providerAccountID: "account-a"), AccountID(providerAccountID: "account-b")]))
}

func testReaderSkipsMalformedLineAndReportsIt() throws {
    let result = UsageHistoryReader().decode(data: fixtureData)
    XCTAssertEqual(result.samples.count, 4)
    XCTAssertEqual(result.invalidLineNumbers, [3])
}
```

- [ ] **Step 3: Run the tests to verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/UsageHistoryAnalyzerTests`

Expected: FAIL because reader and analyzer types are undefined.

- [ ] **Step 4: Implement line decoding and account-key normalization**

```swift
struct HistoryReadResult: Sendable { let samples: [UsageSample]; let invalidLineNumbers: [Int] }

private struct HistoryDTO: Decodable {
    let accountKey: String
    let provider: String
    let sampledAt: Date
    let resetsAt: Date
    let usedPercent: Double
    let windowMinutes: Int
    func normalized() throws -> UsageSample {
        let prefix = "codex:v1:provider-account:"
        guard provider == "codex", accountKey.hasPrefix(prefix) else { throw HistoryError.unsupportedAccountKey }
        return UsageSample(accountID: AccountID(providerAccountID: String(accountKey.dropFirst(prefix.count))), sampledAt: sampledAt, resetsAt: resetsAt, usedPercent: usedPercent, windowMinutes: windowMinutes)
    }
}
private enum HistoryError: Error { case unsupportedAccountKey }

struct UsageHistoryReader: Sendable {
    func decode(data: Data) -> HistoryReadResult {
        var samples: [UsageSample] = []; var invalid: [Int] = []
        for (offset, line) in data.split(separator: 0x0A).enumerated() where !line.isEmpty {
            do { samples.append(try JSONDecoder.codex.decode(HistoryDTO.self, from: Data(line)).normalized()) }
            catch { invalid.append(offset + 1) }
        }
        return HistoryReadResult(samples: samples.sorted { $0.sampledAt < $1.sampledAt }, invalidLineNumbers: invalid)
    }
}
```

Normalize `codex:v1:provider-account:<id>` by removing only that exact prefix. Reject other provider prefixes instead of guessing identity.

- [ ] **Step 5: Implement delta analysis and the weighted forecast**

Group samples by account, compare consecutive samples, and count a delta only when `resetsAt` and `windowMinutes` match and the delta is positive. Aggregate by `LocalDay`. For the most recent 14 sampled days, compute weights with `pow(0.5, ageInDays / 7.0)` and return `sum(demand * weight) / sum(weight)`. Use `.normal` confidence with at least three sampled days and `.low` otherwise.

- [ ] **Step 6: Run tests and commit**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/UsageHistoryAnalyzerTests`

Expected: `** TEST SUCCEEDED **`; malformed line 3 is reported and both accounts remain on the same day.

```bash
git add BankedResetPlanner/Data/UsageHistoryReader.swift BankedResetPlanner/Planning BankedResetPlannerTests/UsageHistoryAnalyzerTests.swift BankedResetPlannerTests/Fixtures BankedResetPlanner.xcodeproj
git commit -m "feat: infer demand from CodexBar history"
```

### Task 5: Allocate ordinary capacity across accounts in parallel

**Files:**
- Create: `BankedResetPlanner/Planning/PlanningEngine.swift`
- Create: `BankedResetPlannerTests/PlanningEngineTests.swift`

- [ ] **Step 1: Write failing tests for horizon and overlapping allocation**

```swift
func testPlanStartsTodayAndExtendsAtLeastFourWeeks() throws {
    let plan = engine.makePlan(accounts: accounts, history: [], forecast: .init(dailyPercent: 60, confidence: .normal), overrides: [], now: now, calendar: stockholm)
    XCTAssertGreaterThanOrEqual(plan.horizonEnd, LocalDay(date: now, calendar: stockholm).adding(days: 27, calendar: stockholm))
}

func testDailyDemandCanUseSeveralAccounts() throws {
    let plan = engine.makePlan(accounts: threeHalfFullAccounts, history: [], forecast: .init(dailyPercent: 120, confidence: .normal), overrides: [], now: now, calendar: stockholm)
    let today = LocalDay(date: now, calendar: stockholm)
    XCTAssertGreaterThan(Set(plan.allocations.filter { $0.day == today && $0.plannedPercent > 0 }.map(\.accountID)).count, 1)
}
```

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlanningEngineTests`

Expected: FAIL because `PlanningEngine` is undefined.

- [ ] **Step 3: Implement deterministic daily water-fill allocation**

Create one mutable state per account with remaining ordinary capacity `100 - usedPercent`. At the start of each simulated day, apply ordinary resets whose exact timestamps fall before the end of that local day. Allocate forecast demand in one-percent quanta to the usable account with the greatest remaining capacity; break ties by `AccountID`. Continue until demand or aggregate capacity reaches zero. Record every account receiving a positive amount as a `DayAllocation`, which naturally creates overlapping calendar lanes.

Generate ordinary-reset `PlanEvent` values with IDs `ordinary-reset:<account-id>:<ISO8601 instant>`. Extend the horizon to `max(today + 27 days, latest credit expiry day + 1 day)`.

- [ ] **Step 4: Run tests and commit**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlanningEngineTests`

Expected: `** TEST SUCCEEDED **`; 120 percent demand creates allocations on at least two accounts.

```bash
git add BankedResetPlanner/Planning/PlanningEngine.swift BankedResetPlannerTests/PlanningEngineTests.swift BankedResetPlanner.xcodeproj
git commit -m "feat: plan parallel account capacity"
```

### Task 6: Add banked-reset priorities and locked overrides

**Files:**
- Modify: `BankedResetPlanner/Planning/PlanningEngine.swift`
- Modify: `BankedResetPlannerTests/PlanningEngineTests.swift`

- [ ] **Step 1: Add failing expiry and override tests**

```swift
func testEarliestExpiringCreditIsRedeemedFirstAfterExhaustion() throws {
    let plan = engine.makePlan(accounts: accountsWithCredits, history: [], forecast: .init(dailyPercent: 180, confidence: .normal), overrides: [], now: now, calendar: stockholm)
    XCTAssertEqual(plan.events.first(where: { $0.kind == .redeemBankedReset })?.creditID, "credit-early")
}

func testLowDemandProducesHonestUnavoidableExpiryWarning() throws {
    let plan = engine.makePlan(accounts: accountsWithCredits, history: [], forecast: .init(dailyPercent: 1, confidence: .normal), overrides: [], now: now, calendar: stockholm)
    XCTAssertTrue(plan.warnings.contains { $0.kind == .unavoidableExpiry })
}

func testLockedOverrideIsPreserved() throws {
    let locked = PlanOverride(id: UUID(), accountID: accounts[0].id, startDay: day, endDay: day.adding(days: 2, calendar: stockholm), dailyPercent: 20, isLocked: true)
    let plan = engine.makePlan(accounts: accounts, history: [], forecast: .init(dailyPercent: 40, confidence: .normal), overrides: [locked], now: now, calendar: stockholm)
    XCTAssertEqual(plan.allocations.filter { $0.accountID == locked.accountID && $0.day >= locked.startDay && $0.day <= locked.endDay }.map(\.plannedPercent), [20, 20, 20])
}
```

- [ ] **Step 2: Run tests and verify the new assertions fail**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlanningEngineTests`

Expected: FAIL on missing credit events, warning, and override behavior.

- [ ] **Step 3: Implement lexicographic credit scheduling**

Before ordinary water-fill scoring, sort available credits by expiry and give their account an urgency score equal to remaining capacity plus `100 * creditsExpiringByDay`. Allocate demand to the earliest-expiring reachable credit first. When that account reaches zero capacity, emit a redemption event, restore 100 capacity, and remove exactly that credit. Never redeem while capacity is positive. At the end of the horizon, emit one `.unavoidableExpiry` warning for each unconsumed credit whose expiry lies within the horizon.

- [ ] **Step 4: Apply locked overrides before free allocation**

For each day, reserve valid locked percentages first. Subtract them from both daily demand and account capacity. If an override requests more than available capacity or lies outside the account's valid span, emit `.invalidOverride`, keep the visible requested allocation, and do not silently move it. Unlocked overrides are preferences: score that account first while the date range is active, but allow redistribution.

- [ ] **Step 5: Run focused and full planning tests, then commit**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlanningEngineTests`

Expected: `** TEST SUCCEEDED **` and earliest expiry wins.

```bash
git add BankedResetPlanner/Planning/PlanningEngine.swift BankedResetPlannerTests/PlanningEngineTests.swift
git commit -m "feat: schedule banked resets and overrides"
```

### Task 7: Persist aliases, overrides, and the last valid plan atomically

**Files:**
- Create: `BankedResetPlanner/Data/PlannerStore.swift`
- Create: `BankedResetPlannerTests/PlannerStoreTests.swift`

- [ ] **Step 1: Write failing round-trip, migration, and privacy tests**

```swift
func testRoundTripsAliasesOverridesAndCachedPlan() async throws {
    try await store.save(.init(version: 1, aliases: [accountID: "Jobb"], overrides: [locked], cachedPlan: plan, deliveredNotificationIDs: []))
    XCTAssertEqual(try await store.load().aliases[accountID], "Jobb")
    XCTAssertEqual(try await store.load().overrides, [locked])
}

func testStoredJSONDoesNotContainEmail() async throws {
    try await store.save(state)
    XCTAssertFalse(String(decoding: try Data(contentsOf: stateURL), as: UTF8.self).contains("@example.test"))
}
```

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlannerStoreTests`

Expected: FAIL because `PlannerStore` is undefined.

- [ ] **Step 3: Implement versioned atomic JSON state**

```swift
struct PlannerState: Codable, Sendable {
    let version: Int
    var aliases: [AccountID: String]
    var overrides: [PlanOverride]
    var cachedPlan: ResetPlan?
    var deliveredNotificationIDs: Set<String>
}

actor PlannerStore {
    let url: URL
    init(url: URL) { self.url = url }
    func load() throws -> PlannerState {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return PlannerState(version: 1, aliases: [:], overrides: [], cachedPlan: nil, deliveredNotificationIDs: [])
        }
        let state = try JSONDecoder.codex.decode(PlannerState.self, from: Data(contentsOf: url))
        guard state.version == 1 else { throw PlannerStoreError.unsupportedVersion(state.version) }
        return state
    }
    func save(_ state: PlannerState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder.codex.encode(state).write(to: url, options: .atomic)
    }
}
```

- [ ] **Step 4: Run tests and commit**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlannerStoreTests`

Expected: `** TEST SUCCEEDED **`; stored JSON contains `Jobb` but no e-mail address.

```bash
git add BankedResetPlanner/Data/PlannerStore.swift BankedResetPlannerTests/PlannerStoreTests.swift BankedResetPlanner.xcodeproj
git commit -m "feat: persist planner state"
```

### Task 8: Coordinate live refresh and stale fallback

**Files:**
- Create: `BankedResetPlanner/Refresh/RefreshCoordinator.swift`
- Create: `BankedResetPlannerTests/RefreshCoordinatorTests.swift`

- [ ] **Step 1: Write failing tests for live success and cached fallback**

```swift
func testRefreshPublishesOneCoherentLivePlan() async throws {
    let result = await coordinator.refresh(reason: .manual)
    XCTAssertFalse(result.isStale)
    XCTAssertEqual(result.accounts.count, 3)
    XCTAssertNotNil(result.plan)
}

func testRefreshKeepsCachedPlanWhenEverySourceFails() async throws {
    let result = await failingCoordinator.refresh(reason: .periodic)
    XCTAssertTrue(result.isStale)
    XCTAssertEqual(result.plan, cachedPlan)
    XCTAssertNotNil(result.errorMessage)
}
```

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/RefreshCoordinatorTests`

Expected: FAIL because coordinator types are undefined.

- [ ] **Step 3: Implement actor-isolated refresh state**

```swift
struct RefreshResult: Sendable {
    let accounts: [AccountSnapshot]; let plan: ResetPlan?; let refreshedAt: Date?
    let isStale: Bool; let errorMessage: String?
}
enum RefreshReason: Sendable { case launch, fileChange, periodic, manual }

actor RefreshCoordinator {
    private var active = false
    private var pending = false
    private var lastResult: RefreshResult
    init(initialResult: RefreshResult) { lastResult = initialResult }
    func refresh(reason: RefreshReason) async -> RefreshResult {
        if active { pending = true; return lastResult }
        active = true
        var nextReason = reason
        repeat {
            pending = false
            lastResult = await performRefresh(reason: nextReason)
            nextReason = .fileChange
        } while pending
        active = false
        return lastResult
    }
}
```

`performRefresh` must load cached state, read local history, request live accounts with a ten-second timeout, analyze and plan off the main actor, save only a complete valid result, and otherwise return the cached plan as stale. Add a `DispatchSourceFileSystemObject` watcher for snapshot and history paths with a 500 ms debounce plus a five-minute `ContinuousClock` loop.

- [ ] **Step 4: Run tests and commit**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/RefreshCoordinatorTests`

Expected: `** TEST SUCCEEDED **`; failure preserves the exact cached plan.

```bash
git add BankedResetPlanner/Refresh BankedResetPlannerTests/RefreshCoordinatorTests.swift BankedResetPlanner.xcodeproj
git commit -m "feat: coordinate planner refreshes"
```

### Task 9: Schedule actionable, deduplicated notifications

**Files:**
- Create: `BankedResetPlanner/Notifications/NotificationCoordinator.swift`
- Create: `BankedResetPlannerTests/NotificationCoordinatorTests.swift`

- [ ] **Step 1: Write failing tests for aliases and deduplication**

```swift
func testSchedulesCustomNameWithoutEmail() async throws {
    await coordinator.sync(plan: plan, aliases: [accountID: "Jobb"], now: now)
    XCTAssertTrue(fake.requests.contains { $0.title.contains("Jobb") })
    XCTAssertFalse(fake.requests.contains { $0.title.contains("@") || $0.body.contains("@") })
}

func testSecondSyncDoesNotDuplicateStableEventIDs() async throws {
    await coordinator.sync(plan: plan, aliases: [:], now: now)
    await coordinator.sync(plan: plan, aliases: [:], now: now)
    XCTAssertEqual(Set(fake.requests.map(\.identifier)).count, fake.requests.count)
}
```

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/NotificationCoordinatorTests`

Expected: FAIL because notification abstractions are undefined.

- [ ] **Step 3: Implement notification scheduling**

Define `NotificationScheduling` over `UNUserNotificationCenter` so tests use a fake. Translate plan events into requests with identifiers equal to event IDs, local-calendar triggers, alias-first titles, and `userInfo` containing only account ID and local day. Remove pending planner IDs no longer present before adding the new set. Request authorization once; denial updates settings health but does not fail planning.

- [ ] **Step 4: Run tests and commit**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/NotificationCoordinatorTests`

Expected: `** TEST SUCCEEDED **`; notification text contains aliases and never e-mails.

```bash
git add BankedResetPlanner/Notifications BankedResetPlannerTests/NotificationCoordinatorTests.swift BankedResetPlanner.xcodeproj
git commit -m "feat: notify about planned reset actions"
```

### Task 10: Build the observable app model and rolling parallel calendar

**Files:**
- Create: `BankedResetPlanner/App/AppModel.swift`
- Modify: `BankedResetPlanner/App/BankedResetPlannerApp.swift`
- Create: `BankedResetPlanner/UI/PlannerPopoverView.swift`
- Create: `BankedResetPlanner/UI/RollingCalendarView.swift`
- Create: `BankedResetPlanner/UI/WeekRowView.swift`
- Create: `BankedResetPlannerTests/AppModelTests.swift`

- [ ] **Step 1: Write failing view-state tests**

```swift
@MainActor
func testCalendarContainsExactlySevenHistoricalDays() async {
    let model = AppModel.preview(plan: plan, accounts: accounts, now: now, calendar: stockholm)
    XCTAssertEqual(model.calendar.historyDays.count, 7)
    XCTAssertEqual(model.calendar.futureWeeks.first?.days.first, LocalDay(date: now, calendar: stockholm))
}

@MainActor
func testSameDayExposesAllAllocatedAccounts() async {
    let model = AppModel.preview(plan: parallelPlan, accounts: accounts, now: now, calendar: stockholm)
    XCTAssertEqual(model.calendar.lanes(on: LocalDay(date: now, calendar: stockholm)).count, 3)
}
```

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/AppModelTests`

Expected: FAIL because `AppModel` and calendar view state are undefined.

- [ ] **Step 3: Implement main-actor app and calendar view state**

Create `@Observable @MainActor final class AppModel` with `accounts`, `plan`, `aliases`, `refreshState`, `selectedEvent`, and derived `CalendarViewState`. `CalendarViewState` must construct one history week from `today - 7 ... today - 1` and contiguous future weeks beginning on `today`, continuing through `plan.horizonEnd`.

- [ ] **Step 4: Implement the popover and parallel lanes**

`PlannerPopoverView` uses a fixed minimum size of 760 by 620 points, a compact status header, `ScrollView`, and `RollingCalendarView`. Each `WeekRowView` renders seven date columns and one horizontal lane per account. A lane draws separate shapes for historical use, available capacity, and planned allocation; overlapping accounts remain on distinct vertical lanes. Reset and expiry events render below account lanes. Every visual state has text or an SF Symbol in addition to color.

Replace the app entry point with:

```swift
@main
struct BankedResetPlannerApp: App {
    @State private var model = AppModel.live()
    var body: some Scene {
        MenuBarExtra { PlannerPopoverView(model: model) } label: {
            Label(model.menuBarTitle, systemImage: model.menuBarSymbol)
                .accessibilityLabel(model.menuBarAccessibilityLabel)
        }
        .menuBarExtraStyle(.window)
    }
}
```

- [ ] **Step 5: Run model tests and build**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/AppModelTests && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' build`

Expected: `** TEST SUCCEEDED **` and `** BUILD SUCCEEDED **`.

- [ ] **Step 6: Commit the primary UI**

```bash
git add BankedResetPlanner/App BankedResetPlanner/UI BankedResetPlannerTests/AppModelTests.swift BankedResetPlanner.xcodeproj
git commit -m "feat: show rolling parallel reset calendar"
```

### Task 11: Add custom names, plan inspection, and manual locks

**Files:**
- Create: `BankedResetPlanner/UI/PlanInspectorView.swift`
- Create: `BankedResetPlanner/UI/SettingsView.swift`
- Modify: `BankedResetPlanner/UI/PlannerPopoverView.swift`
- Modify: `BankedResetPlanner/UI/WeekRowView.swift`
- Modify: `BankedResetPlanner/App/AppModel.swift`
- Modify: `BankedResetPlanner/App/BankedResetPlannerApp.swift`
- Create: `BankedResetPlannerTests/PlannerInteractionTests.swift`

- [ ] **Step 1: Write failing alias and lock interaction tests**

```swift
@MainActor
func testAliasAppearsEverywhereButEmailOnlyInSettings() async throws {
    model.rename(accountID, to: "Reserv")
    XCTAssertEqual(model.displayName(for: accountID), "Reserv")
    XCTAssertFalse(model.calendar.accessibilityText.contains("@example.test"))
    XCTAssertTrue(model.settingsRows.first!.email.contains("@example.test"))
}

@MainActor
func testLockedEditPersistsAndReplans() async throws {
    model.saveOverride(accountID: accountID, start: start, end: end, dailyPercent: 25, locked: true)
    XCTAssertEqual(model.plan?.allocations.first { $0.accountID == accountID && $0.day == start }?.plannedPercent, 25)
    XCTAssertEqual(try await store.load().overrides.count, 1)
}
```

- [ ] **Step 2: Run tests and verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlannerInteractionTests`

Expected: FAIL because editing APIs and views are missing.

- [ ] **Step 3: Implement alias editing and Settings**

Render every discovered account with an editable custom name and read-only e-mail. Trim whitespace; an empty custom name removes the alias and restores the CodexBar workspace label. Persist after each committed edit, then resync notification content. Settings also show CLI path, last successful refresh, forecast confidence, notification authorization, and partial/stale account errors.

Add `Settings { SettingsView(model: model) }` to `BankedResetPlannerApp.body` after the `MenuBarExtra` scene.

- [ ] **Step 4: Implement inspector and override editing**

Selecting a future lane presents `PlanInspectorView` with account name, dates, planned percent, available percent, reset rationale, confidence, start and end date pickers, percent stepper, and a Lock toggle. Disable dates outside today through horizon. `Save` calls `AppModel.saveOverride`, persists, replans, and reschedules notifications. Conflicts remain visible with `.overrideConflict` and an Unlock action.

- [ ] **Step 5: Run tests and commit**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerTests/PlannerInteractionTests`

Expected: `** TEST SUCCEEDED **`; custom name is visible and the locked 25 percent allocation survives reload.

```bash
git add BankedResetPlanner/App/AppModel.swift BankedResetPlanner/UI BankedResetPlannerTests/PlannerInteractionTests.swift BankedResetPlanner.xcodeproj
git commit -m "feat: customize accounts and lock plan periods"
```

### Task 12: Finish stale states, accessibility, packaging, and live verification

**Files:**
- Modify: `BankedResetPlanner/UI/PlannerPopoverView.swift`
- Modify: `BankedResetPlanner/UI/RollingCalendarView.swift`
- Create: `BankedResetPlannerUITests/PlannerUITests.swift`
- Create: `README.md`

- [ ] **Step 1: Add failing UI smoke tests with deterministic launch fixtures**

```swift
import XCTest

final class PlannerUITests: XCTestCase {
    func testCalendarShowsHistoryTodayAndParallelAccounts() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-test-fixture", "parallel"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Historik · senaste 7 dagarna"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["I dag"].exists)
        XCTAssertEqual(app.otherElements.matching(identifier: "account-lane-today").count, 3)
    }

    func testStaleStateIncludesTimestampAndReason() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-test-fixture", "stale"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Inaktuell data"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'CLI kunde inte nås'")).firstMatch.exists)
    }
}
```

- [ ] **Step 2: Run UI tests and verify failure**

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test -only-testing:BankedResetPlannerUITests`

Expected: FAIL because deterministic launch fixtures and identifiers are missing.

- [ ] **Step 3: Add deterministic UI launch state and final accessibility labels**

When `--ui-testing` is present, expose `PlannerPopoverView` in a normal `WindowGroup` so XCUITest can inspect it without interacting with the system menu bar. When `--ui-test-fixture parallel` is present, construct a fixed three-account plan entirely in memory. When `stale` is present, use the same plan with a stale timestamp and reason. Add stable identifiers from the tests, keyboard focus order, VoiceOver descriptions containing account name/date/state, and reduced-motion behavior. Do not put e-mail addresses in calendar accessibility text.

- [ ] **Step 4: Document build and privacy boundaries**

`README.md` must include:

````markdown
# Banked Reset Planner

Native macOS menu bar planning for ordinary and banked Codex resets across CodexBar accounts.

## Build

```bash
xcodegen generate
xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' test
open BankedResetPlanner.xcodeproj
```

## Data access

The app reads CodexBar's usage CLI, account snapshots, managed-account identity, and usage history. It never reads `auth.json`, never switches accounts, and never redeems resets.
````

- [ ] **Step 5: Run all automated gates**

Run: `xcodegen generate && xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -destination 'platform=macOS' clean test`

Expected: `** TEST SUCCEEDED **` with unit, integration, and UI suites passing.

Run: `xcodebuild -project BankedResetPlanner.xcodeproj -scheme BankedResetPlanner -configuration Release -destination 'platform=macOS' -derivedDataPath .build/DerivedData build`

Expected: `** BUILD SUCCEEDED **` and `.build/DerivedData/Build/Products/Release/BankedResetPlanner.app` exists.

- [ ] **Step 6: Perform read-only live acceptance against CodexBar**

Launch the Release app. Verify all configured accounts appear; set custom aliases; compare current percentages, ordinary reset times, credit counts, and every expiry against `CodexBarCLI usage --provider codex --all-accounts --json-only`. Confirm one historical row, overlapping future lanes, persistence after relaunch, and a test notification. Quit CodexBar or temporarily select a missing CLI path through the debug launch argument and confirm the cached plan becomes `Inaktuell` with a reason. Inspect unified logs and confirm no e-mail or token content appears. Do not redeem a credit or switch an account.

- [ ] **Step 7: Commit the verified release candidate**

```bash
git add BankedResetPlanner BankedResetPlannerUITests README.md BankedResetPlanner.xcodeproj
git commit -m "test: verify reset planner app"
git status --short --branch
```

Expected: clean `main` worktree after the commit.
