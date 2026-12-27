import SwiftUI

// MARK: - Scroll Wheel Handler (NSView bridge for macOS)
struct ScrollWheelHandler: NSViewRepresentable {
    let onScroll: (_ delta: CGFloat) -> Void

    func makeNSView(context: Context) -> ScrollCaptureView {
        let view = ScrollCaptureView()
        view.onScroll = onScroll
        return view
    }

    func updateNSView(_ nsView: ScrollCaptureView, context: Context) {
        nsView.onScroll = onScroll
    }
}

class ScrollCaptureView: NSView {
    var onScroll: ((CGFloat) -> Void)?

    private var eventMonitor: Any?
    private var accumulatedDelta: CGFloat = 0
    private var lastTriggerTime: TimeInterval = 0
    private let swipeThreshold: CGFloat = 16
    private let swipeCooldown: TimeInterval = 0.35

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            installMonitorIfNeeded()
        } else {
            removeMonitor()
        }
    }

    deinit {
        removeMonitor()
    }

    private func installMonitorIfNeeded() {
        guard eventMonitor == nil else { return }
        // Use a local event monitor so trackpad swipes and mouse wheel events work anywhere over the card
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self = self,
                  let window = self.window,
                  event.window == window else {
                return event
            }

            let locationInView = self.convert(event.locationInWindow, from: nil)
            guard self.bounds.contains(locationInView) else {
                return event
            }

            // Support both horizontal trackpad swipes and vertical mouse wheel scrolling
            let useHorizontal = abs(event.scrollingDeltaX) >= abs(event.scrollingDeltaY)
            let delta = useHorizontal ? event.scrollingDeltaX : event.scrollingDeltaY
            guard abs(delta) > 0.1 else {
                return event
            }

            let now = Date().timeIntervalSinceReferenceDate

            // Discrete mouse wheel notch: trigger immediately once per cooldown
            if !event.hasPreciseScrollingDeltas {
                if now - self.lastTriggerTime >= self.swipeCooldown {
                    self.lastTriggerTime = now
                    self.onScroll?(delta)
                }
                return event
            }

            if event.phase == .began || event.phase == .mayBegin {
                self.accumulatedDelta = 0
            }

            self.accumulatedDelta += delta

            if abs(self.accumulatedDelta) >= self.swipeThreshold,
               now - self.lastTriggerTime >= self.swipeCooldown {
                self.lastTriggerTime = now
                let triggeredDelta = self.accumulatedDelta
                self.accumulatedDelta = 0
                self.onScroll?(triggeredDelta)
            }

            if event.phase == .ended || event.phase == .cancelled {
                self.accumulatedDelta = 0
            }

            return event
        }
    }

    private func removeMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}

// MARK: - Observed Thumbnail Slide
/// Observes an individual DisplayCardViewModel so Panel thumbnails update immediately on wallpaper change.
private struct ObservedThumbnailSlide: View {
    @ObservedObject var viewModel: DisplayCardViewModel
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ThumbnailAvatarView(
            screen: viewModel.screen,
            thumbnailImage: viewModel.thumbnailImage,
            width: width,
            height: height
        )
    }
}

// MARK: - Panel View
struct PanelView: View {
    @EnvironmentObject var container: AppContainer
    @StateObject private var viewModel = PanelViewModel()
    @State private var currentPage: Int = 0
    @State private var showAllBlockedAlert = false

    private let horizontalPadding: CGFloat = 14
    private var cardWidth: CGFloat {
        Constants.popoverWidth - horizontalPadding * 2
    }

    private var thumbnailHeight: CGFloat {
        // Keep a balanced 16:10 thumbnail proportion matching the mockup
        round(cardWidth * 0.625)
    }

    private var validIndex: Int {
        guard !container.displayCardViewModels.isEmpty else { return 0 }
        return min(max(currentPage, 0), container.displayCardViewModels.count - 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            if !container.displayCardViewModels.isEmpty {
                let count = container.displayCardViewModels.count
                let activeCard = container.displayCardViewModels[validIndex]

                // Independent thumbnail slider: only images slide horizontally
                ZStack(alignment: .topTrailing) {
                    HStack(spacing: 0) {
                        ForEach(container.displayCardViewModels) { card in
                            ObservedThumbnailSlide(
                                viewModel: card,
                                width: cardWidth,
                                height: thumbnailHeight
                            )
                            .frame(width: cardWidth, height: thumbnailHeight)
                        }
                    }
                    .offset(x: -CGFloat(validIndex) * cardWidth)
                    .animation(.interactiveSpring(response: 0.32, dampingFraction: 0.88), value: validIndex)
                    .frame(width: cardWidth, height: thumbnailHeight, alignment: .leading)
                    .clipped()

                    // Floating action buttons stay pinned in the top-right corner for the active display
                    ButtonColumnView(viewModel: activeCard)
                        .padding(8)
                }
                .frame(width: cardWidth, height: thumbnailHeight)
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 14)
                .background(
                    ScrollWheelHandler { delta in
                        if delta > 0 {
                            goToPrevious(count: count)
                        } else if delta < 0 {
                            goToNext(count: count)
                        }
                    }
                )

                // Independent display info section: stays fixed and updates in place
                DisplayInfoView(
                    viewModel: activeCard,
                    isExpanded: $viewModel.isExpanded,
                    width: cardWidth
                )
                .padding(.horizontal, horizontalPadding)
            }

            Divider()

            BottomBarView()
                .padding(.horizontal, horizontalPadding)
        }
        .frame(width: Constants.popoverWidth)
        .fixedSize(horizontal: false, vertical: true)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isExpanded)
        .onAppear {
            container.ensureDisplaysLoaded()
            container.syncWallpapersWithSystem()
        }
        .onChange(of: container.displayCardViewModels.count) { newCount in
            if newCount == 0 {
                currentPage = 0
            } else if currentPage >= newCount {
                currentPage = newCount - 1
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .allImagesBlocked)) { _ in
            showAllBlockedAlert = true
        }
        .alert(L("panel.all_blocked.title"), isPresented: $showAllBlockedAlert) {
            Button(L("common.done"), role: .cancel) { }
        } message: {
            Text(L("panel.all_blocked.message"))
        }
    }

    private func goToPrevious(count: Int) {
        guard count > 1, validIndex > 0 else { return }
        currentPage = validIndex - 1
    }

    private func goToNext(count: Int) {
        guard count > 1, validIndex < count - 1 else { return }
        currentPage = validIndex + 1
    }
}
