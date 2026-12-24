import SwiftUI
import UniformTypeIdentifiers
import CoreData

struct CollectionColumnView: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    let width: CGFloat

    @State private var draggingItem: Collection?
    @State private var targetedCollectionID: NSManagedObjectID?

    var body: some View {
        VStack(spacing: 0) {
            Text(L("image_manager.collections"))
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

            Divider()

            List {
                ForEach(Array(viewModel.collections.enumerated()), id: \.element.id) { index, collection in
                    let isTargeted = targetedCollectionID == collection.objectID

                    CollectionBadgeRow(
                        index: index,
                        collection: collection,
                        isTargeted: isTargeted
                    )
                    .onDrag {
                        self.draggingItem = collection
                        let idString = collection.objectID.uriRepresentation().absoluteString
                        return NSItemProvider(object: idString as NSString)
                    }
                    .onDrop(
                        of: [.plainText],
                        isTargeted: Binding(
                            get: { targetedCollectionID == collection.objectID },
                            set: { targeted in
                                if targeted {
                                    targetedCollectionID = collection.objectID
                                } else if targetedCollectionID == collection.objectID {
                                    targetedCollectionID = nil
                                }
                            }
                        )
                    ) { providers in
                        guard let provider = providers.first else { return false }
                        _ = provider.loadObject(ofClass: String.self) { string, _ in
                            guard let str = string, let data = str.data(using: .utf8) else { return }
                            if let dict = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
                               let event = dict["event"] as? String, event == "add_to_collection",
                               let imageURIs = dict["images"] as? [String] {

                                DispatchQueue.main.async {
                                    let context = PersistenceController.shared.mainContext
                                    var changed = false
                                    for uriStr in imageURIs {
                                        if let uri = URL(string: uriStr),
                                           let id = context.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: uri),
                                           let image = try? context.existingObject(with: id) as? WallpaperImage {
                                            image.addToCollections(collection)
                                            changed = true
                                        }
                                    }
                                    if changed {
                                        try? context.save()
                                        viewModel.objectWillChange.send()
                                    }
                                }
                            }
                        }
                        return true
                    }
                }
                .onMove { sourceIndices, destinationIndex in
                    var reordered = viewModel.collections
                    reordered.move(fromOffsets: sourceIndices, toOffset: destinationIndex)
                    viewModel.reorderCollections(reordered)
                }
            }
            .listStyle(.plain)
        }
        .frame(width: width)
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct CollectionBadgeRow: View {
    let index: Int
    @ObservedObject var collection: Collection
    var isTargeted: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            Text(index < 9 ? "\(index + 1)" : "")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundColor(.secondary)
                .frame(width: 14, alignment: .trailing)

            Circle()
                .fill(colorMapping(collection.color ?? "blue"))
                .frame(width: 10, height: 10)

            Text(collection.topic ?? "Unnamed")
                .font(.system(size: 13))
                .lineLimit(1)

            Spacer()
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isTargeted ? Color.accentColor.opacity(0.22) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(isTargeted ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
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

/// Center-column bottom trash drop zone that appears only while dragging a collection color badge.
struct TrashDropTargetView: View {
    @ObservedObject var viewModel: ImageManagerViewModel
    @State private var isTargeted = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isTargeted ? "trash.fill" : "trash")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(isTargeted ? .white : .red)

            Text(L("image_manager.drop_to_remove"))
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(isTargeted ? .white : .primary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(isTargeted ? Color.red.opacity(0.9) : Color(NSColor.windowBackgroundColor).opacity(0.95))
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(Color.red.opacity(isTargeted ? 1 : 0.6), lineWidth: 1.5)
        )
        .shadow(color: Color.black.opacity(0.2), radius: 8, y: 2)
        .onDrop(of: [.plainText], isTargeted: $isTargeted) { providers in
            defer {
                DispatchQueue.main.async {
                    viewModel.isDraggingBadge = false
                }
            }
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: String.self) { string, _ in
                guard let str = string, let data = str.data(using: .utf8) else { return }
                if let dict = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: String],
                   dict["event"] == "trash_badge",
                   let imageURIString = dict["imageURI"],
                   let collectionURIString = dict["collectionURI"],
                   let imageURI = URL(string: imageURIString),
                   let collectionURI = URL(string: collectionURIString) {

                    let context = PersistenceController.shared.mainContext
                    Task { @MainActor in
                        if let imageID = context.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: imageURI),
                           let collectionID = context.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: collectionURI),
                           let image = try? context.existingObject(with: imageID) as? WallpaperImage,
                           let collection = try? context.existingObject(with: collectionID) as? Collection {
                            viewModel.removeSelectedImage(image, from: collection)
                        }
                    }
                }
            }
            return true
        }
    }
}
