import SwiftUI

struct RollingCalendarView: View {
    @Bindable var model: AppModel
    let plan: ResetPlan
    var futureDays: [LocalDay] { var days: [LocalDay] = []; var day = LocalDay(date: model.now, calendar: model.calendar); while day <= plan.horizonEnd { days.append(day); day = day.adding(days: 1, calendar: model.calendar) }; return days }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Historik · senaste 7 dagarna").font(.caption).foregroundStyle(.secondary)
                WeekRowView(days: model.historyDays, model: model, historical: true)
                Label("I dag · planen börjar här", systemImage: "arrow.down").font(.caption.bold()).foregroundStyle(.green)
                ForEach(Array(stride(from: 0, to: futureDays.count, by: 7)), id: \.self) { start in WeekRowView(days: Array(futureDays[start..<min(start + 7, futureDays.count)]), model: model, historical: false) }
            }.padding()
        }
    }
}
