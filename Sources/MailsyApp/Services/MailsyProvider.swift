import Foundation

final class MailsyProvider: MailProvider {
    static let shared = MailsyProvider()
    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder()
    }

    // MARK: - DTOs for api.mail.tm (Hydra JSON-LD)

    private struct DomainsResponse: Decodable {
        let members: [DomainItem]
        enum CodingKeys: String, CodingKey {
            case members = "hydra:member"
        }
    }

    private struct DomainItem: Decodable {
        let id: String
        let domain: String
        let isActive: Bool
        let isPrivate: Bool
    }

    private struct CreateAccountRequest: Encodable {
        let address: String
        let password: String
    }

    private struct AccountResponse: Decodable {
        let id: String
        let address: String
        let createdAt: String?
    }

    private struct TokenResponse: Decodable {
        let id: String
        let token: String
    }

    private struct MessagesResponse: Decodable {
        let members: [MessageSummaryDTO]
        enum CodingKeys: String, CodingKey {
            case members = "hydra:member"
        }
    }

    private struct AddressDTO: Decodable {
        let address: String?
        let name: String?
    }

    private struct AttachmentDTO: Decodable {
        let id: String
        let filename: String?
        let contentType: String?
        let size: Int?
        let downloadUrl: String?
    }

    private struct MessageSummaryDTO: Decodable {
        let id: String
        let msgid: String?
        let from: AddressDTO?
        let to: [AddressDTO]?
        let subject: String?
        let intro: String?
        let seen: Bool?
        let hasAttachments: Bool?
        let size: Int?
        let createdAt: String?
    }

    private struct MessageDetailDTO: Decodable {
        let id: String
        let msgid: String?
        let from: AddressDTO?
        let to: [AddressDTO]?
        let cc: [AddressDTO]?
        let subject: String?
        let intro: String?
        let text: String?
        let html: [String]?
        let seen: Bool?
        let hasAttachments: Bool?
        let attachments: [AttachmentDTO]?
        let size: Int?
        let createdAt: String?
    }

    private struct SourceResponse: Decodable {
        let id: String
        let data: String?
    }

    struct LocalMailsyImport {
        let email: String
        let password: String?
        let token: String?
        let remoteID: String?
    }

    // MARK: - Account Creation & Local CLI Import

    func fetchAvailableDomains(baseURL: String = "https://api.mail.tm") async throws -> [String] {
        guard let url = URL(string: "\(baseURL)/domains") else {
            throw MailProviderError.invalidConfiguration("Invalid API URL: \(baseURL)")
        }
        let (data, response) = try await session.data(from: url)
        try validateHTTP(response, data: data)
        let decoded = try decoder.decode(DomainsResponse.self, from: data)
        return decoded.members.filter { $0.isActive }.map { $0.domain }
    }

    func createDisposableAccount(
        username: String? = nil,
        domain: String? = nil,
        customPassword: String? = nil,
        baseURL: String = "https://api.mail.tm"
    ) async throws -> MailAccount {
        let chosenDomain: String
        if let domain, !domain.isEmpty {
            chosenDomain = domain
        } else {
            let domains = try await fetchAvailableDomains(baseURL: baseURL)
            guard let first = domains.first else {
                throw MailProviderError.networkError("No active domains returned by mail.tm.")
            }
            chosenDomain = first
        }

        let localPart = (username?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? username!.trimmingCharacters(in: .whitespacesAndNewlines)
            : Self.randomUsername()
        let address = localPart.contains("@") ? localPart : "\(localPart)@\(chosenDomain)"
        let password = (customPassword?.isEmpty == false) ? customPassword! : Self.randomPassword()

        guard let createURL = URL(string: "\(baseURL)/accounts") else {
            throw MailProviderError.invalidConfiguration("Invalid API URL")
        }
        var req = URLRequest(url: createURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(CreateAccountRequest(address: address, password: password))

        let (createData, createResp) = try await session.data(for: req)
        try validateHTTP(createResp, data: createData)
        let created = try decoder.decode(AccountResponse.self, from: createData)

        let token = try await authenticate(address: address, password: password, baseURL: baseURL)

        let account = MailAccount(
            label: address,
            email: address,
            providerType: .mailsy,
            remoteAccountID: created.id,
            apiBaseURL: baseURL
        )

        try KeychainService.shared.saveSecret(password, forAccountID: account.id, key: "password")
        try KeychainService.shared.saveSecret(token, forAccountID: account.id, key: "token")
        return account
    }

    func signInExistingAccount(
        email: String,
        password: String,
        label: String? = nil,
        baseURL: String = "https://api.mail.tm"
    ) async throws -> MailAccount {
        let token = try await authenticate(address: email, password: password, baseURL: baseURL)
        let me = try await fetchMe(token: token, baseURL: baseURL)

        let account = MailAccount(
            label: (label?.isEmpty == false) ? label! : email,
            email: me.address,
            providerType: .mailsy,
            remoteAccountID: me.id,
            apiBaseURL: baseURL
        )
        try KeychainService.shared.saveSecret(password, forAccountID: account.id, key: "password")
        try KeychainService.shared.saveSecret(token, forAccountID: account.id, key: "token")
        return account
    }

    func detectLocalMailsyAccount(cliPath: String) -> LocalMailsyImport? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path

        var candidatePaths = [
            "\(home)/.config/mailsy/account.json",
            "\(home)/.mailsy/account.json",
            "/opt/homebrew/lib/node_modules/mailsy/data/account.json",
            "/usr/local/lib/node_modules/mailsy/data/account.json"
        ]

        // Resolve symlink from CLI binary (e.g. /opt/homebrew/bin/mailsy -> ../lib/node_modules/mailsy/index.js)
        if !cliPath.isEmpty, fm.fileExists(atPath: cliPath) {
            let resolved = URL(fileURLWithPath: cliPath).resolvingSymlinksInPath()
            let packageDir = resolved.deletingLastPathComponent()
            candidatePaths.insert(packageDir.appendingPathComponent("data/account.json").path, at: 0)
        }

        for path in candidatePaths where fm.fileExists(atPath: path) {
            if let data = fm.contents(atPath: path),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let email = json["email"] as? String ?? json["address"] as? String,
               !email.isEmpty {
                let password = json["password"] as? String
                let token = json["token"] as? String
                let id = json["id"] as? String
                return LocalMailsyImport(email: email, password: password, token: token, remoteID: id)
            }
        }
        return nil
    }

    func deleteRemoteAccount(account: MailAccount) async throws {
        guard let remoteID = account.remoteAccountID else { return }
        let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
        let token = try await validToken(for: account)
        guard let url = URL(string: "\(baseURL)/accounts/\(remoteID)") else { return }

        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await session.data(for: req)
        try validateHTTP(resp, data: data)
    }

    // MARK: - MailProvider

    func fetchMessages(account: MailAccount, folder: String, page: Int = 1) async throws -> [MailMessage] {
        let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
        guard let url = URL(string: "\(baseURL)/messages?page=\(page)") else {
            throw MailProviderError.invalidConfiguration("Invalid URL")
        }

        let (data, _) = try await authorizedRequest(url: url, method: "GET", account: account)
        let decoded = try decoder.decode(MessagesResponse.self, from: data)
        return decoded.members.map { dto in
            MailMessage(
                id: dto.id,
                accountID: account.id,
                folder: "INBOX",
                messageIDHeader: dto.msgid,
                from: MailAddress(name: dto.from?.name, address: dto.from?.address ?? "unknown@unknown"),
                to: (dto.to ?? []).map { MailAddress(name: $0.name, address: $0.address ?? "") },
                subject: (dto.subject?.isEmpty == false) ? dto.subject! : "(No Subject)",
                intro: dto.intro ?? "",
                seen: dto.seen ?? false,
                hasAttachments: dto.hasAttachments ?? false,
                size: dto.size ?? 0,
                receivedAt: Self.parseISO8601(dto.createdAt) ?? Date(),
                isDetailLoaded: false
            )
        }
    }

    func fetchMessageDetail(account: MailAccount, message: MailMessage) async throws -> MailMessage {
        let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
        guard let url = URL(string: "\(baseURL)/messages/\(message.id)") else {
            throw MailProviderError.invalidConfiguration("Invalid URL")
        }

        let (data, _) = try await authorizedRequest(url: url, method: "GET", account: account)
        let dto = try decoder.decode(MessageDetailDTO.self, from: data)

        let combinedHTML: String? = {
            guard let parts = dto.html, !parts.isEmpty else { return nil }
            return parts.joined(separator: "\n")
        }()

        let attachments = (dto.attachments ?? []).map { att in
            MailAttachment(
                id: att.id,
                filename: att.filename ?? "attachment",
                contentType: att.contentType ?? "application/octet-stream",
                size: att.size ?? 0,
                downloadURL: att.downloadUrl
            )
        }

        return MailMessage(
            id: dto.id,
            accountID: account.id,
            folder: message.folder,
            messageIDHeader: dto.msgid,
            from: MailAddress(name: dto.from?.name, address: dto.from?.address ?? message.from.address),
            to: (dto.to ?? []).map { MailAddress(name: $0.name, address: $0.address ?? "") },
            cc: (dto.cc ?? []).map { MailAddress(name: $0.name, address: $0.address ?? "") },
            subject: (dto.subject?.isEmpty == false) ? dto.subject! : "(No Subject)",
            intro: dto.intro ?? message.intro,
            textBody: dto.text,
            htmlBody: combinedHTML,
            rawSource: message.rawSource,
            seen: dto.seen ?? message.seen,
            hasAttachments: dto.hasAttachments ?? !attachments.isEmpty,
            attachments: attachments,
            size: dto.size ?? message.size,
            receivedAt: Self.parseISO8601(dto.createdAt) ?? message.receivedAt,
            isDetailLoaded: true
        )
    }

    func markAsRead(account: MailAccount, message: MailMessage, seen: Bool) async throws {
        let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
        guard let url = URL(string: "\(baseURL)/messages/\(message.id)") else {
            throw MailProviderError.invalidConfiguration("Invalid URL")
        }
        let body = try JSONSerialization.data(withJSONObject: ["seen": seen])
        _ = try await authorizedRequest(
            url: url,
            method: "PATCH",
            account: account,
            contentType: "application/merge-patch+json",
            body: body
        )
    }

    func deleteMessage(account: MailAccount, message: MailMessage) async throws {
        let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
        guard let url = URL(string: "\(baseURL)/messages/\(message.id)") else {
            throw MailProviderError.invalidConfiguration("Invalid URL")
        }
        _ = try await authorizedRequest(url: url, method: "DELETE", account: account)
    }

    func fetchRawSource(account: MailAccount, message: MailMessage) async throws -> String {
        let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
        guard let url = URL(string: "\(baseURL)/sources/\(message.id)") else {
            throw MailProviderError.invalidConfiguration("Invalid URL")
        }
        let (data, _) = try await authorizedRequest(url: url, method: "GET", account: account)
        let dto = try decoder.decode(SourceResponse.self, from: data)
        return dto.data ?? "(Empty source)"
    }

    func testConnection(account: MailAccount) async throws {
        let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
        let token = try await validToken(for: account)
        _ = try await fetchMe(token: token, baseURL: baseURL)
    }

    // MARK: - Private Helpers

    private func authenticate(address: String, password: String, baseURL: String) async throws -> String {
        guard let url = URL(string: "\(baseURL)/token") else {
            throw MailProviderError.invalidConfiguration("Invalid URL")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(CreateAccountRequest(address: address, password: password))

        let (data, response) = try await session.data(for: req)
        try validateHTTP(response, data: data)
        let decoded = try decoder.decode(TokenResponse.self, from: data)
        return decoded.token
    }

    private func fetchMe(token: String, baseURL: String) async throws -> AccountResponse {
        guard let url = URL(string: "\(baseURL)/me") else {
            throw MailProviderError.invalidConfiguration("Invalid URL")
        }
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: req)
        try validateHTTP(response, data: data)
        return try decoder.decode(AccountResponse.self, from: data)
    }

    private func validToken(for account: MailAccount) async throws -> String {
        if let token = KeychainService.shared.getSecret(forAccountID: account.id, key: "token"), !token.isEmpty {
            return token
        }
        if let password = KeychainService.shared.getSecret(forAccountID: account.id, key: "password"), !password.isEmpty {
            let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
            let newToken = try await authenticate(address: account.email, password: password, baseURL: baseURL)
            try? KeychainService.shared.saveSecret(newToken, forAccountID: account.id, key: "token")
            return newToken
        }
        throw MailProviderError.authenticationFailed("Missing token or password for \(account.email).")
    }

    private func authorizedRequest(
        url: URL,
        method: String,
        account: MailAccount,
        contentType: String = "application/json",
        body: Data? = nil,
        retried: Bool = false
    ) async throws -> (Data, HTTPURLResponse) {
        let token = try await validToken(for: account)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            req.setValue(contentType, forHTTPHeaderField: "Content-Type")
            req.httpBody = body
        }

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw MailProviderError.networkError("Invalid HTTP response")
        }

        if http.statusCode == 401 && !retried,
           let password = KeychainService.shared.getSecret(forAccountID: account.id, key: "password") {
            let baseURL = account.apiBaseURL ?? "https://api.mail.tm"
            let refreshed = try await authenticate(address: account.email, password: password, baseURL: baseURL)
            try? KeychainService.shared.saveSecret(refreshed, forAccountID: account.id, key: "token")
            return try await authorizedRequest(url: url, method: method, account: account, contentType: contentType, body: body, retried: true)
        }

        try validateHTTP(response, data: data)
        return (data, http)
    }

    private func validateHTTP(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw MailProviderError.networkError("No HTTP response")
        }
        guard (200...299).contains(http.statusCode) else {
            let bodyText = String(data: data, encoding: .utf8) ?? ""
            if http.statusCode == 401 {
                throw MailProviderError.authenticationFailed("Unauthorized (401). \(bodyText)")
            }
            throw MailProviderError.serverError(http.statusCode, bodyText)
        }
    }

    private static func parseISO8601(_ str: String?) -> Date? {
        guard let str else { return nil }
        let f1 = ISO8601DateFormatter()
        f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f1.date(from: str) { return d }
        let f2 = ISO8601DateFormatter()
        f2.formatOptions = [.withInternetDateTime]
        return f2.date(from: str)
    }

    private static func randomUsername() -> String {
        let chars = "abcdefghijklmnopqrstuvwxyz0123456789"
        return "mailsy_" + String((0..<8).map { _ in chars.randomElement()! })
    }

    private static func randomPassword() -> String {
        let chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$"
        return String((0..<16).map { _ in chars.randomElement()! })
    }
}
