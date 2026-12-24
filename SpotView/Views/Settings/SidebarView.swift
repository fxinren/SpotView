import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general = "General"
    case gallery = "Gallery"
    case displays = "Displays"
    case advanced = "Advanced"
    case about = "About"

    var id: String { rawValue }

    static var mainPages: [SettingsPage] {
        [.general, .gallery, .displays, .advanced]
    }

    var localizedTitle: String {
        switch self {
        case .general: return L("settings.sidebar.general")
        case .gallery: return L("settings.sidebar.gallery")
        case .displays: return L("settings.sidebar.displays")
        case .advanced: return L("settings.sidebar.advanced")
        case .about: return L("settings.sidebar.about")
        }
    }

    var iconName: String {
        switch self {
        case .general: return "gearshape"
        case .gallery: return "photo.on.rectangle.angled"
        case .displays: return "display.2"
        case .advanced: return "gearshape.2"
        case .about: return "person.crop.circle.badge.questionmark"
        }
    }
}

private struct SidebarRow: View {
    let page: SettingsPage
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: page.iconName)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(isSelected ? .white : .accentColor)
                    .frame(width: 18, alignment: .center)

                Text(page.localizedTitle)
                    .font(.system(size: SettingsFont.sidebarItem, weight: isSelected ? .medium : .regular))
                    .foregroundColor(isSelected ? .white : .primary)

                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Color.accentColor : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct SidebarView: View {
    @Binding var selection: SettingsPage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top breathing room aligned with the native macOS traffic light buttons
            Spacer()
                .frame(height: 46)

            Text(L("panel.tooltip.settings"))
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.primary)
                .padding(.horizontal, 14)
                .padding(.bottom, 16)

            VStack(spacing: 3) {
                ForEach(SettingsPage.mainPages) { page in
                    SidebarRow(
                        page: page,
                        isSelected: selection == page,
                        action: { selection = page }
                    )
                }
            }
            .padding(.horizontal, 8)

            // Extra gap separating About from the main settings sections
            Spacer()
                .frame(height: 28)

            SidebarRow(
                page: .about,
                isSelected: selection == .about,
                action: { selection = .about }
            )
            .padding(.horizontal, 8)

            Spacer()
        }
        .frame(width: 168, alignment: .leading)
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
    }
}
