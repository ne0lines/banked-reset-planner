import Foundation
import UserNotifications

struct NotificationDraft: Sendable { let id: String; let title: String; let body: String; let date: Date }

struct NotificationCoordinator: Sendable {
    func drafts(events: [PlanEvent], aliases: [AccountID: String]) -> [NotificationDraft] {
        events.filter { $0.kind == .redeemBankedReset || $0.kind == .creditExpiry }.map { event in
            let name = aliases[event.accountID] ?? event.accountID.rawValue
            return event.kind == .redeemBankedReset
                ? NotificationDraft(id: event.id, title: "Använd bankad reset · \(name)", body: "Planerad reset är redo att lösas in.", date: event.instant)
                : NotificationDraft(id: event.id, title: "Reset löper snart ut · \(name)", body: "Kontrollera planen innan reseten förfaller.", date: event.instant.addingTimeInterval(-86_400))
        }
    }

    @MainActor func sync(events: [PlanEvent], aliases: [AccountID: String]) async {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let values = drafts(events: events, aliases: aliases).filter { $0.date > .now }
        center.removePendingNotificationRequests(withIdentifiers: values.map(\.id))
        for value in values {
            let content = UNMutableNotificationContent(); content.title = value.title; content.body = value.body; content.sound = .default
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: value.date)
            try? await center.add(UNNotificationRequest(identifier: value.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)))
        }
    }
}
