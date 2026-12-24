import SwiftUI
import CoreData

struct ImageSourceColumnView: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    let width: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Text(L("image_manager.sources"))
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

            Divider()

            List(selection: Binding(
                get: { viewModel.selectedImageSource?.objectID },
                set: { newID in
                    viewModel.selectedImageSource = viewModel.imageSources.first { $0.objectID == newID }
                }
            )) {
                ForEach(viewModel.imageSources, id: \.objectID) { source in
                    HStack(spacing: 8) {
                        Image(systemName: "folder")
                            .foregroundColor(.accentColor)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(source.name ?? "Unknown")
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1)
                            Text(String(format: L("image_manager.image_count"), source.images?.count ?? 0))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tag(source.objectID as NSManagedObjectID?)
                }
            }
            .listStyle(.sidebar)
        }
        .frame(width: width)
        .background(Color(NSColor.controlBackgroundColor))
    }
}
