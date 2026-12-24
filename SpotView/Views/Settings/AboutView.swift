import SwiftUI

struct AboutView: View {
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            if let nsImage = NSImage(named: NSImage.applicationIconName) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 96, height: 96)
            } else {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 44, weight: .regular))
                    .foregroundColor(.white)
                    .frame(width: 96, height: 96)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color.accentColor.gradient)
                    )
            }

            VStack(spacing: 4) {
                Text("SpotView")
                    .font(.system(size: 22, weight: .semibold))

                Text("Version \(appVersion) (\(buildNumber))")
                    .font(.system(size: SettingsFont.body))
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }

            Text(L("about.tagline"))
                .font(.system(size: SettingsFont.subtitle))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
