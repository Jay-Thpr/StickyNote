import AppKit
import SwiftUI

// MARK: - Observable tile state

/// Lightweight ObservableObject shared between TileWindowController and
/// PinnedTileView so that running-status / icon updates flow reactively
/// without recreating the whole view hierarchy.
class TileState: ObservableObject {
    @Published var isRunning: Bool
    @Published var appIcon: NSImage?

    init(isRunning: Bool, appIcon: NSImage?) {
        self.isRunning = isRunning
        self.appIcon   = appIcon
    }
}

// MARK: - TileWindowController

/// Creates and manages an NSPanel that floats above every window, across all
/// Mission Control spaces and full-screen apps.
class TileWindowController: NSWindowController, NSWindowDelegate {

    // MARK: Properties

    private let pinnedApp:    PinnedApp
    private let stateManager: AppStateManager
    let tileState: TileState

    /// Set to `true` before calling `window?.close()` programmatically so
    /// `windowShouldClose` doesn't re-trigger the unpin path.
    private var isClosingByUnpin = false

    // MARK: Init

    init(
        pinnedApp:    PinnedApp,
        runningApp:   NSRunningApplication?,
        stateManager: AppStateManager
    ) {
        self.pinnedApp    = pinnedApp
        self.stateManager = stateManager
        let icon: NSImage? = runningApp?.icon ?? {
            guard let path = pinnedApp.bundlePath else { return nil }
            return NSWorkspace.shared.icon(forFile: path)
        }()
        self.tileState    = TileState(
            isRunning: runningApp != nil,
            appIcon:   icon
        )

        // ── Build the NSPanel ──────────────────────────────────────────────
        let size    = CGSize(
            width:  max(pinnedApp.width,  120),
            height: max(pinnedApp.height, 70)
        )
        let origin  = CGPoint(x: pinnedApp.positionX, y: pinnedApp.positionY)
        let rect    = NSRect(origin: origin, size: size)

        let panel = NSPanel(
            contentRect: rect,
            styleMask:   [.nonactivatingPanel, .resizable],
            backing:     .buffered,
            defer:       false
        )

        // Stay above all normal windows; also above full-screen apps.
        panel.level = .floating

        // Appear on every Space, including full-screen apps; excluded from
        // the Exposé / Mission Control window cycle.
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        panel.isFloatingPanel          = true
        panel.hidesOnDeactivate        = false
        panel.isMovableByWindowBackground = true
        panel.isOpaque                 = false
        panel.backgroundColor          = .clear
        panel.hasShadow                = false   // SwiftUI view provides shadow

        super.init(window: panel)
        panel.delegate = self

        // ── Embed SwiftUI content ──────────────────────────────────────────
        let tileView = PinnedTileView(
            appName:   pinnedApp.name,
            tileState: tileState,
            onOpen:    { [weak self] in self?.activateApp() },
            onClose:   { [weak self] in
                guard let self else { return }
                self.isClosingByUnpin = true
                stateManager.unpin(bundleID: pinnedApp.bundleID)
            }
        )
        panel.contentView = NSHostingView(rootView: tileView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public interface (called by AppDelegate)

    func updateRunningStatus(_ isRunning: Bool, runningApp: NSRunningApplication?) {
        DispatchQueue.main.async {
            self.tileState.isRunning = isRunning
            if let app = runningApp {
                self.tileState.appIcon = app.icon
            } else if self.tileState.appIcon == nil, let path = self.pinnedApp.bundlePath {
                self.tileState.appIcon = NSWorkspace.shared.icon(forFile: path)
            }
        }
    }

    /// Close the window without going through the unpin logic again.
    func forceClose() {
        isClosingByUnpin = true
        window?.close()
    }

    // MARK: - Private helpers

    private func activateApp() {
        guard let app = NSWorkspace.shared.runningApplications
            .first(where: { $0.bundleIdentifier == pinnedApp.bundleID })
        else { return }

        if #available(macOS 14.0, *) {
            _ = app.activate(from: NSRunningApplication.current, options: [])
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }
    }

    // MARK: - NSWindowDelegate

    /// Handle the user clicking the native close mechanism (if any).
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !isClosingByUnpin else { return true }
        isClosingByUnpin = true
        stateManager.unpin(bundleID: pinnedApp.bundleID)
        return false  // stateManager.unpin will call forceClose() which closes it
    }

    func windowDidMove(_ notification: Notification) {
        saveFrame()
    }

    func windowDidResize(_ notification: Notification) {
        saveFrame()
    }

    private func saveFrame() {
        guard let w = window else { return }
        stateManager.updateFrame(
            bundleID: pinnedApp.bundleID,
            origin:   w.frame.origin,
            size:     w.frame.size
        )
    }
}
