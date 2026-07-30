import Foundation

enum CodexBarDataError: Error { case noMatchingAccount(String) }

struct CodexBarNormalizer: Sendable {
    func normalize(cli: Data, managed: Data) throws -> [AccountSnapshot] {
        let live = try JSONDecoder.codex.decode([CLIAccountDTO].self, from: cli)
        let identities = try JSONDecoder.codex.decode(ManagedAccountsFileDTO.self, from: managed).accounts
        return try live.filter { $0.provider == "codex" }.map { item in
            guard let identity = identities.first(where: { $0.email.caseInsensitiveCompare(item.usage.accountEmail) == .orderedSame }) else {
                throw CodexBarDataError.noMatchingAccount(item.usage.accountEmail)
            }
            let credits = item.usage.codexResetCredits.credits
                .filter { $0.status == "available" }
                .map { ResetCredit(id: $0.id, expiresAt: $0.expiresAt, grantedAt: $0.grantedAt) }
                .sorted { $0.expiresAt < $1.expiresAt }
            return AccountSnapshot(
                id: AccountID(providerAccountID: identity.providerAccountID),
                sourceLabel: identity.workspaceLabel ?? item.account,
                email: item.usage.accountEmail,
                usedPercent: min(100, max(0, item.usage.secondary.usedPercent)),
                ordinaryResetsAt: item.usage.secondary.resetsAt,
                windowMinutes: item.usage.secondary.windowMinutes,
                resetCredits: credits,
                updatedAt: item.usage.updatedAt,
                confidence: ForecastConfidence(rawValue: item.usage.dataConfidence) ?? .low
            )
        }.sorted { $0.id < $1.id }
    }
}
