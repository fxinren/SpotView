import Foundation
import Combine

@MainActor
class PanelViewModel: ObservableObject {
    @Published var isExpanded: Bool = false

    // Shared container provides the display card VMs globally.
    // Panel simply uses its state logic for UI level toggles.
}
