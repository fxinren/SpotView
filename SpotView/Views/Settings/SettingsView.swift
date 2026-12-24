import SwiftUI
import AppKit

/// Centralized font sizes for all Settings sub-pages.
enum SettingsFont {
    static let pageTitle: CGFloat = 15
    static let sidebarItem: CGFloat = 13
    static let sectionHeader: CGFloat = 13
    static let body: CGFloat = 13
    static let subtitle: CGFloat = 11
}

/// Directly configures the underlying NSWindow so the SwiftUI Settings scene
/// truly hides its native title bar and uses a seamless full-size content view.
private struct SettingsWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.styleMask.insert(.fullSizeContentView)
                window.styleMask.insert(.resizable)
                window.toolbar = nil
                window.isMovableByWindowBackground = true
                window.minSize = NSSize(width: Constants.settingsWindowMinWidth, height: Constants.settingsWindowMinHeight)
                window.invalidateShadow()
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                if !window.styleMask.contains(.fullSizeContentView) {
                    window.styleMask.insert(.fullSizeContentView)
                }
                if window.toolbar != nil {
                    window.toolbar = nil
                }
            }
        }
    }
}

/// Seamless header bar aligned vertically with the window traffic lights.
struct SettingsTitleBar: View {
    let title: String

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: SettingsFont.pageTitle, weight: .semibold))
                .foregroundColor(.primary)
            Spacer()
        }
        .padding(.horizontal, 20)
        .frame(height: 52)
    }
}

struct SettingsView: View {
    @State private var selectedPage: SettingsPage? = .general

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(selection: $selectedPage)

            Divider()

            if let page = selectedPage {
                VStack(spacing: 0) {
                    SettingsTitleBar(title: page.localizedTitle)
                    pageContentView(for: page)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .background(Color(nsColor: .windowBackgroundColor))
            } else {
                Text(L("settings.sidebar.general"))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(SettingsWindowConfigurator())
        .frame(
            minWidth: Constants.settingsWindowMinWidth,
            idealWidth: Constants.settingsWindowWidth,
            maxWidth: .infinity,
            minHeight: Constants.settingsWindowMinHeight,
            idealHeight: Constants.settingsWindowHeight,
            maxHeight: .infinity
        )
    }

    @ViewBuilder
    private func pageContentView(for page: SettingsPage) -> some View {
        switch page {
        case .general:
            GeneralView()
        case .gallery:
            GalleryView()
        case .displays:
            DisplaysView()
        case .advanced:
            AdvancedView()
        case .about:
            AboutView()
        }
    }
}
