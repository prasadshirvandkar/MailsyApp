import SwiftUI

@main
struct MailsyApp: App {
    @StateObject private var store = MailStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 1020, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Disposable Mailsy Address") {
                    Task { await store.createDisposableMailsyAccount() }
                }
                .keyboardShortcut("n", modifiers: .command)
            }

            CommandMenu("Mail") {
                Button("Refresh Inbox") {
                    Task { await store.refreshSelectedAccount() }
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("Copy Active Email Address") {
                    store.copyActiveEmailToClipboard()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(store.selectedAccount == nil)

                Divider()

                Button("Delete Selected Message") {
                    if let msg = store.selectedMessage {
                        Task { await store.deleteMessage(msg) }
                    }
                }
                .keyboardShortcut(.delete, modifiers: [])
                .disabled(store.selectedMessage == nil)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(store)
        }
    }
}
