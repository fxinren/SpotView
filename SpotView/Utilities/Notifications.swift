import Foundation

extension Notification.Name {
    /// Posted when wallpaper changes on a screen
    /// userInfo: ["screen": NSScreen, "wallpaperImage": WallpaperImage]
    /// Must be posted on the main thread
    static let wallpaperDidChange = Notification.Name("wallpaperDidChange")

    /// Posted when all images are blocked and scheduling cannot proceed
    /// userInfo: nil
    /// Must be posted on the main thread
    static let allImagesBlocked = Notification.Name("allImagesBlocked")

    /// Posted when an image source begins scanning (initial or manual refresh)
    /// userInfo: ["imageSource": ImageSource]
    /// Must be posted on the main thread
    static let imageSourceScanStarted = Notification.Name("imageSourceScanStarted")

    /// Posted when an image source finishes scanning (initial or manual refresh)
    /// userInfo: ["imageSource": ImageSource, "addedCount": Int, "removedCount": Int, "thumbnailCount": Int]
    /// Must be posted on the main thread
    static let imageSourceScanCompleted = Notification.Name("imageSourceScanCompleted")

    /// Posted as background thumbnail generation progresses for an image source
    /// userInfo: ["sourceID": NSManagedObjectID, "done": Int, "total": Int]
    /// Must be posted on the main thread
    static let thumbnailGenerationProgress = Notification.Name("thumbnailGenerationProgress")

    /// Posted when an image source content changes via FSEvents
    /// userInfo: ["imageSource": ImageSource]
    /// Must be posted on the main thread
    static let imageSourceDidUpdate = Notification.Name("imageSourceDidUpdate")

    /// Posted when an image source folder path is no longer accessible
    /// userInfo: ["imageSource": ImageSource]
    /// Reserved for V1.1, defined here for future use
    static let imageSourcePathLost = Notification.Name("imageSourcePathLost")

    /// Posted when the app display language changes at runtime
    static let languageDidChange = Notification.Name("languageDidChange")
}
