import SwiftUI

/// Independent display info component (display name row + expandable metadata & scheduling countdown).
/// Stays stationary below the thumbnail slider and updates in place when the active display changes.
struct DisplayInfoView: View {
    @ObservedObject var viewModel: DisplayCardViewModel
    @Binding var isExpanded: Bool
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Display name row with right-side expand/collapse chevron
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            }) {
                HStack(spacing: 8) {
                    Text(viewModel.screen.localizedName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.primary.opacity(0.85))
                        .lineLimit(1)

                    Spacer()

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: 20)
                }
                .padding(.horizontal, 4)
                .padding(.top, 10)
                .padding(.bottom, isExpanded ? 6 : 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Expandable metadata & live scheduling countdown
            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    if let path = viewModel.displayPath {
                        PanelDetailRow(
                            label: L("panel.label.path"),
                            value: path,
                            lineLimit: 1,
                            truncationMode: .middle,
                            helpText: L("panel.tooltip.copy_path"),
                            action: { viewModel.copyPath() }
                        )
                    }

                    if let res = viewModel.displayResolution {
                        PanelDetailRow(
                            label: L("panel.label.resolution"),
                            value: res
                        )
                    }

                    if let size = viewModel.displayFileSize {
                        PanelDetailRow(
                            label: L("panel.label.file_size"),
                            value: size
                        )
                    }

                    if let captured = viewModel.fallbackCapturedDate {
                        PanelDetailRow(
                            label: L("panel.label.captured_date"),
                            value: captured
                        )
                    }

                    if let location = viewModel.fallbackGPSLocation {
                        PanelDetailRow(
                            label: L("panel.label.location"),
                            value: location,
                            helpText: L("panel.tooltip.open_in_maps"),
                            action: { viewModel.openLocationInMaps() }
                        )
                    }

                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        HStack {
                            if viewModel.isScheduling() {
                                Text(L("panel.status.scheduling"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.primary.opacity(0.9))
                            } else {
                                Text(L("panel.status.idle"))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            if let nextFireDate = viewModel.nextFireDate() {
                                Text(formatCountdown(until: nextFireDate, now: context.date))
                                    .font(.system(size: 12).monospacedDigit())
                                    .foregroundColor(.primary.opacity(0.85))
                            }
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 10)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(width: width, alignment: .leading)
    }

    private func formatCountdown(until fireDate: Date, now: Date) -> String {
        let remaining = max(0, Int(fireDate.timeIntervalSince(now).rounded(.down)))
        let hours = remaining / 3600
        let minutes = (remaining % 3600) / 60
        let seconds = remaining % 60

        if hours > 0 {
            return "\(hours)h \(minutes)m \(seconds)s"
        } else if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
}

/// Compact label-value row used inside the expanded Panel detail section.
private struct PanelDetailRow: View {
    let label: String
    let value: String
    var lineLimit: Int = 1
    var truncationMode: Text.TruncationMode = .tail
    var helpText: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label + ":")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.primary.opacity(0.9))
                .fixedSize()

            if let action = action {
                Button(action: action) {
                    Text(value)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .lineLimit(lineLimit)
                        .truncationMode(truncationMode)
                }
                .buttonStyle(.plain)
                .help(helpText ?? value)
            } else {
                Text(value)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(lineLimit)
                    .truncationMode(truncationMode)
            }

            Spacer(minLength: 0)
        }
    }
}
