import AppKit
import SwiftUI

enum AppTheme {
    // Deep Obsidian / Graphite palette (Linear / Raycast / Cursor inspired)
    static let windowBG = Color(red: 0.055, green: 0.059, blue: 0.075)        // #0E0F13
    static let sidebarBG = Color(red: 0.071, green: 0.075, blue: 0.094)       // #121318
    static let listBG = Color(red: 0.082, green: 0.088, blue: 0.110)          // #15161C
    static let surfaceBG = Color(red: 0.110, green: 0.118, blue: 0.149)       // #1C1E26
    static let surfaceHover = Color(red: 0.133, green: 0.143, blue: 0.180)    // #22242E
    static let surfaceSelected = Color(red: 0.153, green: 0.165, blue: 0.212) // #272A36

    static let borderSubtle = Color.white.opacity(0.07)
    static let borderStrong = Color.white.opacity(0.13)

    static let textPrimary = Color(red: 0.945, green: 0.953, blue: 0.969)     // #F1F3F7
    static let textSecondary = Color(red: 0.565, green: 0.592, blue: 0.651)   // #9097A6
    static let textMuted = Color(red: 0.388, green: 0.412, blue: 0.467)       // #636977

    static let accent = Color(red: 0.388, green: 0.522, blue: 1.0)            // #6385FF (Indigo-Blue)
    static let accentSoft = Color(red: 0.388, green: 0.522, blue: 1.0).opacity(0.16)
    static let success = Color(red: 0.204, green: 0.780, blue: 0.549)         // #34C78C
    static let danger = Color(red: 0.949, green: 0.345, blue: 0.388)          // #F25863

    static func avatarColor(for seed: String) -> Color {
        let palette: [Color] = [
            Color(red: 0.388, green: 0.522, blue: 1.0),
            Color(red: 0.608, green: 0.435, blue: 0.980),
            Color(red: 0.204, green: 0.780, blue: 0.549),
            Color(red: 0.965, green: 0.620, blue: 0.247),
            Color(red: 0.925, green: 0.388, blue: 0.616),
            Color(red: 0.235, green: 0.718, blue: 0.898)
        ]
        return palette[abs(seed.hashValue) % palette.count]
    }
}

/// Configures the NSWindow with a unified dark obsidian background and seamless titlebar.
struct ModernWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
            window.appearance = NSAppearance(named: .darkAqua)
            window.backgroundColor = NSColor(red: 0.055, green: 0.059, blue: 0.075, alpha: 1.0)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Subtle keyboard shortcut badge (e.g. ⌘N).
struct KeycapBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
            )
    }
}

/// Sleek icon button with hover background.
struct ModernIconButton: View {
    let systemImage: String
    var helpText: String = ""
    var tint: Color = AppTheme.textSecondary
    var isSpinning: Bool = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Group {
                if isSpinning {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(isHovering ? AppTheme.textPrimary : tint)
                }
            }
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isHovering ? AppTheme.surfaceHover : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(helpText)
    }
}
