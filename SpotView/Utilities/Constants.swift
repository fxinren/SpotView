import Foundation

struct Constants {
    // Panel
    static let popoverWidth: CGFloat = 380
    static let buttonAreaWidth: CGFloat = 30
    static let buttonSpacing: CGFloat = 12

    // Thumbnail container (Panel)
    static let thumbnailContainerSize: CGFloat = 220
    static let thumbnailBorderThickness: CGFloat = 3
    static let thumbnailAspectRatioMin: CGFloat = 0.5
    static let thumbnailAspectRatioMax: CGFloat = 2.0

    // Thumbnail container (Displays page)
    static let displaysAvatarSize: CGFloat = 80

    // Collections
    static let maxCollections: Int = 32
    static let defaultCollectionPreference: Int16 = 50

    // Ratings
    static let defaultLikeRating: Int16 = 50
    static let defaultDislikeRating: Int16 = -50

    // Scheduling parameters
    static let recentAccessPenalty: Double = 0.5
    static let accessCountThreshold: Int32 = 10
    static let accessFrequencyPenalty: Double = 0.67
    static let minimumImageWeight: Double = 1.0
    static let defaultCollectionWeightRatio: Double = 0.7
    static let defaultDecayInterval: TimeInterval = 86400

    // Default scheduling interval
    static let defaultSchedulingInterval: TimeInterval = 3600

    // Wallpaper crossfade transition duration (seconds)
    static let wallpaperTransitionDuration: TimeInterval = 0.7

    // Batch processing
    static let importBatchSize: Int = 100
    static let imageManagerPageSize: Int = 200

    // Settings window
    static let settingsWindowWidth: CGFloat = 700
    static let settingsWindowHeight: CGFloat = 500
    static let settingsWindowMinWidth: CGFloat = 600
    static let settingsWindowMinHeight: CGFloat = 400

    // Settings title bar
    static let settingsTitleBarHeight: CGFloat = 52

    // Image Manager window
    static let imageManagerWindowWidth: CGFloat = 1100
    static let imageManagerWindowHeight: CGFloat = 700
    static let imageManagerMinWidth: CGFloat = 900
    static let imageManagerMinHeight: CGFloat = 600
    static let imageManagerLeftColumnWidth: CGFloat = 160
    static let imageManagerRightColumnWidth: CGFloat = 160

    // Supported image file extensions (hardcoded, not exposed in UI)
    static let supportedImageExtensions = ["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp", "webp"]

    // Collection color pool (12 colors, assigned in rotation)
    static let collectionColors = ["red", "orange", "yellow", "green", "mint", "teal",
                                   "cyan", "blue", "indigo", "purple", "pink", "brown"]

    // Default sync interval
    static let defaultSyncInterval: TimeInterval = 86400
}
