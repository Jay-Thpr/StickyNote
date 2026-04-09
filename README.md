# PinBoard — Floating Sticky-Note App Launcher

A lightweight macOS **menu-bar app** that lets you "pin" any running application
as a floating tile that persists across every Mission Control space and
full-screen app.

---

## Features

| Feature | Detail |
|---|---|
| **Menu-bar only** | No Dock icon (`LSUIElement = true`) |
| **Pin any running app** | Click 📌 next to any app in the popover |
| **Floating tiles** | Appear above every window, on every Space, including full-screen apps |
| **Drag & resize** | Move tiles anywhere; size persists across restarts |
| **"Open" button** | Focuses the pinned app with one click |
| **Live status** | Tile dims and shows "Not running" when the app quits; restores when it re-launches |
| **Persistence** | Pinned apps and tile positions are saved to `UserDefaults` and restored on next launch |
| **Search** | Filter the app list by name in the popover |

---

## Requirements

- macOS **13 Ventura** or later
- Xcode **15** or later (Swift 5.9+)
- No external dependencies — pure Apple frameworks only

---

## Build & Run

```bash
# 1. Clone the repo
git clone https://github.com/Jay-Thpr/StickyNote.git
cd StickyNote   # the repo folder is "StickyNote"; the Xcode project inside is PinBoard

# 2. Open in Xcode
open PinBoard.xcodeproj

# 3. Press Cmd+R  (or Product → Run)
```

> **Note:** Because this is a local build (not App Store), sandboxing is **not**
> required and is intentionally disabled. Xcode may prompt about code signing;
> select *"Sign to Run Locally"* or set the team to your personal team.

---

## Project Structure

```
PinBoard.xcodeproj/          Xcode project
PinBoard/
├── PinBoardApp.swift        @main entry point; hooks AppDelegate via adaptor
├── AppDelegate.swift        Status-bar item, popover, tile-window lifecycle
├── Info.plist               LSUIElement = true
├── Models/
│   ├── PinnedApp.swift      Codable struct (bundleID, name, position, size)
│   └── AppStateManager.swift  ObservableObject — pin/unpin, UserDefaults I/O
└── Views/
    ├── AppListView.swift    Popover: running-app list with pin buttons
    ├── PinnedTileView.swift Floating tile UI (SwiftUI)
    └── TileWindowController.swift  NSPanel setup + NSWindowDelegate
```

---

## How It Works

### Menu-bar icon
`AppDelegate` creates an `NSStatusItem` using `NSStatusBar.system`. Clicking it
shows an `NSPopover` containing `AppListView`.

### Floating tiles
Each pinned app gets a dedicated `NSPanel` configured to:

```swift
panel.level = .floating
panel.collectionBehavior = [
    .canJoinAllSpaces,       // visible on every Space
    .fullScreenAuxiliary,    // visible above full-screen apps
    .stationary,             // doesn't animate during Exposé
    .ignoresCycle            // excluded from Cmd-` window cycle
]
panel.hidesOnDeactivate = false
```

### State & persistence
`AppStateManager` is an `ObservableObject` injected as an
`@EnvironmentObject` into SwiftUI views. Mutations call `UserDefaults` via
`JSONEncoder`/`JSONDecoder` so tiles survive restarts.

---

## Tile UI

```
┌────────────────────────────────┐
│  [icon]  AppName               │  ✕
│          ● Running   [Open]    │
└────────────────────────────────┘
 ← drag anywhere to reposition →
 ← drag edge/corner to resize  →
```

- **Drag** anywhere on the tile background to reposition
- **Resize** by dragging the window edges or corners
- **Open** focuses the app (`NSRunningApplication.activate`)
- **✕** unpins the app and removes the tile
