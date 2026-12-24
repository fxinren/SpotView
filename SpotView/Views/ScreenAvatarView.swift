import SwiftUI
import AppKit

// MARK: - Screen Avatar
// Displays the screen wallpaper thumbnail.
// Automatically updates when the system wallpaper changes.
struct ScreenAvatar: View {
    let screen: NSScreen

    @State private var wallpaper: NSImage? = nil

    var body: some View {
        VStack(alignment: .topTrailing, spacing: 4) {
            // Wallpaper thumbnail
            ZStack {
                if let wallpaper {
                    Image(nsImage: wallpaper)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 80, height: 50)
                        .clipped()
                        .cornerRadius(6)
                } else {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.secondary.opacity(0.2))
                        .frame(width: 80, height: 50)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
            )
        }
        .onAppear {
            loadThumbnail()
        }
        .onReceive(
            // Listen for wallpaper change notifications
            NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
        ) { _ in
            loadThumbnail()
        }
    }

    // MARK: - Private
    private func loadThumbnail() {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return }
        thumbnail = NSImage(contentsOf: url)
    }
}