import SwiftUI

struct MessageListView: View {
    @EnvironmentObject private var store: MailStore
    @Binding var isSidebarVisible: Bool

    @State private var hoveredMessageID: String?
    @State private var copiedRecently = false

    var body: some View {
        VStack(spacing: 0) {
            // Top Header Bar
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    if !isSidebarVisible {
                        Spacer().frame(width: 64)
                        ModernIconButton(systemImage: "sidebar.left", helpText: "Show Sidebar") {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                isSidebarVisible = true
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.showUnreadOnly ? "Unread" : "Inbox")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        if let account = store.selectedAccount {
                            Button {
                                store.copyActiveEmailToClipboard()
                                copiedRecently = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                    copiedRecently = false
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Text(account.email)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(copiedRecently ? AppTheme.success : AppTheme.textSecondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Image(systemName: copiedRecently ? "checkmark" : "doc.on.doc")
                                        .font(.system(size: 10))
                                        .foregroundStyle(copiedRecently ? AppTheme.success : AppTheme.textMuted)
                                }
                            }
                            .buttonStyle(.plain)
                            .help("Click to copy email address (⇧⌘C)")
                        }
                    }

                    Spacer()

                    ModernIconButton(
                        systemImage: "arrow.clockwise",
                        helpText: "Refresh Inbox (⌘R)",
                        isSpinning: store.isLoading
                    ) {
                        Task { await store.refreshSelectedAccount() }
                    }
                }

                // Modern Search Input
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textMuted)

                    TextField("Search messages…", text: $store.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(AppTheme.textPrimary)

                    if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppTheme.surfaceBG, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(AppTheme.borderSubtle, lineWidth: 0.75)
                )
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 12)

            Rectangle()
                .fill(AppTheme.borderSubtle)
                .frame(height: 1)

            // Message List or Modern Empty State
            if store.selectedAccount == nil {
                emptyState(
                    icon: "tray",
                    title: "No Account Selected",
                    subtitle: "Choose an account on the left or generate a new temporary email."
                )
            } else if store.currentMessages.isEmpty && !store.isLoading {
                if store.searchQuery.isEmpty {
                    waitingForMailEmptyState
                } else {
                    emptyState(
                        icon: "magnifyingglass",
                        title: "No Matching Emails",
                        subtitle: "No messages matched \"\(store.searchQuery)\"."
                    )
                }
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 4) {
                        ForEach(store.currentMessages) { message in
                            messageRow(message)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                }
            }
        }
        .background(AppTheme.listBG)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(AppTheme.borderSubtle)
                .frame(width: 1)
        }
    }

    // MARK: - Rows & Empty States

    private func messageRow(_ message: MailMessage) -> some View {
        let isSelected = store.selectedMessageID == message.id
        let isHovering = hoveredMessageID == message.id
        let color = AppTheme.avatarColor(for: message.from.address)

        return Button {
            Task { await store.selectMessage(message) }
        } label: {
            HStack(alignment: .top, spacing: 11) {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(color.opacity(0.18))
                        .frame(width: 34, height: 34)
                        .overlay(
                            Text(message.from.initials)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(color)
                        )

                    if !message.seen {
                        Circle()
                            .fill(AppTheme.accent)
                            .frame(width: 9, height: 9)
                            .overlay(
                                Circle()
                                    .stroke(AppTheme.listBG, lineWidth: 1.5)
                            )
                            .offset(x: 2, y: -2)
                    }
                }
                .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(message.from.displayName)
                            .font(.system(size: 13, weight: message.seen ? .medium : .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text(Self.relativeDate(message.receivedAt))
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textMuted)
                    }

                    HStack(spacing: 5) {
                        Text(message.subject)
                            .font(.system(size: 12.5, weight: message.seen ? .regular : .medium))
                            .foregroundStyle(message.seen ? AppTheme.textSecondary : AppTheme.textPrimary)
                            .lineLimit(1)
                        if message.hasAttachments {
                            Image(systemName: "paperclip")
                                .font(.system(size: 10.5))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }

                    if !message.intro.isEmpty {
                        Text(message.intro)
                            .font(.system(size: 11.5))
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(2)
                    }
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? AppTheme.surfaceSelected : (isHovering ? AppTheme.surfaceHover : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? AppTheme.borderStrong : Color.clear, lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoveredMessageID = $0 ? message.id : nil }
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

    private var waitingForMailEmptyState: some View {
        VStack(spacing: 14) {
            Spacer()

            ZStack {
                Circle()
                    .fill(AppTheme.accentSoft)
                    .frame(width: 52, height: 52)
                Image(systemName: "tray.and.arrow.down")
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(AppTheme.accent)
            }

            VStack(spacing: 4) {
                Text("Inbox is quiet")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                HStack(spacing: 6) {
                    Circle()
                        .fill(AppTheme.success)
                        .frame(width: 6, height: 6)
                    Text("Listening for incoming mail")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if let email = store.selectedAccount?.email {
                Button {
                    store.copyActiveEmailToClipboard()
                    copiedRecently = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedRecently = false
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(email)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: copiedRecently ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundStyle(copiedRecently ? AppTheme.success : AppTheme.accent)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppTheme.surfaceBG, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(AppTheme.borderStrong, lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func emptyState(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 26))
                .foregroundStyle(AppTheme.textMuted)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 240)
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private static func relativeDate(_ date: Date) -> String {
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
