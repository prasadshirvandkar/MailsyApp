import SwiftUI

struct MessageDetailView: View {
    @EnvironmentObject private var store: MailStore
    @State private var renderMode: MessageRenderMode = .html
    @State private var rawSourceText: String?

    var body: some View {
        Group {
            if let message = store.selectedMessage {
                VStack(spacing: 0) {
                    headerView(for: message)
                    Divider()

                    if !message.attachments.isEmpty {
                        attachmentsBar(message.attachments)
                        Divider()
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
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Picker("View Mode", selection: $renderMode) {
                            ForEach(MessageRenderMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: renderMode) { _, newValue in
                            if newValue == .rawSource && rawSourceText == nil {
                                Task {
                                    rawSourceText = await store.loadRawSource(for: message)
                                }
                            }
                        }

                        Button {
                            Task { await store.setReadStatus(message, seen: !message.seen) }
                        } label: {
                            Label(
                                message.seen ? "Mark Unread" : "Mark Read",
                                systemImage: message.seen ? "envelope.badge" : "envelope.open"
                            )
                        }
                        .help(message.seen ? "Mark as unread" : "Mark as read")

                        Button(role: .destructive) {
                            Task { await store.deleteMessage(message) }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .help("Delete message (⌫)")
                    }
                }
            } else {
                ContentUnavailableView(
                    "No Message Selected",
                    systemImage: "envelope",
                    description: Text("Select a message from the list to read its contents.")
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }

    @ViewBuilder
    private func headerView(for message: MailMessage) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(Color.accentColor.opacity(0.15))
                .frame(width: 40, height: 40)
                .overlay(
                    Text(message.from.initials)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(message.subject)
                        .font(.title3.weight(.semibold))
                        .textSelection(.enabled)
                    Spacer()
                    Text(message.receivedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("From: \(message.from.displayName) <\(message.from.address)>")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)

                if !message.to.isEmpty {
                    Text("To: \(message.to.map(\.address).joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    @ViewBuilder
    private func attachmentsBar(_ attachments: [MailAttachment]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(attachments) { att in
                    HStack(spacing: 6) {
                        Image(systemName: "doc")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(att.filename)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Text(att.formattedSize)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private func bodyContentView(for message: MailMessage) -> some View {
        if store.isLoadingDetail && !message.isDetailLoaded {
            ProgressView("Loading message…")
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
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                }
            }
        }
    }

    private func plainTextView(_ text: String) -> some View {
        ScrollView {
            Text(text.isEmpty ? "(Empty body)" : text)
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
    }
}
