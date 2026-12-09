import Foundation

enum RefreshIntervalOption: Int, Codable, CaseIterable, Identifiable {
    case manual = 0
    case fifteenSeconds = 15
    case thirtySeconds = 30
    case oneMinute = 60
    case fiveMinutes = 300

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .manual: return "Manual Only"
        case .fifteenSeconds: return "Every 15 seconds"
        case .thirtySeconds: return "Every 30 seconds"
        case .oneMinute: return "Every 1 minute"
        case .fiveMinutes: return "Every 5 minutes"
        }
    }
}

enum MessageRenderMode: String, Codable, CaseIterable, Identifiable {
    case html = "HTML"
    case plainText = "Plain Text"
    case rawSource = "Raw Source"

    var id: String { rawValue }
}

struct AppSettings: Codable {
    var refreshInterval: RefreshIntervalOption = .thirtySeconds
    var defaultRenderMode: MessageRenderMode = .html
    var mailsyCLIPath: String = "/opt/homebrew/bin/mailsy"
    var autoMarkReadOnOpen: Bool = true
    var blockRemoteImages: Bool = false
}
