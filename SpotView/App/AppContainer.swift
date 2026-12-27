import Foundation
import Combine
import AppKit
import CoreData
import SwiftUI

/// AppContainer serves as the main dependency injection container for SpotView.
@MainActor
class AppContainer: ObservableObject {

    // MARK: - Repositories
    let imageSourceRepo: ImageSourceRepository
    let wallpaperImageRepo: WallpaperImageRepository
    let collectionRepo: CollectionRepository
    let displaySettingRepo: DisplaySettingRepository

    // MARK: - Services
    let thumbnailService: ThumbnailService
    let imageSourceService: ImageSourceService
    let fileMonitorService: FileMonitorService
    let wallpaperScheduler: WallpaperScheduler
    let syncService: SyncService
    let launchAtLoginService: LaunchAtLoginService

    // MARK: - Shared ViewModels
    // Panel and Displays page share the SAME DisplayCardViewModel instances
    // Never create separate instances for each view
    // Note: displayCardViewModels is populated dynamically, thus a var.
    @Published var displayCardViewModels: [DisplayCardViewModel] = []

    init(context: NSManagedObjectContext) {
        // 1. Create repositories first (no dependencies)
        self.imageSourceRepo = ImageSourceRepository(context: context)
        self.wallpaperImageRepo = WallpaperImageRepository(context: context)
        self.collectionRepo = CollectionRepository(context: context)
        self.displaySettingRepo = DisplaySettingRepository(context: context)

        // 2. Create services in dependency order:
        let thumbnailSvc = ThumbnailService(wallpaperImageRepo: self.wallpaperImageRepo)
        ThumbnailService.shared = thumbnailSvc
        self.thumbnailService = thumbnailSvc

        let imageSourceSvc = ImageSourceService(imageSourceRepo: self.imageSourceRepo, wallpaperImageRepo: self.wallpaperImageRepo, thumbnailService: thumbnailSvc)
        ImageSourceService.shared = imageSourceSvc
        self.imageSourceService = imageSourceSvc

        let fileMonitorSvc = FileMonitorService(imageSourceService: imageSourceSvc)
        FileMonitorService.shared = fileMonitorSvc
        self.fileMonitorService = fileMonitorSvc

        let scheduler = WallpaperScheduler(collectionRepo: self.collectionRepo, wallpaperImageRepo: self.wallpaperImageRepo, displaySettingRepo: self.displaySettingRepo)
        WallpaperScheduler.shared = scheduler
        self.wallpaperScheduler = scheduler

        let syncSvc = SyncService(imageSourceService: imageSourceSvc, imageSourceRepo: self.imageSourceRepo)
        SyncService.shared = syncSvc
        self.syncService = syncSvc
        self.launchAtLoginService = LaunchAtLoginService()

        // 3. Populate displays immediately if available, and also observe launch/hotplug events
        let initialScreens = Self.sortedScreens()
        if !initialScreens.isEmpty {
            self.displayCardViewModels = initialScreens.map { DisplayCardViewModel(screen: $0, container: self) }
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidFinishLaunching),
            name: NSApplication.didFinishLaunchingNotification,
            object: nil
        )

        Task { @MainActor in
            self.ensureDisplaysLoaded()
            self.start()
        }
    }

    private static func sortedScreens() -> [NSScreen] {
        NSScreen.screens.sorted { lhs, rhs in
            if lhs.frame.minX != rhs.frame.minX {
                return lhs.frame.minX < rhs.frame.minX
            }
            return lhs.frame.minY < rhs.frame.minY
        }
    }

    @objc private func handleAppDidFinishLaunching() {
        ensureDisplaysLoaded()
        syncWallpapersWithSystem()
    }

    func syncWallpapersWithSystem() {
        for viewModel in displayCardViewModels {
            viewModel.syncWithSystemWallpaperIfNeeded()
        }
    }

    func ensureDisplaysLoaded() {
        let currentScreens = Self.sortedScreens()
        guard !currentScreens.isEmpty else { return }
        if displayCardViewModels.isEmpty {
            displayCardViewModels = currentScreens.map { DisplayCardViewModel(screen: $0, container: self) }
            wallpaperScheduler.start()
        } else if displayCardViewModels.count != currentScreens.count {
            screensDidChange()
        }
    }

    @MainActor
    func start() {
        // Start all background services
        fileMonitorService.startMonitoring()
        wallpaperScheduler.start()
        let interval = UserDefaults.standard.double(forKey: "syncInterval")
        syncService.start(interval: interval > 0 ? interval : Constants.defaultSyncInterval)

        // Listen for hotplug events to update shared displayCardViewModels
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        // Re-sync with system wallpapers when the active Space changes
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleActiveSpaceDidChange),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
    }

    @MainActor
    @objc private func handleActiveSpaceDidChange() {
        syncWallpapersWithSystem()
    }

    @MainActor
    @objc private func screensDidChange() {
        // Incremental update — preserve existing ViewModels
        let currentScreens = NSScreen.screens
        var newModels: [DisplayCardViewModel] = []

        for screen in currentScreens {
            let id = wallpaperScheduler.screenID(for: screen)
            if let existing = displayCardViewModels.first(where: { wallpaperScheduler.screenID(for: $0.screen) == id }) {
                // Keep the existing initialized object
                existing.screen = screen
                existing.syncWithSystemWallpaperIfNeeded()
                newModels.append(existing)
            } else {
                // New display, add a new card
                newModels.append(DisplayCardViewModel(screen: screen, container: self))
            }
        }

        // Re-sort by screen.frame.minX (physical left-to-right order)
        newModels.sort { $0.screen.frame.minX < $1.screen.frame.minX }
        displayCardViewModels = newModels
    }
}
