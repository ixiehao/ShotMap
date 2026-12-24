import AppKit
import SwiftUI

public extension View {
    /// Enables relative seeking over the preview surface. Positive values advance the video.
    /// `onEnd` runs after a wheel burst settles. The host owns cancellation when switching media.
    @MainActor
    func playbackWheelSeek(
        isEnabled: Bool = true,
        onMove: @escaping (TimeInterval) -> Void,
        onEnd: @escaping () -> Void = {}
    ) -> some View {
        overlay {
            PlaybackWheelBridge(isEnabled: isEnabled, onMove: onMove, onEnd: onEnd)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

struct PlaybackWheelDelta {
    static func seconds(horizontal: Double, vertical: Double, precise: Bool, fine: Bool) -> TimeInterval {
        guard horizontal.isFinite, vertical.isFinite else { return 0 }
        let delta = abs(horizontal) > abs(vertical) ? horizontal : vertical
        let scale = precise ? 0.05 : 5.0
        let limit = precise ? 8.0 : 15.0
        let seconds = min(limit, max(-limit, -delta * scale))
        return fine ? seconds / 5 : seconds
    }
}

private struct PlaybackWheelBridge: NSViewRepresentable {
    let isEnabled: Bool
    let onMove: (TimeInterval) -> Void
    let onEnd: () -> Void

    func makeNSView(context: Context) -> PlaybackWheelView {
        PlaybackWheelView()
    }

    func updateNSView(_ view: PlaybackWheelView, context: Context) {
        view.configure(enabled: isEnabled, onMove: onMove, onEnd: onEnd)
    }

    static func dismantleNSView(_ view: PlaybackWheelView, coordinator: ()) {
        view.configure(enabled: false, onMove: { _ in }, onEnd: {})
    }
}

private final class PlaybackWheelView: NSView {
    private var monitor: WheelMonitor?
    private var enabled = false
    private var onMove: (TimeInterval) -> Void = { _ in }
    private var onEnd: () -> Void = {}
    private let clock = ContinuousClock()
    private var lastInput: ContinuousClock.Instant?
    private var accumulatedSeconds = 0.0
    private var delivery: Task<Void, Never>?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        resetDelivery()
        updateMonitor()
    }

    deinit {
        delivery?.cancel()
    }

    func configure(enabled: Bool, onMove: @escaping (TimeInterval) -> Void, onEnd: @escaping () -> Void) {
        let enabledChanged = self.enabled != enabled
        self.enabled = enabled
        self.onMove = onMove
        self.onEnd = onEnd
        if !enabled { resetDelivery() }
        if enabledChanged { updateMonitor() }
    }

    private func updateMonitor() {
        monitor = nil
        guard enabled, window != nil else { return }
        if let token = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { [weak self] event in
            self?.route(event) == true ? nil : event
        }) {
            monitor = WheelMonitor(token)
        }
    }

    private func route(_ event: NSEvent) -> Bool {
        guard enabled, let window, window.isKeyWindow, event.window == nil || event.window === window,
              !isHiddenOrHasHiddenAncestor,
              event.modifierFlags.intersection([.command, .control]).isEmpty else { return false }
        // Some wheel events, including ones re-delivered by AppKit, have no associated window.
        let location = event.window == nil
            ? window.convertPoint(fromScreen: NSEvent.mouseLocation) : event.locationInWindow
        guard visibleRect.contains(convert(location, from: nil)) else { return false }

        let seconds = PlaybackWheelDelta.seconds(
            horizontal: event.scrollingDeltaX, vertical: event.scrollingDeltaY,
            precise: event.hasPreciseScrollingDeltas, fine: event.modifierFlags.contains(.option)
        )
        if seconds == 0 { return delivery != nil }
        lastInput = clock.now
        accumulatedSeconds += seconds
        if delivery == nil {
            delivery = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(33))
                    guard !Task.isCancelled, let self, let lastInput = self.lastInput else { break }
                    self.deliverMovement()
                    if self.clock.now - lastInput >= .milliseconds(150) {
                        self.delivery = nil
                        self.lastInput = nil
                        self.onEnd()
                        break
                    }
                }
            }
            deliverMovement()
        }
        return true
    }

    private func deliverMovement() {
        let seconds = accumulatedSeconds
        accumulatedSeconds = 0
        if seconds != 0 { onMove(seconds) }
    }

    private func resetDelivery() {
        delivery?.cancel()
        delivery = nil
        lastInput = nil
        accumulatedSeconds = 0
    }
}

// Owns a single immutable AppKit token and releases it exactly once.
private final class WheelMonitor {
    private let token: Any

    init(_ token: Any) { self.token = token }
    deinit { NSEvent.removeMonitor(token) }
}
