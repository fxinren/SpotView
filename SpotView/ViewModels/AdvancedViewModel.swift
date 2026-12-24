import SwiftUI

class AdvancedViewModel: ObservableObject {

    // Single slider controls both weights — they always sum to 100%
    @AppStorage("collectionWeightRatio") var collectionWeightRatio: Double = Constants.defaultCollectionWeightRatio

    // COMPUTED property — never stored independently
    // Always equals 1.0 - collectionWeightRatio
    var imageWeightRatio: Double { 1.0 - collectionWeightRatio }

    @AppStorage("decayInterval") var decayInterval: Double = Constants.defaultDecayInterval

    @Published var showResetAlert: Bool = false

    func resetToDefaults() {
        collectionWeightRatio = Constants.defaultCollectionWeightRatio
        decayInterval = Constants.defaultDecayInterval
    }
}
