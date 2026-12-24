import Foundation
import SwiftUI
import Combine

@MainActor
class DisplaysViewModel: ObservableObject {
    @Published var selectedScreenID: String?

    var container: AppContainer?

    var displayCards: [DisplayCardViewModel] {
        return container?.displayCardViewModels.sorted {
            $0.screen.frame.minX < $1.screen.frame.minX
        } ?? []
    }

    var selectedSetting: DisplaySetting? {
        guard let id = selectedScreenID else { return nil }
        let repo = DisplaySettingRepository(context: PersistenceController.shared.mainContext)
        return repo.fetch(for: id)
    }

    init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleHotplug()
            }
        }
    }

    func setup(container: AppContainer) {
        self.container = container
        if selectedScreenID == nil {
            selectInitialScreen()
        }
    }

    private func handleHotplug() {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            let cards = self.displayCards

            if let currentID = self.selectedScreenID {
                let stillConnected = cards.contains {
                    WallpaperScheduler.shared.screenID(for: $0.screen) == currentID
                }
                if !stillConnected {
                    self.selectInitialScreen()
                }
            } else {
                self.selectInitialScreen()
            }

            self.objectWillChange.send()
        }
    }

    private func selectInitialScreen() {
        if let first = displayCards.first {
            selectScreen(WallpaperScheduler.shared.screenID(for: first.screen))
        } else {
            selectedScreenID = nil
            // Publish change to reflect
            self.objectWillChange.send()
        }
    }

    func selectScreen(_ screenID: String) {
        let repo = DisplaySettingRepository(context: PersistenceController.shared.mainContext)
        _ = repo.fetch(for: screenID) ?? {
            // New display inherits defaults implicitly, but let's persist it
            repo.setInterval(Constants.defaultSchedulingInterval, for: screenID)
            return repo.fetch(for: screenID)!
        }()

        selectedScreenID = screenID
    }

    func updateInterval(_ interval: TimeInterval, for screenID: String) {
        let repo = DisplaySettingRepository(context: PersistenceController.shared.mainContext)
        repo.setInterval(interval, for: screenID)

        if let card = displayCards.first(where: { WallpaperScheduler.shared.screenID(for: $0.screen) == screenID }) {
            WallpaperScheduler.shared.restartTimer(for: card.screen)
        }

        // Notify UI to re-read selectedSetting
        objectWillChange.send()
    }

    func autoRotate(for screenID: String) -> Bool {
        let repo = DisplaySettingRepository(context: PersistenceController.shared.mainContext)
        return repo.autoRotate(for: screenID)
    }

    func updateAutoRotate(_ enabled: Bool, for screenID: String) {
        let repo = DisplaySettingRepository(context: PersistenceController.shared.mainContext)
        repo.setAutoRotate(enabled, for: screenID)

        if let card = displayCards.first(where: { WallpaperScheduler.shared.screenID(for: $0.screen) == screenID }) {
            WallpaperScheduler.shared.restartTimer(for: card.screen)
        }

        objectWillChange.send()
    }

    func isRandom(for screenID: String) -> Bool {
        let repo = DisplaySettingRepository(context: PersistenceController.shared.mainContext)
        return repo.isRandom(for: screenID)
    }

    func updateIsRandom(_ enabled: Bool, for screenID: String) {
        let repo = DisplaySettingRepository(context: PersistenceController.shared.mainContext)
        repo.setIsRandom(enabled, for: screenID)
        objectWillChange.send()
    }
}
