import SwiftUI

struct CollectionListView: View {
    @ObservedObject var viewModel: GalleryViewModel
    @State private var showCreateDialog = false
    @State private var newCollectionName = ""

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(L("gallery.tab.collections"))
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()

                Button(action: {
                    showCreateDialog = true
                }) {
                    Text(L("gallery.collections.create"))
                }
                .buttonStyle(.plain)
                .sheet(isPresented: $showCreateDialog) {
                    VStack(spacing: 20) {
                        Text(L("gallery.collections.create_title"))
                            .font(.headline)
                        TextField(L("gallery.collections.name_placeholder"), text: $newCollectionName)
                            .textFieldStyle(.roundedBorder)
                        HStack {
                            Button(L("common.cancel")) { showCreateDialog = false }
                            Button(L("gallery.collections.create_action")) {
                                if !newCollectionName.isEmpty {
                                    viewModel.createCollection(name: newCollectionName)
                                }
                                newCollectionName = ""
                                showCreateDialog = false
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding()
                    .frame(width: 300)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // List
            List {
                ForEach(viewModel.collections, id: \.objectID) { collection in
                    CollectionRow(viewModel: viewModel, collection: collection)
                        .padding(.vertical, 4)
                }
            }
            .listStyle(.plain)
        }
    }
}

struct CollectionRow: View {
    @ObservedObject var viewModel: GalleryViewModel
    @ObservedObject var collection: Collection
    @Environment(\.openWindow) private var openWindow

    @State private var isHovered = false
    @State private var isEditing = false
    @State private var editName = ""
    @State private var showDeleteAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: collection.sourceType == 0 ? "photo.stack" : "folder")
                    .foregroundColor(colorMapping(collection.color ?? "blue"))

                if isEditing {
                    TextField("", text: $editName, onCommit: {
                        isEditing = false
                        if !editName.isEmpty && editName != collection.topic {
                            viewModel.renameCollection(collection, newName: editName)
                        }
                    })
                    .textFieldStyle(.roundedBorder)
                    .onExitCommand {
                        isEditing = false
                    }
                } else {
                    Text(collection.topic ?? "Unnamed")
                        .font(.system(size: 13, weight: .medium))
                        .onTapGesture(count: 2) {
                            editName = collection.topic ?? ""
                            isEditing = true
                        }
                }

                // Compact macOS Wallpaper-style circular delete badge right next to the name (shown on hover)
                Button(action: {
                    showDeleteAlert = true
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13, weight: .regular))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundColor(.secondary.opacity(0.85))
                }
                .buttonStyle(.plain)
                .opacity(isHovered ? 1 : 0)
                .allowsHitTesting(isHovered)
                .animation(.easeInOut(duration: 0.12), value: isHovered)
                .help(L("common.delete"))
                .alert(isPresented: $showDeleteAlert) {
                    let name = collection.topic ?? "Unnamed"
                    let msg = collection.sourceType == 0 ? "Delete collection「\(name)」? This cannot be undone. Image files are not affected." : "Remove「\(name)」from collections? The image source data will be kept."
                    let cancelText = L("common.cancel")
                    let deleteText = L("common.delete")
                    return Alert(title: Text("Delete \(name)"), message: Text(msg), primaryButton: .destructive(Text(deleteText)) {
                        viewModel.deleteCollection(collection)
                    }, secondaryButton: .cancel(Text(cancelText)))
                }

                Spacer()
            }

            HStack(spacing: 4) {
                let imagesCount = collection.images?.count ?? 0
                Text(String(format: L("image_manager.image_count"), imagesCount))
                    .font(.caption)
                    .foregroundColor(.secondary)

                if collection.sourceType == 0, let images = collection.images?.allObjects as? [WallpaperImage] {
                    let sourcesCount = Set(images.compactMap { $0.source?.id }).count
                    Text(String(format: L("gallery.collections.from_sources"), sourcesCount))
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()

                    Button(action: {
                        openWindow(id: "imageManager")
                    }) {
                        Image(systemName: "gearshape")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)

            HStack {
                Text(L("gallery.collections.preference"))
                    .font(.caption2)
                    .foregroundColor(.secondary)

                Slider(value: Binding(
                    get: { Double(collection.preferenceLevel) },
                    set: { viewModel.updateCollectionPreference(collection, level: Int($0)) }
                ), in: 1...100)
                .controlSize(.mini)

                Text("\(collection.preferenceLevel)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(width: 20)
            }
        }
        .padding(8)
        .background(isHovered ? Color(NSColor.selectedControlColor).opacity(0.1) : Color.clear)
        .cornerRadius(6)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private func colorMapping(_ color: String) -> Color {
        switch color {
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
