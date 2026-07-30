import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    var body: some View {
        Form {
            Section("Konton") {
                ForEach(model.accounts, id: \.id) { account in
                    VStack(alignment: .leading) {
                        TextField("Eget namn", text: Binding(get: { model.displayName(for: account.id) }, set: { model.rename(account.id, to: $0) }))
                        if let email = account.email { Text(email).font(.caption).foregroundStyle(.secondary) }
                    }
                }
            }
            Section("Datakälla") { LabeledContent("CodexBar", value: model.isStale ? "Inaktuell" : "Ansluten"); if let error = model.errorMessage { Text(error).font(.caption).foregroundStyle(.orange) } }
        }.formStyle(.grouped).frame(width: 460, height: 360).padding()
    }
}
