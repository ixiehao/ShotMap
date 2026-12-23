import Darwin
import Foundation

/// A session-only cache of final automatic frames. Rendering and output
/// allocation still run for each generation, including after settings changes.
struct GeneratedStoryboardCache {
    struct SourceVersion: Equatable, Sendable {
        private let device: Int32
        private let inode: UInt64
        private let size: Int64
        private let modifiedSeconds: Int
        private let modifiedNanoseconds: Int
        private let changedSeconds: Int
        private let changedNanoseconds: Int

        init?(url: URL) {
            guard url.isFileURL else { return nil }
            var information = stat()
            let readable = url.withUnsafeFileSystemRepresentation { path in
                guard let path else { return false }
                let descriptor = Darwin.open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC)
                guard descriptor >= 0 else { return false }
                defer { _ = Darwin.close(descriptor) }
                return Darwin.fstat(descriptor, &information) == 0
            }
            guard readable, (information.st_mode & S_IFMT) == S_IFREG else { return nil }
            device = information.st_dev
            inode = information.st_ino
            size = information.st_size
            modifiedSeconds = information.st_mtimespec.tv_sec
            modifiedNanoseconds = information.st_mtimespec.tv_nsec
            changedSeconds = information.st_ctimespec.tv_sec
            changedNanoseconds = information.st_ctimespec.tv_nsec
        }
    }

    struct Key: Equatable, Sendable {
        let source: URL
        let version: SourceVersion
        let gridSide: Int
        let outputWidth: Int
        let recognitionLevel: FrameRecognitionLevel

        init?(source: URL, settings: ExportSettings, recognitionLevel: FrameRecognitionLevel) {
            guard let version = SourceVersion(url: source) else { return nil }
            self.source = source
            self.version = version
            gridSide = StoryboardGrid.boundedSide(settings.gridSide)
            outputWidth = settings.safeWidth
            self.recognitionLevel = recognitionLevel
        }

        var sourceMatches: Bool { SourceVersion(url: source) == version }
    }

    private struct Entry {
        let key: Key
        let result: StoryboardResult
        let bytes: Int
    }

    private var entries: [URL: Entry] = [:]
    private var retainedBytes = 0
    private let byteLimit: Int
    private let entryLimit: Int

    init(byteLimit: Int = 32 * 1_024 * 1_024, entryLimit: Int = 24) {
        self.byteLimit = max(0, byteLimit)
        self.entryLimit = max(0, entryLimit)
    }

    mutating func result(for key: Key) -> StoryboardResult? {
        guard let entry = entries[key.source] else { return nil }
        guard entry.key == key else {
            if entry.key.version != key.version { remove(key.source) }
            return nil
        }
        return entry.result
    }

    mutating func insert(_ result: StoryboardResult, for key: Key) {
        let bytes = result.frames.reduce(0) { $0 + $1.jpegData.count }
        remove(key.source)
        guard entryLimit > 0, bytes > 0, bytes <= byteLimit else { return }
        // Prefer retaining longer videos, so walking a queue larger than the
        // cache cannot wipe out all of its expensive results before the next run.
        let victims = entries.values.sorted { lhs, rhs in
            if lhs.result.duration == rhs.result.duration { return lhs.key.source.path < rhs.key.source.path }
            return lhs.result.duration < rhs.result.duration
        }
        var remainingBytes = retainedBytes
        var remainingEntries = entries.count
        var evictions: [URL] = []
        for victim in victims where remainingEntries >= entryLimit || remainingBytes + bytes > byteLimit {
            guard victim.result.duration <= result.duration else { return }
            evictions.append(victim.key.source)
            remainingBytes -= victim.bytes
            remainingEntries -= 1
        }
        for url in evictions { remove(url) }
        entries[key.source] = Entry(key: key, result: result, bytes: bytes)
        retainedBytes += bytes
    }

    mutating func removeAll() {
        entries.removeAll()
        retainedBytes = 0
    }

    private mutating func remove(_ url: URL) {
        if let removed = entries.removeValue(forKey: url) { retainedBytes -= removed.bytes }
    }
}
