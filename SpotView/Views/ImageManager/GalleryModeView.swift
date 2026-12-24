import SwiftUI
import CoreData

struct GalleryModeView: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    @State private var currentIndex: Int = 0
    @State private var previewImage: NSImage?

    // Focus state for key handling
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Upper large preview area
            GeometryReader { geo in
                ZStack {
                    Color(NSColor.controlBackgroundColor)

                    if viewModel.images.isEmpty {
                        Text(L("image_manager.empty.no_images"))
                            .foregroundColor(.secondary)
                    } else if let image = currentImage() {
                        VStack(spacing: 12) {
                            if let nsImage = previewImage {
                                Image(nsImage: nsImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(maxHeight: geo.size.height - 64)
                            } else {
                                ProgressView()
                            }

                            VStack(spacing: 4) {
                                Text(image.fileName ?? "Unknown")
                                    .font(.system(size: 14, weight: .medium))
                                    .lineLimit(1)

                                if let res = image.resolution {
                                    Text(res)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .padding()
            .background(
                ScrollWheelHandler { delta in
                    if delta > 0 {
                        if currentIndex > 0 {
                            currentIndex -= 1
                            updateSelection()
                        }
                    } else if delta < 0 {
                        if currentIndex < viewModel.images.count - 1 {
                            currentIndex += 1
                            updateSelection()
                        }
                    }
                }
            )

            Divider()

            // Lower filmstrip: scrolls minimally only when the selected item is out of view
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        ForEach(Array(viewModel.images.enumerated()), id: \.element.objectID) { index, image in
                            GalleryThumbnailCell(
                                viewModel: viewModel,
                                image: image,
                                isSelected: index == currentIndex
                            )
                            .id(image.objectID)
                            .onTapGesture {
                                currentIndex = index
                                viewModel.selectedImageIDs = [image.objectID]
                                loadPreview()
                            }
                            .onAppear {
                                viewModel.loadNextPageIfNeeded(near: image)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .frame(height: 100)
                .background(Color(NSColor.windowBackgroundColor))
                .onChange(of: currentIndex) { index in
                    guard index >= 0 && index < viewModel.images.count else { return }
                    let targetID = viewModel.images[index].objectID
                    withAnimation(.easeInOut(duration: 0.18)) {
                        proxy.scrollTo(targetID, anchor: nil)
                    }
                }
                .onChange(of: viewModel.selectedImageSource?.objectID) { _ in
                    if let firstID = viewModel.images.first?.objectID {
                        proxy.scrollTo(firstID, anchor: .leading)
                    }
                }
            }
        }
        .focusable()
        .focused($isFocused)
        .onAppear {
            isFocused = true
            resetToFirstImage()
        }
        .onChange(of: viewModel.selectedImageSource?.objectID) { _ in
            resetToFirstImage()
        }
        .onChange(of: viewModel.images) { _ in
            if viewModel.images.isEmpty {
                currentIndex = 0
                previewImage = nil
            } else if currentIndex >= viewModel.images.count {
                currentIndex = viewModel.images.count - 1
                updateSelection()
            } else if previewImage == nil {
                loadPreview()
            }
        }
        .onMoveCommand { direction in
            switch direction {
            case .left:
                if currentIndex > 0 {
                    currentIndex -= 1
                    updateSelection()
                }
            case .right:
                if currentIndex < viewModel.images.count - 1 {
                    currentIndex += 1
                    updateSelection()
                }
            default: break
            }
        }
    }

    private func resetToFirstImage() {
        currentIndex = 0
        previewImage = nil
        if let first = viewModel.images.first {
            viewModel.selectedImageIDs = [first.objectID]
            loadPreview()
        } else {
            viewModel.selectedImageIDs.removeAll()
        }
    }

    private func currentImage() -> WallpaperImage? {
        guard currentIndex >= 0 && currentIndex < viewModel.images.count else { return nil }
        return viewModel.images[currentIndex]
    }

    private func updateSelection() {
        if let image = currentImage() {
            viewModel.selectedImageIDs = [image.objectID]
            loadPreview()
        }
    }

    private func loadPreview() {
        guard let image = currentImage(), let url = image.url else {
            previewImage = nil
            return
        }
        let targetID = image.objectID

        DispatchQueue.global(qos: .userInitiated).async {
            let loaded = NSImage(contentsOf: url)
            DispatchQueue.main.async {
                if self.currentImage()?.objectID == targetID {
                    self.previewImage = loaded
                }
            }
        }
    }
}

struct GalleryThumbnailCell: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    @ObservedObject var image: WallpaperImage
    let isSelected: Bool

    @State private var thumbnail: NSImage?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ZStack {
                Color(NSColor.controlBackgroundColor)
                    .frame(width: 100, height: 75)

                if let thumb = thumbnail {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 100, height: 75)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .cornerRadius(4)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
            )

            // Collection color badges displayed in the top-right corner of each filmstrip thumbnail
            ColorBadgeSequenceView(
                viewModel: viewModel,
                image: image,
                collections: Array((image.collections as? Set<Collection>) ?? [])
            )
            .padding(4)
        }
        .onAppear {
            loadThumbnail()
        }
        .onChange(of: image.objectID) { _ in
            thumbnail = nil
            loadThumbnail()
        }
        .onChange(of: image.thumbnailPath) { _ in
            loadThumbnail()
        }
    }

    private func loadThumbnail() {
        let targetID = image.objectID
        ThumbnailLoader.load(for: image, size: .thumbnail) { loaded in
            if image.objectID == targetID {
                thumbnail = loaded
            }
        }
    }
}
