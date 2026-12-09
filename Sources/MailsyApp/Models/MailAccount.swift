import Foundation

enum AccountProviderType: String, Codable, CaseIterable, Identifiable {
    case mailsy = "mailsy"
    case imap = "imap"
    case gmail = "gmail"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mailsy: return "Mailsy (Temp Mail)"
        case .imap: return "IMAP / SMTP"
        case .gmail: return "Gmail"
        }
    }

    var systemImage: String {
        switch self {
        case .mailsy: return "bolt.shield"
        case .imap: return "server.rack"
        case .gmail: return "envelope.badge"
        }
    }
}

enum TransportSecurity: String, Codable, CaseIterable, Identifiable {
    case tls = "SSL/TLS"
    case startTLS = "STARTTLS"
    case none = "None"

    var id: String { rawValue }
}

struct IMAPConfig: Codable, Hashable {
    var host: String
    var port: Int
    var security: TransportSecurity
    var username: String

    static let gmailDefault = IMAPConfig(
        host: "imap.gmail.com",
        port: 993,
        security: .tls,
        username: ""
    )

    static let genericDefault = IMAPConfig(
        host: "",
        port: 993,
        security: .tls,
        username: ""
    )
}

struct SMTPConfig: Codable, Hashable {
    var host: String
    var port: Int
    var security: TransportSecurity
    var username: String

    static let gmailDefault = SMTPConfig(
        host: "smtp.gmail.com",
        port: 465,
        security: .tls,
        username: ""
    )

    static let genericDefault = SMTPConfig(
        host: "",
        port: 587,
        security: .startTLS,
        username: ""
    )
}

enum GmailAuthMethod: String, Codable, CaseIterable, Identifiable {
    case appPassword = "App Password (IMAP)"
    case oauth2 = "OAuth 2.0"

    var id: String { rawValue }
}

struct GmailOAuthConfig: Codable, Hashable {
    var authMethod: GmailAuthMethod = .appPassword
    var clientID: String = ""
    var redirectURI: String = "http://127.0.0.1:8765/callback"
    var scopes: [String] = ["https://mail.google.com/"]
}

struct MailAccount: Identifiable, Codable, Hashable {
    var id: UUID
    var label: String
    var email: String
    var providerType: AccountProviderType
    var createdAt: Date

    // Mailsy / mail.tm specific
    var remoteAccountID: String?
    var apiBaseURL: String?

    // IMAP / SMTP / Gmail config
    var imapConfig: IMAPConfig?
    var smtpConfig: SMTPConfig?
    var gmailOAuthConfig: GmailOAuthConfig?

    var isEnabled: Bool = true

    init(
        id: UUID = UUID(),
        label: String,
        email: String,
        providerType: AccountProviderType,
        createdAt: Date = Date(),
        remoteAccountID: String? = nil,
        apiBaseURL: String? = "https://api.mail.tm",
        imapConfig: IMAPConfig? = nil,
        smtpConfig: SMTPConfig? = nil,
        gmailOAuthConfig: GmailOAuthConfig? = nil,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.label = label
        self.email = email
        self.providerType = providerType
        self.createdAt = createdAt
        self.remoteAccountID = remoteAccountID
        self.apiBaseURL = apiBaseURL
        self.imapConfig = imapConfig
        self.smtpConfig = smtpConfig
        self.gmailOAuthConfig = gmailOAuthConfig
        self.isEnabled = isEnabled
    }
}
