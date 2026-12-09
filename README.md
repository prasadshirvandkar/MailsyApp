# Mailsy for macOS

A native macOS SwiftUI mail client for **Mailsy** (`api.mail.tm` & local `mailsy` CLI), with built-in **IMAP / SMTP** and **Gmail** configuration support so you can connect personal accounts later without changing the app.

## Features

- **Native 3-Pane macOS UI** (`NavigationSplitView`):
  - **Sidebar**: Accounts list with unread badges, one-click temp email generation (`⌘N`), local `mailsy` CLI import, and folder filters (`INBOX`, `Unread`).
  - **Message List**: Search by subject/sender/preview, Unread filter, sender avatars, relative timestamps, and context menus.
  - **Message Detail**: Rich HTML rendering via `WKWebView` (with dark/light mode support and external link opening), **HTML / Plain Text / Raw Source** switcher, and attachment chips.
- **Mailsy / `mail.tm` Integration**:
  - Generate a new disposable address with one click (automatically copied to clipboard).
  - Import your active terminal `mailsy` CLI session (`account.json`).
  - Sign in to an existing `mail.tm` account.
  - Auto-refresh polling (configurable in Settings `⌘,`: Manual, 15s, 30s, 1m, 5m).
- **Extensible IMAP / SMTP & Gmail Ready**:
  - Native `Network.framework` (`NWConnection` + TLS) IMAP4rev1 client (`LOGIN`, `SELECT`, `UID SEARCH`, `UID FETCH`, `STORE`, `EXPUNGE`).
  - Pre-configured **Gmail** setup (`imap.gmail.com:993`, `smtp.gmail.com:465`) supporting **App Password** or **OAuth 2.0 (`XOAUTH2`)** configuration.
  - Passwords and tokens stored securely in the **macOS Keychain**.

## Build & Run on macOS

### Option 1: Swift Package Manager (Fastest)
```bash
cd MailsyApp
swift run
```

### Option 2: Build a Standalone `Mailsy.app` Bundle
```bash
cd MailsyApp
chmod +x scripts/build_app.sh
./scripts/build_app.sh
open dist/Mailsy.app
```

### Option 3: Open in Xcode (via XcodeGen)
```bash
cd MailsyApp
brew install xcodegen   # if not installed
xcodegen generate
open MailsyApp.xcodeproj
```

## Keyboard Shortcuts
- `⌘N` — Generate new disposable Mailsy email address
- `⌘R` — Refresh active inbox
- `⇧⌘C` — Copy active email address to clipboard
- `⌘,` — Open Settings (Refresh interval, IMAP/Gmail config, local `mailsy` CLI path)
- `⌫` — Delete selected message
