import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var store: MailStore
    @Binding var showAddAccountSheet: Bool

    @State private var hoveredMessageID: String?

    var body: some View {
        VStack(spacing: 0) {
            // Top Controls: New Temp Email + Account Switcher + Add Account
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Button {
                        Task { await store.createDisposableMailsyAccount() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 13, weight: .semibold))
                            Text("New Temp Email")
                                .font(.system(size: 13, weight: .semibold))
                            if store.isLoading {
                                ProgressView()
                                    .controlSize(.mini)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .glassSurface(cornerRadius: 10, isSelected: true)
                    }
                    .buttonStyle(.plain)
                    .help("Generate a new Mailsy disposable address (⌘N)")

                    Button {
                        showAddAccountSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 34, height: 34)
                            .glassSurface(cornerRadius: 10)
                    }
                    .buttonStyle(.plain)
                    .help("Add Mailsy, IMAP, or Gmail account")
                }

                // Compact Account Switcher
                if !store.accounts.isEmpty {
                    accountSwitcherBar
                }

                // Inline Search Bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    TextField("Search subject, sender, or preview…", text: $store.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                    if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 10)

            Divider()

            // Spacious Inbox Message List
            if store.selectedAccount == nil {
                ContentUnavailableView(
                    "No Account",
                    systemImage: "tray",
                    description: Text("Create a temp email or import your local mailsy CLI.")
                )
            } else if store.currentMessages.isEmpty && !store.isLoading {
                ContentUnavailableView(
                    store.searchQuery.isEmpty ? "Inbox Empty" : "No Matches",
                    systemImage: "envelope.open",
                    description: Text(
                        store.searchQuery.isEmpty
                            ? "Waiting for emails to \(store.selectedAccount?.email ?? "")"
                            : "Try another search term."
                    )
                )
            } else {
                List(selection: Binding(
                    get: { store.selectedMessageID },
                    set: { newID in
                        if let newID, let msg = store.currentMessages.first(where: { $0.id == newID }) {
                            Task { await store.selectMessage(msg) }
                        } else {
                            store.selectedMessageID = newID
                        }
                    }
                )) {
                    ForEach(store.currentMessages) { message in
                        messageRow(message)
                            .tag(message.id)
                            .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                            .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.sidebar)
            }

            Divider()

            // Bottom Pinned Footer
            bottomFooter
        }
    }

    // MARK: - Subviews

    private var accountSwitcherBar: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(store.accounts) { account in
                    Button {
                        store.selectedAccountID = account.id
                        store.selectedMessageID = nil
                        Task { await store.refreshSelectedAccount() }
                    } label: {
                        HStack {
                            Label(account.email, systemImage: account.providerType.systemImage)
                            if account.id == store.selectedAccountID {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }

                Divider()

                Button {
                    Task { _ = await store.importFromLocalMailsyCLI() }
                } label: {
                    Label("Import Local Mailsy CLI", systemImage: "terminal")
                }

                Button {
                    showAddAccountSheet = true
                } label: {
                    Label("Connect Gmail / IMAP…", systemImage: "envelope.badge")
                }

                if let active = store.selectedAccount {
                    Divider()
                    Button("Remove \(active.email)", role: .destructive) {
                        Task { await store.removeAccount(active, deleteRemote: false) }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: store.selectedAccount?.providerType.systemImage ?? "person.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(.blue)
                    Text(store.selectedAccount?.email ?? "Select Account")
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .menuStyle(.borderlessButton)

            Button {
                store.copyActiveEmailToClipboard()
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 12))
                    .frame(width: 28, height: 28)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Copy active email (⇧⌘C)")

            Button {
                Task { await store.refreshSelectedAccount() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12))
                    .frame(width: 28, height: 28)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Refresh inbox (⌘R)")
        }
    }

    private func messageRow(_ message: MailMessage) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack(alignment: .topLeading) {
                Circle()
                    .fill(avatarColor(for: message.from.address).opacity(0.2))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Text(message.from.initials)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(avatarColor(for: message.from.address))
                    )

                if !message.seen {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 9, height: 9)
                        .offset(x: -1, y: -1)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(message.from.displayName)
                        .font(.system(size: 13.5, weight: message.seen ? .medium : .bold))
                        .lineLimit(1)
                    Spacer()
                    Text(Self.compactRelativeDate(message.receivedAt))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Text(message.subject)
                    .font(.system(size: 12.5, weight: message.seen ? .regular : .semibold))
                    .lineLimit(1)

                if !message.intro.isEmpty {
                    Text(message.intro)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .contextMenu {
            Button(message.seen ? "Mark as Unread" : "Mark as Read") {
                Task { await store.setReadStatus(message, seen: !message.seen) }
            }
            Button("Copy Sender Address") {
                store.copyToClipboard(message.from.address)
            }
            Divider()
            Button("Delete", role: .destructive) {
                Task { await store.deleteMessage(message) }
            }
        }
    }

    private var bottomFooter: some View {
        HStack(spacing: 10) {
            let activeEmail = store.selectedAccount?.email ?? "No Account"
            let initials = String(activeEmail.prefix(2)).uppercased()

            Circle()
                .fill(Color.green.opacity(0.22))
                .frame(width: 24, height: 24)
                .overlay(
                    Text(initials)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.green)
                )

            VStack(alignment: .leading, spacing: 0) {
                Text(activeEmail)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let id = store.selectedAccountID {
                    let unread = store.unreadCount(for: id)
                    Text("\(store.currentMessages.count) messages · \(unread) unread")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Toggle(isOn: $store.showUnreadOnly) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                    .font(.system(size: 14))
            }
            .toggleStyle(.button)
            .buttonStyle(.borderless)
            .help("Show Unread Only")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func avatarColor(for email: String) -> Color {
        let palette: [Color] = [.blue, .indigo, .purple, .teal, .orange, .pink]
        return palette[abs(email.hashValue) % palette.count]
    }

    private static func compactRelativeDate(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            return date.formatted(date: .abbreviated, time: .omitted)
        }
    }
}
