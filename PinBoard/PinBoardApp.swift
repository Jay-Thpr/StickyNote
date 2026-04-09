import SwiftUI

/// App entry point.
/// Uses LSUIElement=true (Info.plist) so no Dock icon appears.
/// The AppDelegate owns the status-bar item and all tile windows.
@main
struct PinBoardApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // A Settings scene is required to satisfy SwiftUI's App protocol on
        // macOS when there are no regular windows.  It is never shown unless
        // the user explicitly opens Preferences (which we don't surface).
        Settings {
            EmptyView()
        }
    }
}
