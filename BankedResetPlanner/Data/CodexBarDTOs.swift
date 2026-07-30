import Foundation

struct CLIAccountDTO: Decodable {
    let account: String
    let provider: String
    let usage: UsageDTO
}

struct UsageDTO: Decodable {
    let accountEmail: String
    let updatedAt: Date
    let dataConfidence: String
    let secondary: WindowDTO
    let codexResetCredits: ResetCreditsDTO
}

struct WindowDTO: Decodable { let resetsAt: Date; let usedPercent: Double; let windowMinutes: Int }
struct ResetCreditsDTO: Decodable { let availableCount: Int; let credits: [ResetCreditDTO] }
struct ResetCreditDTO: Decodable {
    let id: String
    let expiresAt: Date
    let grantedAt: Date?
    let status: String
    enum CodingKeys: String, CodingKey { case id, status; case expiresAt = "expires_at"; case grantedAt = "granted_at" }
}
struct ManagedAccountsFileDTO: Decodable { let accounts: [ManagedAccountDTO] }
struct ManagedAccountDTO: Decodable { let email: String; let providerAccountID: String; let workspaceLabel: String? }
