import Foundation
import CoreData

class DisplaySettingRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func fetch(for screenID: String) -> DisplaySetting? {
        let request: NSFetchRequest<DisplaySetting> = DisplaySetting.fetchRequest()
        request.predicate = NSPredicate(format: "screenID == %@", screenID)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    func setInterval(_ interval: TimeInterval, for screenID: String) {
        if let existing = fetch(for: screenID) {
            existing.changeInterval = interval
        } else {
            let newSetting = DisplaySetting(context: context)
            newSetting.id = UUID()
            newSetting.screenID = screenID
            newSetting.changeInterval = interval
        }

        try? context.save()
    }

    // MARK: - Per-display Auto Rotate & Randomly (stored in UserDefaults to avoid schema migration)

    private func autoRotateKey(for screenID: String) -> String {
        "display.\(screenID).autoRotate"
    }

    private func isRandomKey(for screenID: String) -> String {
        "display.\(screenID).isRandom"
    }

    func autoRotate(for screenID: String) -> Bool {
        let key = autoRotateKey(for: screenID)
        if UserDefaults.standard.object(forKey: key) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: key)
    }

    func setAutoRotate(_ enabled: Bool, for screenID: String) {
        UserDefaults.standard.set(enabled, forKey: autoRotateKey(for: screenID))
    }

    func isRandom(for screenID: String) -> Bool {
        let key = isRandomKey(for: screenID)
        if UserDefaults.standard.object(forKey: key) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: key)
    }

    func setIsRandom(_ enabled: Bool, for screenID: String) {
        UserDefaults.standard.set(enabled, forKey: isRandomKey(for: screenID))
    }
}
