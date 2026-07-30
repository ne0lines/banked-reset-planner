import Foundation

struct UsageAnalysis: Sendable {
    let observations: [DailyObservation]
    let forecast: DemandForecast
}

struct UsageHistoryAnalyzer: Sendable {
    func analyze(samples: [UsageSample], now: Date, calendar: Calendar) -> UsageAnalysis {
        var totals: [LocalDay: [AccountID: Double]] = [:]
        for group in Dictionary(grouping: samples, by: \UsageSample.accountID).values {
            let sorted = group.sorted { $0.sampledAt < $1.sampledAt }
            for pair in zip(sorted, sorted.dropFirst()) where pair.0.resetsAt == pair.1.resetsAt && pair.0.windowMinutes == pair.1.windowMinutes {
                let delta = pair.1.usedPercent - pair.0.usedPercent
                guard delta > 0 else { continue }
                let day = LocalDay(date: pair.1.sampledAt, calendar: calendar)
                totals[day, default: [:]][pair.1.accountID, default: 0] += delta
            }
        }
        let observations = totals.flatMap { day, values in values.map { DailyObservation(day: day, accountID: $0.key, consumedPercent: $0.value) } }.sorted { ($0.day, $0.accountID) < ($1.day, $1.accountID) }
        let daily = totals.mapValues { $0.values.reduce(0, +) }
        let recent = daily.keys.sorted().suffix(14)
        let today = LocalDay(date: now, calendar: calendar)
        let weighted = recent.map { day -> (Double, Double) in
            let age = calendar.dateComponents([.day], from: day.start(in: calendar), to: today.start(in: calendar)).day ?? 0
            let weight = pow(0.5, Double(max(0, age)) / 7)
            return (daily[day] ?? 0, weight)
        }
        let weightSum = weighted.reduce(0) { $0 + $1.1 }
        let demand = weightSum == 0 ? 0 : weighted.reduce(0) { $0 + $1.0 * $1.1 } / weightSum
        return UsageAnalysis(observations: observations, forecast: DemandForecast(dailyPercent: demand, confidence: recent.count >= 3 ? .normal : .low))
    }
}
