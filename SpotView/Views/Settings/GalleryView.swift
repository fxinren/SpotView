import SwiftUI

struct GalleryView: View {
    @StateObject private var viewModel = GalleryViewModel()
    @State private var selectedTab = 0
    @State private var showBlockedImages = false
    @Namespace private var tabNamespace

    var body: some View {
        VStack(spacing: 0) {
            // Underline tab bar matching the reference design
            VStack(spacing: 0) {
                HStack(spacing: 24) {
                    GalleryTabButton(
                        title: L("gallery.tab.sources"),
                        isSelected: selectedTab == 0,
                        namespace: tabNamespace
                    ) {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedTab = 0
                        }
                    }

                    GalleryTabButton(
                        title: L("gallery.tab.collections"),
                        isSelected: selectedTab == 1,
                        namespace: tabNamespace
                    ) {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedTab = 1
                        }
                    }

                    Spacer()
                }
                .padding(.horizontal, 20)

                Divider()
            }

            if selectedTab == 0 {
                ImageSourceListView(viewModel: viewModel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                CollectionListView(viewModel: viewModel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Divider()

            // Others section
            HStack {
                Text(L("gallery.others"))
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                Button(action: {
                    showBlockedImages = true
                }) {
                    HStack {
                        Text("\(L("gallery.blocked.title")) (\(viewModel.blockedImages.count))")
                        Image(systemName: "chevron.right")
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                .sheet(isPresented: $showBlockedImages) {
                    BlockedImagesView(viewModel: viewModel)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor))
        }
    }
}

/// Minimal underline tab button matching the target orange-accent tab style.
private struct GalleryTabButton: View {
    let title: String
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(title)
                    .font(.system(size: SettingsFont.body, weight: isSelected ? .medium : .regular))
                    .foregroundColor(isSelected ? Color.accentColor : .secondary)

                ZStack {
                    Color.clear
                        .frame(height: 2)

                    if isSelected {
                        Rectangle()
                            .fill(Color.accentColor)
                            .frame(height: 2)
                            .matchedGeometryEffect(id: "galleryTabUnderline", in: namespace)
                    }
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
