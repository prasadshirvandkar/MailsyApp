import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var store: MailStore
    @Binding var showAddAccountSheet: Bool
    @Binding var isSidebarVisible: Bool

    @State private var showSearchBar = false
    @State private var hoveredMessageID: String?
    @State private var hoveredAccountID: UUID?

    var body: some View {
        VStack(spacing: 0) {
            // Top bar aligned next to macOS traffic lights
            topToolbar
                .padding(.top, 10)
                .padding(.bottom, 10)
                .padding(.leading, 76) // Clear space for traffic lights
                .padding(.trailing, 12)

            if showSearchBar {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Search mails…", text: $store.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.subheadline)
                    if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .glassSurface(cornerRadius: 8, fillOpacity: 0.08)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Primary Glass Pill Action (like "New Chat" in Cursor)
                    VStack(spacing: 4) {
                        Button {
                            Task { await store.createDisposableMailsyAccount() }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "bolt.shield")
                                    .font(.subheadline.weight(.medium))
                                Text("New Temp Email")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                if store.isLoading {
                                    ProgressView()
                                        .controlSize(.mini)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .glassSurface(cornerRadius: 8, fillOpacity: 0.09)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        sidebarActionRow(icon: "envelope.badge", title: "Connect Gmail / IMAP") {
                            showAddAccountSheet = true
                        }

                        sidebarActionRow(icon: "terminal", title: "Import Local Mailsy") {
                            Task {
                                let ok = await store.importFromLocalMailsyCLI()
                                if !ok {
                                    showAddAccountSheet = true
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)

                    // Accounts Section
                    if !store.accounts.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Accounts")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    showAddAccountSheet = true
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Add Account")
                            }
                            .padding(.horizontal, 14)

                            ForEach(store.accounts) { account in
                                accountRow(account)
                            }
                            .padding(.horizontal, 10)
                        }
                    }

                    // Inbox Messages Section
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(store.showUnreadOnly ? "Unread" : "Inbox")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if let id = store.selectedAccountID {
                                let unread = store.unreadCount(for: id)
                                if unread > 0 {
                                    Text("\(unread) unread")
                                        .font(.caption2)
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .padding(.horizontal, 14)

                        if store.selectedAccount == nil {
                            Text("No account selected")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                        } else if store.currentMessages.isEmpty && !store.isLoading {
                            Text(store.searchQuery.isEmpty ? "No messages yet" : "No matches")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                        } else {
                            LazyVStack(spacing: 2) {
                                ForEach(store.currentMessages) { message in
                                    messageRow(message)
                                }
                            }
                            .padding(.horizontal, 10)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Divider()
                .overlay(Color.white.opacity(0.08))

            // Bottom Footer (Cursor-style user/account bar)
            bottomFooter
        }
        .background(
            ZStack {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.01)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.28),
                            Color.white.opacity(0.05),
                            Color.white.opacity(0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        )
        .shadow(color: .black.opacity(0.35), radius: 14, x: 0, y: 4)
    }

    // MARK: - Subviews

    private var topToolbar: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isSidebarVisible.toggle()
                }
            } label: {
                Image(systemName: "sidebar.left")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Toggle Sidebar")

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    showSearchBar.toggle()
                    if !showSearchBar { store.searchQuery = "" }
                }
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline)
                    .foregroundStyle(showSearchBar ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .help("Search Inbox (⌘F)")

            Spacer()

            Button {
                Task { await store.refreshSelectedAccount() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Refresh Inbox (⌘R)")
        }
    }

    private func sidebarActionRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.primary.opacity(0.9))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func accountRow(_ account: MailAccount) -> some View {
        let isSelected = account.id == store.selectedAccountID
        let isHovered = hoveredAccountID == account.id

        return Button {
            store.selectedAccountID = account.id
            store.selectedMessageID = nil
            Task { await store.refreshSelectedAccount() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: account.providerType.systemImage)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .blue : .secondary)
                    .frame(width: 16)

                Text(account.email)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer()

                if isHovered {
                    Button {
                        store.copyToClipboard(account.email)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy address")
                } else {
                    let unread = store.unreadCount(for: account.id)
                    if unread > 0 {
                        Text("\(unread)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glassSurface(
                cornerRadius: 7,
                fillOpacity: isSelected ? 0.12 : (isHovered ? 0.05 : 0.0),
                isSelected: isSelected
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredAccountID = hovering ? account.id : nil
        }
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

    private func messageRow(_ message: MailMessage) -> some View {
        let isSelected = store.selectedMessageID == message.id
        let isHovered = hoveredMessageID == message.id

        return Button {
            Task { await store.selectMessage(message) }
        } label: {
            HStack(alignment: .center, spacing: 8) {
                // Unread dot or mail icon
                if !message.seen {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 7, height: 7)
                        .frame(width: 14)
                } else {
                    Image(systemName: "envelope.open")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(width: 14)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(message.from.displayName)
                            .font(.subheadline.weight(message.seen ? .regular : .semibold))
                            .lineLimit(1)
                        Spacer()
                        Text(Self.compactRelativeDate(message.receivedAt))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    Text(message.subject)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .glassSurface(
                cornerRadius: 8,
                fillOpacity: isSelected ? 0.12 : (isHovered ? 0.05 : 0.0),
                isSelected: isSelected
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredMessageID = hovering ? message.id : nil
        }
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

            Text(activeEmail)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(.primary.opacity(0.9))

            Spacer()

            Button {
                store.copyActiveEmailToClipboard()
            } label: {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.body)
                    .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)
            .disabled(store.selectedAccount == nil)
            .help("Copy active email address (⇧⌘C)")

            Button {
                store.showUnreadOnly.toggle()
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.caption)
                    .foregroundStyle(store.showUnreadOnly ? .blue : .secondary)
            }
            .buttonStyle(.plain)
            .help("Toggle Unread Only")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private static func compactRelativeDate(_ date: Date) -> String {
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "now" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h" }
        let days = hours / 24
        return "\(days)d"
    }
}
