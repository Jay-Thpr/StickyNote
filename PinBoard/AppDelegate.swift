import AppKit
import SwiftUI

/// Manages the status-bar item, the app-list popover, and the lifecycle of
/// all floating tile windows.
class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: - Properties

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?

    /// Live tile window controllers, keyed by bundle ID.
    private(set) var tileControllers: [String: TileWindowController] = [:]

    /// Shared state passed to every SwiftUI view that needs it.
    let stateManager = AppStateManager()

    private var terminationObserver: Any?
    private var launchObserver: Any?

    // MARK: - App lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide Dock icon at runtime (belt-and-suspenders alongside LSUIElement).
        NSApp.setActivationPolicy(.accessory)

        stateManager.delegate = self

        setupStatusItem()

        // Restore previously pinned apps.
        stateManager.load()
        restoreRunningTiles()

        observeWorkspaceNotifications()
    }

    func applicationWillTerminate(_ notification: Notification) {
        [terminationObserver, launchObserver].forEach {
            if let obs = $0 {
                NSWorkspace.shared.notificationCenter.removeObserver(obs)
            }
        }
    }

    // MARK: - Status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem?.button else { return }
        button.image = NSImage(
            systemSymbolName: "pin.fill",
            accessibilityDescription: "PinBoard"
        )
        button.action = #selector(togglePopover(_:))
        button.target  = self
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        if let popover, popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem?.button else { return }

        if popover == nil {
            let p = NSPopover()
            p.contentSize = NSSize(width: 300, height: 420)
            p.behavior    = .transient
            p.contentViewController = NSHostingController(
                rootView: AppListView()
                    .environmentObject(stateManager)
            )
            popover = p
        }
        popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    // MARK: - Tile management (called by AppStateManager)

    func createTile(for pinnedApp: PinnedApp, runningApp: NSRunningApplication?) {
        guard tileControllers[pinnedApp.bundleID] == nil else { return }
        let ctrl = TileWindowController(
            pinnedApp:   pinnedApp,
            runningApp:  runningApp,
            stateManager: stateManager
        )
        tileControllers[pinnedApp.bundleID] = ctrl
        ctrl.showWindow(nil)
    }

    func removeTile(bundleID: String) {
        tileControllers[bundleID]?.forceClose()
        tileControllers.removeValue(forKey: bundleID)
    }

    // MARK: - Session restore

    private func restoreRunningTiles() {
        let running = NSWorkspace.shared.runningApplications
        for pinned in stateManager.pinnedApps {
            let app = running.first { $0.bundleIdentifier == pinned.bundleID }
            createTile(for: pinned, runningApp: app)
        }
    }

    // MARK: - Workspace observers

    private func observeWorkspaceNotifications() {
        let nc = NSWorkspace.shared.notificationCenter

        terminationObserver = nc.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication,
                let bid = app.bundleIdentifier
            else { return }
            self?.tileControllers[bid]?.updateRunningStatus(false, runningApp: nil)
        }

        launchObserver = nc.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication,
                let bid = app.bundleIdentifier
            else { return }
            self?.tileControllers[bid]?.updateRunningStatus(true, runningApp: app)
        }
    }
}
