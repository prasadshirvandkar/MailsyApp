import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: MailStore
    @State private var showAddAccountSheet = false
    @State private var isSidebarVisible = true

    var body: some View {
        ZStack(alignment: .bottom) {
            WindowConfigurator()
                .frame(width: 0, height: 0)

            HStack(spacing: 0) {
                if isSidebarVisible {
                    SidebarView(
                        showAddAccountSheet: $showAddAccountSheet,
                        isSidebarVisible: $isSidebarVisible
                    )
                    .frame(width: 300)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                }

                if store.accounts.isEmpty {
                    onboardingView
                } else {
                    MessageDetailView(isSidebarVisible: $isSidebarVisible)
                }
            }
            .ignoresSafeArea(.container, edges: .top)

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassSurface(cornerRadius: 20, fillOpacity: 0.14)
                    .background(.ultraThinMaterial, in: Capsule())
                    .shadow(radius: 10)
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
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .shadow(radius: 10)
                .padding(.bottom, 18)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        .sheet(isPresented: $showAddAccountSheet) {
            AddAccountSheet()
        }
    }

    private var onboardingView: some View {
        VStack(spacing: 20) {
            Image(systemName: "bolt.shield.fill")
                .font(.system(size: 54))
                .foregroundStyle(.blue.gradient)

            Text("Mailsy for Mac")
                .font(.largeTitle.weight(.bold))

            Text("Visualize your Mailsy inbox in a translucent Liquid Glass workspace, or connect your Gmail / IMAP account.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 12) {
                Button {
                    Task { await store.createDisposableMailsyAccount() }
                } label: {
                    Label("New Temp Email", systemImage: "bolt.badge.plus")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassSurface(cornerRadius: 10, fillOpacity: 0.14, isSelected: true)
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
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassSurface(cornerRadius: 10, fillOpacity: 0.08)
                }
                .buttonStyle(.plain)

                Button {
                    showAddAccountSheet = true
                } label: {
                    Label("Connect Gmail / IMAP", systemImage: "envelope.badge")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassSurface(cornerRadius: 10, fillOpacity: 0.08)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .padding(40)
    }
}
