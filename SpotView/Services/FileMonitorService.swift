import Foundation
import CoreServices
import CoreData

private func fileMonitorCallback(
    streamRef: ConstFSEventStreamRef,
    clientCallBackInfo: UnsafeMutableRawPointer?,
    numEvents: Int,
    eventPaths: UnsafeMutableRawPointer,
    eventFlags: UnsafePointer<FSEventStreamEventFlags>,
    eventIds: UnsafePointer<FSEventStreamEventId>
) {
    guard let clientCallBackInfo = clientCallBackInfo else { return }
    let streamContextObj = Unmanaged<FileMonitorService.StreamContext>.fromOpaque(clientCallBackInfo).takeUnretainedValue()

    guard let service = streamContextObj.service else { return }

    let pathsPointer = eventPaths.bindMemory(to: UnsafePointer<CChar>.self, capacity: numEvents)
    var newEvents: [(path: String, flags: FSEventStreamEventFlags)] = []

    for i in 0..<numEvents {
        let path = String(cString: pathsPointer[i])
        let flag = eventFlags[i]
        newEvents.append((path: path, flags: flag))
    }

    DispatchQueue.main.async {
        service.queueEvents(newEvents, for: streamContextObj.sourceUUID, sourceID: streamContextObj.sourceID)
    }
}

class FileMonitorService {
    static var shared: FileMonitorService!

    private let imageSourceService: ImageSourceService

    private var eventStreams: [UUID: FSEventStreamRef] = [:]
    private var debounceTimers: [UUID: Timer] = [:]
    private var pendingEvents: [UUID: [(path: String, flags: FSEventStreamEventFlags)]] = [:]

    class StreamContext {
        let sourceID: NSManagedObjectID
        let sourceUUID: UUID
        weak var service: FileMonitorService?

        init(sourceID: NSManagedObjectID, sourceUUID: UUID, service: FileMonitorService) {
            self.sourceID = sourceID
            self.sourceUUID = sourceUUID
            self.service = service
        }
    }

    // Hold onto the StreamContexts so they are not deallocated while FSEvents uses them through unmanaged pointers.
    private var contexts: [UUID: StreamContext] = [:]

    init(imageSourceService: ImageSourceService) {
        self.imageSourceService = imageSourceService
    }

    func startMonitoring() {
        let context = PersistenceController.shared.mainContext
        let repo = ImageSourceRepository(context: context)
        let sources = repo.fetchAll()

        for source in sources {
            addMonitor(for: source)
        }
    }

    func stopMonitoring() {
        let context = PersistenceController.shared.mainContext
        let repo = ImageSourceRepository(context: context)
        let sources = repo.fetchAll()

        for source in sources {
            removeMonitor(for: source)
        }
        eventStreams.removeAll()
        debounceTimers.removeAll()
        pendingEvents.removeAll()
        contexts.removeAll()
    }

    func addMonitor(for source: ImageSource) {
        guard let sourceUUID = source.id, let pathURL = source.path else { return }

        removeMonitor(for: source) // clean up if already monitoring

        let path = pathURL.path as CFString
        let pathsToWatch = [path] as CFArray

        let streamContextObj = StreamContext(sourceID: source.objectID, sourceUUID: sourceUUID, service: self)
        contexts[sourceUUID] = streamContextObj

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(streamContextObj).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let flags = UInt32(kFSEventStreamCreateFlagFileEvents)

        guard let streamRef = FSEventStreamCreate(
            kCFAllocatorDefault,
            fileMonitorCallback,
            &context,
            pathsToWatch,
            FSEventsGetCurrentEventId(),
            2.0, // FSEvents latency parameter
            flags
        ) else { return }

        eventStreams[sourceUUID] = streamRef

        FSEventStreamSetDispatchQueue(streamRef, DispatchQueue.main)
        FSEventStreamStart(streamRef)
    }

    func removeMonitor(for source: ImageSource) {
        guard let sourceUUID = source.id else { return }

        if let timer = debounceTimers[sourceUUID] {
            timer.invalidate()
            debounceTimers.removeValue(forKey: sourceUUID)
        }

        if let streamRef = eventStreams[sourceUUID] {
            FSEventStreamStop(streamRef)
            FSEventStreamInvalidate(streamRef)
            FSEventStreamRelease(streamRef)
            eventStreams.removeValue(forKey: sourceUUID)
        }

        pendingEvents.removeValue(forKey: sourceUUID)
        contexts.removeValue(forKey: sourceUUID)
    }

    func queueEvents(_ events: [(path: String, flags: FSEventStreamEventFlags)], for sourceUUID: UUID, sourceID: NSManagedObjectID) {
        var currentPending = pendingEvents[sourceUUID] ?? []
        currentPending.append(contentsOf: events)
        pendingEvents[sourceUUID] = currentPending

        if let timer = debounceTimers[sourceUUID] {
            timer.invalidate()
        }

        // 2-second debounce batching
        let timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
            self?.flushEvents(for: sourceUUID, sourceID: sourceID)
        }
        debounceTimers[sourceUUID] = timer
    }

    private func flushEvents(for sourceUUID: UUID, sourceID: NSManagedObjectID) {
        debounceTimers.removeValue(forKey: sourceUUID)

        guard let events = pendingEvents[sourceUUID], !events.isEmpty else { return }
        pendingEvents.removeValue(forKey: sourceUUID)

        let context = PersistenceController.shared.mainContext
        guard let source = try? context.existingObject(with: sourceID) as? ImageSource else { return }

        handleEvents(paths: events.map { $0.path }, flags: events.map { $0.flags }, for: source)
    }

    private func handleEvents(paths: [String], flags: [FSEventStreamEventFlags], for source: ImageSource) {
        let service = self.imageSourceService

        for i in 0..<paths.count {
            let path = paths[i]
            let flag = flags[i]
            let url = URL(fileURLWithPath: path)

            if (flag & UInt32(kFSEventStreamEventFlagMustScanSubDirs)) != 0 {
                // Trigger full scan fallback
                Task {
                    await service.fullScan(source: source)
                }
                // Stop processing other individual file events for this batch as fullScan will handle them all
                return
            }

            if (flag & UInt32(kFSEventStreamEventFlagItemCreated)) != 0 {
                Task {
                    await service.handleFileAdded(url: url, in: source)
                }
            } else if (flag & UInt32(kFSEventStreamEventFlagItemRemoved)) != 0 {
                Task {
                    await service.handleFileRemoved(url: url, in: source)
                }
            }
        }
    }
}
