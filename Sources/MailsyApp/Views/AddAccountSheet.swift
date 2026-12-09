import SwiftUI

struct AddAccountSheet: View {
    @EnvironmentObject private var store: MailStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: AccountProviderType = .mailsy
    @State private var isBusy = false
    @State private var statusError: String?
    @State private var statusSuccess: String?

    // Mailsy state
    @State private var customUsername = ""
    @State private var existingEmail = ""
    @State private var existingPassword = ""

    // IMAP state
    @State private var imapLabel = ""
    @State private var imapEmail = ""
    @State private var imapHost = ""
    @State private var imapPort = "993"
    @State private var imapSecurity: TransportSecurity = .tls
    @State private var imapUsername = ""
    @State private var imapPassword = ""
    @State private var smtpHost = ""
    @State private var smtpPort = "587"
    @State private var smtpSecurity: TransportSecurity = .startTLS

    // Gmail state
    @State private var gmailAddress = ""
    @State private var gmailAuthMethod: GmailAuthMethod = .appPassword
    @State private var gmailAppPassword = ""
    @State private var gmailClientID = ""
    @State private var gmailRedirectURI = "http://127.0.0.1:8765/callback"
    @State private var gmailOAuthToken = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Add Mail Account")
                    .font(.headline)
                Spacer()
                Button("Close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding()

            Picker("Provider", selection: $selectedTab) {
                ForEach(AccountProviderType.allCases) { type in
                    Label(type.displayName, systemImage: type.systemImage).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            Divider()
                .padding(.top, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch selectedTab {
                    case .mailsy:
                        mailsyTab
                    case .imap:
                        imapTab
                    case .gmail:
                        gmailTab
                    }

                    if let statusError {
                        Text(statusError)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .textSelection(.enabled)
                    }
                    if let statusSuccess {
                        Text(statusSuccess)
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 520, height: 540)
    }

    // MARK: - Mailsy Tab

    private var mailsyTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox("Quick Generate Disposable Address") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Optional username (leave blank for random)", text: $customUsername)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        Button {
                            Task {
                                isBusy = true
                                statusError = nil
                                await store.createDisposableMailsyAccount(
                                    username: customUsername.isEmpty ? nil : customUsername
                                )
                                isBusy = false
                                if store.errorMessage == nil {
                                    dismiss()
                                } else {
                                    statusError = store.errorMessage
                                }
                            }
                        } label: {
                            Label("Generate & Connect", systemImage: "bolt.shield")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isBusy)

                        Button {
                            Task {
                                isBusy = true
                                statusError = nil
                                let ok = await store.importFromLocalMailsyCLI()
                                isBusy = false
                                if ok {
                                    dismiss()
                                } else {
                                    statusError = "No active local mailsy CLI account found. Check your CLI path in Settings or generate a new one above."
                                }
                            }
                        } label: {
                            Label("Import Local Mailsy CLI", systemImage: "terminal")
                        }
                        .disabled(isBusy)
                    }
                }
                .padding(8)
            }

            GroupBox("Sign In to Existing Mailsy / mail.tm Account") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Email address", text: $existingEmail)
                        .textFieldStyle(.roundedBorder)
                    SecureField("Password", text: $existingPassword)
                        .textFieldStyle(.roundedBorder)
                    Button("Sign In") {
                        Task {
                            isBusy = true
                            statusError = nil
                            do {
                                try await store.signInMailsyAccount(email: existingEmail, password: existingPassword)
                                dismiss()
                            } catch {
                                statusError = error.localizedDescription
                            }
                            isBusy = false
                        }
                    }
                    .disabled(isBusy || existingEmail.isEmpty || existingPassword.isEmpty)
                }
                .padding(8)
            }
        }
    }

    // MARK: - IMAP Tab

    private var imapTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox("Account") {
                VStack(spacing: 8) {
                    TextField("Account Label (e.g. Work)", text: $imapLabel)
                    TextField("Email Address", text: $imapEmail)
                }
                .textFieldStyle(.roundedBorder)
                .padding(8)
            }

            GroupBox("Incoming Mail (IMAP)") {
                VStack(spacing: 8) {
                    HStack {
                        TextField("IMAP Host (e.g. imap.example.com)", text: $imapHost)
                        TextField("Port", text: $imapPort)
                            .frame(width: 70)
                    }
                    Picker("Security", selection: $imapSecurity) {
                        ForEach(TransportSecurity.allCases) { sec in
                            Text(sec.rawValue).tag(sec)
                        }
                    }
                    TextField("Username (defaults to email)", text: $imapUsername)
                    SecureField("Password / App Password", text: $imapPassword)
                }
                .textFieldStyle(.roundedBorder)
                .padding(8)
            }

            GroupBox("Outgoing Mail (SMTP — Optional)") {
                VStack(spacing: 8) {
                    HStack {
                        TextField("SMTP Host (e.g. smtp.example.com)", text: $smtpHost)
                        TextField("Port", text: $smtpPort)
                            .frame(width: 70)
                    }
                    Picker("Security", selection: $smtpSecurity) {
                        ForEach(TransportSecurity.allCases) { sec in
                            Text(sec.rawValue).tag(sec)
                        }
                    }
                }
                .textFieldStyle(.roundedBorder)
                .padding(8)
            }

            HStack {
                Button("Test Connection") {
                    Task { await testIMAPAccount() }
                }
                .disabled(isBusy || imapHost.isEmpty || imapEmail.isEmpty)

                Spacer()

                Button("Save Account") {
                    Task { await saveIMAPAccount() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isBusy || imapHost.isEmpty || imapEmail.isEmpty)
            }
        }
    }

    // MARK: - Gmail Tab

    private var gmailTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            GroupBox("Gmail Configuration") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Gmail Address (you@gmail.com)", text: $gmailAddress)
                        .textFieldStyle(.roundedBorder)

                    Picker("Authentication", selection: $gmailAuthMethod) {
                        ForEach(GmailAuthMethod.allCases) { method in
                            Text(method.rawValue).tag(method)
                        }
                    }

                    if gmailAuthMethod == .appPassword {
                        SecureField("Google App Password (16-char)", text: $gmailAppPassword)
                            .textFieldStyle(.roundedBorder)
                        Text("Pre-configured with imap.gmail.com:993 (SSL/TLS) and smtp.gmail.com:465.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        TextField("Google OAuth Client ID", text: $gmailClientID)
                            .textFieldStyle(.roundedBorder)
                        TextField("Redirect URI", text: $gmailRedirectURI)
                            .textFieldStyle(.roundedBorder)
                        SecureField("OAuth Access Token (optional for immediate use)", text: $gmailOAuthToken)
                            .textFieldStyle(.roundedBorder)
                        Text("Stores OAuth 2.0 client settings so you can connect via XOAUTH2 without reconfiguring.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(8)
            }

            HStack {
                Spacer()
                Button("Add Gmail Account") {
                    Task { await saveGmailAccount() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isBusy || gmailAddress.isEmpty)
            }
        }
    }

    // MARK: - Helpers

    private func buildIMAPAccount() -> MailAccount {
        let imap = IMAPConfig(
            host: imapHost.trimmingCharacters(in: .whitespaces),
            port: Int(imapPort) ?? 993,
            security: imapSecurity,
            username: imapUsername.isEmpty ? imapEmail : imapUsername
        )
        let smtp = SMTPConfig(
            host: smtpHost.trimmingCharacters(in: .whitespaces),
            port: Int(smtpPort) ?? 587,
            security: smtpSecurity,
            username: imapUsername.isEmpty ? imapEmail : imapUsername
        )
        return MailAccount(
            label: imapLabel.isEmpty ? imapEmail : imapLabel,
            email: imapEmail,
            providerType: .imap,
            imapConfig: imap,
            smtpConfig: smtp
        )
    }

    private func testIMAPAccount() async {
        isBusy = true
        statusError = nil
        statusSuccess = nil
        defer { isBusy = false }

        let temp = buildIMAPAccount()
        do {
            try KeychainService.shared.saveSecret(imapPassword, forAccountID: temp.id, key: "password")
            try await IMAPProvider.shared.testConnection(account: temp)
            KeychainService.shared.deleteSecrets(forAccountID: temp.id)
            statusSuccess = "IMAP connection succeeded!"
        } catch {
            KeychainService.shared.deleteSecrets(forAccountID: temp.id)
            statusError = error.localizedDescription
        }
    }

    private func saveIMAPAccount() async {
        isBusy = true
        statusError = nil
        defer { isBusy = false }

        let account = buildIMAPAccount()
        do {
            try await store.addIMAPOrGmailAccount(account, password: imapPassword)
            dismiss()
        } catch {
            statusError = error.localizedDescription
        }
    }

    private func saveGmailAccount() async {
        isBusy = true
        statusError = nil
        defer { isBusy = false }

        var imap = IMAPConfig.gmailDefault
        imap.username = gmailAddress
        var smtp = SMTPConfig.gmailDefault
        smtp.username = gmailAddress

        let oauth = GmailOAuthConfig(
            authMethod: gmailAuthMethod,
            clientID: gmailClientID,
            redirectURI: gmailRedirectURI
        )

        let account = MailAccount(
            label: gmailAddress,
            email: gmailAddress,
            providerType: .gmail,
            imapConfig: imap,
            smtpConfig: smtp,
            gmailOAuthConfig: oauth
        )

        do {
            try await store.addIMAPOrGmailAccount(
                account,
                password: gmailAuthMethod == .appPassword ? gmailAppPassword : nil,
                oauthToken: gmailAuthMethod == .oauth2 ? gmailOAuthToken : nil
            )
            dismiss()
        } catch {
            statusError = error.localizedDescription
        }
    }
}
