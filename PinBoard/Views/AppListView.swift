import AppKit
import Combine
import SwiftUI

/// Popover view listing all currently running apps with pin/unpin buttons.
struct AppListView: View {

    @EnvironmentObject var stateManager: AppStateManager
    @State private var runningApps: [NSRunningApplication] = []
    @State private var searchText = ""

    var filteredApps: [NSRunningApplication] {
        guard !searchText.isEmpty else { return runningApps }
        return runningApps.filter {
            ($0.localizedName ?? "").localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {

            // ── Header ────────────────────────────────────────────────────
            HStack(spacing: 6) {
                Image(systemName: "pin.fill")
                    .foregroundColor(.accentColor)
                    .font(.system(size: 13, weight: .semibold))
                Text("PinBoard")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
                    .font(.system(size: 12))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // ── Search ────────────────────────────────────────────────────
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 12))
                TextField("Search apps…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            // ── App list ──────────────────────────────────────────────────
            if filteredApps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: searchText.isEmpty ? "app.dashed" : "magnifyingglass")
                        .font(.title2)
                        .foregroundColor(.secondary)
                    Text(searchText.isEmpty ? "No running apps" : "No matching apps")
                        .foregroundColor(.secondary)
                        .font(.system(size: 12))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(filteredApps, id: \.bundleIdentifier) { app in
                            AppRowView(app: app)
                                .environmentObject(stateManager)
                            if app.bundleIdentifier != filteredApps.last?.bundleIdentifier {
                                Divider().padding(.leading, 52)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .frame(width: 300, height: 420)
        .onAppear { refreshApps() }
        // Re-query running apps whenever the pinned-set changes so pin icons update.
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
    }

    private func refreshApps() {
        runningApps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }
}

// MARK: - Row

struct AppRowView: View {

    @EnvironmentObject var stateManager: AppStateManager
    let app: NSRunningApplication

    private var isPinned: Bool {
        guard let bid = app.bundleIdentifier else { return false }
        return stateManager.isPinned(bundleID: bid)
    }

    var body: some View {
        HStack(spacing: 10) {

            // Icon
            Group {
                if let icon = app.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                } else {
                    Image(systemName: "app.fill")
                        .resizable()
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 28, height: 28)
            .cornerRadius(6)

            // Name
            Text(app.localizedName ?? "Unknown")
                .font(.system(size: 13))
                .lineLimit(1)

            Spacer()

            // Pin / unpin button
            Button {
                guard let bid = app.bundleIdentifier else { return }
                isPinned ? stateManager.unpin(bundleID: bid) : stateManager.pin(app: app)
            } label: {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .foregroundColor(isPinned ? .accentColor : .secondary)
                    .font(.system(size: 14))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help(isPinned ? "Unpin" : "Pin to all spaces")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}
