import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var store: MailStore
    @Binding var showAddAccountSheet: Bool
    @Binding var isSidebarVisible: Bool

    @State private var hoveredNav: String?
    @State private var hoveredAccountID: UUID?
    @State private var isHoveringNewTemp = false

    var body: some View {
        VStack(spacing: 0) {
            // Top bar aligned with macOS traffic lights
            HStack(spacing: 8) {
                Spacer()
                    .frame(width: 68) // Space for traffic lights

                HStack(spacing: 6) {
                    Circle()
                        .fill(AppTheme.success)
                        .frame(width: 7, height: 7)
                    Text("Mailsy")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                }

                Spacer()

                ModernIconButton(
                    systemImage: "sidebar.left",
                    helpText: "Hide Sidebar"
                ) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isSidebarVisible = false
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 12)

            // Primary Action Button: New Temp Email
            Button {
                Task { await store.createDisposableMailsyAccount() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text("New Temp Email")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    if store.isLoading {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        KeycapBadge(text: "⌘N")
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isHoveringNewTemp ? AppTheme.surfaceHover : AppTheme.surfaceBG)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.14), Color.white.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.8
                        )
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHoveringNewTemp = $0 }
            .disabled(store.isLoading)
            .padding(.horizontal, 12)
            .padding(.bottom, 16)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    // MAILBOX section
                    VStack(alignment: .leading, spacing: 3) {
                        sectionHeader("MAILBOX")

                        navRow(
                            id: "inbox",
                            title: "Inbox",
                            icon: "tray.fill",
                            count: store.selectedAccountID.map { (store.messagesByAccount[$0] ?? []).count } ?? 0,
                            isSelected: !store.showUnreadOnly
                        ) {
                            store.showUnreadOnly = false
                        }

                        navRow(
                            id: "unread",
                            title: "Unread",
                            icon: "circle.inset.filled",
                            count: store.selectedAccountID.map { store.unreadCount(for: $0) } ?? 0,
                            highlightCount: true,
                            isSelected: store.showUnreadOnly
                        ) {
                            store.showUnreadOnly = true
                        }
                    }

                    // ACCOUNTS section
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            sectionHeader("ACCOUNTS")
                            Spacer()
                            Button {
                                showAddAccountSheet = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .frame(width: 20, height: 20)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help("Add Account (Mailsy, IMAP, Gmail)")
                            .padding(.trailing, 10)
                        }

                        if store.accounts.isEmpty {
                            Text("No accounts yet")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textMuted)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                        } else {
                            ForEach(store.accounts) { account in
                                accountRow(account)
                            }
                        }
                    }
                }
                .padding(.bottom, 16)
            }

            // Bottom Utility Bar
            VStack(spacing: 0) {
                Rectangle()
                    .fill(AppTheme.borderSubtle)
                    .frame(height: 1)

                VStack(spacing: 2) {
                    footerActionRow(icon: "terminal", title: "Import Local Mailsy") {
                        Task {
                            let ok = await store.importFromLocalMailsyCLI()
                            if !ok { showAddAccountSheet = true }
                        }
                    }

                    footerActionRow(icon: "envelope.badge", title: "Connect Gmail / IMAP") {
                        showAddAccountSheet = true
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
            }
        }
        .background(AppTheme.sidebarBG)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(AppTheme.borderSubtle)
                .frame(width: 1)
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10.5, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(AppTheme.textMuted)
            .padding(.horizontal, 14)
            .padding(.bottom, 2)
    }

    private func navRow(
        id: String,
        title: String,
        icon: String,
        count: Int,
        highlightCount: Bool = false,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let isHovering = hoveredNav == id

        return Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textSecondary)
                    .frame(width: 16)

                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)

                Spacer()

                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(highlightCount ? AppTheme.accent : AppTheme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            (highlightCount ? AppTheme.accentSoft : Color.white.opacity(0.06)),
                            in: Capsule()
                        )
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? AppTheme.surfaceSelected : (isHovering ? AppTheme.surfaceHover : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .onHover { hoveredNav = $0 ? id : nil }
    }

    private func accountRow(_ account: MailAccount) -> some View {
        let isSelected = account.id == store.selectedAccountID
        let isHovering = hoveredAccountID == account.id
        let color = AppTheme.avatarColor(for: account.email)

        return Button {
            store.selectedAccountID = account.id
            store.selectedMessageID = nil
            Task { await store.refreshSelectedAccount() }
        } label: {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(color.opacity(0.18))
                        .frame(width: 24, height: 24)
                    Image(systemName: account.providerType.systemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(color)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(account.email)
                        .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                        .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(account.providerType.displayName)
                        .font(.system(size: 10.5))
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if isHovering {
                    Button {
                        store.copyToClipboard(account.email)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                    .help("Copy email")
                } else {
                    let unread = store.unreadCount(for: account.id)
                    if unread > 0 {
                        Text("\(unread)")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(AppTheme.accent, in: Capsule())
                    }
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? AppTheme.surfaceSelected : (isHovering ? AppTheme.surfaceHover : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? AppTheme.borderStrong : Color.clear, lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .onHover { hoveredAccountID = $0 ? account.id : nil }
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

    private func footerActionRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        let isHovering = hoveredNav == title
        return Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: 16)
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(isHovering ? AppTheme.textPrimary : AppTheme.textSecondary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isHovering ? AppTheme.surfaceHover : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoveredNav = $0 ? title : nil }
    }
}
