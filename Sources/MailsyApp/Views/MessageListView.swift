import SwiftUI

struct MessageListView: View {
    @EnvironmentObject private var store: MailStore

    var body: some View {
        Group {
            if store.selectedAccount == nil {
                ContentUnavailableView(
                    "No Account Selected",
                    systemImage: "tray",
                    description: Text("Select an account from the sidebar or generate a new temp email.")
                )
            } else if store.currentMessages.isEmpty && !store.isLoading {
                ContentUnavailableView(
                    store.searchQuery.isEmpty ? "Inbox is Empty" : "No Matching Messages",
                    systemImage: "envelope.open",
                    description: Text(
                        store.searchQuery.isEmpty
                            ? "Emails sent to \(store.selectedAccount?.email ?? "") will appear here."
                            : "Try a different search query."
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
                        MessageRowView(message: message)
                            .tag(message.id)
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
                }
                .listStyle(.inset(alternatesRowBackgrounds: false))
            }
        }
        .searchable(text: $store.searchQuery, placement: .toolbar, prompt: "Search")
        .navigationTitle(store.selectedAccount?.email ?? "Inbox")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if store.selectedAccount != nil {
                    Button {
                        store.copyActiveEmailToClipboard()
                    } label: {
                        Label("Copy Email", systemImage: "doc.on.doc")
                    }
                    .help("Copy active email address (⇧⌘C)")

                    Button {
                        Task { await store.refreshSelectedAccount() }
                    } label: {
                        if store.isLoading {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("Refresh", systemImage: "arrow.clockwise")
                        }
                    }
                    .help("Refresh inbox (⌘R)")
                }
            }
        }
    }
}

private struct MessageRowView: View {
    let message: MailMessage

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(message.seen ? Color.clear : Color.accentColor)
                .frame(width: 8, height: 8)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(message.from.displayName)
                        .font(.system(size: 13, weight: message.seen ? .medium : .bold))
                        .lineLimit(1)
                    Spacer()
                    Text(Self.relativeDate(message.receivedAt))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 4) {
                    Text(message.subject)
                        .font(.system(size: 12.5, weight: message.seen ? .regular : .semibold))
                        .lineLimit(1)
                    if message.hasAttachments {
                        Image(systemName: "paperclip")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                if !message.intro.isEmpty {
                    Text(message.intro)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 5)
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
