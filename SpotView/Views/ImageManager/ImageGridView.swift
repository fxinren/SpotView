import SwiftUI
import CoreData

struct ImageGridView: View {
    @ObservedObject var viewModel: ImageManagerViewModel

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                // Top view mode bar
                HStack {
                    Spacer()
                    Picker("", selection: $viewModel.viewMode) {
                        Image(systemName: "list.bullet")
                            .help(L("image_manager.mode.list"))
                            .tag(ViewMode.list)
                        Image(systemName: "square.grid.2x2")
                            .help(L("image_manager.mode.grid"))
                            .tag(ViewMode.grid)
                        Image(systemName: "squares.below.rectangle")
                            .help(L("image_manager.mode.gallery"))
                            .tag(ViewMode.gallery)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                    Spacer()
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 16)
                .background(Color(NSColor.windowBackgroundColor))

                Divider()

                if viewModel.imageSources.isEmpty {
                    Spacer()
                    Text(L("image_manager.empty.no_sources"))
                        .foregroundColor(.secondary)
                    Spacer()
                } else if viewModel.selectedImageSource == nil {
                    Spacer()
                    Text(L("image_manager.empty.select_source"))
                        .foregroundColor(.secondary)
                    Spacer()
                } else if viewModel.images.isEmpty {
                    Spacer()
                    Text(L("image_manager.empty.no_images"))
                        .foregroundColor(.secondary)
                    Spacer()
                } else {
                    GeometryReader { geo in
                        switch viewModel.viewMode {
                        case .list:
                            ImageListView(viewModel: viewModel)
                        case .grid:
                            ImageGridContentView(viewModel: viewModel, availableWidth: geo.size.width)
                        case .gallery:
                            GalleryModeView(viewModel: viewModel)
                        }
                    }
                }
            }

            // Trash drop target: centered at the bottom of the middle column, shown only while dragging a badge
            if viewModel.isDraggingBadge {
                TrashDropTargetView(viewModel: viewModel)
                    .padding(.bottom, 18)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.16), value: viewModel.isDraggingBadge)
        .onDrop(of: [.plainText], isTargeted: nil) { _ in
            // Hide trash badge indicator if a badge drag is cancelled/dropped back inside the grid
            if viewModel.isDraggingBadge {
                viewModel.isDraggingBadge = false
            }
            return false
        }
    }
}

/// Draggable color badge sequence reflecting the collections an image belongs to.
struct ColorBadgeSequenceView: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    let image: WallpaperImage
    let collections: [Collection]

    var body: some View {
        HStack(spacing: 3) {
            let sorted = collections.sorted { $0.managerSortOrder < $1.managerSortOrder }
            let prefix = sorted.prefix(4)

            ForEach(prefix, id: \.objectID) { col in
                Circle()
                    .fill(colorMapping(col.color ?? "blue"))
                    .frame(width: 8, height: 8)
                    .onDrag {
                        DispatchQueue.main.async {
                            viewModel.isDraggingBadge = true
                        }
                        let dict = [
                            "event": "trash_badge",
                            "imageURI": image.objectID.uriRepresentation().absoluteString,
                            "collectionURI": col.objectID.uriRepresentation().absoluteString
                        ]
                        if let data = try? JSONSerialization.data(withJSONObject: dict, options: []),
                           let str = String(data: data, encoding: .utf8) {
                            return NSItemProvider(object: str as NSString)
                        }
                        return NSItemProvider()
                    }
            }

            if collections.count > 4 {
                Text("…")
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
            }
        }
    }

    private func colorMapping(_ colorName: String) -> Color {
        switch colorName {
        case "red": return .red
        case "orange": return .orange
        case "yellow": return .yellow
        case "green": return .green
        case "mint": return .mint
        case "teal": return .teal
        case "cyan": return .cyan
        case "blue": return .blue
        case "indigo": return .indigo
        case "purple": return .purple
        case "pink": return .pink
        case "brown": return .brown
        case "gray": return .gray
        default: return .accentColor
        }
    }
}

struct ImageListView: View {
    @ObservedObject var viewModel: ImageManagerViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.images, id: \.objectID) { image in
                    ImageListRow(viewModel: viewModel, image: image)
                        .onAppear {
                            viewModel.loadNextPageIfNeeded(near: image)
                        }
                    Divider()
                }
            }
        }
    }
}

struct ImageListRow: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    @ObservedObject var image: WallpaperImage

    @State private var thumbnail: NSImage?
    private var isSelected: Bool {
        viewModel.selectedImageIDs.contains(image.objectID)
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Color(NSColor.controlBackgroundColor)
                    .frame(width: 60, height: 40)
                if let thumb = thumbnail {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 60, height: 40)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .cornerRadius(4)

            Text(image.fileName ?? "Unknown")
                .font(.system(size: 13))
                .lineLimit(1)

            Spacer()

            ColorBadgeSequenceView(
                viewModel: viewModel,
                image: image,
                collections: Array((image.collections as? Set<Collection>) ?? [])
            )

            if let res = image.resolution {
                Text(res)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(width: 80, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.3) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.selectImage(image)
        }
        .onDrag {
            let dragIDs = viewModel.selectedImageIDs.contains(image.objectID)
                ? viewModel.selectedImageIDs
                : [image.objectID]
            let idStringArr = dragIDs.map { $0.uriRepresentation().absoluteString }

            if let data = try? JSONSerialization.data(withJSONObject: ["event": "add_to_collection", "images": idStringArr], options: []),
               let str = String(data: data, encoding: .utf8) {
                return NSItemProvider(object: str as NSString)
            }
            return NSItemProvider()
        }
        .onAppear {
            loadThumbnail()
        }
        .onChange(of: image.thumbnailPath) { _ in
            loadThumbnail()
        }
    }

    private func loadThumbnail() {
        ThumbnailLoader.load(for: image, size: .thumbnail) { loaded in
            thumbnail = loaded
        }
    }
}

struct ImageGridContentView: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    let availableWidth: CGFloat

    private let itemSize: CGFloat = 160
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: itemSize), spacing: 16)]
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(viewModel.images, id: \.objectID) { image in
                    ImageGridCell(viewModel: viewModel, image: image, size: itemSize)
                        .onAppear {
                            viewModel.loadNextPageIfNeeded(near: image)
                        }
                }
            }
            .padding(16)
        }
    }
}

struct ImageGridCell: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    @ObservedObject var image: WallpaperImage
    let size: CGFloat

    @State private var thumbnail: NSImage?
    private var isSelected: Bool {
        viewModel.selectedImageIDs.contains(image.objectID)
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    Color(NSColor.controlBackgroundColor)
                        .frame(width: size, height: size * 0.75)

                    if let thumb = thumbnail {
                        Image(nsImage: thumb)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: size, height: size * 0.75)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isSelected ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: isSelected ? 3 : 1)
                )

                ColorBadgeSequenceView(
                    viewModel: viewModel,
                    image: image,
                    collections: Array((image.collections as? Set<Collection>) ?? [])
                )
                .padding(8)
            }

            Text(image.fileName ?? "Unknown")
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(width: size)
        .help(image.fileName ?? "")
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.selectImage(image)
        }
        .onDrag {
            let dragIDs = viewModel.selectedImageIDs.contains(image.objectID)
                ? viewModel.selectedImageIDs
                : [image.objectID]
            let idStringArr = dragIDs.map { $0.uriRepresentation().absoluteString }

            if let data = try? JSONSerialization.data(withJSONObject: ["event": "add_to_collection", "images": idStringArr], options: []),
               let str = String(data: data, encoding: .utf8) {
                return NSItemProvider(object: str as NSString)
            }
            return NSItemProvider()
        }
        .onAppear {
            loadThumbnail()
        }
        .onChange(of: image.thumbnailPath) { _ in
            loadThumbnail()
        }
    }

    private func loadThumbnail() {
        ThumbnailLoader.load(for: image, size: .medium) { loaded in
            thumbnail = loaded
        }
    }
}

/// Shared async thumbnail loader with cache lookup, stored-path fallback, and direct ImageIO fallback.
enum ThumbnailLoader {
    static func load(for image: WallpaperImage, size: ThumbnailSize, completion: @escaping (NSImage?) -> Void) {
        let preferredURL = ThumbnailService.shared?.thumbnailPath(for: image, size: size)
        let storedPath = image.thumbnailPath
        let originalURL = image.url
        let maxPixelSize = max(size.dimensions.width, size.dimensions.height)

        Task.detached(priority: .utility) {
            let cgImage: CGImage? = {
                // 1. Current cache directory path
                if let url = preferredURL, FileManager.default.fileExists(atPath: url.path),
                   let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                   let img = CGImageSourceCreateImageAtIndex(src, 0, nil) {
                    return img
                }
                // 2. Stored Core Data thumbnailPath fallback (e.g. before cache directory change)
                if let path = storedPath, FileManager.default.fileExists(atPath: path) {
                    let url = URL(fileURLWithPath: path)
                    if let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                       let img = CGImageSourceCreateImageAtIndex(src, 0, nil) {
                        return img
                    }
                }
                // 3. Direct downscaled fallback from the original image URL
                if let url = originalURL,
                   let src = CGImageSourceCreateWithURL(url as CFURL, nil) {
                    let options: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceThumbnailMaxPixelSize: maxPixelSize * 2,
                        kCGImageSourceCreateThumbnailWithTransform: true
                    ]
                    return CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
                }
                return nil
            }()

            await MainActor.run {
                if let cgImage = cgImage {
                    completion(NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height)))
                } else {
                    completion(nil)
                }
            }
        }
    }
}
