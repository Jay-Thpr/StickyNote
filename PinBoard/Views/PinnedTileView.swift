import AppKit
import SwiftUI

/// The sticky-note tile that floats on screen for a pinned application.
/// Observes `TileState` so running-status / icon changes update reactively.
struct PinnedTileView: View {

    let appName:   String
    @ObservedObject var tileState: TileState
    let onOpen:  () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {

            // ── App icon ──────────────────────────────────────────────────
            Group {
                if let icon = tileState.appIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                } else {
                    Image(systemName: "app.fill")
                        .resizable()
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 36, height: 36)
            .cornerRadius(8)
            .opacity(tileState.isRunning ? 1.0 : 0.4)

            // ── App info ──────────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 3) {
                Text(appName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(tileState.isRunning ? .primary : .secondary)

                HStack(spacing: 4) {
                    Circle()
                        .fill(tileState.isRunning ? Color.green : Color.gray)
                        .frame(width: 6, height: 6)
                    Text(tileState.isRunning ? "Running" : "Not running")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                if tileState.isRunning {
                    Button("Open") { onOpen() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.accentColor)
                        .padding(.top, 1)
                }
            }

            Spacer(minLength: 4)

            // ── Close button ──────────────────────────────────────────────
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.secondary.opacity(0.8))
                    .font(.system(size: 16))
            }
            .buttonStyle(.plain)
            .padding(2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.regularMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.18), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 4)
    }
}
