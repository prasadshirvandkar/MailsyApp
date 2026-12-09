import SwiftUI

struct MessageDetailView: View {
    @EnvironmentObject private var store: MailStore
    @State private var renderMode: MessageRenderMode = .html
    @State private var rawSourceText: String?

    var body: some View {
        Group {
            if let message = store.selectedMessage {
                VStack(spacing: 0) {
                    topActionBar(for: message)

                    Rectangle()
                        .fill(AppTheme.borderSubtle)
                        .frame(height: 1)

                    headerView(for: message)

                    Rectangle()
                        .fill(AppTheme.borderSubtle)
                        .frame(height: 1)

                    if !message.attachments.isEmpty {
                        attachmentsBar(message.attachments)
                        Rectangle()
                            .fill(AppTheme.borderSubtle)
                            .frame(height: 1)
                    }

                    bodyContentView(for: message)
                }
                .onAppear {
                    renderMode = store.settings.defaultRenderMode
                    rawSourceText = message.rawSource
                }
                .onChange(of: message.id) { _, _ in
                    renderMode = store.settings.defaultRenderMode
                    rawSourceText = message.rawSource
                }
            } else {
                shortcutEmptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.windowBG)
    }

    // MARK: - Top Bar & Header

    @ViewBuilder
    private func topActionBar(for message: MailMessage) -> some View {
        HStack(spacing: 8) {
            // Custom Segmented Pill Switcher (HTML / Plain Text / Raw Source)
            HStack(spacing: 2) {
                ForEach(MessageRenderMode.allCases) { mode in
                    let isSelected = renderMode == mode
                    Button {
                        withAnimation(.easeInOut(duration: 0.14)) {
                            renderMode = mode
                        }
                        if mode == .rawSource && rawSourceText == nil {
                            Task {
                                rawSourceText = await store.loadRawSource(for: message)
                            }
                        }
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isSelected ? AppTheme.surfaceSelected : Color.clear)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(AppTheme.surfaceBG, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(AppTheme.borderSubtle, lineWidth: 0.75)
            )

            Spacer()

            ModernIconButton(
                systemImage: message.seen ? "envelope.badge" : "envelope.open",
                helpText: message.seen ? "Mark as Unread" : "Mark as Read"
            ) {
                Task { await store.setReadStatus(message, seen: !message.seen) }
            }

            ModernIconButton(
                systemImage: "doc.on.doc",
                helpText: "Copy Sender Address"
            ) {
                store.copyToClipboard(message.from.address)
            }

            ModernIconButton(
                systemImage: "trash",
                helpText: "Delete Message (⌫)",
                tint: AppTheme.danger.opacity(0.85)
            ) {
                Task { await store.deleteMessage(message) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func headerView(for message: MailMessage) -> some View {
        let color = AppTheme.avatarColor(for: message.from.address)

        HStack(alignment: .top, spacing: 14) {
            Circle()
                .fill(color.opacity(0.18))
                .frame(width: 40, height: 40)
                .overlay(
                    Text(message.from.initials)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(color)
                )

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(message.subject)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .textSelection(.enabled)

                    Spacer()

                    Text(message.receivedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 11.5))
                        .foregroundStyle(AppTheme.textMuted)
                }

                HStack(spacing: 6) {
                    Text(message.from.displayName)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("<\(message.from.address)>")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .textSelection(.enabled)

                if !message.to.isEmpty {
                    Text("To: \(message.to.map(\.address).joined(separator: ", "))")
                        .font(.system(size: 11.5))
                        .foregroundStyle(AppTheme.textMuted)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
    }

    @ViewBuilder
    private func attachmentsBar(_ attachments: [MailAttachment]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(attachments) { att in
                    HStack(spacing: 7) {
                        Image(systemName: "doc.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.accent)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(att.filename)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                            Text(att.formattedSize)
                                .font(.system(size: 10))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppTheme.surfaceBG, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(AppTheme.borderSubtle, lineWidth: 0.75)
                    )
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 9)
        }
    }

    @ViewBuilder
    private func bodyContentView(for message: MailMessage) -> some View {
        if store.isLoadingDetail && !message.isDetailLoaded {
            VStack(spacing: 10) {
                ProgressView()
                Text("Loading message…")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            switch renderMode {
            case .html:
                if let html = message.htmlBody, !html.isEmpty {
                    WebMailView(htmlContent: html, blockRemoteImages: store.settings.blockRemoteImages)
                } else if let text = message.textBody, !text.isEmpty {
                    plainTextView(text)
                } else {
                    plainTextView(message.intro)
                }
            case .plainText:
                plainTextView(message.textBody ?? message.intro)
            case .rawSource:
                ScrollView {
                    Text(rawSourceText ?? "Loading raw RFC822 source…")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(AppTheme.textSecondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(22)
                }
            }
        }
    }

    private func plainTextView(_ text: String) -> some View {
        ScrollView {
            Text(text.isEmpty ? "(Empty body)" : text)
                .font(.system(size: 13.5))
                .lineSpacing(4)
                .foregroundStyle(AppTheme.textPrimary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
        }
    }

    // MARK: - Minimal Shortcut Empty State (Superhuman / Linear style)

    private var shortcutEmptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "envelope.open")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(AppTheme.textMuted)

            Text("Select a message to read")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            VStack(spacing: 8) {
                shortcutRow("New Disposable Email", key: "⌘N")
                shortcutRow("Copy Active Address", key: "⇧⌘C")
                shortcutRow("Refresh Inbox", key: "⌘R")
                shortcutRow("IMAP & Gmail Settings", key: "⌘,")
            }
            .padding(14)
            .frame(width: 260)
            .background(AppTheme.sidebarBG, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(AppTheme.borderSubtle, lineWidth: 0.75)
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func shortcutRow(_ label: String, key: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
            Spacer()
            KeycapBadge(text: key)
        }
    }
}
