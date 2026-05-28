import Foundation

nonisolated final class FileWatcher {
    private var sources: [DispatchSourceFileSystemObject] = []
    private var fsEventStream: FSEventStreamRef?

    func watchFile(_ url: URL, onChange: @escaping @Sendable () -> Void) {
        let fd = open(url.path, O_EVTONLY)
        guard fd != -1 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename],
            queue: .main)
        src.setEventHandler(handler: onChange)
        src.setCancelHandler { close(fd) }
        src.resume()
        sources.append(src)
    }

    func watchDirectories(_ paths: [String], onChange: @escaping @Sendable () -> Void) {
        stopDirectoryWatch()
        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            guard let info = info else { return }
            let handler = Unmanaged<Handler>.fromOpaque(info).takeUnretainedValue()
            DispatchQueue.main.async { handler.fn() }
        }
        let handler = Handler(fn: onChange)
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passRetained(handler).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)

        let stream = FSEventStreamCreate(
            nil, callback, &context,
            paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            1.0,
            UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer))
        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
        fsEventStream = stream
    }

    func stopAll() {
        for s in sources { s.cancel() }
        sources.removeAll()
        stopDirectoryWatch()
    }

    private func stopDirectoryWatch() {
        if let s = fsEventStream {
            FSEventStreamStop(s); FSEventStreamInvalidate(s); FSEventStreamRelease(s)
            fsEventStream = nil
        }
    }

    private final class Handler: @unchecked Sendable {
        let fn: @Sendable () -> Void
        init(fn: @escaping @Sendable () -> Void) { self.fn = fn }
    }
}
