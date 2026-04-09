# PinBoard Bug Fixes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix four issues: deprecated `activate` API on macOS 14+, missing tile icon when a pinned app is not running at launch, stale popover app list when apps launch/quit while it's open, and missing Assets.xcassets.

**Architecture:** Each fix is isolated — no cross-task dependencies. Fix 1 is a one-line API swap. Fix 2 adds `bundlePath` to the persisted `PinnedApp` model so the icon can be loaded from disk even when the app is not running. Fix 3 wires NSWorkspace Combine publishers directly into `AppListView` so the list stays live. Fix 4 is a manual Xcode step with no code changes.

**Tech Stack:** Swift 5.9+, AppKit, SwiftUI, Combine, NSWorkspace, NSRunningApplication

---

## File Map

| File | Change |
|---|---|
| `PinBoard/Models/PinnedApp.swift` | Add `bundlePath: String?` property |
| `PinBoard/Models/AppStateManager.swift` | Populate `bundlePath` from `NSRunningApplication.bundleURL` when pinning |
| `PinBoard/Views/TileWindowController.swift` | Load icon from bundlePath when `runningApp` is nil on init; fix deprecated `activate(options:)` |
| `PinBoard/Views/AppListView.swift` | Add two `onReceive` publishers to refresh running-app list on launch/terminate events |

---

## Task 1: Fix deprecated `activate(options:)` API

**Files:**
- Modify: `PinBoard/Views/TileWindowController.swift:123-127`

The method `NSRunningApplication.activate(options:)` was deprecated in macOS 14. The replacement is `NSRunningApplication.activate(from:options:)` when you have a window, or falling back to `NSWorkspace.open(_:)` by bundle URL. The cleanest drop-in is to call `activate(from:options:)` passing the panel as the activating window, with an empty options set (Apple ignores `activateIgnoringOtherApps` on Sonoma anyway).

- [ ] **Step 1: Open `TileWindowController.swift` and locate `activateApp()`**

Current code at line ~123:
```swift
private func activateApp() {
    NSWorkspace.shared.runningApplications
        .first { $0.bundleIdentifier == pinnedApp.bundleID }?
        .activate(options: [.activateIgnoringOtherApps])
}
```

- [ ] **Step 2: Replace with the non-deprecated call**

```swift
private func activateApp() {
    guard let app = NSWorkspace.shared.runningApplications
        .first(where: { $0.bundleIdentifier == pinnedApp.bundleID })
    else { return }

    if #available(macOS 14.0, *) {
        app.activate(from: NSApp, options: [])
    } else {
        app.activate(options: [.activateIgnoringOtherApps])
    }
}
```

- [ ] **Step 3: Build in Xcode (Cmd+B)**

Expected: zero warnings about deprecated `activate(options:)` on macOS 14 SDK.

- [ ] **Step 4: Verify manually**

Run (Cmd+R), pin any app, click "Open" on the tile. The app should come to the foreground.

- [ ] **Step 5: Commit**

```bash
git add PinBoard/Views/TileWindowController.swift
git commit -m "fix: replace deprecated activate(options:) with macOS 14 API"
```

---

## Task 2: Persist bundle path so icon loads when app is not running

**Files:**
- Modify: `PinBoard/Models/PinnedApp.swift`
- Modify: `PinBoard/Models/AppStateManager.swift`
- Modify: `PinBoard/Views/TileWindowController.swift`

`PinnedApp` is decoded from `UserDefaults`. Adding an optional `bundlePath` field is backward-compatible — existing saved data just decodes it as `nil`.

- [ ] **Step 1: Add `bundlePath` to `PinnedApp`**

Replace the entire `PinnedApp.swift` contents:

```swift
import Foundation

/// Represents a pinned application — stored in UserDefaults.
struct PinnedApp: Identifiable, Codable {
    var id: UUID
    var bundleID: String
    var name: String
    /// Filesystem path to the .app bundle, used to load the icon when the app is not running.
    var bundlePath: String?
    /// Window origin X (screen coordinates, bottom-left origin).
    var positionX: Double
    /// Window origin Y (screen coordinates, bottom-left origin).
    var positionY: Double
    var width: Double
    var height: Double

    init(
        id: UUID = UUID(),
        bundleID: String,
        name: String,
        bundlePath: String? = nil,
        positionX: Double = 0,
        positionY: Double = 0,
        width: Double = 200,
        height: Double = 80
    ) {
        self.id = id
        self.bundleID = bundleID
        self.name = name
        self.bundlePath = bundlePath
        self.positionX = positionX
        self.positionY = positionY
        self.width = width
        self.height = height
    }
}
```

- [ ] **Step 2: Populate `bundlePath` in `AppStateManager.pin(app:)`**

In `AppStateManager.swift`, locate the `pin(app:)` method. Replace the `PinnedApp` initialiser call (currently around line 38) to pass the bundle URL:

```swift
let pinned = PinnedApp(
    bundleID: bundleID,
    name: app.localizedName ?? bundleID,
    bundlePath: app.bundleURL?.path,
    positionX: posX,
    positionY: posY
)
```

- [ ] **Step 3: Use `bundlePath` to load icon in `TileWindowController.init`**

In `TileWindowController.swift`, replace the `TileState` initialiser:

```swift
// Before (line ~46):
self.tileState = TileState(
    isRunning: runningApp != nil,
    appIcon:   runningApp?.icon
)
```

```swift
// After:
let icon: NSImage? = runningApp?.icon ?? {
    guard let path = pinnedApp.bundlePath else { return nil }
    return NSWorkspace.shared.icon(forFile: path)
}()
self.tileState = TileState(
    isRunning: runningApp != nil,
    appIcon:   icon
)
```

- [ ] **Step 4: Build (Cmd+B)**

Expected: builds cleanly with no errors.

- [ ] **Step 5: Verify manually**

1. Run the app. Pin any running app (e.g. Safari).
2. Quit Safari. The tile should dim to "Not running" but the icon should still be visible (not the generic `app.fill` glyph).
3. Quit PinBoard. Relaunch it. Safari is still not running. The tile should show Safari's real icon immediately on restore.

- [ ] **Step 6: Commit**

```bash
git add PinBoard/Models/PinnedApp.swift PinBoard/Models/AppStateManager.swift PinBoard/Views/TileWindowController.swift
git commit -m "fix: persist bundle path so tile icon loads when pinned app is not running"
```

---

## Task 3: Live-refresh popover list when apps launch or quit

**Files:**
- Modify: `PinBoard/Views/AppListView.swift`

The fix is to subscribe to the two `NSWorkspace` notifications via Combine `NotificationCenter.Publisher` and call `refreshApps()` on each event. Both publishers fire on the main thread so no dispatch needed.

- [ ] **Step 1: Add two `onReceive` modifiers to `AppListView.body`**

In `AppListView.swift`, the `body` currently ends with:
```swift
.onAppear { refreshApps() }
.onReceive(stateManager.$pinnedApps) { _ in refreshApps() }
```

Replace those two lines with:
```swift
.onAppear { refreshApps() }
.onReceive(stateManager.$pinnedApps) { _ in refreshApps() }
.onReceive(
    NSWorkspace.shared.notificationCenter.publisher(
        for: NSWorkspace.didLaunchApplicationNotification
    )
) { _ in refreshApps() }
.onReceive(
    NSWorkspace.shared.notificationCenter.publisher(
        for: NSWorkspace.didTerminateApplicationNotification
    )
) { _ in refreshApps() }
```

- [ ] **Step 2: Build (Cmd+B)**

Expected: builds cleanly.

- [ ] **Step 3: Verify manually**

1. Run the app and open the popover.
2. While the popover is open, launch a new app (e.g. TextEdit from Spotlight).
3. TextEdit should appear in the popover list immediately without closing/reopening it.
4. Quit TextEdit. It should disappear from the list immediately.

- [ ] **Step 4: Commit**

```bash
git add PinBoard/Views/AppListView.swift
git commit -m "fix: live-refresh popover app list on workspace launch/terminate notifications"
```

---

## Task 4: Add Assets.xcassets (Xcode manual step)

**Files:**
- Create: `PinBoard/Assets.xcassets` (via Xcode — do NOT hand-edit `project.pbxproj`)

This must be done in Xcode to ensure the pbxproj is updated correctly. No Swift code changes required.

- [ ] **Step 1: Add the asset catalog in Xcode**

1. In Xcode's Project Navigator, right-click the `PinBoard` group folder.
2. Select **New File…**
3. Choose **Asset Catalog** (under Resource).
4. Name it `Assets` → **Create**.

Xcode will create `PinBoard/Assets.xcassets` and automatically add it to the build target.

- [ ] **Step 2: Build (Cmd+B)**

Expected: builds cleanly, no warning about missing asset catalog.

- [ ] **Step 3: Commit**

```bash
git add PinBoard/Assets.xcassets PinBoard.xcodeproj/project.pbxproj
git commit -m "chore: add Assets.xcassets to silence missing asset catalog warning"
```

---

## Self-Review

| Requirement | Covered by |
|---|---|
| Fix deprecated `activate(options:)` on macOS 14 | Task 1 |
| Show real icon when pinned app is not running on restore | Task 2 |
| Popover list stays current while open | Task 3 |
| Asset catalog warning eliminated | Task 4 |
| Backward-compat: existing UserDefaults data not broken | Task 2 (`bundlePath` is `Optional`, decodes as `nil` from old data) |
| No placeholders, no TBD | ✓ |
| Type/method name consistency across tasks | ✓ — `bundlePath`, `activateApp()`, `refreshApps()` used consistently |
