import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: MailStore
    @State private var selectedAccountID: UUID?

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            accountsTab
                .tabItem {
                    Label("Accounts & IMAP", systemImage: "server.rack")
                }
        }
        .frame(width: 620, height: 440)
    }

    private var generalTab: some View {
        Form {
            Section("Inbox Sync") {
                Picker("Auto-Refresh Interval", selection: $store.settings.refreshInterval) {
                    ForEach(RefreshIntervalOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                Toggle("Automatically mark messages as read when opened", isOn: $store.settings.autoMarkReadOnOpen)
            }

            Section("Message Display") {
                Picker("Default View Mode", selection: $store.settings.defaultRenderMode) {
                    ForEach(MessageRenderMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                Toggle("Block remote images in HTML emails", isOn: $store.settings.blockRemoteImages)
            }

            Section("Local Mailsy CLI") {
                TextField("mailsy executable path", text: $store.settings.mailsyCLIPath)
                    .textFieldStyle(.roundedBorder)
                Text("Used when importing your active terminal mailsy account (e.g. /opt/homebrew/bin/mailsy).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private var accountsTab: some View {
        HSplitView {
            List(store.accounts, selection: $selectedAccountID) { account in
                Label(account.email, systemImage: account.providerType.systemImage)
                    .tag(account.id)
            }
            .frame(minWidth: 190, maxWidth: 220)

            if let id = selectedAccountID ?? store.accounts.first?.id,
               let account = store.accounts.first(where: { $0.id == id }) {
                AccountConfigEditor(account: account)
            } else {
                ContentUnavailableView(
                    "No Accounts",
                    systemImage: "person.crop.circle.badge.plus",
                    description: Text("Add an account from the main window to configure IMAP, SMTP, or Gmail settings.")
                )
            }
        }
    }
}

private struct AccountConfigEditor: View {
    @EnvironmentObject private var store: MailStore
    let account: MailAccount

    @State private var label: String = ""
    @State private var isEnabled: Bool = true
    @State private var imapHost: String = ""
    @State private var imapPort: String = "993"
    @State private var imapSecurity: TransportSecurity = .tls
    @State private var imapUsername: String = ""
    @State private var smtpHost: String = ""
    @State private var smtpPort: String = "587"
    @State private var newPassword: String = ""
    @State private var gmailClientID: String = ""
    @State private var gmailRedirectURI: String = ""
    @State private var savedBanner: String?

    var body: some View {
        Form {
            Section("Account") {
                TextField("Label", text: $label)
                LabeledContent("Email", value: account.email)
                LabeledContent("Provider", value: account.providerType.displayName)
                Toggle("Enabled", isOn: $isEnabled)
            }

            if account.providerType == .imap || account.providerType == .gmail {
                Section("IMAP Settings") {
                    TextField("IMAP Host", text: $imapHost)
                    TextField("IMAP Port", text: $imapPort)
                    Picker("Security", selection: $imapSecurity) {
                        ForEach(TransportSecurity.allCases) { sec in
                            Text(sec.rawValue).tag(sec)
                        }
                    }
                    TextField("Username", text: $imapUsername)
                    SecureField("Update Password / App Password", text: $newPassword)
                }

                Section("SMTP Settings") {
                    TextField("SMTP Host", text: $smtpHost)
                    TextField("SMTP Port", text: $smtpPort)
                }
            }

            if account.providerType == .gmail {
                Section("Gmail OAuth 2.0") {
                    TextField("OAuth Client ID", text: $gmailClientID)
                    TextField("Redirect URI", text: $gmailRedirectURI)
                }
            }

            HStack {
                if let savedBanner {
                    Text(savedBanner)
                        .font(.caption)
                        .foregroundStyle(.green)
                }
                Spacer()
                Button("Save Changes") {
                    saveChanges()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .formStyle(.grouped)
        .onAppear { loadFields() }
        .onChange(of: account.id) { _, _ in loadFields() }
    }

    private func loadFields() {
        label = account.label
        isEnabled = account.isEnabled
        imapHost = account.imapConfig?.host ?? ""
        imapPort = String(account.imapConfig?.port ?? 993)
        imapSecurity = account.imapConfig?.security ?? .tls
        imapUsername = account.imapConfig?.username ?? account.email
        smtpHost = account.smtpConfig?.host ?? ""
        smtpPort = String(account.smtpConfig?.port ?? 587)
        gmailClientID = account.gmailOAuthConfig?.clientID ?? ""
        gmailRedirectURI = account.gmailOAuthConfig?.redirectURI ?? "http://127.0.0.1:8765/callback"
        newPassword = ""
        savedBanner = nil
    }

    private func saveChanges() {
        var updated = account
        updated.label = label.isEmpty ? account.email : label
        updated.isEnabled = isEnabled

        if account.providerType == .imap || account.providerType == .gmail {
            updated.imapConfig = IMAPConfig(
                host: imapHost,
                port: Int(imapPort) ?? 993,
                security: imapSecurity,
                username: imapUsername
            )
            updated.smtpConfig = SMTPConfig(
                host: smtpHost,
                port: Int(smtpPort) ?? 587,
                security: account.smtpConfig?.security ?? .startTLS,
                username: imapUsername
            )
        }
        if account.providerType == .gmail {
            var oauth = updated.gmailOAuthConfig ?? GmailOAuthConfig()
            oauth.clientID = gmailClientID
            oauth.redirectURI = gmailRedirectURI
            updated.gmailOAuthConfig = oauth
        }

        store.updateAccount(updated, newPassword: newPassword.isEmpty ? nil : newPassword)
        newPassword = ""
        savedBanner = "Saved"
    }
}
