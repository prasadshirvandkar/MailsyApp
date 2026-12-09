import SwiftUI

struct MessageDetailView: View {
    @EnvironmentObject private var store: MailStore
    @Binding var isSidebarVisible: Bool
    @State private var renderMode: MessageRenderMode = .html
    @State private var rawSourceText: String?

    var body: some View {
        Group {
            if let message = store.selectedMessage {
                VStack(spacing: 0) {
                    topActionBar(for: message)
                    headerView(for: message)
                    Divider()
                        .overlay(Color.white.opacity(0.08))

                    if !message.attachments.isEmpty {
                        attachmentsBar(message.attachments)
                        Divider()
                            .overlay(Color.white.opacity(0.08))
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
                VStack(spacing: 0) {
                    if !isSidebarVisible {
                        HStack {
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    isSidebarVisible = true
                                }
                            } label: {
                                Image(systemName: "sidebar.left")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 76)
                            Spacer()
                        }
                        .padding(.top, 10)
                    }

                    ContentUnavailableView(
                        "No Message Selected",
                        systemImage: "envelope.open",
                        description: Text("Select an email from the Liquid Glass sidebar to view its HTML or plain-text content.")
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private func topActionBar(for message: MailMessage) -> some View {
        HStack(spacing: 10) {
            if !isSidebarVisible {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isSidebarVisible = true
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .padding(.leading, 64)
            }

            Picker("View Mode", selection: $renderMode) {
                ForEach(MessageRenderMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 260)
            .onChange(of: renderMode) { _, newValue in
                if newValue == .rawSource && rawSourceText == nil {
                    Task {
                        rawSourceText = await store.loadRawSource(for: message)
                    }
                }
            }

            Spacer()

            Button {
                Task { await store.setReadStatus(message, seen: !message.seen) }
            } label: {
                Label(
                    message.seen ? "Mark Unread" : "Mark Read",
                    systemImage: message.seen ? "envelope.badge" : "envelope.open"
                )
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .glassSurface(cornerRadius: 7, fillOpacity: 0.06)
            }
            .buttonStyle(.plain)

            Button(role: .destructive) {
                Task { await store.deleteMessage(message) }
            } label: {
                Image(systemName: "trash")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.red.opacity(0.9))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .glassSurface(cornerRadius: 7, fillOpacity: 0.06)
            }
            .buttonStyle(.plain)
            .help("Delete message (⌫)")
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private func headerView(for message: MailMessage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message.subject)
                .font(.title2.weight(.semibold))
                .textSelection(.enabled)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("From:")
                            .foregroundStyle(.secondary)
                        Text("\(message.from.displayName) <\(message.from.address)>")
                            .fontWeight(.medium)
                            .textSelection(.enabled)
                    }
                    .font(.callout)

                    if !message.to.isEmpty {
                        HStack(spacing: 6) {
                            Text("To:")
                                .foregroundStyle(.secondary)
                            Text(message.to.map(\.address).joined(separator: ", "))
                                .textSelection(.enabled)
                        }
                        .font(.caption)
                    }
                }

                Spacer()

                Text(message.receivedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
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
                    .glassSurface(cornerRadius: 8, fillOpacity: 0.06)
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
