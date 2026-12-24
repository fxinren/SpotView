import SwiftUI

struct DisplaysView: View {
    @EnvironmentObject var container: AppContainer
    @StateObject private var viewModel = DisplaysViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // Top display selector bar matching macOS System Settings > Displays
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(viewModel.displayCards, id: \.id) { card in
                        let screenID = WallpaperScheduler.shared.screenID(for: card.screen)
                        let isSelected = screenID == viewModel.selectedScreenID

                        VStack(spacing: 6) {
                            ThumbnailAvatarView(
                                screen: card.screen,
                                thumbnailImage: card.thumbnailImage,
                                containerSize: Constants.displaysAvatarSize
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .padding(3)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: isSelected ? 2.5 : 1)
                            )

                            Text(card.screen.localizedName)
                                .font(.system(size: SettingsFont.subtitle, weight: isSelected ? .semibold : .regular))
                                .foregroundColor(isSelected ? .primary : .secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(width: Constants.displaysAvatarSize + 16)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                viewModel.selectScreen(screenID)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }

            // Bottom grouped settings card for the selected display
            if let selectedID = viewModel.selectedScreenID,
               let activeSetting = viewModel.selectedSetting {
                let activeCard = viewModel.displayCards.first {
                    WallpaperScheduler.shared.screenID(for: $0.screen) == selectedID
                }

                Form {
                    Section(activeCard?.screen.localizedName ?? L("displays.section.settings")) {
                        if let screen = activeCard?.screen {
                            HStack {
                                Text(L("panel.label.resolution"))
                                Spacer()
                                Text("\(Int(screen.frame.width)) × \(Int(screen.frame.height))")
                                    .foregroundColor(.secondary)
                                    .monospacedDigit()
                            }
                        }

                        // Auto Rotate toggle
                        let isAutoRotateOn = viewModel.autoRotate(for: selectedID)
                        HStack {
                            Text(L("displays.auto_rotate"))
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { viewModel.autoRotate(for: selectedID) },
                                set: { viewModel.updateAutoRotate($0, for: selectedID) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                        }

                        // Change picture interval + Randomly toggle
                        HStack(spacing: 12) {
                            Text(L("displays.change_picture"))

                            Spacer()

                            Picker("", selection: Binding(
                                get: { activeSetting.changeInterval },
                                set: { newValue in
                                    viewModel.updateInterval(newValue, for: selectedID)
                                }
                            )) {
                                Text(L("displays.interval.5seconds")).tag(5.0)
                                Text(L("displays.interval.1minute")).tag(60.0)
                                Text(L("displays.interval.5minutes")).tag(300.0)
                                Text(L("displays.interval.15minutes")).tag(900.0)
                                Text(L("displays.interval.30minutes")).tag(1800.0)
                                Text(L("displays.interval.1hour")).tag(3600.0)
                                Text(L("displays.interval.1day")).tag(86400.0)
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .fixedSize()

                            Text(L("displays.randomly"))
                                .foregroundColor(isAutoRotateOn ? .primary : .secondary)

                            Toggle("", isOn: Binding(
                                get: { viewModel.isRandom(for: selectedID) },
                                set: { viewModel.updateIsRandom($0, for: selectedID) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                        }
                        .disabled(!isAutoRotateOn)
                    }
                }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
            } else {
                Spacer()
                Text(L("displays.empty"))
                    .foregroundColor(.secondary)
                Spacer()
            }
        }
        .onAppear {
            viewModel.setup(container: container)
        }
        .onChange(of: container.displayCardViewModels.count) { _ in
            viewModel.setup(container: container)
        }
    }
}
