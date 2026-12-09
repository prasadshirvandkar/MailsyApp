import Foundation

enum MailProviderError: LocalizedError {
    case invalidConfiguration(String)
    case authenticationFailed(String)
    case networkError(String)
    case serverError(Int, String)
    case decodingError(String)
    case notImplemented(String)

    var errorDescription: String? {
        switch self {
        case .invalidConfiguration(let msg): return "Configuration error: \(msg)"
        case .authenticationFailed(let msg): return "Authentication failed: \(msg)"
        case .networkError(let msg): return "Network error: \(msg)"
        case .serverError(let code, let msg): return "Server error (\(code)): \(msg)"
        case .decodingError(let msg): return "Decoding error: \(msg)"
        case .notImplemented(let msg): return msg
        }
    }
}

protocol MailProvider {
    func fetchMessages(account: MailAccount, folder: String, page: Int) async throws -> [MailMessage]
    func fetchMessageDetail(account: MailAccount, message: MailMessage) async throws -> MailMessage
    func markAsRead(account: MailAccount, message: MailMessage, seen: Bool) async throws
    func deleteMessage(account: MailAccount, message: MailMessage) async throws
    func fetchRawSource(account: MailAccount, message: MailMessage) async throws -> String
    func testConnection(account: MailAccount) async throws
}
