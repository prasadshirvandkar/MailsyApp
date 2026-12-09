import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: MailStore
    @State private var showAddAccountSheet = false
    @State private var isSidebarVisible = true

    var body: some View {
        ZStack(alignment: .bottom) {
            ModernWindowConfigurator()
                .frame(width: 0, height: 0)

            AppTheme.windowBG
                .ignoresSafeArea()

            if store.accounts.isEmpty {
                onboardingView
            } else {
                HStack(spacing: 0) {
                    if isSidebarVisible {
                        SidebarView(
                            showAddAccountSheet: $showAddAccountSheet,
                            isSidebarVisible: $isSidebarVisible
                        )
                        .frame(width: 235)
                        .transition(.move(edge: .leading).combined(with: .opacity))
                    }

                    MessageListView(isSidebarVisible: $isSidebarVisible)
                        .frame(width: 335)

                    MessageDetailView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .ignoresSafeArea(.container, edges: .top)
            }

            if let toast = store.toastMessage {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.success)
                    Text(toast)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(AppTheme.surfaceSelected, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(AppTheme.borderStrong, lineWidth: 0.75)
                )
                .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
                .padding(.bottom, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let err = store.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.yellow)
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                    Button("Dismiss") {
                        store.errorMessage = nil
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(AppTheme.surfaceSelected, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(AppTheme.borderStrong, lineWidth: 0.75)
                )
                .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
                .padding(.bottom, 20)
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.18), value: store.toastMessage)
        .sheet(isPresented: $showAddAccountSheet) {
            AddAccountSheet()
        }
    }

    private var onboardingView: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(AppTheme.accentSoft)
                    .frame(width: 68, height: 68)
                Image(systemName: "bolt.shield.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(AppTheme.accent)
            }

            VStack(spacing: 8) {
                Text("Mailsy")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                Text("A fast, modern macOS inbox for your disposable Mailsy addresses — with IMAP and Gmail built in.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }

            HStack(spacing: 10) {
                Button {
                    Task { await store.createDisposableMailsyAccount() }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 12))
                        Text("New Temp Email")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    Task {
                        let imported = await store.importFromLocalMailsyCLI()
                        if !imported { showAddAccountSheet = true }
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "terminal")
                            .font(.system(size: 12))
                        Text("Import Local Mailsy")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 9)
                    .background(AppTheme.surfaceBG, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(AppTheme.borderStrong, lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    showAddAccountSheet = true
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "envelope.badge")
                            .font(.system(size: 12))
                        Text("Connect Gmail / IMAP")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 9)
                    .background(AppTheme.surfaceBG, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(AppTheme.borderStrong, lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}
