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
                        .navigationSplitViewColumnWidth(min: 310, ideal: 360, max: 460)
                } detail: {
                    MessageDetailView()
                }
            }

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassSurface(cornerRadius: 20)
                    .padding(.bottom, 18)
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
                .glassSurface(cornerRadius: 12)
                .padding(.bottom, 18)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        .sheet(isPresented: $showAddAccountSheet) {
            AddAccountSheet()
        }
    }

    private var onboardingView: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.18))
                    .frame(width: 76, height: 76)
                Image(systemName: "bolt.shield.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(.blue.gradient)
            }

            Text("Mailsy for Mac")
                .font(.largeTitle.weight(.bold))

            Text("Visualize your Mailsy inbox in a native Liquid Glass workspace, or connect your Gmail / IMAP account.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 12) {
                Button {
                    Task { await store.createDisposableMailsyAccount() }
                } label: {
                    Label("New Temp Email", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .glassSurface(cornerRadius: 10, isSelected: true)
                }
                .buttonStyle(.plain)

                Button {
                    Task {
                        let imported = await store.importFromLocalMailsyCLI()
                        if !imported {
                            showAddAccountSheet = true
                        }
                    }
                } label: {
                    Label("Import Local Mailsy", systemImage: "terminal")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .glassSurface(cornerRadius: 10)
                }
                .buttonStyle(.plain)

                Button {
                    showAddAccountSheet = true
                } label: {
                    Label("Connect Gmail / IMAP", systemImage: "envelope.badge")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .glassSurface(cornerRadius: 10)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}
