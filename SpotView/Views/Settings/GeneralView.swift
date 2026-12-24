import SwiftUI

struct GeneralView: View {
    @StateObject private var viewModel = GeneralViewModel()

    var body: some View {
        Form {
            // Startup & Sync group (no header, matching macOS System Settings style)
            Section {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("general.launch_at_login.title"))
                            .font(.system(size: SettingsFont.body))
                        Text(L("general.launch_at_login.subtitle"))
                            .font(.system(size: SettingsFont.subtitle))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { viewModel.launchAtLogin },
                        set: { viewModel.launchAtLogin = $0 }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                Picker(L("general.sync_interval.title"), selection: $viewModel.syncInterval) {
                    Text(L("displays.interval.1hour")).tag(3600.0)
                    Text("6 Hours").tag(21600.0)
                    Text("12 Hours").tag(43200.0)
                    Text("24 Hours").tag(86400.0)
                }
                .pickerStyle(.menu)
            }

            // Appearance group
            Section(L("general.appearance.header")) {
                Picker(L("general.language.title"), selection: Binding(
                    get: { viewModel.language },
                    set: { viewModel.language = $0 }
                )) {
                    Text(L("general.language.english")).tag("en")
                    Text(L("general.language.chinese")).tag("zh-Hans")
                    Text(L("general.language.system")).tag("system")
                }
                .pickerStyle(.menu)

                Picker(L("general.color_scheme.title"), selection: $viewModel.colorScheme) {
                    Text(L("general.color_scheme.light")).tag("light")
                    Text(L("general.color_scheme.dark")).tag("dark")
                    Text(L("general.color_scheme.system")).tag("system")
                }
                .pickerStyle(.radioGroup)
                .horizontalRadioGroupLayout()
            }

            // Cache group
            Section(L("general.cache.title")) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L("general.cache.location"))
                        Spacer()
                        Button(L("general.cache.choose")) {
                            viewModel.chooseCacheDirectory()
                        }
                        .controlSize(.small)

                        if viewModel.isUsingCustomCacheDirectory {
                            Button(L("general.cache.reset_default")) {
                                viewModel.resetCacheDirectory()
                            }
                            .controlSize(.small)
                        }

                        Button(L("general.cache.show_in_finder")) {
                            viewModel.openCacheDirectoryInFinder()
                        }
                        .controlSize(.small)
                    }

                    Text(viewModel.cacheDirectoryPath)
                        .font(.system(size: SettingsFont.subtitle))
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                HStack {
                    Text(L("general.cache.current_size"))
                    Spacer()
                    if viewModel.isCalculatingCache {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text(viewModel.cacheSize)
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }
                }

                HStack {
                    Spacer()
                    Button(L("general.cache.clear")) {
                        viewModel.showClearCacheAlert = true
                    }
                    .alert(Text(L("general.cache.clear_confirm_title")), isPresented: $viewModel.showClearCacheAlert) {
                        Button(L("common.cancel"), role: .cancel) { }
                        Button(L("general.cache.clear"), role: .destructive) {
                            viewModel.clearCache()
                        }
                    } message: {
                        Text(L("general.cache.clear_confirm_message"))
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .onAppear {
            viewModel.calculateCacheSize()
        }
    }
}
