import Foundation
import Network

/// Native IMAP4rev1 client built on Apple's Network.framework (NWConnection + TLS).
/// Supports generic IMAP servers and Gmail (via App Password or XOAUTH2 token).
final class IMAPProvider: MailProvider {
    static let shared = IMAPProvider()
    private init() {}

    func testConnection(account: MailAccount) async throws {
        let session = try await openAuthenticatedSession(for: account)
        defer { session.close() }
        _ = try await session.sendCommand("NOOP")
        _ = try? await session.sendCommand("LOGOUT")
    }

    func fetchMessages(account: MailAccount, folder: String, page: Int = 1) async throws -> [MailMessage] {
        let session = try await openAuthenticatedSession(for: account)
        defer { session.close() }

        let mailbox = mapFolderName(folder)
        _ = try await session.sendCommand("SELECT \"\(escapeIMAPString(mailbox))\"")

        let searchResp = try await session.sendCommand("UID SEARCH ALL")
        let uids = parseSearchUIDs(searchResp)
        guard !uids.isEmpty else {
            _ = try? await session.sendCommand("LOGOUT")
            return []
        }

        // Paginate from newest to oldest (50 per page)
        let pageSize = 50
        let reversed = Array(uids.reversed())
        let startIdx = max(0, (page - 1) * pageSize)
        guard startIdx < reversed.count else {
            _ = try? await session.sendCommand("LOGOUT")
            return []
        }
        let endIdx = min(reversed.count, startIdx + pageSize)
        let slice = Array(reversed[startIdx..<endIdx])
        let uidSet = slice.joined(separator: ",")

        let fetchResp = try await session.sendCommand(
            "UID FETCH \(uidSet) (UID FLAGS RFC822.SIZE BODY.PEEK[HEADER.FIELDS (FROM TO SUBJECT DATE MESSAGE-ID)])"
        )
        _ = try? await session.sendCommand("LOGOUT")

        return parseFetchHeaders(fetchResp, accountID: account.id, folder: folder)
            .sorted { $0.receivedAt > $1.receivedAt }
    }

    func fetchMessageDetail(account: MailAccount, message: MailMessage) async throws -> MailMessage {
        let session = try await openAuthenticatedSession(for: account)
        defer { session.close() }

        let mailbox = mapFolderName(message.folder)
        _ = try await session.sendCommand("SELECT \"\(escapeIMAPString(mailbox))\"")
        let rawResp = try await session.sendCommand("UID FETCH \(message.id) BODY.PEEK[]")
        _ = try? await session.sendCommand("LOGOUT")

        let rawEmail = extractLiteralBody(from: rawResp) ?? rawResp
        let (textPart, htmlPart) = SimpleMIMEParser.extractBodies(from: rawEmail)

        var updated = message
        updated.rawSource = rawEmail
        updated.textBody = textPart
        updated.htmlBody = htmlPart
        updated.isDetailLoaded = true
        return updated
    }

    func markAsRead(account: MailAccount, message: MailMessage, seen: Bool) async throws {
        let session = try await openAuthenticatedSession(for: account)
        defer { session.close() }

        let mailbox = mapFolderName(message.folder)
        _ = try await session.sendCommand("SELECT \"\(escapeIMAPString(mailbox))\"")
        let op = seen ? "+FLAGS.SILENT" : "-FLAGS.SILENT"
        _ = try await session.sendCommand("UID STORE \(message.id) \(op) (\\Seen)")
        _ = try? await session.sendCommand("LOGOUT")
    }

    func deleteMessage(account: MailAccount, message: MailMessage) async throws {
        let session = try await openAuthenticatedSession(for: account)
        defer { session.close() }

        let mailbox = mapFolderName(message.folder)
        _ = try await session.sendCommand("SELECT \"\(escapeIMAPString(mailbox))\"")
        _ = try await session.sendCommand("UID STORE \(message.id) +FLAGS.SILENT (\\Deleted)")
        _ = try await session.sendCommand("EXPUNGE")
        _ = try? await session.sendCommand("LOGOUT")
    }

    func fetchRawSource(account: MailAccount, message: MailMessage) async throws -> String {
        let detailed = try await fetchMessageDetail(account: account, message: message)
        return detailed.rawSource ?? "(No raw source)"
    }

    // MARK: - Session & Auth

    private func openAuthenticatedSession(for account: MailAccount) async throws -> IMAPConnection {
        guard let imap = account.imapConfig, !imap.host.isEmpty else {
            throw MailProviderError.invalidConfiguration("IMAP host is not configured.")
        }

        let username = imap.username.isEmpty ? account.email : imap.username
        let useTLS = (imap.security == .tls)

        let conn = IMAPConnection(host: imap.host, port: UInt16(imap.port), useTLS: useTLS)
        try await conn.connect()

        if account.providerType == .gmail,
           account.gmailOAuthConfig?.authMethod == .oauth2 {
            guard let accessToken = KeychainService.shared.getSecret(forAccountID: account.id, key: "token"),
                  !accessToken.isEmpty else {
                conn.close()
                throw MailProviderError.authenticationFailed(
                    "Gmail OAuth 2.0 access token is not configured yet. Switch to App Password in Settings or complete OAuth sign-in."
                )
            }
            let xoauth = "user=\(username)\u{01}auth=Bearer \(accessToken)\u{01}\u{01}"
            let encoded = Data(xoauth.utf8).base64EncodedString()
            _ = try await conn.sendCommand("AUTHENTICATE XOAUTH2 \(encoded)")
        } else {
            guard let password = KeychainService.shared.getSecret(forAccountID: account.id, key: "password"),
                  !password.isEmpty else {
                conn.close()
                throw MailProviderError.authenticationFailed("Missing password in Keychain for \(username).")
            }
            _ = try await conn.sendCommand("LOGIN \"\(escapeIMAPString(username))\" \"\(escapeIMAPString(password))\"")
        }

        return conn
    }

    private func mapFolderName(_ folder: String) -> String {
        switch folder.lowercased() {
        case "inbox", "unread": return "INBOX"
        case "sent": return "Sent"
        case "trash": return "Trash"
        case "archive": return "Archive"
        default: return folder
        }
    }

    private func escapeIMAPString(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    // MARK: - Parsing Helpers

    private func parseSearchUIDs(_ response: String) -> [String] {
        for line in response.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.uppercased().hasPrefix("* SEARCH") {
                let parts = trimmed.dropFirst("* SEARCH".count)
                    .split(whereSeparator: { $0.isWhitespace })
                    .map(String.init)
                    .filter { Int($0) != nil }
                return parts
            }
        }
        return []
    }

    private func parseFetchHeaders(_ response: String, accountID: UUID, folder: String) -> [MailMessage] {
        var messages: [MailMessage] = []
        let chunks = response.components(separatedBy: "\r\n* ")

        for rawChunk in chunks {
            let chunk = rawChunk.hasPrefix("* ") ? String(rawChunk.dropFirst(2)) : rawChunk
            guard chunk.uppercased().contains("FETCH") else { continue }

            let uid = extractRegex(pattern: #"UID\s+(\d+)"#, in: chunk) ?? UUID().uuidString
            let sizeStr = extractRegex(pattern: #"RFC822\.SIZE\s+(\d+)"#, in: chunk)
            let size = Int(sizeStr ?? "0") ?? 0
            let seen = chunk.uppercased().contains("\\SEEN")

            // Extract header block after {byteCount}\r\n
            var headerBlock = ""
            if let braceRange = chunk.range(of: #"\}\r?\n"#, options: .regularExpression) {
                headerBlock = String(chunk[braceRange.upperBound...])
                if let endParen = headerBlock.range(of: "\r\n)", options: .backwards) {
                    headerBlock = String(headerBlock[..<endParen.lowerBound])
                }
            }

            let headers = SimpleMIMEParser.parseHeaders(headerBlock)
            let fromRaw = headers["from"] ?? "Unknown"
            let toRaw = headers["to"] ?? ""
            let subject = headers["subject"] ?? "(No Subject)"
            let dateStr = headers["date"]
            let msgID = headers["message-id"]

            let fromAddr = SimpleMIMEParser.parseAddress(fromRaw)
            let toAddrs = toRaw.isEmpty ? [] : [SimpleMIMEParser.parseAddress(toRaw)]
            let receivedAt = SimpleMIMEParser.parseRFC2822Date(dateStr) ?? Date()

            messages.append(
                MailMessage(
                    id: uid,
                    accountID: accountID,
                    folder: folder,
                    messageIDHeader: msgID,
                    from: fromAddr,
                    to: toAddrs,
                    subject: subject,
                    intro: fromAddr.displayName,
                    seen: seen,
                    size: size,
                    receivedAt: receivedAt,
                    isDetailLoaded: false
                )
            )
        }
        return messages
    }

    private func extractLiteralBody(from response: String) -> String? {
        guard let braceRange = response.range(of: #"\{\d+\}\r?\n"#, options: .regularExpression) else {
            return nil
        }
        var body = String(response[braceRange.upperBound...])
        if let endTag = body.range(of: "\r\n)", options: .backwards) {
            body = String(body[..<endTag.lowerBound])
        }
        return body
    }

    private func extractRegex(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let swiftRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[swiftRange])
    }
}

// MARK: - Low-level NWConnection IMAP Socket

private final class IMAPConnection {
    private let connection: NWConnection
    private let queue = DispatchQueue(label: "com.mailsy.imap")
    private var tagCounter = 0

    init(host: String, port: UInt16, useTLS: Bool) {
        let nwHost = NWEndpoint.Host(host)
        let nwPort = NWEndpoint.Port(rawValue: port) ?? .imaps
        let params: NWParameters = useTLS ? NWParameters(tls: NWProtocolTLS.Options()) : .tcp
        self.connection = NWConnection(host: nwHost, port: nwPort, using: params)
    }

    func connect() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var resumed = false
            connection.stateUpdateHandler = { state in
                guard !resumed else { return }
                switch state {
                case .ready:
                    resumed = true
                    continuation.resume()
                case .failed(let error):
                    resumed = true
                    continuation.resume(throwing: MailProviderError.networkError(error.localizedDescription))
                case .cancelled:
                    resumed = true
                    continuation.resume(throwing: MailProviderError.networkError("Connection cancelled"))
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
        // Read server greeting (* OK ...)
        _ = try await readUntilLinePrefix("* ")
    }

    func sendCommand(_ command: String) async throws -> String {
        tagCounter += 1
        let tag = "A\(String(format: "%04d", tagCounter))"
        let payload = "\(tag) \(command)\r\n"
        guard let data = payload.data(using: .utf8) else {
            throw MailProviderError.networkError("Failed to encode IMAP command")
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error {
                    continuation.resume(throwing: MailProviderError.networkError(error.localizedDescription))
                } else {
                    continuation.resume()
                }
            })
        }

        let response = try await readUntilTaggedResponse(tag: tag)
        if response.contains("\(tag) NO") || response.contains("\(tag) BAD") {
            throw MailProviderError.serverError(400, response)
        }
        return response
    }

    func close() {
        connection.cancel()
    }

    private func readUntilLinePrefix(_ prefix: String) async throws -> String {
        var buffer = ""
        while true {
            let chunk = try await receiveChunk()
            buffer += chunk
            if buffer.contains(prefix) && buffer.hasSuffix("\r\n") {
                return buffer
            }
        }
    }

    private func readUntilTaggedResponse(tag: String) async throws -> String {
        var buffer = ""
        while true {
            let chunk = try await receiveChunk()
            buffer += chunk
            let lines = buffer.components(separatedBy: "\r\n")
            if lines.contains(where: { $0.hasPrefix("\(tag) OK") || $0.hasPrefix("\(tag) NO") || $0.hasPrefix("\(tag) BAD") }) {
                return buffer
            }
        }
    }

    private func receiveChunk() async throws -> String {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
                if let error {
                    continuation.resume(throwing: MailProviderError.networkError(error.localizedDescription))
                } else if let data, let str = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
                    continuation.resume(returning: str)
                } else if isComplete {
                    continuation.resume(throwing: MailProviderError.networkError("IMAP server closed connection"))
                } else {
                    continuation.resume(returning: "")
                }
            }
        }
    }
}

// MARK: - Lightweight RFC2822 / MIME Parser

private enum SimpleMIMEParser {
    static func parseHeaders(_ raw: String) -> [String: String] {
        var result: [String: String] = [:]
        var currentKey: String?
        for line in raw.components(separatedBy: .newlines) {
            if line.hasPrefix(" ") || line.hasPrefix("\t"), let key = currentKey {
                result[key, default: ""] += " " + line.trimmingCharacters(in: .whitespaces)
            } else if let colon = line.firstIndex(of: ":") {
                let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
                let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                currentKey = key
                result[key] = value
            }
        }
        return result
    }

    static func parseAddress(_ raw: String) -> MailAddress {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let lt = trimmed.firstIndex(of: "<"), let gt = trimmed.firstIndex(of: ">"), lt < gt {
            let name = String(trimmed[..<lt]).trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
            let email = String(trimmed[trimmed.index(after: lt)..<gt]).trimmingCharacters(in: .whitespaces)
            return MailAddress(name: name.isEmpty ? nil : name, address: email)
        }
        return MailAddress(name: nil, address: trimmed)
    }

    static func parseRFC2822Date(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let formats = [
            "EEE, d MMM yyyy HH:mm:ss Z",
            "d MMM yyyy HH:mm:ss Z",
            "EEE, d MMM yyyy HH:mm:ss z"
        ]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for fmt in formats {
            formatter.dateFormat = fmt
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        return nil
    }

    static func extractBodies(from rawEmail: String) -> (text: String?, html: String?) {
        let parts = rawEmail.components(separatedBy: "\r\n\r\n")
        guard parts.count >= 2 else { return (rawEmail, nil) }
        let headerSection = parts[0]
        let bodySection = parts.dropFirst().joined(separator: "\r\n\r\n")

        if let boundaryRange = headerSection.range(of: #"boundary="?([^"\r\n;]+)"?"#, options: [.regularExpression, .caseInsensitive]) {
            let match = String(headerSection[boundaryRange])
            let boundary = match
                .replacingOccurrences(of: "boundary=", with: "", options: .caseInsensitive)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\" ;"))

            var textOut: String?
            var htmlOut: String?
            for segment in bodySection.components(separatedBy: "--\(boundary)") {
                let lower = segment.lowercased()
                let segParts = segment.components(separatedBy: "\r\n\r\n")
                guard segParts.count >= 2 else { continue }
                let content = segParts.dropFirst().joined(separator: "\r\n\r\n")
                if lower.contains("content-type: text/html") {
                    htmlOut = content
                } else if lower.contains("content-type: text/plain") {
                    textOut = content
                }
            }
            return (textOut, htmlOut)
        }

        if headerSection.lowercased().contains("text/html") {
            return (nil, bodySection)
        }
        return (bodySection, nil)
    }
}
