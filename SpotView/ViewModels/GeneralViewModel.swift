import Foundation
import SwiftUI
import AppKit
import Combine

@MainActor
class GeneralViewModel: ObservableObject {
    private let launchAtLoginService = LaunchAtLoginService()

    var launchAtLogin: Bool {
        get { launchAtLoginService.isEnabled }
        set {
            if newValue {
                launchAtLoginService.enable()
            } else {
                launchAtLoginService.disable()
            }
            objectWillChange.send()
        }
    }

    var language: String {
        get { LocalizationManager.shared.language }
        set {
            LocalizationManager.shared.setLanguage(newValue)
            objectWillChange.send()
        }
    }
    @AppStorage("colorScheme") var colorScheme: String = "system"
    @AppStorage("syncInterval") var syncInterval: Double = Constants.defaultSyncInterval {
        didSet {
            SyncService.shared?.start(interval: syncInterval > 0 ? syncInterval : Constants.defaultSyncInterval)
        }
    }

    @Published var cacheSize: String = ""
    @Published var cacheDirectoryPath: String = ""
    @Published var isCalculatingCache: Bool = false
    @Published var showClearCacheAlert: Bool = false

    var isUsingCustomCacheDirectory: Bool {
        guard let custom = UserDefaults.standard.string(forKey: ThumbnailService.customCacheDirectoryKey) else {
            return false
        }
        return !custom.isEmpty
    }

    init() {
        refreshCacheDirectoryPath()
    }

    func refreshCacheDirectoryPath() {
        if let service = ThumbnailService.shared {
            cacheDirectoryPath = service.cacheBaseDirectory.path
        } else {
            cacheDirectoryPath = ThumbnailService.defaultCacheBaseDirectory.path
        }
    }

    func chooseCacheDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if let service = ThumbnailService.shared {
            panel.directoryURL = service.cacheBaseDirectory
        }

        if panel.runModal() == .OK, let selectedURL = panel.url {
            ThumbnailService.shared?.updateCacheBaseDirectory(selectedURL)
            refreshCacheDirectoryPath()
            calculateCacheSize()
        }
    }

    func resetCacheDirectory() {
        ThumbnailService.shared?.resetCacheBaseDirectory()
        refreshCacheDirectoryPath()
        calculateCacheSize()
    }

    func openCacheDirectoryInFinder() {
        let cacheURL = ThumbnailService.shared?.cacheBaseDirectory ?? ThumbnailService.defaultCacheBaseDirectory
        try? FileManager.default.createDirectory(at: cacheURL, withIntermediateDirectories: true)
        NSWorkspace.shared.open(cacheURL)
    }

    func calculateCacheSize() {
        isCalculatingCache = true
        let thumbnailsURL = ThumbnailService.shared?.cacheDirectory
            ?? ThumbnailService.defaultCacheBaseDirectory.appendingPathComponent("Thumbnails", isDirectory: true)

        Task.detached(priority: .background) {
            let fileManager = FileManager.default

            var totalSize: Int64 = 0
            var fileCount = 0

            if let enumerator = fileManager.enumerator(at: thumbnailsURL, includingPropertiesForKeys: [.fileSizeKey], options: []) {
                for case let fileURL as URL in enumerator {
                    if let attributes = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                       let fileSize = attributes.fileSize {
                        totalSize += Int64(fileSize)
                        fileCount += 1
                    }
                }
            }

            let formatter = ByteCountFormatter()
            formatter.allowedUnits = [.useAll]
            formatter.countStyle = .file
            let sizeString = formatter.string(fromByteCount: totalSize)
            let capturedCount = fileCount

            await MainActor.run {
                self.cacheSize = "\(sizeString) · \(capturedCount) thumbnails"
                self.isCalculatingCache = false
            }
        }
    }

    func clearCache() {
        let thumbnailsURL = ThumbnailService.shared?.cacheDirectory
            ?? ThumbnailService.defaultCacheBaseDirectory.appendingPathComponent("Thumbnails", isDirectory: true)

        Task.detached(priority: .userInitiated) {
            let fileManager = FileManager.default

            try? fileManager.removeItem(at: thumbnailsURL)
            try? fileManager.createDirectory(at: thumbnailsURL, withIntermediateDirectories: true)

            await MainActor.run {
                self.calculateCacheSize()
            }
        }
    }
}
