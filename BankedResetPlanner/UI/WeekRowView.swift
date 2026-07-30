import SwiftUI

struct WeekRowView: View {
    let days: [LocalDay]; @Bindable var model: AppModel; let historical: Bool
    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) { ForEach(days, id: \.self) { day in Text(day.start(in: model.calendar), format: .dateTime.weekday(.abbreviated).day()).frame(maxWidth: .infinity).font(.caption2).foregroundStyle(.secondary) } }
            ForEach(model.accounts, id: \.id) { account in
                HStack(spacing: 4) {
                    Text(model.displayName(for: account.id)).frame(width: 70, alignment: .leading).font(.caption2).lineLimit(1)
                    ForEach(days, id: \.self) { day in
                        let amount = historical ? (model.plan?.history.filter { $0.day == day && $0.accountID == account.id }.reduce(0) { $0 + $1.consumedPercent } ?? 0) : (model.allocations(on: day).first(where: { $0.accountID == account.id })?.plannedPercent ?? 0)
                        Button { if !historical, let allocation = model.allocations(on: day).first(where: { $0.accountID == account.id }) { model.selectedAllocation = allocation } } label: { RoundedRectangle(cornerRadius: 4).fill(amount > 0 ? Color.accentColor.opacity(historical ? 0.45 : 0.8) : Color.secondary.opacity(0.08)).overlay(Text(amount > 0 ? "\(Int(amount))%" : "").font(.system(size: 8))) }.buttonStyle(.plain).frame(maxWidth: .infinity, minHeight: 22).disabled(amount == 0).accessibilityLabel("\(model.displayName(for: account.id)), \(Int(amount)) procent")
                    }
                }
            }
        }.padding(8).background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
    }
}
