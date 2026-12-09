import Foundation

struct MailAddress: Codable, Hashable {
    var name: String?
    var address: String

    var displayName: String {
        if let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        return address
    }

    var initials: String {
        let source = displayName
        let parts = source.split(whereSeparator: { $0 == " " || $0 == "." || $0 == "@" || $0 == "_" || $0 == "-" })
        if parts.count >= 2 {
            let first = parts[0].prefix(1)
            let second = parts[1].prefix(1)
            return "\(first)\(second)".uppercased()
        }
        return String(source.prefix(2)).uppercased()
    }
}

struct MailAttachment: Identifiable, Codable, Hashable {
    var id: String
    var filename: String
    var contentType: String
    var size: Int
    var downloadURL: String?

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }
}

enum MailFolderKind: String, Codable, CaseIterable, Identifiable {
    case inbox = "INBOX"
    case unread = "Unread"
    case sent = "Sent"
    case archive = "Archive"
    case trash = "Trash"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .inbox: return "tray"
        case .unread: return "envelope.badge"
        case .sent: return "paperplane"
        case .archive: return "archivebox"
        case .trash: return "trash"
        }
    }
}

struct MailMessage: Identifiable, Codable, Hashable {
    var id: String
    var accountID: UUID
    var folder: String
    var messageIDHeader: String?
    var from: MailAddress
    var to: [MailAddress]
    var cc: [MailAddress]
    var subject: String
    var intro: String
    var textBody: String?
    var htmlBody: String?
    var rawSource: String?
    var seen: Bool
    var hasAttachments: Bool
    var attachments: [MailAttachment]
    var size: Int
    var receivedAt: Date
    var isDetailLoaded: Bool

    init(
        id: String,
        accountID: UUID,
        folder: String = "INBOX",
        messageIDHeader: String? = nil,
        from: MailAddress,
        to: [MailAddress] = [],
        cc: [MailAddress] = [],
        subject: String,
        intro: String = "",
        textBody: String? = nil,
        htmlBody: String? = nil,
        rawSource: String? = nil,
        seen: Bool = false,
        hasAttachments: Bool = false,
        attachments: [MailAttachment] = [],
        size: Int = 0,
        receivedAt: Date = Date(),
        isDetailLoaded: Bool = false
    ) {
        self.id = id
        self.accountID = accountID
        self.folder = folder
        self.messageIDHeader = messageIDHeader
        self.from = from
        self.to = to
        self.cc = cc
        self.subject = subject
        self.intro = intro
        self.textBody = textBody
        self.htmlBody = htmlBody
        self.rawSource = rawSource
        self.seen = seen
        self.hasAttachments = hasAttachments
        self.attachments = attachments
        self.size = size
        self.receivedAt = receivedAt
        self.isDetailLoaded = isDetailLoaded
    }
}
