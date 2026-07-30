import Foundation

struct HistoryDTO: Decodable {
    let accountKey: String; let provider: String; let sampledAt: Date; let resetsAt: Date; let usedPercent: Double; let windowMinutes: Int
}

struct UsageHistoryReader: Sendable {
    func decode(_ data: Data) -> [UsageSample] {
        let prefix = "codex:v1:provider-account:"
        return data.split(separator: 10).compactMap { line in
            guard let value = try? JSONDecoder.codex.decode(HistoryDTO.self, from: Data(line)), value.provider == "codex", value.accountKey.hasPrefix(prefix) else { return nil }
            return UsageSample(accountID: .init(providerAccountID: String(value.accountKey.dropFirst(prefix.count))), sampledAt: value.sampledAt, resetsAt: value.resetsAt, usedPercent: value.usedPercent, windowMinutes: value.windowMinutes)
        }
    }
}

struct CodexBarLiveLoader: Sendable {
    func load() throws -> ([AccountSnapshot], [UsageSample]) {
        let support = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/CodexBar")
        let managed = try Data(contentsOf: support.appending(path: "managed-codex-accounts.json"))
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/Applications/CodexBar.app/Contents/Helpers/CodexBarCLI")
        process.arguments = ["usage", "--provider", "codex", "--all-accounts", "--json-only", "--no-color"]
        process.standardOutput = pipe; process.standardError = FileHandle.nullDevice
        try process.run(); process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.fileReadUnknown) }
        let accounts = try CodexBarNormalizer().normalize(cli: pipe.fileHandleForReading.readDataToEndOfFile(), managed: managed)
        let history = (try? Data(contentsOf: support.appending(path: "usage-history.jsonl"))).map { UsageHistoryReader().decode($0) } ?? []
        return (accounts, history)
    }
}
