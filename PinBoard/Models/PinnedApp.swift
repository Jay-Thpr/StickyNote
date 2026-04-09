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
