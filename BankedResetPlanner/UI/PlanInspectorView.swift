import SwiftUI

struct PlanInspectorView: View {
    @Bindable var model: AppModel
    let allocation: DayAllocation
    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var end: Date
    @State private var percent: Double
    @State private var locked = true

    init(model: AppModel, allocation: DayAllocation) {
        self.model = model; self.allocation = allocation
        _start = State(initialValue: allocation.day.start(in: model.calendar)); _end = State(initialValue: allocation.day.start(in: model.calendar)); _percent = State(initialValue: allocation.plannedPercent)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(model.displayName(for: allocation.accountID)).font(.title2.bold())
            DatePicker("Start", selection: $start, displayedComponents: .date)
            DatePicker("Slut", selection: $end, in: start..., displayedComponents: .date)
            Stepper("Planerad användning: \(Int(percent))%", value: $percent, in: 1...100)
            Toggle("Lås perioden", isOn: $locked)
            HStack { Spacer(); Button("Avbryt") { dismiss() }; Button("Spara") { model.saveOverride(.init(id: UUID(), accountID: allocation.accountID, startDay: LocalDay(date: start, calendar: model.calendar), endDay: LocalDay(date: end, calendar: model.calendar), dailyPercent: percent, isLocked: locked)); dismiss() }.keyboardShortcut(.defaultAction) }
        }.padding().frame(width: 380)
    }
}
