import SwiftUI

struct BlockedImagesView: View {
    @ObservedObject var viewModel: GalleryViewModel
    @Environment(\.presentationMode) private var presentationMode

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("gallery.blocked.title"))
                    .font(.system(size: SettingsFont.pageTitle, weight: .semibold))
                Spacer()
                Button(L("common.done")) {
                    presentationMode.wrappedValue.dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 18)
            .frame(height: 46)

            Divider()

            if viewModel.blockedImages.isEmpty {
                VStack {
                    Spacer()
                    Image(systemName: "slash.circle")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                        .padding(.bottom, 8)
                    Text(L("gallery.blocked.empty"))
                        .font(.headline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else {
                List {
                    ForEach(viewModel.blockedImages, id: \.objectID) { image in
                        BlockedImageRow(viewModel: viewModel, image: image)
                            .padding(.vertical, 4)
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(minWidth: 460, minHeight: 340)
    }
}

struct BlockedImageRow: View {
    @ObservedObject var viewModel: GalleryViewModel
    @ObservedObject var image: WallpaperImage

    @State private var thumbnail: NSImage?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Color(NSColor.controlBackgroundColor)
                    .frame(width: 80, height: 60)

                if let thumb = thumbnail {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 80, height: 60)
                } else {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .cornerRadius(4)
            .onAppear {
                loadThumbnail()
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(image.fileName ?? "Unknown filename")
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    Button(L("gallery.blocked.restore")) {
                        viewModel.unblockImage(image)
                    }
                }

                Text(image.url?.path ?? "Unknown path")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)

                if let sourceName = image.source?.name {
                    Text("Source: \(sourceName)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(8)
    }

    private func loadThumbnail() {
        ThumbnailLoader.load(for: image, size: .thumbnail) { loaded in
            thumbnail = loaded
        }
    }
}
