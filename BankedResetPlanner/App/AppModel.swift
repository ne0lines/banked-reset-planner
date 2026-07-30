import Foundation
import Observation

@Observable @MainActor
final class AppModel {
    var accounts: [AccountSnapshot]
    var plan: ResetPlan?
    var aliases: [AccountID: String] = [:]
    var overrides: [PlanOverride] = []
    var selectedAllocation: DayAllocation?
    private var forecast = DemandForecast(dailyPercent: 0, confidence: .low)
    var isRefreshing = false
    var isStale = false
    var errorMessage: String?
    let now: Date
    let calendar: Calendar

    init(plan: ResetPlan?, accounts: [AccountSnapshot], now: Date = .now, calendar: Calendar = .current) { self.plan = plan; self.accounts = accounts; self.now = now; self.calendar = calendar }
    static func preview(plan: ResetPlan, accounts: [AccountSnapshot], now: Date, calendar: Calendar) -> AppModel { AppModel(plan: plan, accounts: accounts, now: now, calendar: calendar) }
    static func live() -> AppModel { AppModel(plan: nil, accounts: []) }
    var historyDays: [LocalDay] { (1...7).reversed().map { LocalDay(date: now, calendar: calendar).adding(days: -$0, calendar: calendar) } }
    func allocations(on day: LocalDay) -> [DayAllocation] { plan?.allocations.filter { $0.day == day }.sorted { $0.accountID < $1.accountID } ?? [] }
    func events(on day: LocalDay) -> [PlanEvent] { plan?.events.filter { $0.day == day }.sorted { $0.instant < $1.instant } ?? [] }
    func displayName(for id: AccountID) -> String { aliases[id] ?? accounts.first(where: { $0.id == id })?.sourceLabel ?? id.rawValue }
    func rename(_ id: AccountID, to name: String) {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { aliases.removeValue(forKey: id); UserDefaults.standard.removeObject(forKey: "alias.\(id.rawValue)") }
        else { aliases[id] = value; UserDefaults.standard.set(value, forKey: "alias.\(id.rawValue)") }
    }
    func saveOverride(_ value: PlanOverride) {
        overrides.removeAll { $0.id == value.id || ($0.accountID == value.accountID && $0.startDay == value.startDay) }
        overrides.append(value)
        if let data = try? JSONEncoder.codex.encode(overrides) { UserDefaults.standard.set(data, forKey: "plan.overrides") }
        if let current = plan { plan = PlanningEngine().makePlan(accounts: accounts, history: current.history, forecast: forecast, overrides: overrides, now: .now, calendar: calendar) }
    }
    var menuBarTitle: String { plan?.warnings.contains(where: { $0.kind == .unavoidableExpiry }) == true ? "Reset!" : "Resets" }
    var menuBarSymbol: String { isStale ? "exclamationmark.triangle" : "calendar.badge.clock" }
    func refresh() async {
        isRefreshing = true; defer { isRefreshing = false }
        do {
            let loaded = try await Task.detached { try CodexBarLiveLoader().load() }.value
            let analysis = UsageHistoryAnalyzer().analyze(samples: loaded.1, now: .now, calendar: calendar)
            forecast = analysis.forecast
            accounts = loaded.0
            for account in loaded.0 { if let alias = UserDefaults.standard.string(forKey: "alias.\(account.id.rawValue)") { aliases[account.id] = alias } }
            if let data = UserDefaults.standard.data(forKey: "plan.overrides"), let saved = try? JSONDecoder.codex.decode([PlanOverride].self, from: data) { overrides = saved }
            let newPlan = PlanningEngine().makePlan(accounts: loaded.0, history: analysis.observations, forecast: analysis.forecast, overrides: overrides, now: .now, calendar: calendar)
            plan = newPlan
            await NotificationCoordinator().sync(events: newPlan.events, aliases: aliases)
            isStale = false; errorMessage = nil
        } catch { isStale = plan != nil; errorMessage = error.localizedDescription }
    }
}
