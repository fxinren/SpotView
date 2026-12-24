import SwiftUI

struct BottomBarView: View {
    var body: some View {
        HStack(spacing: 14) {
            Spacer()

            if #available(macOS 14.0, *) {
                SettingsLink {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.primary.opacity(0.8))
                }
                .buttonStyle(.plain)
                .simultaneousGesture(TapGesture().onEnded {
                    // Close the menu bar panel and bring Settings to front
                    let panelWindow = NSApp.keyWindow
                    DispatchQueue.main.async {
                        panelWindow?.orderOut(nil)
                        NSApp.activate(ignoringOtherApps: true)
                    }
                })
                .help(L("panel.tooltip.settings"))
            } else {
                Button {
                    // Close the menu bar panel immediately before showing Settings
                    NSApp.keyWindow?.orderOut(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.primary.opacity(0.8))
                }
                .buttonStyle(.plain)
                .help(L("panel.tooltip.settings"))
            }

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(.primary.opacity(0.8))
            }
            .buttonStyle(.plain)
            .help(L("panel.tooltip.quit"))
        }
        .frame(height: 36)
    }
}
