import SwiftUI

struct ThumbnailAvatarView: View {
    let screen: NSScreen
    let thumbnailImage: NSImage?
    let width: CGFloat
    let height: CGFloat
    var overlayActions: (() -> AnyView)? = nil

    init(
        screen: NSScreen,
        thumbnailImage: NSImage?,
        width: CGFloat,
        height: CGFloat,
        overlayActions: (() -> AnyView)? = nil
    ) {
        self.screen = screen
        self.thumbnailImage = thumbnailImage
        self.width = width
        self.height = height
        self.overlayActions = overlayActions
    }

    /// Convenience initializer preserving aspect-fit square container usage (e.g. Displays settings).
    init(screen: NSScreen, thumbnailImage: NSImage?, containerSize: CGFloat) {
        let ratio = screen.frame.width / max(screen.frame.height, 1)
        let clampedRatio = min(max(ratio, Constants.thumbnailAspectRatioMin), Constants.thumbnailAspectRatioMax)
        let fittedWidth = clampedRatio >= 1.0 ? containerSize : containerSize * clampedRatio
        let fittedHeight = clampedRatio >= 1.0 ? containerSize / clampedRatio : containerSize

        self.init(
            screen: screen,
            thumbnailImage: thumbnailImage,
            width: fittedWidth,
            height: fittedHeight
        )
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color.black.opacity(0.18))

            if let image = thumbnailImage {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width, height: height)
                    .clipped()
            } else {
                ProgressView()
                    .controlSize(.small)
            }

            // Top-right floating action buttons
            if let overlayActions = overlayActions {
                VStack {
                    HStack {
                        Spacer()
                        overlayActions()
                    }
                    Spacer()
                }
                .padding(8)
            }
        }
        .frame(width: width, height: height)
        .clipped()
    }
}
