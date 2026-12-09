import AppKit
import Foundation
import SwiftUI

@MainActor
final class MailStore: ObservableObject {
    @Published var accounts: [MailAccount] = []
    @Published var selectedAccountID: UUID?
    @Published var selectedFolder: MailFolderKind = .inbox
    @Published var selectedMessageID: String?
    @Published var messagesByAccount: [UUID: [MailMessage]] = [:]

    @Published var searchQuery: String = ""
    @Published var showUnreadOnly: Bool = false

    @Published var isLoading: Bool = false
    @Published var isLoadingDetail: Bool = false
    @Published var errorMessage: String?
    @Published var toastMessage: String?

    @Published var settings: AppSettings {
        didSet {
            saveSettings()
            rescheduleTimer()
        }
    }

    private var refreshTimer: Timer?
    private let accountsStorageKey = "com.mailsy.macapp.accounts"
    private let settingsStorageKey = "com.mailsy.macapp.settings"

    init() {
        if let data = UserDefaults.standard.data(forKey: settingsStorageKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }

        if let data = UserDefaults.standard.data(forKey: accountsStorageKey),
           let decoded = try? JSONDecoder().decode([MailAccount].self, from: data) {
            var unique: [MailAccount] = []
            for acc in decoded {
                if !unique.contains(where: {
                    $0.providerType == acc.providerType &&
                    $0.email.caseInsensitiveCompare(acc.email) == .orderedSame
                }) {
                    unique.append(acc)
                }
            }
            self.accounts = unique
            self.selectedAccountID = unique.first?.id
            if unique.count != decoded.count {
                saveAccounts()
            }
        }

        rescheduleTimer()

        if selectedAccountID != nil {
            Task { await refreshSelectedAccount() }
        }
    }

    // MARK: - Computed Properties

    var selectedAccount: MailAccount? {
        accounts.first { $0.id == selectedAccountID }
    }

    var currentMessages: [MailMessage] {
        guard let accountID = selectedAccountID else { return [] }
        let all = messagesByAccount[accountID] ?? []

        return all.filter { msg in
            if selectedFolder == .unread || showUnreadOnly {
                if msg.seen { return false }
            }
            if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let q = searchQuery.lowercased()
                let matchesSubject = msg.subject.lowercased().contains(q)
                let matchesSender = msg.from.displayName.lowercased().contains(q) || msg.from.address.lowercased().contains(q)
                let matchesIntro = msg.intro.lowercased().contains(q)
                return matchesSubject || matchesSender || matchesIntro
            }
            return true
        }
    }

    var selectedMessage: MailMessage? {
        guard let accountID = selectedAccountID, let msgID = selectedMessageID else { return nil }
        return messagesByAccount[accountID]?.first { $0.id == msgID }
    }

    func unreadCount(for accountID: UUID) -> Int {
        (messagesByAccount[accountID] ?? []).filter { !$0.seen }.count
    }

    // MARK: - Provider Routing

    private func provider(for account: MailAccount) -> MailProvider {
        switch account.providerType {
        case .mailsy:
            return MailsyProvider.shared
        case .imap, .gmail:
            return IMAPProvider.shared
        }
    }

    // MARK: - Fetching & Actions

    func refreshSelectedAccount() async {
        guard let account = selectedAccount, account.isEnabled else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let fetched = try await provider(for: account).fetchMessages(
                account: account,
                folder: selectedFolder.rawValue,
                page: 1
            )
            // Preserve already-loaded detail bodies if message IDs match
            let existing = messagesByAccount[account.id] ?? []
            let existingByID = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
            let merged = fetched.map { item -> MailMessage in
                if let prev = existingByID[item.id], prev.isDetailLoaded {
                    var copy = prev
                    copy.seen = item.seen
                    return copy
                }
                return item
            }
            messagesByAccount[account.id] = merged
            if selectedMessageID == nil, let first = merged.first {
                await selectMessage(first)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectMessage(_ message: MailMessage) async {
        selectedMessageID = message.id
        guard let account = selectedAccount else { return }

        if !message.isDetailLoaded {
            isLoadingDetail = true
            do {
                let detailed = try await provider(for: account).fetchMessageDetail(account: account, message: message)
                updateMessageInStore(detailed)
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoadingDetail = false
        }

        if settings.autoMarkReadOnOpen && !message.seen {
            await setReadStatus(message, seen: true)
        }
    }

    func setReadStatus(_ message: MailMessage, seen: Bool) async {
        guard let account = selectedAccount else { return }
        var updated = message
        updated.seen = seen
        updateMessageInStore(updated)

        do {
            try await provider(for: account).markAsRead(account: account, message: message, seen: seen)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteMessage(_ message: MailMessage) async {
        guard let account = selectedAccount else { return }
        do {
            try await provider(for: account).deleteMessage(account: account, message: message)
            messagesByAccount[account.id]?.removeAll { $0.id == message.id }
            if selectedMessageID == message.id {
                selectedMessageID = currentMessages.first?.id
            }
            showToast("Message deleted")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadRawSource(for message: MailMessage) async -> String? {
        guard let account = selectedAccount else { return nil }
        if let cached = message.rawSource { return cached }
        do {
            let raw = try await provider(for: account).fetchRawSource(account: account, message: message)
            var updated = message
            updated.rawSource = raw
            updateMessageInStore(updated)
            return raw
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    // MARK: - Account Management

    func createDisposableMailsyAccount(username: String? = nil, domain: String? = nil) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let account = try await MailsyProvider.shared.createDisposableAccount(username: username, domain: domain)
            addAccount(account)
            copyToClipboard(account.email)
            showToast("Created & copied \(account.email)")
            await refreshSelectedAccount()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signInMailsyAccount(email: String, password: String) async throws {
        let account = try await MailsyProvider.shared.signInExistingAccount(email: email, password: password)
        addAccount(account)
        await refreshSelectedAccount()
    }

    func importFromLocalMailsyCLI() async -> Bool {
        guard !isLoading else { return false }
        guard let found = MailsyProvider.shared.detectLocalMailsyAccount(cliPath: settings.mailsyCLIPath) else {
            return false
        }

        // If this local mailsy email is already in the app, just select and refresh it
        if let existing = accounts.first(where: {
            $0.providerType == .mailsy && $0.email.caseInsensitiveCompare(found.email) == .orderedSame
        }) {
            if let token = found.token, !token.isEmpty {
                try? KeychainService.shared.saveSecret(token, forAccountID: existing.id, key: "token")
            }
            if let password = found.password, !password.isEmpty {
                try? KeychainService.shared.saveSecret(password, forAccountID: existing.id, key: "password")
            }
            selectedAccountID = existing.id
            selectedMessageID = nil
            showToast("Switched to \(existing.email)")
            await refreshSelectedAccount()
            return true
        }

        if let password = found.password, !password.isEmpty {
            do {
                try await signInMailsyAccount(email: found.email, password: password)
                showToast("Imported \(found.email) from local mailsy")
                return true
            } catch {
                errorMessage = error.localizedDescription
                return false
            }
        } else if let token = found.token, !token.isEmpty {
            let account = MailAccount(
                label: found.email,
                email: found.email,
                providerType: .mailsy,
                remoteAccountID: found.remoteID
            )
            try? KeychainService.shared.saveSecret(token, forAccountID: account.id, key: "token")
            addAccount(account)
            showToast("Imported \(found.email) from local mailsy")
            await refreshSelectedAccount()
            return true
        }
        return false
    }

    func addIMAPOrGmailAccount(_ account: MailAccount, password: String?, oauthToken: String? = nil) async throws {
        if let password, !password.isEmpty {
            try KeychainService.shared.saveSecret(password, forAccountID: account.id, key: "password")
        }
        if let oauthToken, !oauthToken.isEmpty {
            try KeychainService.shared.saveSecret(oauthToken, forAccountID: account.id, key: "token")
        }
        addAccount(account)
        await refreshSelectedAccount()
    }

    func updateAccount(_ account: MailAccount, newPassword: String? = nil) {
        if let idx = accounts.firstIndex(where: { $0.id == account.id }) {
            accounts[idx] = account
            saveAccounts()
        }
        if let newPassword, !newPassword.isEmpty {
            try? KeychainService.shared.saveSecret(newPassword, forAccountID: account.id, key: "password")
        }
    }

    func removeAccount(_ account: MailAccount, deleteRemote: Bool = false) async {
        if deleteRemote && account.providerType == .mailsy {
            try? await MailsyProvider.shared.deleteRemoteAccount(account: account)
        }
        KeychainService.shared.deleteSecrets(forAccountID: account.id)
        accounts.removeAll { $0.id == account.id }
        messagesByAccount.removeValue(forKey: account.id)
        if selectedAccountID == account.id {
            selectedAccountID = accounts.first?.id
            selectedMessageID = nil
        }
        saveAccounts()
        showToast("Removed \(account.email)")
    }

    func copyActiveEmailToClipboard() {
        guard let email = selectedAccount?.email else { return }
        copyToClipboard(email)
        showToast("Copied \(email)")
    }

    func copyToClipboard(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }

    // MARK: - Persistence & Timer

    private func addAccount(_ account: MailAccount) {
        if let idx = accounts.firstIndex(where: {
            $0.providerType == account.providerType &&
            $0.email.caseInsensitiveCompare(account.email) == .orderedSame
        }) {
            // Migrate any saved secrets to the existing account ID if needed, or replace metadata
            let existingID = accounts[idx].id
            if existingID != account.id {
                if let pw = KeychainService.shared.getSecret(forAccountID: account.id, key: "password") {
                    try? KeychainService.shared.saveSecret(pw, forAccountID: existingID, key: "password")
                }
                if let tok = KeychainService.shared.getSecret(forAccountID: account.id, key: "token") {
                    try? KeychainService.shared.saveSecret(tok, forAccountID: existingID, key: "token")
                }
                KeychainService.shared.deleteSecrets(forAccountID: account.id)
            }
            selectedAccountID = existingID
            selectedMessageID = nil
            saveAccounts()
            return
        }
        accounts.append(account)
        selectedAccountID = account.id
        selectedMessageID = nil
        saveAccounts()
    }

    private func updateMessageInStore(_ message: MailMessage) {
        guard var list = messagesByAccount[message.accountID] else { return }
        if let idx = list.firstIndex(where: { $0.id == message.id }) {
            list[idx] = message
            messagesByAccount[message.accountID] = list
        }
    }

    private func saveAccounts() {
        if let data = try? JSONEncoder().encode(accounts) {
            UserDefaults.standard.set(data, forKey: accountsStorageKey)
        }
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsStorageKey)
        }
    }

    private func rescheduleTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        let seconds = settings.refreshInterval.rawValue
        guard seconds > 0 else { return }

        refreshTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(seconds), repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshSelectedAccount()
            }
        }
    }

    private func showToast(_ text: String) {
        toastMessage = text
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if toastMessage == text {
                toastMessage = nil
            }
        }
    }
}
