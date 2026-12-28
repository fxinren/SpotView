import SwiftUI
import AppKit
import QuartzCore

/// Hardware-composited crossfade image view using CoreAnimation CATransition.
/// Always matches the latest bound NSImage with zero alpha dip and zero state lag.
private struct CrossfadeImageView: NSViewRepresentable {
    let image: NSImage?

    func makeNSView(context: Context) -> CrossfadeImageNSView {
        let view = CrossfadeImageNSView()
        view.setImage(image, animated: false)
        return view
    }

    func updateNSView(_ nsView: CrossfadeImageNSView, context: Context) {
        nsView.setImage(image, animated: nsView.window != nil && nsView.window?.isVisible == true)
    }
}

private final class CrossfadeImageNSView: NSView {
    private var currentImage: NSImage?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.contentsGravity = .resizeAspectFill
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setImage(_ image: NSImage?, animated: Bool) {
        guard currentImage !== image else { return }
        let hadImage = currentImage != nil
        currentImage = image

        if animated && hadImage && image != nil {
            let transition = CATransition()
            transition.type = .fade
            transition.duration = Constants.wallpaperTransitionDuration
            transition.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer?.add(transition, forKey: "crossfade")
        } else {
            layer?.removeAnimation(forKey: "crossfade")
        }

        if let image = image,
           let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            layer?.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
            layer?.contents = cgImage
        } else {
            layer?.contents = image
        }
    }
}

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

            CrossfadeImageView(image: thumbnailImage)
                .frame(width: width, height: height)

            if thumbnailImage == nil {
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
