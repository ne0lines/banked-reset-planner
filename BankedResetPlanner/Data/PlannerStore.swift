import Foundation

struct PlannerState: Codable, Sendable {
    let version: Int
    var aliases: [AccountID: String]
    var overrides: [PlanOverride]
    var cachedPlan: ResetPlan?
    var deliveredNotificationIDs: Set<String>
}

enum PlannerStoreError: Error { case unsupportedVersion(Int) }

actor PlannerStore {
    let url: URL
    init(url: URL) { self.url = url }
    func load() throws -> PlannerState {
        guard FileManager.default.fileExists(atPath: url.path) else { return .init(version: 1, aliases: [:], overrides: [], cachedPlan: nil, deliveredNotificationIDs: []) }
        let state = try JSONDecoder.codex.decode(PlannerState.self, from: Data(contentsOf: url))
        guard state.version == 1 else { throw PlannerStoreError.unsupportedVersion(state.version) }
        return state
    }
    func save(_ state: PlannerState) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder.codex.encode(state).write(to: url, options: .atomic)
    }
}
