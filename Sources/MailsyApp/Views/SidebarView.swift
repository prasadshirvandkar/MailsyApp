import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var store: MailStore
    @Binding var showAddAccountSheet: Bool

    var body: some View {
        List(selection: Binding(
            get: { store.selectedAccountID },
            set: { newID in
                if let newID {
                    store.selectedAccountID = newID
                    store.selectedMessageID = nil
                    Task { await store.refreshSelectedAccount() }
                }
            }
        )) {
            Section("Filter") {
                Button {
                    store.showUnreadOnly = false
                } label: {
                    HStack {
                        Label("Inbox", systemImage: "tray")
                        Spacer()
                        if !store.showUnreadOnly {
                            Image(systemName: "checkmark")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)

                Button {
                    store.showUnreadOnly = true
                } label: {
                    HStack {
                        Label("Unread", systemImage: "envelope.badge")
                        Spacer()
                        if let id = store.selectedAccountID {
                            let unread = store.unreadCount(for: id)
                            if unread > 0 {
                                Text("\(unread)")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(.blue.opacity(0.15), in: Capsule())
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            Section("Accounts") {
                ForEach(store.accounts) { account in
                    HStack(spacing: 8) {
                        Image(systemName: account.providerType.systemImage)
                            .foregroundStyle(account.id == store.selectedAccountID ? Color.accentColor : .secondary)
                            .frame(width: 16)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(account.email)
                                .font(.body)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text(account.providerType.displayName)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        let unread = store.unreadCount(for: account.id)
                        if unread > 0 {
                            Text("\(unread)")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(.secondary.opacity(0.2), in: Capsule())
                        }
                    }
                    .padding(.vertical, 2)
                    .tag(account.id)
                    .contextMenu {
                        Button("Copy Email Address") {
                            store.copyToClipboard(account.email)
                        }
                        Divider()
                        Button("Remove from App", role: .destructive) {
                            Task { await store.removeAccount(account, deleteRemote: false) }
                        }
                        if account.providerType == .mailsy {
                            Button("Dispose Account Permanently", role: .destructive) {
                                Task { await store.removeAccount(account, deleteRemote: true) }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Divider()
                HStack(spacing: 8) {
                    Button {
                        Task { await store.createDisposableMailsyAccount() }
                    } label: {
                        Label("New Temp", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .disabled(store.isLoading)
                    .help("Generate a new Mailsy disposable address (⌘N)")

                    Button {
                        showAddAccountSheet = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .help("Add Mailsy, IMAP, or Gmail account")
                }
                .padding(10)
            }
            .background(.bar)
        }
        .navigationTitle("Mailsy")
    }
}
