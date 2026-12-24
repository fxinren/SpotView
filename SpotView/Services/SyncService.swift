import Foundation

@MainActor
class SyncService {
    static var shared: SyncService?
    private let imageSourceService: ImageSourceService
    private let imageSourceRepo: ImageSourceRepository
    private var syncTimer: Timer?
    private var isSyncing = false

    init(imageSourceService: ImageSourceService, imageSourceRepo: ImageSourceRepository) {
        self.imageSourceService = imageSourceService
        self.imageSourceRepo = imageSourceRepo
    }

    func start(interval: TimeInterval) {
        stop()

        syncTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task(priority: .background) {
                await self.startFullSync()
            }
        }
    }

    func stop() {
        if let timer = syncTimer {
            timer.invalidate()
            syncTimer = nil
        }
    }

    func startFullSync() async {
        guard !isSyncing else {
            print("[SyncService] Sync already in progress, skipping.")
            return
        }

        isSyncing = true
        defer { isSyncing = false }

        let sources = imageSourceRepo.fetchAll()

        for source in sources {
            await imageSourceService.fullScan(source: source)
        }
    }
}
