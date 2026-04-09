# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

Open and run entirely through Xcode — there is no CLI build script.

```bash
open PinBoard.xcodeproj   # then Cmd+R to build and run
```

- macOS 13 Ventura+ required; Xcode 15+ (Swift 5.9+)
- No external dependencies — pure Apple frameworks only
- Sandboxing is intentionally disabled (local build, not App Store)
- Code signing: select "Sign to Run Locally" or a personal team when prompted

To reset persisted state (pinned apps / tile positions):

```bash
defaults delete $(defaults domains | tr ',' '\n' | grep -i pinboard | head -1)
# or nuke the key directly:
defaults delete <bundle-id> pinnedApps
```

## Architecture

The repo folder is `StickyNote`; the Xcode project and target are both named `PinBoard`.

### Entry point & delegate split

`PinBoardApp.swift` is the `@main` SwiftUI entry point but owns no real logic — it simply attaches `AppDelegate` via `@NSApplicationDelegateAdaptor`. All menu-bar, popover, and tile-window lifecycle lives in `AppDelegate`.

### State flow

`AppStateManager` (an `ObservableObject`) is the single source of truth:
- Holds `@Published var pinnedApps: [PinnedApp]`
- Persists to `UserDefaults` as JSON on every mutation (`save()` / `load()`)
- Holds a `weak var delegate: AppDelegate?` back-reference to trigger window creation/removal

The circular dependency is intentional: SwiftUI views mutate `AppStateManager` → it calls back into `AppDelegate` to create/destroy `NSPanel` windows.

### Tile windows

Each pinned app gets one `TileWindowController` (keyed by bundle ID in `AppDelegate.tileControllers`). The controller wraps an `NSPanel` with:
- `.floating` level + `.canJoinAllSpaces` + `.fullScreenAuxiliary` — always-on-top across all Spaces and full-screen apps
- `hidesOnDeactivate = false` — tile stays visible when the user switches apps
- Hosts a SwiftUI `PinnedTileView` via `NSHostingController`

Frame changes (drag/resize) are persisted immediately via `AppStateManager.updateFrame(bundleID:origin:size:)`.

### Live app status

`AppDelegate` observes `NSWorkspace` notifications (`didLaunchApplication`, `didTerminateApplication`) and calls `TileWindowController.updateRunningStatus(_:runningApp:)` to dim/restore the tile UI without recreating the window.

### Key files

| File | Role |
|---|---|
| `AppDelegate.swift` | Status-bar item, popover, tile lifecycle, workspace observers |
| `Models/AppStateManager.swift` | Pin/unpin logic, UserDefaults persistence |
| `Models/PinnedApp.swift` | Codable value type stored in UserDefaults |
| `Views/AppListView.swift` | Popover content — lists running apps with pin buttons |
| `Views/TileWindowController.swift` | NSPanel configuration and NSWindowDelegate |
| `Views/PinnedTileView.swift` | SwiftUI tile UI (icon, name, status, Open/✕ buttons) |
