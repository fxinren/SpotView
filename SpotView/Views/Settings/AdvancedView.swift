import SwiftUI

struct AdvancedView: View {
    @StateObject private var viewModel = AdvancedViewModel()
    @State private var localRatio: Double = Constants.defaultCollectionWeightRatio

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("\(L("advanced.collection_preference")) \(Int(localRatio * 100))%")
                                .font(.system(size: SettingsFont.body))
                                .monospacedDigit()
                            Spacer()
                            Text("\(L("advanced.image_rating")) \(Int((1.0 - localRatio) * 100))%")
                                .font(.system(size: SettingsFont.body))
                                .monospacedDigit()
                        }

                        Slider(value: $localRatio, in: 0.0...1.0) { editing in
                            if !editing {
                                viewModel.collectionWeightRatio = localRatio
                            }
                        }

                        GeometryReader { geo in
                            HStack(spacing: 0) {
                                Rectangle()
                                    .fill(Color.accentColor.opacity(0.75))
                                    .frame(width: max(0, geo.size.width * localRatio))

                                Rectangle()
                                    .fill(Color.orange.opacity(0.75))
                                    .frame(width: max(0, geo.size.width * (1.0 - localRatio)))
                            }
                            .clipShape(Capsule())
                        }
                        .frame(height: 6)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text(L("advanced.scheduling_weight.title"))
                } footer: {
                    Text(L("advanced.scheduling_weight.hint"))
                        .font(.system(size: SettingsFont.subtitle))
                        .foregroundColor(.secondary)
                }

                Section {
                    Picker(L("advanced.decay.title"), selection: $viewModel.decayInterval) {
                        Text("1 hour").tag(3600.0)
                        Text("6 hours").tag(21600.0)
                        Text("12 hours").tag(43200.0)
                        Text("24 hours").tag(86400.0)
                        Text("48 hours").tag(172800.0)
                        Text("72 hours").tag(259200.0)
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text(L("advanced.decay.header"))
                } footer: {
                    Text(L("advanced.decay.hint"))
                        .font(.system(size: SettingsFont.subtitle))
                        .foregroundColor(.secondary)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            HStack {
                Spacer()
                Button(L("advanced.restore_defaults")) {
                    viewModel.showResetAlert = true
                }
                .alert(Text(L("advanced.restore_defaults.confirm_title")), isPresented: $viewModel.showResetAlert) {
                    Button(L("common.cancel"), role: .cancel) { }
                    Button(L("advanced.restore_defaults"), role: .destructive) {
                        viewModel.resetToDefaults()
                    }
                } message: {
                    Text(L("advanced.restore_defaults.confirm_message"))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .onAppear {
            localRatio = viewModel.collectionWeightRatio
        }
        .onChange(of: viewModel.collectionWeightRatio) { newValue in
            localRatio = newValue
        }
    }
}
