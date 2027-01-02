#if canImport(ClipGlanceKit) || canImport(NextFramePlayerKit)
@preconcurrency import AVFoundation
import Combine
import Foundation
import MediaPlayback

#if canImport(ClipGlanceKit)
import ClipGlanceKit
#else
import NextFramePlayerKit
#endif

/// ShotMap's existing editor transport contract, backed by the shared native
/// session when the local Kit integration is available. The editor still owns
/// its exact still-frame extraction, candidate selections and source timeline.
@MainActor
final class ManualVideoPlayback: ObservableObject {
    typealias StateDelivery = @MainActor (@escaping @MainActor () -> Void) -> Void
    @Published private(set) var player: AVPlayer
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime = 0.0
    @Published private(set) var endCount = 0

    private let legacy = LegacyManualVideoPlayback()
    private let deliverState: StateDelivery
    private(set) var session: PlaybackSession?
    private var legacyObservers: Set<AnyCancellable> = []
    private var sessionObservers: Set<AnyCancellable> = []
    private var expectedDuration = 0.0
    private var pendingIntent: Intent?
    private var preparedURL: URL?

    private enum Intent {
        case seek(Double, tolerance: Double)
        case play(Double, duration: Double)
    }

    init(deliverState: @escaping StateDelivery = { update in
        Task { @MainActor in update() }
    }) {
        self.deliverState = deliverState
        player = legacy.player
        legacy.$currentTime.sink { [weak self] time in
            guard let self, self.session == nil else { return }
            self.currentTime = time
        }.store(in: &legacyObservers)
        legacy.$isPlaying.sink { [weak self] playing in
            guard let self, self.session == nil else { return }
            self.isPlaying = playing
        }.store(in: &legacyObservers)
        legacy.$endCount.dropFirst().sink { [weak self] _ in
            guard let self, self.session == nil else { return }
            self.endCount += 1
        }.store(in: &legacyObservers)
    }

    var hasObservers: Bool { session != nil || legacy.hasObservers }
    var usesClipGlanceKit: Bool { session != nil }
    var positionForSeek: Double {
        guard let session else { return legacy.positionForSeek }
        guard pendingIntent == nil, session.isReady, !session.isSeeking, session.activeScrub == nil else { return currentTime }
        let seconds = session.player.currentTime().seconds
        return seconds.isFinite ? max(0, seconds) : currentTime
    }

    func prepare(url: URL) {
        stopAndRelease()
        preparedURL = url
        // Preserve the existing handling of unavailable paths; a native load
        // failure on an existing file also falls back to the original player.
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path) else {
            legacy.prepare(url: url)
            return
        }
        let session = PlaybackSession(resumesPlaybackAfterScrub: false, automaticallyLoadsExternalSubtitles: false)
        self.session = session
        player = session.player
        observe(session)
        session.open(url)
    }

    private func observe(_ session: PlaybackSession) {
        session.$state.sink { [weak self, weak session] state in
            self?.deliverState { [weak self, weak session] in
                guard let self, let session, self.session === session, session.state == state else { return }
                switch state {
                case .ready:
                    if let intent = self.pendingIntent {
                        self.pendingIntent = nil
                        self.apply(intent, to: session)
                    }
                case .failed:
                    self.fallBack(from: session)
                case .loading, .empty:
                    break
                }
            }
        }.store(in: &sessionObservers)
        session.$confirmedTime.sink { [weak self, weak session] time in
            guard let self, let session, self.session === session, self.isPlaying, session.isPlaying else { return }
            self.currentTime = time
        }.store(in: &sessionObservers)
        session.$isPlaying.combineLatest(session.$isSeeking).sink { [weak self, weak session] _, _ in
            Task { @MainActor in
                guard let self, let session, self.session === session, session.isReady, self.pendingIntent == nil else { return }
                // An explicit play seek is pending until the native seek commits.
                // Do not flicker the editor's play state in between.
                self.isPlaying = session.hasPlaybackIntent
            }
        }.store(in: &sessionObservers)
        session.$completion.compactMap { $0 }.sink { [weak self, weak session] completion in
            Task { @MainActor in
                guard let self, let session, self.session === session,
                      session.isValidCompletion(completion) else { return }
                // The natural completion token represents the logical end,
                // even if AVPlayer's final visible sample is slightly earlier.
                self.currentTime = session.duration
                self.isPlaying = false
                self.endCount += 1
            }
        }.store(in: &sessionObservers)
    }

    private func apply(_ intent: Intent, to session: PlaybackSession) {
        switch intent {
        case .seek(let time, let tolerance):
            if tolerance > 0 {
                // ShotMap owns the gesture and exact frame capture on release.
                // The Kit coalesces nearby decodes during the gesture.
                session.scrub(to: time, surface: .timelineDrag)
            } else {
                session.seek(to: time, resumePlayback: false)
            }
        case .play(let time, _):
            session.seek(to: time, resumePlayback: true)
        }
    }

    private func request(_ intent: Intent, on session: PlaybackSession) {
        if session.isReady {
            pendingIntent = nil
            apply(intent, to: session)
        } else {
            pendingIntent = intent
        }
    }

    @discardableResult
    func play(from time: Double, duration: Double) -> Double {
        guard let session else { return legacy.play(from: time, duration: duration) }
        expectedDuration = PlaybackTime.bounded(duration, duration: duration)
        let position = PlaybackTime.bounded(time, duration: expectedDuration)
        let start = position >= max(0, expectedDuration - 0.001) ? 0 : position
        currentTime = start
        isPlaying = true
        request(.play(start, duration: expectedDuration), on: session)
        return start
    }

    @discardableResult
    func pause() -> Double {
        guard let session else { return legacy.pause() }
        let position = positionForSeek
        currentTime = position
        isPlaying = false
        if pendingIntent == nil, session.isReady, session.isPlaying, !session.isSeeking, session.activeScrub == nil {
            session.togglePlayback()
        } else {
            // Cancel a still-loading play request or an in-flight resume seek.
            request(.seek(position, tolerance: 0), on: session)
        }
        return position
    }

    func seek(to time: Double, tolerance: Double = 0) {
        guard let session else { legacy.seek(to: time, tolerance: tolerance); return }
        let upperBound = expectedDuration > 0 ? expectedDuration : Double.greatestFiniteMagnitude
        currentTime = PlaybackTime.bounded(time, duration: upperBound)
        isPlaying = false
        request(.seek(currentTime, tolerance: tolerance.isFinite ? tolerance : 0), on: session)
    }

    private func fallBack(from failedSession: PlaybackSession) {
        guard let url = preparedURL, session === failedSession else { return }
        let intent = pendingIntent ?? (isPlaying
            ? .play(currentTime, duration: expectedDuration)
            : .seek(currentTime, tolerance: 0))
        pendingIntent = nil
        sessionObservers.removeAll()
        failedSession.close()
        session = nil
        legacy.prepare(url: url)
        player = legacy.player
        switch intent {
        case .seek(let time, let tolerance): legacy.seek(to: time, tolerance: tolerance)
        case .play(let time, let duration): legacy.play(from: time, duration: duration)
        }
    }

    func stopAndRelease() {
        pendingIntent = nil
        preparedURL = nil
        sessionObservers.removeAll()
        session?.close()
        session = nil
        legacy.stopAndRelease()
        player = legacy.player
        expectedDuration = 0
        currentTime = 0
        isPlaying = false
    }

    deinit {
        // A host normally calls stopAndRelease from onDisappear. Retire native
        // loading or playback even if the SwiftUI editor is released first.
        let session = session
        if Thread.isMainThread {
            MainActor.assumeIsolated { session?.close() }
        } else {
            Task { @MainActor in session?.close() }
        }
    }
}
#endif
