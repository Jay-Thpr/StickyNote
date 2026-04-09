import AppKit
import Combine

/// Central state manager: owns the list of pinned apps, handles pin/unpin,
/// and persists data to UserDefaults.
class AppStateManager: ObservableObject {

    @Published var pinnedApps: [PinnedApp] = []

    /// Back-reference to AppDelegate so we can create/remove tile windows.
    weak var delegate: AppDelegate?

    // MARK: - Queries

    func isPinned(bundleID: String) -> Bool {
        pinnedApps.contains { $0.bundleID == bundleID }
    }

    // MARK: - Mutations

    /// Pin a running app. Creates its floating tile window.
    func pin(app: NSRunningApplication) {
        guard let bundleID = app.bundleIdentifier else { return }
        guard !isPinned(bundleID: bundleID) else { return }

        // Position new tile at a sensible default on the main screen.
        var posX: Double = 100
        var posY: Double = 100
        if let screen = NSScreen.main {
            let sf = screen.visibleFrame
            let tileW: Double = 200
            let tileH: Double = 80
            let offset = Double(pinnedApps.count) * 24
            posX = sf.midX - tileW / 2 + offset
            posY = sf.midY - tileH / 2 + offset
        }

        let pinned = PinnedApp(
            bundleID: bundleID,
            name: app.localizedName ?? bundleID,
            bundlePath: app.bundleURL?.path,
            positionX: posX,
            positionY: posY
        )
        pinnedApps.append(pinned)
        save()
        delegate?.createTile(for: pinned, runningApp: app)
    }

    /// Unpin by bundle ID. Removes the floating tile window.
    func unpin(bundleID: String) {
        pinnedApps.removeAll { $0.bundleID == bundleID }
        save()
        delegate?.removeTile(bundleID: bundleID)
    }

    /// Persist the window's new frame after the user moves / resizes it.
    func updateFrame(bundleID: String, origin: CGPoint, size: CGSize) {
        guard let idx = pinnedApps.firstIndex(where: { $0.bundleID == bundleID }) else { return }
        pinnedApps[idx].positionX = origin.x
        pinnedApps[idx].positionY = origin.y
        pinnedApps[idx].width     = size.width
        pinnedApps[idx].height    = size.height
        save()
    }

    // MARK: - Persistence

    func save() {
        guard let data = try? JSONEncoder().encode(pinnedApps) else { return }
        UserDefaults.standard.set(data, forKey: "pinnedApps")
    }

    func load() {
        guard
            let data = UserDefaults.standard.data(forKey: "pinnedApps"),
            let apps = try? JSONDecoder().decode([PinnedApp].self, from: data)
        else { return }
        pinnedApps = apps
    }
}
