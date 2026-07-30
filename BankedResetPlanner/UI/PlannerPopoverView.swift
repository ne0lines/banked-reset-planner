import SwiftUI

struct PlannerPopoverView: View {
    @Bindable var model: AppModel
    var body: some View {
        VStack(spacing: 0) {
            HStack { Text("Reset Planner").font(.headline); Spacer(); if model.isRefreshing { ProgressView().controlSize(.small) }; Button { Task { await model.refresh() } } label: { Image(systemName: "arrow.clockwise") }.buttonStyle(.plain) }.padding()
            if model.isStale { Label("Inaktuell data", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).padding(.horizontal) }
            if let plan = model.plan { RollingCalendarView(model: model, plan: plan) } else { ContentUnavailableView("Ingen plan ännu", systemImage: "calendar", description: Text(model.errorMessage ?? "Hämtar data från CodexBar")) }
        }
        .frame(minWidth: 760, minHeight: 620)
        .task {
            await model.refresh()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(300))
                guard !Task.isCancelled else { return }
                await model.refresh()
            }
        }
        .sheet(item: $model.selectedAllocation) { PlanInspectorView(model: model, allocation: $0) }
    }
}
