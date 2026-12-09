import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: MailStore
    @State private var showAddAccountSheet = false
    @State private var isSidebarVisible = true

    var body: some View {
        ZStack(alignment: .bottom) {
            WindowConfigurator()
                .frame(width: 0, height: 0)

            // Full-bleed translucent dark backdrop so there is never a white border
            VisualEffectBlur(material: .underWindowBackground, blendingMode: .behindWindow)
                .ignoresSafeArea()

            HStack(spacing: 0) {
                if isSidebarVisible {
                    SidebarView(
                        showAddAccountSheet: $showAddAccountSheet,
                        isSidebarVisible: $isSidebarVisible
                    )
                    .frame(width: 300)
                    .padding(.leading, 8)
                    .padding(.vertical, 8)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                }

                Group {
                    if store.accounts.isEmpty {
                        onboardingView
                    } else {
                        MessageDetailView(isSidebarVisible: $isSidebarVisible)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .ignoresSafeArea(.container, edges: .top)

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassSurface(cornerRadius: 20, fillOpacity: 0.14)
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
                .glassSurface(cornerRadius: 12, fillOpacity: 0.14)
                .padding(.bottom, 18)
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
        .sheet(isPresented: $showAddAccountSheet) {
            AddAccountSheet()
        }
    }

    private var onboardingView: some View {
        ZStack {
            // Subtle ambient glow behind the glass card
            Circle()
                .fill(Color.blue.opacity(0.16))
                .frame(width: 320, height: 320)
                .blur(radius: 90)
                .offset(y: -40)

            VStack(spacing: 22) {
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
                }

                Spacer()

                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(Color.blue.opacity(0.2))
                            .frame(width: 72, height: 72)
                        Image(systemName: "bolt.shield.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.blue.gradient)
                    }

                    Text("Mailsy for Mac")
                        .font(.largeTitle.weight(.bold))

                    Text("Visualize your Mailsy inbox in a translucent Liquid Glass workspace, or connect your Gmail / IMAP account.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 400)

                    HStack(spacing: 12) {
                        Button {
                            Task { await store.createDisposableMailsyAccount() }
                        } label: {
                            Label("New Temp Email", systemImage: "sparkles")
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .glassSurface(cornerRadius: 10, fillOpacity: 0.16, isSelected: true)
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
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .glassSurface(cornerRadius: 10, fillOpacity: 0.08)
                        }
                        .buttonStyle(.plain)

                        Button {
                            showAddAccountSheet = true
                        } label: {
                            Label("Connect Gmail / IMAP", systemImage: "envelope.badge")
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .glassSurface(cornerRadius: 10, fillOpacity: 0.08)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
                .padding(36)
                .glassSurface(cornerRadius: 20, fillOpacity: 0.06)

                Spacer()
            }
            .padding(32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
