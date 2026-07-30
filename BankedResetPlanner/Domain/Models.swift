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
    static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }
}

enum ForecastConfidence: String, Codable, Sendable { case exact, normal, low }
enum PlanEventKind: String, Codable, Sendable { case ordinaryReset, redeemBankedReset, creditExpiry, overrideConflict }
enum PlanWarningKind: String, Codable, Sendable { case unavoidableExpiry, unmetDemand, staleData, invalidOverride }

struct ResetCredit: Codable, Hashable, Sendable { let id: String; let expiresAt: Date; let grantedAt: Date? }
struct AccountSnapshot: Codable, Hashable, Sendable {
    let id: AccountID
    let sourceLabel: String
    let email: String?
    let usedPercent: Double
    let ordinaryResetsAt: Date
    let windowMinutes: Int
    let resetCredits: [ResetCredit]
    let updatedAt: Date
    let confidence: ForecastConfidence
}
struct UsageSample: Codable, Hashable, Sendable {
    let accountID: AccountID
    let sampledAt: Date
    let resetsAt: Date
    let usedPercent: Double
    let windowMinutes: Int
}
struct DailyObservation: Codable, Hashable, Sendable { let day: LocalDay; let accountID: AccountID; let consumedPercent: Double }
struct DemandForecast: Codable, Hashable, Sendable { let dailyPercent: Double; let confidence: ForecastConfidence }
struct DayAllocation: Codable, Hashable, Identifiable, Sendable {
    var id: String { "\(accountID.rawValue):\(day.year)-\(day.month)-\(day.day)" }
    let day: LocalDay; let accountID: AccountID; let plannedPercent: Double; let availablePercent: Double
}
struct PlanEvent: Codable, Hashable, Identifiable, Sendable { let id: String; let day: LocalDay; let instant: Date; let accountID: AccountID; let kind: PlanEventKind; let creditID: String? }
struct PlanWarning: Codable, Hashable, Identifiable, Sendable { let id: String; let day: LocalDay; let accountID: AccountID?; let kind: PlanWarningKind; let message: String }
struct PlanOverride: Codable, Hashable, Identifiable, Sendable { let id: UUID; let accountID: AccountID; let startDay: LocalDay; let endDay: LocalDay; let dailyPercent: Double; let isLocked: Bool }
struct ResetPlan: Codable, Hashable, Sendable {
    let generatedAt: Date
    let horizonEnd: LocalDay
    let history: [DailyObservation]
    let allocations: [DayAllocation]
    let events: [PlanEvent]
    let warnings: [PlanWarning]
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
