import SwiftUI
import CoreData

struct ImageSourceListView: View {
    @ObservedObject var viewModel: GalleryViewModel
    @State private var editingSourceID: NSManagedObjectID?

    // Manage checkbox state
    private var isAllSelected: Bool {
        viewModel.allSelectState == .all
    }
    private var isIndeterminate: Bool {
        viewModel.allSelectState == .partial
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header Row
            HStack {
                Text(L("gallery.sources.as_collection"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()

                Button(action: {
                    if viewModel.allSelectState == .all {
                        viewModel.toggleAllAsCollection(targetState: false)
                    } else {
                        viewModel.toggleAllAsCollection(targetState: true)
                    }
                }) {
                    Image(systemName: isAllSelected ? "checkmark.square.fill" : (isIndeterminate ? "minus.square.fill" : "square"))
                        .foregroundColor(isAllSelected || isIndeterminate ? .accentColor : .secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // List
            List {
                ForEach(viewModel.imageSources, id: \.objectID) { source in
                    ImageSourceRow(
                        viewModel: viewModel,
                        source: source,
                        editingSourceID: $editingSourceID
                    )
                        .padding(.vertical, 4)
                        .contextMenu {
                            Button(L("common.rename")) {
                                editingSourceID = source.objectID
                            }
                            Button(L("common.show_in_finder")) {
                                if let url = source.path {
                                    NSWorkspace.shared.activateFileViewerSelecting([url])
                                }
                            }
                            Button(L("common.refresh")) {
                                viewModel.refreshImageSource(source)
                            }
                            .disabled(viewModel.isScanning(source))
                        }
                }
            }
            .listStyle(.plain)

            Divider()

            HStack {
                Button(action: {
                    viewModel.addImageSource()
                }) {
                    HStack {
                        Text(L("gallery.sources.add"))
                    }
                }
                .padding()
                Spacer()
            }
        }
    }
}

struct ImageSourceRow: View {
    @ObservedObject var viewModel: GalleryViewModel
    @ObservedObject var source: ImageSource
    @Binding var editingSourceID: NSManagedObjectID?

    @State private var isHovered = false
    @State private var editName = ""

    private var isEditing: Bool {
        editingSourceID == source.objectID
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: "folder")
                    .foregroundColor(.accentColor)

                if isEditing {
                    TextField("", text: $editName, onCommit: {
                        editingSourceID = nil
                        if !editName.isEmpty && editName != source.name {
                            viewModel.renameImageSource(source, newName: editName)
                        }
                    })
                    .textFieldStyle(.roundedBorder)
                    .onExitCommand {
                        editingSourceID = nil
                    }
                    .onAppear {
                        editName = source.name ?? ""
                    }
                } else {
                    Text(source.name ?? "Unknown")
                        .font(.system(size: 13, weight: .medium))
                        .onTapGesture(count: 2) {
                            editName = source.name ?? ""
                            editingSourceID = source.objectID
                        }
                }

                // Compact hover delete badge matching CollectionListView
                Button(action: {
                    viewModel.deleteImageSource(source)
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

                Spacer()
            }

            Text(source.path?.path ?? "Unknown path")
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack {
                scanStatusView
                    .animation(.easeInOut(duration: 0.18), value: viewModel.scanState(for: source))

                Spacer()

                Toggle(L("gallery.sources.as_collection"), isOn: Binding(
                    get: { source.useAsCollection },
                    set: { newValue in
                        viewModel.toggleAsCollection(source, enabled: newValue)
                    }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
        }
        .padding(8)
        .background(isHovered ? Color(NSColor.selectedControlColor).opacity(0.1) : Color.clear)
        .cornerRadius(6)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    @ViewBuilder
    private var scanStatusView: some View {
        switch viewModel.scanState(for: source) {
        case .scanning:
            HStack(spacing: 5) {
                ProgressView()
                    .controlSize(.mini)
                Text(L("gallery.sources.scanning"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .transition(.opacity)
        case .generatingThumbnails(let done, let total, _, _):
            HStack(spacing: 5) {
                ProgressView()
                    .controlSize(.mini)
                Text(String(format: L("gallery.sources.thumbnails_progress"), done, total))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.secondary)
            }
            .transition(.opacity)
        case .completed(let added, let removed):
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(Color(nsColor: .systemGreen))
                Text(completedText(added: added, removed: removed))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .transition(.opacity)
        case .idle:
            let count = source.images?.count ?? 0
            Text(count > 0
                ? String(format: L("image_manager.image_count"), count)
                : L("gallery.sources.scanning"))
                .font(.caption)
                .foregroundColor(.secondary)
                .transition(.opacity)
        }
    }

    private func completedText(added: Int, removed: Int) -> String {
        var parts: [String] = []
        if added > 0 { parts.append("+\(added)") }
        if removed > 0 { parts.append("-\(removed)") }
        let base = L("gallery.sources.updated")
        return parts.isEmpty ? base : "\(base) · \(parts.joined(separator: " "))"
    }
}
