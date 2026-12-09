import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: MailStore
    @State private var showAddAccountSheet = false
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        ZStack(alignment: .bottom) {
            if store.accounts.isEmpty {
                onboardingView
            } else {
                NavigationSplitView(columnVisibility: $columnVisibility) {
                    SidebarView(showAddAccountSheet: $showAddAccountSheet)
                        .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 280)
                } content: {
                    MessageListView()
                        .navigationSplitViewColumnWidth(min: 280, ideal: 330, max: 440)
                } detail: {
                    MessageDetailView()
                }
            }

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(radius: 6)
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let err = store.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                    Text(err)
                        .font(.caption)
                        .lineLimit(2)
                    Button("Dismiss") {
                        store.errorMessage = nil
                    }
                    .buttonStyle(.borderless)
                    .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                .shadow(radius: 6)
                .padding(.bottom, 16)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        .sheet(isPresented: $showAddAccountSheet) {
            AddAccountSheet()
        }
    }

    private var onboardingView: some View {
        VStack(spacing: 20) {
            Image(systemName: "envelope.badge.shield.half.filled")
                .font(.system(size: 52))
                .foregroundStyle(Color.accentColor)

            Text("Welcome to Mailsy")
                .font(.largeTitle.weight(.bold))

            Text("View your disposable Mailsy emails natively on macOS, or connect an IMAP / Gmail account.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 12) {
                Button {
                    Task { await store.createDisposableMailsyAccount() }
                } label: {
                    Label("New Temp Email", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    Task {
                        let imported = await store.importFromLocalMailsyCLI()
                        if !imported {
                            showAddAccountSheet = true
                        }
                    }
                } label: {
                    Label("Import Local Mailsy", systemImage: "terminal")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                Button {
                    showAddAccountSheet = true
                } label: {
                    Label("Connect Gmail / IMAP", systemImage: "server.rack")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}
