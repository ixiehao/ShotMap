import Foundation
import os

/// Coordinates a long-running batch without blocking its worker thread.
/// A requested pause takes effect at the next safe checkpoint (between videos),
/// so a partially rendered storyboard is never left behind.
actor BatchRunControl {
    private var pauseRequested = false
    private var resumeWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]

    var waitingWorkerCount: Int { resumeWaiters.count }

    func requestPause() {
        pauseRequested = true
    }

    func isPauseRequested() -> Bool {
        pauseRequested
    }

    func waitUntilResumed() async {
        guard pauseRequested else { return }
        let waiterID = UUID()
        await withTaskCancellationHandler {
            guard !Task.isCancelled else { return }
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled, pauseRequested else {
                    continuation.resume()
                    return
                }
                resumeWaiters[waiterID] = continuation
            }
        } onCancel: {
            // Cancellation must release a paused worker even if the view/model
            // has already gone away and cannot send an explicit resume call.
            Task { await self.cancelWaiter(waiterID) }
        }
    }

    private func cancelWaiter(_ id: UUID) {
        // Cancelling one worker must not resume a different worker or clear a
        // pause that was requested while the cancellation handler was queued.
        resumeWaiters.removeValue(forKey: id)?.resume()
    }

    func resume() {
        pauseRequested = false
        let waiters = resumeWaiters.values
        resumeWaiters.removeAll()
        waiters.forEach { $0.resume() }
    }
}

enum BatchAnalysisWatchdog {
    /// Leave the queue suspended while a file makes progress. If a native
    /// request stops responding, report the timeout before asking it to cancel.
    /// A structured task group would still wait for the unresponsive request.
    static func run(
        idleLimit: Duration = .seconds(90),
        _ analyze: @escaping @Sendable (@escaping @Sendable () -> Void) async throws -> StoryboardResult
    ) async throws -> StoryboardResult {
        try Task.checkCancellation()
        let clock = ContinuousClock()
        let lastActivity = OSAllocatedUnfairLock(initialState: clock.now)
        let (results, completion) = AsyncThrowingStream<StoryboardResult, Error>.makeStream()
        let worker = Task {
            do {
                let result = try await analyze { lastActivity.withLock { $0 = clock.now } }
                completion.yield(result)
                completion.finish()
            } catch {
                completion.finish(throwing: error)
            }
        }
        let watchdog = Task {
            while !Task.isCancelled {
                let deadline = lastActivity.withLock { $0 + idleLimit }
                do { try await clock.sleep(until: deadline) } catch { return }
                if lastActivity.withLock({ clock.now >= $0 + idleLimit }) {
                    completion.finish(throwing: StoryboardError.analysisTimedOut)
                    return
                }
            }
        }
        defer { watchdog.cancel() }
        do {
            var iterator = results.makeAsyncIterator()
            guard let result = try await iterator.next() else { throw CancellationError() }
            try Task.checkCancellation()
            return result
        } catch {
            // A native cancellation handler may itself block. Never run it on
            // the queue worker that has to advance to the next file.
            DispatchQueue.global(qos: .utility).async { worker.cancel() }
            throw error
        }
    }
}
