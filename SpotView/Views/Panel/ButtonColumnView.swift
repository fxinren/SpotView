import SwiftUI

/// Floating circular action button used over the wallpaper thumbnail.
private struct ThumbnailOverlayButton: View {
    let systemName: String
    var foregroundColor: Color = .white
    var helpText: String
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(foregroundColor)
                .frame(width: 26, height: 26)
                .background(
                    Circle()
                        .fill(Color.black.opacity(isHovering ? 0.65 : 0.42))
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(isHovering ? 0.35 : 0.16), lineWidth: 0.75)
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(helpText)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
    }
}

/// Vertical stack of wallpaper action buttons overlaid on the top-right corner of the thumbnail.
struct ButtonColumnView: View {
    @ObservedObject var viewModel: DisplayCardViewModel

    var body: some View {
        VStack(spacing: 6) {
            ThumbnailOverlayButton(
                systemName: "arrow.clockwise",
                helpText: L("panel.tooltip.refresh"),
                action: { viewModel.refresh() }
            )

            ThumbnailOverlayButton(
                systemName: viewModel.isLiked ? "heart.fill" : "heart",
                foregroundColor: viewModel.isLiked ? Color(nsColor: .systemRed) : .white,
                helpText: L("panel.tooltip.like"),
                action: { viewModel.like() }
            )

            ThumbnailOverlayButton(
                systemName: viewModel.isDisliked ? "hand.thumbsdown.fill" : "hand.thumbsdown",
                foregroundColor: viewModel.isDisliked ? Color(nsColor: .systemOrange) : .white,
                helpText: L("panel.tooltip.dislike"),
                action: { viewModel.dislike() }
            )

            ThumbnailOverlayButton(
                systemName: "slash.circle",
                helpText: L("panel.tooltip.block"),
                action: { viewModel.requestBlock() }
            )
            .alert(Text(L("panel.block.alert_title")), isPresented: $viewModel.showBlockAlert) {
                Button(L("panel.block.cancel"), role: .cancel) { }
                Button(L("panel.block.confirm"), role: .destructive) { viewModel.confirmBlock() }
            } message: {
                Text(L("panel.block.alert_message"))
            }
        }
    }
}
