import Foundation

struct PlanningEngine: Sendable {
    private struct State {
        let account: AccountSnapshot
        var remaining: Double
        var nextReset: Date
        var credits: [ResetCredit]
    }

    func makePlan(accounts: [AccountSnapshot], history: [DailyObservation], forecast: DemandForecast, overrides: [PlanOverride], now: Date, calendar: Calendar) -> ResetPlan {
        let today = LocalDay(date: now, calendar: calendar)
        let latestExpiry = accounts.flatMap(\.resetCredits).map { LocalDay(date: $0.expiresAt, calendar: calendar).adding(days: 1, calendar: calendar) }.max()
        let horizon = max(today.adding(days: 27, calendar: calendar), latestExpiry ?? today)
        var states = accounts.sorted { $0.id < $1.id }.map { State(account: $0, remaining: 100 - $0.usedPercent, nextReset: $0.ordinaryResetsAt, credits: $0.resetCredits.sorted { $0.expiresAt < $1.expiresAt }) }
        var allocations: [DayAllocation] = [], events: [PlanEvent] = [], warnings: [PlanWarning] = []
        var day = today
        while day <= horizon {
            let dayEnd = day.adding(days: 1, calendar: calendar).start(in: calendar)
            for index in states.indices {
                while states[index].nextReset < dayEnd {
                    let instant = states[index].nextReset
                    states[index].remaining = 100
                    events.append(.init(id: "ordinary-reset:\(states[index].account.id.rawValue):\(instant.timeIntervalSince1970)", day: LocalDay(date: instant, calendar: calendar), instant: instant, accountID: states[index].account.id, kind: .ordinaryReset, creditID: nil))
                    states[index].nextReset = instant.addingTimeInterval(TimeInterval(states[index].account.windowMinutes * 60))
                }
            }
            var demand = forecast.dailyPercent
            for override in overrides where override.isLocked && day >= override.startDay && day <= override.endDay {
                guard let index = states.firstIndex(where: { $0.account.id == override.accountID }) else { continue }
                let amount = min(override.dailyPercent, states[index].remaining)
                allocations.append(.init(day: day, accountID: override.accountID, plannedPercent: override.dailyPercent, availablePercent: states[index].remaining))
                states[index].remaining -= amount; demand = max(0, demand - amount)
                if amount < override.dailyPercent { warnings.append(.init(id: "override:\(override.id):\(day)", day: day, accountID: override.accountID, kind: .invalidOverride, message: "Låst användning överskrider tillgänglig kapacitet")) }
            }
            while demand > 0.0001 {
                let candidates = states.indices.filter { states[$0].remaining > 0 }.sorted {
                    let le = states[$0].credits.first?.expiresAt ?? .distantFuture, re = states[$1].credits.first?.expiresAt ?? .distantFuture
                    if le != re { return le < re }
                    if states[$0].remaining != states[$1].remaining { return states[$0].remaining > states[$1].remaining }
                    return states[$0].account.id < states[$1].account.id
                }
                guard let index = candidates.first else { break }
                let amount = min(demand, states[index].remaining)
                allocations.append(.init(day: day, accountID: states[index].account.id, plannedPercent: amount, availablePercent: states[index].remaining))
                states[index].remaining -= amount; demand -= amount
                if states[index].remaining <= 0, let credit = states[index].credits.first, credit.expiresAt >= day.start(in: calendar) {
                    states[index].credits.removeFirst(); states[index].remaining = 100
                    let instant = max(now, day.start(in: calendar).addingTimeInterval(9 * 3600))
                    events.append(.init(id: "redeem:\(credit.id)", day: day, instant: instant, accountID: states[index].account.id, kind: .redeemBankedReset, creditID: credit.id))
                }
            }
            if demand > 0 { warnings.append(.init(id: "demand:\(day)", day: day, accountID: nil, kind: .unmetDemand, message: "Prognosen överstiger tillgänglig kapacitet")) }
            day = day.adding(days: 1, calendar: calendar)
        }
        for state in states { for credit in state.credits where credit.expiresAt <= horizon.adding(days: 1, calendar: calendar).start(in: calendar) { let expiryDay = LocalDay(date: credit.expiresAt, calendar: calendar); events.append(.init(id: "expiry:\(credit.id)", day: expiryDay, instant: credit.expiresAt, accountID: state.account.id, kind: .creditExpiry, creditID: credit.id)); warnings.append(.init(id: "unavoidable:\(credit.id)", day: expiryDay, accountID: state.account.id, kind: .unavoidableExpiry, message: "Reset riskerar att löpa ut oanvänd")) } }
        return ResetPlan(generatedAt: now, horizonEnd: horizon, history: history, allocations: allocations, events: events, warnings: warnings)
    }
}
