import AVFoundation
import CoreGraphics
import Foundation
import OSLog

/// A video-local, bounded pipeline. Evidence belongs to a particular decoded
/// PTS; changing the image means running the same quality gate again.
enum AutomaticFramePipeline {
    static func run(
        videoURL: URL,
        gridSide: Int,
        outputWidth: Int,
        recognitionLevel: FrameRecognitionLevel,
        progress: @escaping @Sendable (Double) -> Void,
        onPreviewFrame: @escaping @Sendable (CapturedFrame, Int, Int) async -> Void
    ) async throws -> StoryboardResult {
        let cancellation = AutomaticVisionCancellation()
        return try await withTaskCancellationHandler {
            try await execute(videoURL: videoURL, gridSide: gridSide, outputWidth: outputWidth,
                recognitionLevel: recognitionLevel,
                progress: progress, onPreviewFrame: onPreviewFrame, cancellation: cancellation)
        } onCancel: {
            cancellation.cancel()
        }
    }

    private static func execute(
        videoURL: URL, gridSide: Int, outputWidth: Int,
        recognitionLevel: FrameRecognitionLevel,
        progress: @escaping @Sendable (Double) -> Void,
        onPreviewFrame: @escaping @Sendable (CapturedFrame, Int, Int) async -> Void,
        cancellation: AutomaticVisionCancellation
    ) async throws -> StoryboardResult {
        try Task.checkCancellation()
        let asset = AVURLAsset(url: videoURL)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw StoryboardError.unreadableVideo }
        let playable = try await asset.load(.isPlayable)
        if !playable {
            let tracks = try await asset.loadTracks(withMediaType: .video)
            guard !tracks.isEmpty else {
                throw StoryboardError.unreadableVideo
            }
            throw StoryboardError.unsupportedCodec
        }
        let side = StoryboardGrid.boundedSide(gridSide)
        do {
            return try await selectFrames(from: asset, duration: duration, side: side, outputWidth: outputWidth,
                recognitionLevel: recognitionLevel, progress: progress, onPreviewFrame: onPreviewFrame, cancellation: cancellation)
        } catch StoryboardError.insufficientUsableFrames where recognitionLevel.usesLongVideoSampling(duration: duration) {
            try Task.checkCancellation()
            AutomaticFrameDiagnostics.write("long-video-recovery mode=standard reason=insufficient-frames")
            return try await selectFrames(from: asset, duration: duration, side: side, outputWidth: outputWidth,
                recognitionLevel: .standard, progress: progress, onPreviewFrame: onPreviewFrame, cancellation: cancellation)
        }
    }

    private static func selectFrames(
        from asset: AVURLAsset, duration: Double, side: Int, outputWidth: Int,
        recognitionLevel: FrameRecognitionLevel,
        progress: @escaping @Sendable (Double) -> Void,
        onPreviewFrame: @escaping @Sendable (CapturedFrame, Int, Int) async -> Void,
        cancellation: AutomaticVisionCancellation
    ) async throws -> StoryboardResult {
        let performance = AutomaticFramePerformance()
        defer { performance.emit() }
        let videoURL = asset.url
        let count = side * side
        let policy = AutomaticFrameSamplingPolicy(duration: duration, targetCount: count, recognitionLevel: recognitionLevel)
        var state = AutomaticFrameAnalysisState(policy: policy, cancellation: cancellation, performance: performance)
        let started = Date()
        let initial = state.makeRequests(policy.initialTimes)
        var initialDecoded = 0
        let initialDecodeStarted = performance.begin()
        let analysisGenerator = MediaImageGenerator.make(asset: asset, maximumEdge: 480,
            tolerance: CMTime(seconds: min(0.25, duration / Double(policy.initialCount) * 0.2), preferredTimescale: 60_000))
        let canSplitDiscovery = duration >= 600 && ProcessInfo.processInfo.activeProcessorCount >= 6
            && ProcessInfo.processInfo.physicalMemory >= 8 * 1_024 * 1_024 * 1_024
        try await decodeDiscovery(using: analysisGenerator, videoURL: videoURL, requests: initial,
            canSplit: canSplitDiscovery) { id, pts, image in
            initialDecoded += 1
            state.accept(id: id, pts: pts, image: image)
            progress(0.05 + 0.35 * Double(state.records.count) / Double(max(1, initial.count)))
        }
        performance.finish(.discoveryDecode, since: initialDecodeStarted, count: initial.count)
        performance.increment(.discoveryDecoded, by: initialDecoded)
        AutomaticFrameDiagnostics.write("discovery phase=initial requested=\(initial.count) decoded=\(initialDecoded) newUnique=\(state.records.count)")
        try Task.checkCancellation()
        guard !state.records.isEmpty else {
            if policy.usesLongVideoSampling { throw StoryboardError.insufficientUsableFrames(0, count) }
            throw StoryboardError.unreadableVideo
        }

        // Subsequent discovery batches seek with zero tolerance. Retain the
        // per-video decoder while keeping export-size generation separate.
        analysisGenerator.requestedTimeToleranceBefore = .zero
        analysisGenerator.requestedTimeToleranceAfter = .zero
        let staticRunProbes = policy.usesLongVideoSampling ? [] : state.makeRequests(
            policy.staticRunProbeTimes(in: state.records.values.map(\.descriptor)))
        // Use the existing recovery allowance, before ranking candidates, so a
        // short insert can compete even when repeated frames fill all slots.
        var additionalRequests = staticRunProbes.count
        if !staticRunProbes.isEmpty {
            let previousUnique = state.records.count
            let decodeStarted = performance.begin()
            var decoded = 0
            try await decodeDiscovery(
                using: analysisGenerator, videoURL: videoURL, requests: staticRunProbes, canSplit: canSplitDiscovery
            ) { id, pts, image in
                decoded += 1
                state.accept(id: id, pts: pts, image: image)
            }
            performance.finish(.discoveryDecode, since: decodeStarted, count: staticRunProbes.count)
            performance.increment(.discoveryDecoded, by: decoded)
            AutomaticFrameDiagnostics.write("discovery phase=static-runs requested=\(staticRunProbes.count) decoded=\(decoded) newUnique=\(state.records.count - previousUnique)")
        }

        // Reserve semantic checks for terminal candidates; absence of a check
        // never becomes a fabricated zero-person or zero-text observation.
        progress(0.42)
        // Reserve the existing first-pass budget across the timeline before
        // appearance-based ranking. Repeated layouts otherwise spend the whole
        // semantic allowance on one end of a person-free video.
        let initialSemanticLimit = max(count * 2, count + 8)
        try await state.auditCoverageCandidates(limit: count)
        try await state.auditProvisionalSelection(limit: max(0, initialSemanticLimit - state.semanticChecks))
        progress(0.50)
        additionalRequests += try await reviewDetailedText(from: asset, state: &state,
            requestLimit: min(policy.additionalRequestLimit, max(4, count)))
        try await state.auditProvisionalSelection(limit: count)
        progress(0.55)
        let initialSeconds = Date().timeIntervalSince(started)
        let recoveryDeadline = Date().addingTimeInterval(min(12, max(2, initialSeconds * 2)))
        if policy.usesLongVideoSampling {
            // Leave some of the audit budget for a bounded retry if the first
            // pass has not found enough usable frames for the requested grid.
            let reserve = state.verifiedSelection().count < count ? count : 0
            try await state.auditCoverageCandidates(limit: max(0, policy.semanticRequestLimit - state.semanticChecks - reserve))
            try await state.auditProvisionalSelection(limit: max(0, policy.semanticRequestLimit - state.semanticChecks - reserve))
        }
        for round in 0..<2 {
            try Task.checkCancellation()
            guard additionalRequests < policy.additionalRequestLimit else { break }
            if policy.usesLongVideoSampling || round >= recognitionLevel.optionalRecoveryRounds,
               state.verifiedSelection().count == count {
                break
            }
            // A decoded but unreviewed representative is cheaper than another
            // seek into the same interval. Coverage belongs to the whole verified
            // pool, not only the K thumbnails chosen for the current layout.
            try await state.auditCoverageCandidates(limit: max(4, count / 4))
            additionalRequests += try await reviewDetailedText(from: asset, state: &state,
                requestLimit: policy.additionalRequestLimit - additionalRequests)
            try await state.auditProvisionalSelection()
            // The recovery plan reads this ranking to decide where to sample
            // next. Spreading the provisional ranking there sent extra probes
            // into the gap it had just repaired (+20% wall on a 31-minute film
            // for two extra hits), so only the exported sheet repairs repeats.
            let selected = state.verifiedSelection(spreadCrowdedMoments: false)
            let remaining = policy.additionalRequestLimit - additionalRequests
            let plan = state.recoveryPlan(selected: selected, round: round, remaining: remaining)
            if plan.centres.isEmpty && selected.count == count { break }
            // The deadline limits optional improvement, never discards the
            // remaining bounded recovery allowance while the result is short.
            if selected.count == count && Date() >= recoveryDeadline { break }
            let localTimes = plan.centres.flatMap { policy.localTimes(around: $0, expansion: round) }
            // Keep at least a quarter of recovery work distributed through the
            // video, including parts that never yielded a provisional winner.
            let coverageCount = max(4, min(plan.requestLimit / 4, policy.initialCount / 2))
            let coverageTimes = policy.coverageTimes(round: round, count: coverageCount * 2)
                .filter { !state.isConfirmedCardTime($0) }
            let batch = state.makeRecoveryRequests(localTimes: localTimes,
                coverageTimes: coverageTimes, limit: plan.requestLimit)
            guard !batch.isEmpty else { continue }
            state.recordRecoveryAttempt(plan: plan, requests: batch)
            additionalRequests += batch.count
            let previousUnique = state.records.count
            var recoveryDecoded = 0
            let recoveryDecodeStarted = performance.begin()
            try await decodeDiscovery(
                using: analysisGenerator, videoURL: videoURL, requests: batch, canSplit: canSplitDiscovery
            ) { id, pts, image in
                recoveryDecoded += 1
                state.accept(id: id, pts: pts, image: image)
            }
            performance.finish(.discoveryDecode, since: recoveryDecodeStarted, count: batch.count)
            performance.increment(.discoveryDecoded, by: recoveryDecoded)
            AutomaticFrameDiagnostics.write("discovery phase=recovery requested=\(batch.count) decoded=\(recoveryDecoded) newUnique=\(state.records.count - previousUnique)")
            // New local alternatives must get their own subject evidence;
            // otherwise an old face bonus can prevent a sharper unknown frame
            // from ever entering the provisional set and being inspected.
            try await state.auditRecoveredCandidates(batch.map(\.id), limit: max(count, policy.semanticRequestLimit / 4))
            try await state.auditProvisionalSelection()
            additionalRequests += try await reviewDetailedText(from: asset, state: &state,
                requestLimit: policy.additionalRequestLimit - additionalRequests)
            try await state.auditProvisionalSelection()
            progress(0.55 + 0.15 * Double(round + 1) / 2)
        }

        state.markRiskAroundConfirmedTerminalCard()
        try state.confirmTerminalCardRun()
        var selected = state.verifiedSelection(spreadCrowdedMoments: true) { removed, retained, replacement in
            AutomaticFrameDiagnostics.write("legacy-replacement removed=\(removed.time) retained=\(retained.time) replacement=\(replacement.time)")
        }
        if recognitionLevel == .vision, #available(macOS 14, *) {
            AutomaticFrameDiagnostics.write("vision-baseline-times \(selected.map { String($0.time) }.joined(separator: ","))")
            let review = AutomaticVisualDuplicateReview(
                imageForFrame: state.originalVerifiedImage(for:), cancellation: state.cancellation, performance: performance
            )
            let pool = state.records.values.filter(\.isExportVerified).map(\.descriptor).sorted { $0.time < $1.time }
            selected = FrameSelection.improveVisualDiversity(selected, pool: pool, count: count,
                reviewDuplicate: review.confirmsDuplicate) { removed, retained, replacement in
                    performance.increment(.visualDuplicateReplacements)
                    AutomaticFrameDiagnostics.write("vision-replacement removed=\(removed.time) retained=\(retained.time) replacement=\(replacement.time)")
                }
            try Task.checkCancellation()
        }
        guard selected.count == count else {
            throw StoryboardError.insufficientUsableFrames(selected.count, count)
        }
        progress(0.72)
        let finalEdge = min(1_280, max(480, CGFloat(Double(max(1_920, outputWidth)) / Double(side) * 1.15)))
        let nativeSize = finalEdge > 480 ? await MediaImageGenerator.unscaledSize(for: asset) : nil
        var finalByID: [Int: CapturedFrame] = [:]
        // Validate the alternate before moving the slot. This path can reuse an
        // exact image or do nothing. It never schedules decoding or Vision work.
        if policy.usesLongVideoSampling {
            try Task.checkCancellation()
            let pool = state.records.values.filter { record in
                if finalEdge > 480 { return record.isExportVerified }
                return record.reusableFinalImage(maximumEdge: finalEdge, nativeSize: nativeSize) != nil
            }.map(\.descriptor)
            if let alternate = FrameSelection.chooseLongVideoFrames(from: pool, duration: duration, count: count) {
                selected = alternate
            }
        } else if duration >= 600 {
            try Task.checkCancellation()
            let cached = state.records.values.filter {
                $0.reusableFinalImage(maximumEdge: finalEdge, nativeSize: nativeSize) != nil
            }.map(\.descriptor)
            if let replacement = FrameSelection.longVideoCoverageReplacement(
                in: selected, from: cached, duration: duration
            ), let record = state.records[replacement.frame.id],
               let image = record.reusableFinalImage(maximumEdge: finalEdge, nativeSize: nativeSize),
               case let .accepted(frame) = AutomaticFinalFrameRenderer.render(
                record: record, actualPTS: record.pts, image: image, slotID: replacement.frame.id,
                performance: performance
               ) {
                AutomaticFrameDiagnostics.write("chapter-coverage removed=\(selected[replacement.index].time) added=\(replacement.frame.time)")
                selected[replacement.index] = replacement.frame
                finalByID[frame.id] = frame
                performance.increment(.finalRawCacheHits)
            }
        }
        state.logSelection(selected)
        selected.sort { $0.time < $1.time }
        // Show only semantically and visually audited candidates, before the
        // final-size decode. Exact PTS and chronological slots are frozen here.
        for (index, descriptor) in selected.enumerated() {
            try Task.checkCancellation()
            if let preview = state.preview(for: descriptor.id) {
                await onPreviewFrame(preview, index, count)
            }
            await Task.yield()
        }
        var rejectedFinalIDs = Set<Int>()
        var finalDecoded = 0
        var requests: [AutomaticFrameTimeRequest] = []
        for descriptor in selected where finalByID[descriptor.id] == nil {
            try Task.checkCancellation()
            guard let record = state.records[descriptor.id] else { continue }
            // The retained image is the original decoded CGImage at this exact
            // PTS and cap. A JPEG preview never qualifies for raw-image reuse.
            if let image = record.reusableFinalImage(maximumEdge: finalEdge, nativeSize: nativeSize) {
                performance.increment(.finalRawCacheHits)
                switch AutomaticFinalFrameRenderer.render(record: record, actualPTS: record.pts,
                    image: image, slotID: descriptor.id, performance: performance) {
                case let .accepted(frame): finalByID[descriptor.id] = frame
                case .rejected: rejectedFinalIDs.insert(descriptor.id)
                case .encodingFailed: break
                }
            } else { requests.append(AutomaticFrameTimeRequest(id: descriptor.id, time: record.pts)) }
        }
        let finalDecodeStarted = performance.begin()
        try await ManualFrameExtractor.decodeAutomaticFrames(
            from: asset, requests: requests, maximumEdge: finalEdge, tolerance: .zero, requireExactPTS: true
        ) { id, pts, image in
            finalDecoded += 1
            guard let original = state.records[id] else { return }
            switch AutomaticFinalFrameRenderer.render(record: original, actualPTS: pts,
                image: image, slotID: id, performance: performance) {
            case let .accepted(frame): finalByID[id] = frame
            case .rejected: rejectedFinalIDs.insert(id)
            case .encodingFailed: break
            }
        }
        performance.finish(.finalDecode, since: finalDecodeStarted, count: requests.count)
        performance.increment(.finalDecoded, by: finalDecoded)
        AutomaticFrameDiagnostics.write("samePTS phase=final requested=\(requests.count) decoded=\(finalDecoded) verified=\(finalByID.count) rejected=\(rejectedFinalIDs.count)")
        // A failed exact output decode may use an already audited analysis image
        // at the *same* PTS. It cannot substitute an unexamined neighbouring frame.
        for descriptor in selected where finalByID[descriptor.id] == nil && !rejectedFinalIDs.contains(descriptor.id) {
            if let record = state.records[descriptor.id], record.isExportVerified,
               let frame = state.preview(for: descriptor.id) {
                finalByID[descriptor.id] = frame
            }
        }
        // A final audit rejection is definitive for that PTS. Try an already
        // audited alternate inside the neighbouring chronological slots; do not
        // recover the rejected frame from its lower-resolution preview.
        var replacementByID: [Int: Int] = [:]
        var usedIDs = Set(selected.map(\.id))
        var plannedTimes = Dictionary(uniqueKeysWithValues: selected.map { ($0.id, $0.time) })
        for (index, descriptor) in selected.enumerated() where finalByID[descriptor.id] == nil && replacementByID.count < policy.finalReplacementLimit {
            let lower = index > 0 ? (plannedTimes[selected[index - 1].id] ?? selected[index - 1].time) : 0
            let upper = index + 1 < selected.count ? selected[index + 1].time : duration
            let backup = state.records.values.filter {
                $0.isExportVerified && !usedIDs.contains($0.descriptor.id)
                    && $0.descriptor.time > lower && $0.descriptor.time < upper
            }.min { abs($0.descriptor.time - descriptor.time) < abs($1.descriptor.time - descriptor.time) }
            if let backup {
                replacementByID[backup.descriptor.id] = descriptor.id
                usedIDs.insert(backup.descriptor.id)
                plannedTimes[descriptor.id] = backup.descriptor.time
            }
        }
        let replacementRequests = replacementByID.keys.compactMap { id -> AutomaticFrameTimeRequest? in
            state.records[id].map { AutomaticFrameTimeRequest(id: id, time: $0.pts) }
        }
        var rejectedReplacementIDs = Set<Int>()
        let replacementDecodeStarted = performance.begin()
        try await ManualFrameExtractor.decodeAutomaticFrames(
            from: asset, requests: replacementRequests, maximumEdge: finalEdge, tolerance: .zero, requireExactPTS: true
        ) { id, pts, image in
            guard let slotID = replacementByID[id], let record = state.records[id] else { return }
            switch AutomaticFinalFrameRenderer.render(record: record, actualPTS: pts,
                image: image, slotID: slotID, performance: performance) {
            case let .accepted(frame): finalByID[slotID] = frame
            case .rejected: rejectedReplacementIDs.insert(id)
            case .encodingFailed: break
            }
        }
        performance.finish(.finalDecode, since: replacementDecodeStarted, count: replacementRequests.count)
        for (backupID, slotID) in replacementByID where finalByID[slotID] == nil && !rejectedReplacementIDs.contains(backupID) {
            if let backup = state.preview(for: backupID) {
                finalByID[slotID] = CapturedFrame(id: slotID, time: backup.time, jpegData: backup.jpegData, aspectRatio: backup.aspectRatio)
            }
        }
        let captured = selected.compactMap { finalByID[$0.id] }
        guard captured.count == count else {
            throw StoryboardError.insufficientUsableFrames(captured.count, count)
        }
        AutomaticFrameDiagnostics.write("export-times \(captured.map { String($0.time) }.joined(separator: ","))")
        // Publish the accepted set in chronological slots. Delivering each card
        // separately still lets SwiftUI render immediately without artificial waits.
        for (index, frame) in captured.enumerated() {
            try Task.checkCancellation()
            await onPreviewFrame(frame, index, count)
            progress(0.75 + 0.24 * Double(index + 1) / Double(count))
            await Task.yield()
        }
        // Older SDKs do not mark Logger as Sendable. A local value avoids
        // shared static storage and needs no unchecked concurrency exemption.
        let logger = Logger(subsystem: "com.ixiehao.shotmap", category: "AutomaticFrameV2")
        logger.debug("V2 requests initial=\(initial.count) recovery=\(additionalRequests) final=\(requests.count + replacementRequests.count); semantic=\(state.semanticChecks); retained=\(state.cachedImageBytes) bytes")
        progress(1)
        return StoryboardResult(frames: captured, sourceURL: videoURL, duration: duration)
    }

    private struct DiscoveryFrame: Sendable {
        let id: Int
        let pts: CMTime
        let image: CGImage
    }

    /// Sparse seeks far apart in a long video can use a second decoder.
    /// Source timestamps and tolerances stay identical, and the later range
    /// waits in a bounded buffer so analysis and progress retain their order.
    private static func decodeDiscovery(
        using generator: AVAssetImageGenerator, videoURL: URL,
        requests: [AutomaticFrameTimeRequest], canSplit: Bool,
        consume: (Int, CMTime, CGImage) throws -> Void
    ) async throws {
        guard requests.count >= 24,
              let first = requests.first?.time.seconds, let last = requests.last?.time.seconds else {
            try await ManualFrameExtractor.decodeAutomaticFrames(using: generator,
                requests: requests, requireExactPTS: false, consume: consume)
            return
        }
        if !canSplit || last - first < 120 {
            // A short clip cannot be split into distant ranges, but its sparse
            // samples still serialise one generator's seeks. Fan out over
            // contiguous slices of the same file when the machine has cores to
            // spare; timestamps, tolerance and delivery order are unchanged.
            let cores = ProcessInfo.processInfo.activeProcessorCount
            let memory = ProcessInfo.processInfo.physicalMemory
            guard canSplit || (cores >= 6 && memory >= 8 * 1_024 * 1_024 * 1_024),
                  requests.count >= 36 else {
                try await ManualFrameExtractor.decodeAutomaticFrames(using: generator,
                    requests: requests, requireExactPTS: false, consume: consume)
                return
            }
            let laneCount = min(4, max(2, cores / 2))
            AutomaticFrameDiagnostics.write("discovery-lanes slices=\(laneCount) requests=\(requests.count)")
            try await ManualFrameExtractor.decodeAutomaticFramesInLanes(from: AVURLAsset(url: videoURL),
                requests: requests, maximumEdge: 480, tolerance: generator.requestedTimeToleranceBefore,
                requireExactPTS: false, laneCount: laneCount, consume: consume)
            return
        }
        let lateCount = min(48, requests.count / 2)
        let early = Array(requests.dropLast(lateCount))
        let late = Array(requests.suffix(lateCount))
        let lateTolerance = generator.requestedTimeToleranceBefore
        AutomaticFrameDiagnostics.write("discovery-lanes first=\(early.count) second=\(late.count)")
        async let buffered = bufferDiscovery(videoURL: videoURL, requests: late, tolerance: lateTolerance)
        try await ManualFrameExtractor.decodeAutomaticFrames(using: generator, requests: early,
            requireExactPTS: false, consume: consume)
        for frame in try await buffered {
            try Task.checkCancellation()
            try autoreleasepool { try consume(frame.id, frame.pts, frame.image) }
        }
    }

    private static func bufferDiscovery(
        videoURL: URL, requests: [AutomaticFrameTimeRequest], tolerance: CMTime
    ) async throws -> [DiscoveryFrame] {
        var frames: [DiscoveryFrame] = []
        frames.reserveCapacity(requests.count)
        try await ManualFrameExtractor.decodeAutomaticFrames(from: AVURLAsset(url: videoURL),
            requests: requests, maximumEdge: 480, tolerance: tolerance, requireExactPTS: false) { id, pts, image in
            frames.append(DiscoveryFrame(id: id, pts: pts, image: image))
        }
        return frames
    }

    /// Small credit glyphs can be below both text detectors' resolution at
    /// 480 px. Only uncertain, person-free terminal candidates receive this
    /// same-PTS 1280 px accurate pass, charged to the shared recovery budget.
    private static func reviewDetailedText(
        from asset: AVURLAsset, state: inout AutomaticFrameAnalysisState, requestLimit: Int
    ) async throws -> Int {
        let openingRequests = try await reviewOpeningText(from: asset, state: &state, requestLimit: requestLimit)
        let tailRequestLimit = max(0, requestLimit - openingRequests)
        state.markRiskAroundConfirmedTerminalCard()
        try state.confirmTerminalCardRun()
        guard tailRequestLimit > 0, state.detailedTextChecks < state.policy.detailedTextRequestLimit else { return openingRequests }
        let eligible = state.semanticSelection().filter { descriptor in
            guard let record = state.records[descriptor.id], !record.detailedTextChecked else { return false }
            return record.needsDetailedTextCheck
        }.sorted { lhs, rhs in
            let leftBoundary = lhs.time / state.policy.duration > 0.65
            let rightBoundary = rhs.time / state.policy.duration > 0.65
            if leftBoundary != rightBoundary { return leftBoundary }
            if lhs.textOverlayScore != rhs.textOverlayScore { return lhs.textOverlayScore > rhs.textOverlayScore }
            return lhs.time < rhs.time
        }
        // Two nearly identical instants must not consume both detailed checks.
        // After one strong representative, inspect the farthest uncovered risk.
        var candidates: [FrameDescriptor] = []
        let allowed = min(tailRequestLimit, state.policy.detailedTextRequestLimit - state.detailedTextChecks)
        var coveredTimes = state.detailedTextTimes
        let firstIndependentSeed = state.records.values.filter { $0.independentTextScore >= 0.65
            && $0.descriptor.time > state.policy.duration * 0.5 }.map { $0.descriptor.time }.min()
        for _ in 0..<allowed {
            let available = eligible.filter { candidate in !candidates.contains(where: { $0.id == candidate.id }) }
            let choice: FrameDescriptor?
            var checkingPrecedingBoundary = false
            if coveredTimes.isEmpty { choice = available.first }
            else if let seed = firstIndependentSeed,
                    let precursor = available.filter({ $0.time < seed }).min(by: { $0.time < $1.time }) {
                // Close instants can straddle the actual credit boundary. A
                // precursor is reviewed, not suppressed as a near duplicate of
                // an already confirmed card; an ordinary scene can be cleared.
                choice = precursor
                checkingPrecedingBoundary = true
            }
            else {
                choice = available.max { lhs, rhs in
                    let left = coveredTimes.map { abs($0 - lhs.time) }.min() ?? 0
                    let right = coveredTimes.map { abs($0 - rhs.time) }.min() ?? 0
                    return left < right
                }
            }
            guard let choice else { break }
            if !checkingPrecedingBoundary,
               let distance = coveredTimes.map({ abs($0 - choice.time) }).min(), distance < min(15, max(1.5, state.policy.duration * 0.03)) { break }
            candidates.append(choice)
            coveredTimes.append(choice.time)
        }
        let requests = candidates.compactMap { descriptor -> AutomaticFrameTimeRequest? in
            state.records[descriptor.id].map { AutomaticFrameTimeRequest(id: descriptor.id, time: $0.pts) }
        }
        var completed = Set<Int>()
        state.detailedTextChecks += requests.count
        state.detailedTextTimes += requests.map { $0.time.seconds }
        let detailedDecodeStarted = state.performance.begin()
        try await ManualFrameExtractor.decodeAutomaticFrames(
            from: asset, requests: requests, maximumEdge: 1_280, tolerance: .zero, requireExactPTS: true
        ) { id, _, image in
            completed.insert(id)
            try state.auditDetailedText(id: id, image: image)
        }
        state.performance.finish(.detailedDecode, since: detailedDecodeStarted, count: requests.count)
        for request in requests where !completed.contains(request.id) {
            state.records[request.id]?.descriptor.textObservationState = .failed
        }
        AutomaticFrameDiagnostics.write("samePTS phase=HD requested=\(requests.count) decoded=\(completed.count)")
        state.markRiskAroundConfirmedTerminalCard()
        try state.confirmTerminalCardRun()
        return openingRequests + requests.count
    }

    /// An opening overlay is an optional, one-representative investigation.
    /// Other low-resolution layout hints never become globally pending OCR.
    private static func reviewOpeningText(from asset: AVURLAsset, state: inout AutomaticFrameAnalysisState,
                                          requestLimit: Int) async throws -> Int {
        guard requestLimit > 0, state.openingTextChecks == 0,
              state.records.values.contains(where: { $0.openingLayoutCandidate && !$0.detailedTextChecked }),
              let id = state.openingReviewCandidate(in: state.semanticSelection()),
              let record = state.records[id] else { return 0 }
        state.openingTextChecks += 1
        state.records[id]?.needsDetailedTextCheck = true
        let request = AutomaticFrameTimeRequest(id: id, time: record.pts)
        var completed = false
        let started = state.performance.begin()
        try await ManualFrameExtractor.decodeAutomaticFrames(from: asset, requests: [request],
            maximumEdge: 1_280, tolerance: .zero, requireExactPTS: true) { id, _, image in
            completed = true
            try state.auditDetailedText(id: id, image: image, forOpening: true)
        }
        state.performance.finish(.openingDecode, since: started)
        if !completed { state.records[id]?.descriptor.textObservationState = .failed }
        return 1
    }
}

struct AutomaticFrameRecord: Sendable {
    var descriptor: FrameDescriptor
    let pts: CMTime
    var image: CGImage?
    var encodedPreview: Data?
    var subjectRegions: [CGRect] = []
    var detailedTextChecked = false
    var textRegions: [CGRect] = []
    var needsDetailedTextCheck = false
    /// Direct detector/OCR evidence only. Propagated run penalties must never
    /// become new anchors and recursively move the inferred boundary backwards.
    var independentTextScore: Float = 0
    var detailedTextObservedScore: Float?
    var detailedTextCoveredFullFrame = false
    /// A failed precise review gets at most one positive-evidence fallback at
    /// this PTS. Failed or negative results cannot restart it during recovery.
    var detailedTextFailureFallbackUsed = false
    var propagatedCreditRisk = false
    var openingLayoutCandidate = false
    let analysisMaximumEdge: CGFloat = 480

    func reusableFinalImage(maximumEdge: CGFloat, nativeSize: CGSize? = nil) -> CGImage? {
        guard isExportVerified, let image else { return nil }
        let size = CGSize(width: image.width, height: image.height)
        guard maximumEdge <= analysisMaximumEdge || size == nativeSize else { return nil }
        return image
    }

    /// A review budget is not an eligibility quota. Product names, model years
    /// and small labels are ordinary content even when no human is present.
    /// Mandatory HD review requires a dense layout or several substantial text
    /// rows. Independently confirmed credit context can still add local risk.
    var hasIndependentDetailedTextRisk: Bool {
        descriptor.qualityEvidence?.denseTextLayout == true
            || (descriptor.faceScore < 0.05 && independentTextScore >= 0.35
                && AutomaticTextCardEvidence.lineCount(textRegions) >= 3)
    }

    var isTrustedContentBoundary: Bool {
        guard descriptor.personObservationState == .observed, descriptor.textObservationState == .observed,
              independentTextScore < 0.65,
              descriptor.qualityEvidence?.state == .observed, descriptor.qualityEvidence?.rejection == nil,
              descriptor.qualityEvidence?.denseTextLayout != true else { return false }
        if descriptor.faceScore >= 0.05 { return true }
        return detailedTextChecked && detailedTextCoveredFullFrame
            && descriptor.textObservationState == .observed && detailedTextObservedScore == 0
    }

    var isSemanticallyVerified: Bool {
        descriptor.personObservationState == .observed && descriptor.textObservationState == .observed
            && descriptor.qualityEvidence?.state == .observed && descriptor.isUsable
    }

    var isExportVerified: Bool {
        AutomaticFrameExportGate.allows(quality: descriptor.qualityEvidence?.state,
            person: descriptor.personObservationState, text: descriptor.textObservationState,
            usable: descriptor.isUsable, requiresDetailedText: needsDetailedTextCheck,
            detailedTextComplete: detailedTextChecked)
    }
}

enum AutomaticFinalFrameOutcome {
    case accepted(CapturedFrame)
    case rejected
    case encodingFailed
}

enum AutomaticFinalFrameRenderer {
    static func render(record: AutomaticFrameRecord, actualPTS: CMTime, image: CGImage,
                       slotID: Int, performance: AutomaticFramePerformance) -> AutomaticFinalFrameOutcome {
        guard record.isExportVerified, CMTimeCompare(record.pts, actualPTS) == 0 else { return .rejected }
        let evidence = performance.measure(.finalQuality) {
            FrameQualityAnalyzer.assess(image: image, subjectRegions: record.subjectRegions)
        }
        guard evidence.state == .observed, evidence.rejection == nil else { return .rejected }
        guard let data = performance.measure(.finalJPEG, { ImageCodec.jpegData(from: image, compressionQuality: 0.92) }) else { return .encodingFailed }
        return .accepted(CapturedFrame(id: slotID, time: actualPTS.seconds, jpegData: data,
            aspectRatio: Double(image.width) / Double(max(1, image.height))))
    }
}

struct AutomaticFrameAnalysisState {
    let policy: AutomaticFrameSamplingPolicy
    var cancellation = AutomaticVisionCancellation()
    var performance = AutomaticFramePerformance()
    var records: [Int: AutomaticFrameRecord] = [:]
    var requestedKeys = Set<AutomaticFrameTimeKey>()
    var actualKeys = Set<AutomaticFrameTimeKey>()
    var nextID = 0
    var semanticChecks = 0
    var detailedTextChecks = 0
    var openingTextChecks = 0
    var detailedTextTimes: [Double] = []
    var confirmedCardRanges: [Range<Double>] = []
    var searchedCoverageBuckets = Set<Int>()
    var searchedPersonBuckets = Set<Int>()
    var focusSearchesByBucket: [Int: Int] = [:]
    var didProbePersonFreeContent = false
    var cachedImageBytes = 0
    var cacheOrder: [Int] = []
    let imageCacheLimit = 64 * 1_024 * 1_024

    mutating func makeRequests(_ seconds: [Double], limit: Int = .max) -> [AutomaticFrameTimeRequest] {
        var result: [AutomaticFrameTimeRequest] = []
        for second in seconds where result.count < limit {
            let time = CMTime(seconds: second, preferredTimescale: 60_000)
            guard let key = AutomaticFrameTimeKey(time), !actualKeys.contains(key), requestedKeys.insert(key).inserted else { continue }
            result.append(AutomaticFrameTimeRequest(id: nextID, time: time))
            nextID += 1
        }
        return result.sorted { CMTimeCompare($0.time, $1.time) < 0 }
    }

    mutating func makeRecoveryRequests(localTimes: [Double], coverageTimes: [Double], limit: Int) -> [AutomaticFrameTimeRequest] {
        guard limit > 0 else { return [] }
        let quota = min(limit, max(1, (limit + 3) / 4))
        let orderedCoverage = coverageTimes.sorted()
        let reserveCount = min(quota, orderedCoverage.count)
        let spaced = (0..<reserveCount).map { index -> Double in
            if reserveCount == 1 { return orderedCoverage[orderedCoverage.count / 2] }
            let position = Double(index) * Double(max(0, orderedCoverage.count - 1)) / Double(reserveCount - 1)
            return orderedCoverage[Int(position.rounded())]
        }
        var coverage = makeRequests(spaced, limit: quota)
        if coverage.count < quota { coverage += makeRequests(orderedCoverage, limit: quota - coverage.count) }
        let local = makeRequests(localTimes, limit: limit - coverage.count)
        return (coverage + local).sorted { CMTimeCompare($0.time, $1.time) < 0 }
    }

    mutating func accept(id: Int, pts: CMTime, image: CGImage) {
        guard let key = AutomaticFrameTimeKey(pts), actualKeys.insert(key).inserted else { return }
        let metrics = performance.measure(.pixelMetrics) { PixelMetrics.make(from: image) }
        var descriptor = FrameDescriptor(id: id, time: pts.seconds,
            histogram: metrics.histogram, luminance: metrics.luminance, blackRatio: metrics.blackRatio,
            brightRatio: metrics.brightRatio, dominantToneRatio: metrics.dominantToneRatio,
            sharpness: metrics.sharpness, fingerprint: metrics.fingerprint, previewData: nil)
        descriptor.aspectRatio = Double(image.width) / Double(max(1, image.height))
        descriptor.qualityEvidence = performance.measure(.initialQuality) { FrameQualityAnalyzer.assess(image: image) }
        records[id] = AutomaticFrameRecord(descriptor: descriptor, pts: pts, image: image)
        performance.increment(.uniqueCandidates)
        cacheOrder.append(id)
        cachedImageBytes += image.bytesPerRow * image.height
        while cachedImageBytes > imageCacheLimit, let oldest = cacheOrder.first {
            cacheOrder.removeFirst()
            guard var record = records[oldest], let cached = record.image else { continue }
            record.encodedPreview = performance.measure(.previewJPEG) { ImageCodec.jpegData(from: cached, compressionQuality: 0.9) }
            performance.increment(.rawCacheEvictions)
            record.image = nil
            cachedImageBytes -= cached.bytesPerRow * cached.height
            records[oldest] = record
        }
    }

    func image(for id: Int) -> CGImage? {
        guard let record = records[id] else { return nil }
        return record.image ?? record.encodedPreview.flatMap { ImageCodec.cgImage(from: $0) }
    }

    func originalVerifiedImage(for id: Int) -> CGImage? {
        guard let record = records[id], record.isExportVerified else { return nil }
        return record.image
    }

    func preview(for id: Int) -> CapturedFrame? {
        guard let record = records[id], record.isExportVerified,
              let data = record.encodedPreview ?? record.image.flatMap({ image in performance.measure(.previewJPEG) { ImageCodec.jpegData(from: image, compressionQuality: 0.9) } }) else { return nil }
        return CapturedFrame(id: id, time: record.pts.seconds, jpegData: data, aspectRatio: record.descriptor.aspectRatio)
    }

    func verifiedSelection(
        spreadCrowdedMoments: Bool = false,
        onDiversityReplacement: ((FrameDescriptor, FrameDescriptor, FrameDescriptor) -> Void)? = nil
    ) -> [FrameDescriptor] {
        performance.measure(.verifiedSelection) {
            FrameSelection.chooseFrames(
                from: records.values.filter(\.isExportVerified).map(\.descriptor).sorted { $0.time < $1.time },
                count: policy.targetCount, onDiversityReplacement: onDiversityReplacement,
                spreadCrowdedMoments: spreadCrowdedMoments)
        }
    }

    func semanticSelection() -> [FrameDescriptor] {
        performance.measure(.semanticSelection) {
            FrameSelection.chooseFrames(from: records.values.filter(\.isSemanticallyVerified).map(\.descriptor).sorted { $0.time < $1.time },
                count: policy.targetCount, spreadCrowdedMoments: false)
        }
    }

    mutating func auditProvisionalSelection(limit: Int = .max) async throws {
        let stopAt = policy.semanticStopCount(completed: semanticChecks, additionalLimit: limit)
        while semanticChecks < stopAt {
            try Task.checkCancellation()
            let pool = records.values.filter {
                $0.descriptor.isUsable && $0.descriptor.qualityEvidence?.state == .observed
                    && $0.descriptor.personObservationState != .failed && $0.descriptor.textObservationState != .failed
            }.map(\.descriptor).sorted { $0.time < $1.time }
            let provisional = performance.measure(.provisionalSelection) {
                FrameSelection.chooseFrames(from: pool, count: policy.targetCount,
                    spreadCrowdedMoments: false)
            }
            let pending = provisional.filter { records[$0.id]?.isSemanticallyVerified == false }
            guard !pending.isEmpty else { break }
            let ids = pending.prefix(stopAt - semanticChecks).map(\.id)
            try await auditCandidates(ids)
            semanticChecks += ids.count
            applyLocalFocusComparisons()
        }
    }

    mutating func auditRecoveredCandidates(_ ids: [Int], limit: Int) async throws {
        let remaining = max(0, min(limit, policy.semanticRequestLimit - semanticChecks))
        var pending: [Int] = []
        var seen = Set<Int>()
        for id in ids where pending.count < remaining {
            guard let record = records[id], record.descriptor.isUsable,
                  record.descriptor.personObservationState == .notEvaluated,
                  seen.insert(id).inserted else { continue }
            pending.append(id)
        }
        try await auditCandidates(pending)
        semanticChecks += pending.count
        applyLocalFocusComparisons()
    }

    mutating func audit(id: Int) throws {
        guard let record = records[id] else { return }
        records[id] = try FrameVisualRecognition.audit(record, duration: policy.duration, cancellation: cancellation, performance: performance)
    }

    /// Inference for a shortlist reads independent frames. Keep the same
    /// shortlist and apply its evidence before making another ranking decision.
    private mutating func auditCandidates(_ ids: [Int]) async throws {
        try Task.checkCancellation()
        // Vision runs each frame's person and text request in its own handler,
        // so a fourth in-flight shortlist entry keeps an eight-core machine busy
        // without touching any per-frame evidence.
        let workerCount = min(4, max(1, ProcessInfo.processInfo.activeProcessorCount / 2))
        guard ids.count > 1, workerCount > 1 else {
            for id in ids { try autoreleasepool { try audit(id: id) } }
            return
        }
        var pending = ids.compactMap { records[$0] }.makeIterator()
        let duration = policy.duration
        let cancellation = self.cancellation
        let performance = self.performance
        let started = performance.begin()
        defer { performance.finish(.semanticBatch, since: started, count: ids.count) }
        let reviewed = try await withThrowingTaskGroup(of: AutomaticFrameRecord.self) { group in
            func submit(_ record: AutomaticFrameRecord) throws {
                guard group.addTaskUnlessCancelled(operation: {
                    try autoreleasepool {
                        try FrameVisualRecognition.audit(record, duration: duration, cancellation: cancellation, performance: performance)
                    }
                }) else { throw CancellationError() }
            }
            for _ in 0..<workerCount {
                guard let record = pending.next() else { break }
                try submit(record)
            }
            var output: [AutomaticFrameRecord] = []
            while let record = try await group.next() {
                output.append(record)
                if let next = pending.next() { try submit(next) }
            }
            try Task.checkCancellation()
            return output
        }
        for record in reviewed { records[record.descriptor.id] = record }
    }

    mutating func auditDetailedText(id: Int, image: CGImage, forOpening: Bool = false,
        textReader: FrameVisualRecognition.TextReader? = nil
    ) throws {
        guard let record = records[id], !record.detailedTextFailureFallbackUsed else { return }
        let workflowContext = hasIndependentCardContext(around: record.pts.seconds, excluding: id)
        records[id] = try FrameVisualRecognition.auditDetailedText(record, image: image, forOpening: forOpening,
            workflowContext: workflowContext, cancellation: cancellation, performance: performance, textReader: textReader)
    }

    func hasIndependentCardContext(around time: Double, excluding id: Int) -> Bool {
        let anchors = records.values.filter { $0.descriptor.id != id && $0.independentTextScore >= 0.65 }
        guard let before = anchors.filter({ $0.pts.seconds < time }).map({ $0.pts.seconds }).max(),
              let after = anchors.filter({ $0.pts.seconds > time }).map({ $0.pts.seconds }).min() else { return false }
        return !records.values.contains { $0.descriptor.id != id && $0.pts.seconds > before
            && $0.pts.seconds < after && $0.isTrustedContentBoundary }
    }

    /// Independently observed text cards define runs only when no trusted
    /// ordinary scene separates them. A face cannot be called a credits portrait
    /// merely because two unrelated text cards happen to surround it.
    mutating func confirmTerminalCardRun() throws {
        confirmedCardRanges.removeAll(keepingCapacity: true)
        // Recompute propagation from independent evidence each time. Newly
        // audited content must be able to undo a former uncertain run.
        for id in Array(records.keys) where records[id]?.propagatedCreditRisk == true {
            guard var record = records[id] else { continue }
            record.descriptor.textOverlayScore = record.independentTextScore
            record.propagatedCreditRisk = false
            records[id] = record
        }
        var confirmed = records.values.filter {
            $0.independentTextScore >= 0.65 && $0.descriptor.time > policy.duration * 0.5
        }.sorted { $0.descriptor.time < $1.descriptor.time }
        guard confirmed.count >= 2, let first = confirmed.first else { return }
        let tailIDs = records.values.filter { $0.descriptor.time >= first.descriptor.time - 1.501 }
            .sorted { $0.descriptor.time < $1.descriptor.time }.map { $0.descriptor.id }
        for id in tailIDs {
            try Task.checkCancellation()
            if records[id]?.descriptor.personObservationState == .notEvaluated,
               records[id]?.descriptor.qualityEvidence?.state == .observed,
               records[id]?.descriptor.qualityEvidence?.rejection == nil,
               semanticChecks < policy.semanticRequestLimit {
                semanticChecks += 1
                try autoreleasepool { try audit(id: id) }
            }
        }
        confirmed = records.values.filter {
            $0.independentTextScore >= 0.65 && $0.descriptor.time > policy.duration * 0.5
        }.sorted { $0.descriptor.time < $1.descriptor.time }
        var groups: [[AutomaticFrameRecord]] = []
        for anchor in confirmed {
            if let previous = groups.last?.last,
               records.values.contains(where: { $0.pts.seconds > previous.pts.seconds
                   && $0.pts.seconds < anchor.pts.seconds && $0.isTrustedContentBoundary }) {
                groups.append([anchor])
            } else if groups.isEmpty { groups.append([anchor]) }
            else { groups[groups.count - 1].append(anchor) }
        }
        for group in groups where group.count >= 2 {
            guard let first = group.first, let last = group.last else { continue }
            let before = records.values.filter { $0.pts.seconds < first.pts.seconds && $0.isTrustedContentBoundary }
                .map { $0.pts.seconds }.max() ?? 0
            let start = max(first.pts.seconds - 1.501, before + 0.001)
            let end = records.values.filter { $0.pts.seconds > last.pts.seconds && $0.isTrustedContentBoundary }
                .map { $0.pts.seconds }.min() ?? policy.duration
            let observed = records.values.filter { $0.pts.seconds >= start && $0.pts.seconds < end }
            guard !observed.contains(where: { $0.descriptor.personObservationState != .observed
                && $0.descriptor.qualityEvidence?.rejection == nil }),
                observed.filter({ $0.independentTextScore >= 0.65 }).count >= 2 else { continue }
            confirmedCardRanges.append(start..<end)
            for record in observed where record.descriptor.personObservationState == .observed {
                records[record.descriptor.id]?.descriptor.textOverlayScore = max(0.75, record.independentTextScore)
                records[record.descriptor.id]?.propagatedCreditRisk = true
            }
            AutomaticFrameDiagnostics.write("terminal-card-run start=\(start) end=\(end) observed=\(observed.count) anchors=\(group.count)")
        }
    }

    /// One confirmed card schedules inspection of neighbouring uncertain
    /// content. Any actually observed ordinary scene bounds that inspection.
    mutating func markRiskAroundConfirmedTerminalCard() {
        for id in Array(records.keys) {
            guard let record = records[id] else { continue }
            records[id]?.needsDetailedTextCheck = record.hasIndependentDetailedTextRisk
        }
        let seeds = records.values.filter { $0.independentTextScore >= 0.65 && $0.pts.seconds > policy.duration * 0.5 }
        for seed in seeds {
            let start = precedingCreditReviewStart(seedTime: seed.pts.seconds)
            let end = records.values.filter { $0.pts.seconds > seed.pts.seconds && $0.isTrustedContentBoundary }
                .map { $0.pts.seconds }.min() ?? policy.duration
            for record in records.values where record.pts.seconds >= start && record.pts.seconds < end && !record.isTrustedContentBoundary {
                records[record.descriptor.id]?.needsDetailedTextCheck = true
            }
            AutomaticFrameDiagnostics.write("credit-review-risk seed=\(seed.pts.seconds) precedingStart=\(start) end=\(end)")
        }
    }

    /// Walk the already-decoded evidence back to observed content, rather than
    /// using a grid-dependent time window. This schedules review, never a fixed
    /// percentage or duration trim. Person-free media without a trusted content
    /// boundary retains only local/independent checks instead of blanket risk.
    func precedingCreditReviewStart(seedTime: Double) -> Double {
        let preceding = records.values.filter { $0.descriptor.time < seedTime }
        let strongScene = preceding.filter {
            $0.descriptor.personObservationState == .observed && $0.descriptor.faceScore >= 0.15
                && $0.independentTextScore < 0.1 && $0.descriptor.qualityEvidence?.denseTextLayout != true
        }.map { $0.descriptor.time }.max()
        guard let strongScene else {
            AutomaticFrameDiagnostics.write("preceding-credit-review-limited seed=\(seedTime) reason=no-observed-content-boundary")
            return max(0, seedTime - 3.001)
        }
        let earlierLayout = preceding.filter {
            $0.descriptor.time > strongScene && ($0.independentTextScore > 0.02
                || $0.descriptor.qualityEvidence?.denseTextLayout == true
                || $0.descriptor.qualityEvidence?.isSparseGraphic == true)
        }.map { $0.descriptor.time }.min()
        return min(max(0, seedTime - 3.001), earlierLayout ?? seedTime)
    }

    func logSelection(_ selected: [FrameDescriptor]) {
        let values = Array(records.values)
        AutomaticFrameDiagnostics.write("pool total=\(values.count) qualityUsable=\(values.filter { $0.descriptor.isUsable }.count) semanticsObserved=\(values.filter { $0.isSemanticallyVerified }.count) needsHDUnchecked=\(values.filter { $0.isSemanticallyVerified && $0.needsDetailedTextCheck && !$0.detailedTextChecked }.count) exportVerified=\(values.filter { $0.isExportVerified }.count)")
        AutomaticFrameDiagnostics.write("pool-coverage semanticChecks=\(semanticChecks)/\(policy.semanticRequestLimit) missingBuckets=\(missingContentBuckets().count) unrepresentedLooks=\(unrepresentedLookAuditIDs().count)")
        let verifiedPool = values.filter { $0.isExportVerified && $0.descriptor.isUsable }.map(\.descriptor).sorted { $0.time < $1.time }
        for (index, range) in FrameSelection.sceneRanges(in: verifiedPool).enumerated() {
            let segment = verifiedPool[range]
            AutomaticFrameDiagnostics.write("pool-scene index=\(index) n=\(segment.count) frames=\(segment.map { String(format: "%.2f/q%.2f", $0.time, $0.qualityScore) }.joined(separator: ","))")
        }
        for reason in [FrameQualityRejection.blank, .titleCard, .severelyBlurred] {
            AutomaticFrameDiagnostics.write("quality-rejections reason=\(reason.rawValue) count=\(values.filter { $0.descriptor.qualityEvidence?.rejection == reason }.count)")
        }
        for record in values.filter({ $0.independentTextScore >= 0.65 }).sorted(by: { $0.pts.seconds < $1.pts.seconds }) {
            AutomaticFrameDiagnostics.write("direct-anchor pts=\(record.pts.seconds) direct=\(record.independentTextScore) face=\(record.descriptor.faceScore) dense=\(record.descriptor.qualityEvidence?.denseTextLayout ?? false)")
        }
        for descriptor in selected {
            guard let record = records[descriptor.id] else { continue }
            AutomaticFrameDiagnostics.write("selected pts=\(descriptor.time) face=\(descriptor.faceScore) body=\(descriptor.bodyScore) text=\(descriptor.textOverlayScore) direct=\(record.independentTextScore) propagated=\(descriptor.textOverlayScore > record.independentTextScore) hd=\(record.detailedTextChecked) needsHD=\(record.needsDetailedTextCheck) dense=\(descriptor.qualityEvidence?.denseTextLayout ?? false) focus=\(descriptor.qualityEvidence?.focusScore ?? -1)")
        }
    }

    /// Only nearby, visually similar frames with corresponding subject regions
    /// are eligible references. Sparse all-video samples never create motion or
    /// transition scores. This comparison is conservative around genuine cuts.
    mutating func applyLocalFocusComparisons() {
        let ordered = records.values.filter {
            $0.descriptor.isUsable && $0.descriptor.qualityEvidence?.state == .observed
        }.sorted { $0.pts.seconds < $1.pts.seconds }
        var lower = 0
        var upper = 0
        for record in ordered where record.isSemanticallyVerified {
            guard let evidence = record.descriptor.qualityEvidence,
                  evidence.subjectFocusScore.map({ $0 < 0.12 }) ?? (evidence.focusScore < 0.42)
            else { continue }
            let time = record.pts.seconds
            while lower < ordered.count && ordered[lower].pts.seconds < time - 1.5 { lower += 1 }
            while upper < ordered.count && ordered[upper].pts.seconds <= time + 1.5 { upper += 1 }
            for reference in ordered[lower..<upper] where reference.descriptor.id != record.descriptor.id {
                guard let comparison = reference.descriptor.qualityEvidence else { continue }
                let delta = abs(reference.pts.seconds - time)
                let histogram = FrameVisualSimilarity.histogramDistance(record.descriptor.histogram, reference.descriptor.histogram)
                let structure = FrameVisualSimilarity.hammingDistance(record.descriptor.fingerprint, reference.descriptor.fingerprint)
                let sameLook = histogram < 0.12 && structure < 18
                let noSubjects = record.subjectRegions.isEmpty && reference.subjectRegions.isEmpty
                let closelyAligned = delta <= 0.7 && structure <= 8 && histogram < 0.22
                var adjusted = evidence
                if reference.isSemanticallyVerified && noSubjects && (sameLook || closelyAligned) {
                    adjusted = evidence.rejectingSevereBlur(comparedWith: comparison)
                } else if reference.isSemanticallyVerified && sameLook,
                          let lhs = record.subjectRegions.first, let rhs = reference.subjectRegions.first {
                    let overlap = lhs.intersection(rhs)
                    if !overlap.isNull && overlap.width * overlap.height >= 0.5 * min(lhs.width * lhs.height, rhs.width * rhs.height) {
                        adjusted = evidence.rejectingSevereBlur(comparedWith: comparison)
                    }
                }
                // A decoded reference can confirm a global loss of detail when
                // no focused subject region needs to be compared. This catches
                // focus sweeps whose sharp endpoints were not in the shortlist.
                let aligned = sameLook || delta <= 0.65 && structure <= 15 && histogram < 0.26
                let similarColorsDuringSwing = delta <= 0.65 && histogram < 0.23
                if noSubjects && (aligned || similarColorsDuringSwing) {
                    adjusted = adjusted.rejectingDistributedBlur(comparedWith: comparison, aligned: aligned)
                }
                if adjusted.rejection != nil {
                    records[record.descriptor.id]?.descriptor.qualityEvidence = adjusted
                    break
                }
            }
        }
    }

    func openingReviewCandidate(in selected: [FrameDescriptor]) -> Int? {
        guard openingTextChecks == 0,
              let firstPerson = records.values.filter({ $0.descriptor.personObservationState == .observed
                && $0.descriptor.faceScore >= 0.15 && $0.independentTextScore < 0.1
                && $0.descriptor.qualityEvidence?.state == .observed && $0.descriptor.isUsable
              }).map({ $0.pts.seconds }).min() else { return nil }
        return selected.filter { descriptor in
            guard let record = records[descriptor.id] else { return false }
            return record.openingLayoutCandidate && !record.detailedTextChecked
                && record.descriptor.faceScore < 0.05 && record.pts.seconds < firstPerson
        }.min { $0.time < $1.time }?.id
    }

    func coverageBucket(for time: Double) -> Int {
        min(policy.targetCount - 1, max(0, Int(time / policy.duration * Double(policy.targetCount))))
    }

    func isConfirmedCardTime(_ time: Double) -> Bool { confirmedCardRanges.contains { $0.contains(time) } }

    func missingContentBuckets() -> [Int] {
        let verified = Set(records.values.filter(\.isExportVerified).map { coverageBucket(for: $0.pts.seconds) })
        return (0..<policy.targetCount).filter { bucket in
            guard !verified.contains(bucket) else { return false }
            let centre = (Double(bucket) + 0.5) * policy.duration / Double(policy.targetCount)
            if !isConfirmedCardTime(centre) { return true }
            // A real candidate outside a boundary must still be inspected even
            // when this coarse bucket's midpoint falls in a confirmed card run.
            return records.values.contains { coverageBucket(for: $0.pts.seconds) == bucket
                && !isConfirmedCardTime($0.pts.seconds) && $0.descriptor.isUsable }
        }
    }

    func coverageAuditIDs(limit: Int) -> [Int] {
        guard limit > 0 else { return [] }
        let bucketPicks = missingContentBuckets().compactMap { bucket in
            records.values.filter { coverageBucket(for: $0.pts.seconds) == bucket
                && !isConfirmedCardTime($0.pts.seconds) && $0.descriptor.isUsable
                && $0.descriptor.qualityEvidence?.state == .observed
                && $0.descriptor.personObservationState == .notEvaluated
                && $0.descriptor.textObservationState != .failed
            }.max { lhs, rhs in
                let left = lhs.descriptor.qualityScore, right = rhs.descriptor.qualityScore
                return left == right ? lhs.pts.seconds > rhs.pts.seconds : left < right
            }?.descriptor.id
        }
        // A time bucket is far coarser than a shot in a short video: a five
        // second insert sharing its bucket with a longer neighbour never becomes
        // a missing bucket, so it never receives any semantic evidence and can
        // never be chosen however clearly it differs. Cover looks as well as
        // buckets, so every distinct shot the pool contains gets a chance.
        var ids: [Int] = []
        var seen = Set<Int>()
        for id in bucketPicks + unrepresentedLookAuditIDs() where seen.insert(id).inserted {
            ids.append(id)
        }
        return Array(ids.prefix(limit))
    }

    /// One audit candidate per distinct look that no verified frame represents.
    /// A fixed time bucket, and even a scene run, merges a short insert into a
    /// longer neighbour; comparing looks is what lets such an insert receive
    /// evidence and compete for a slot at all. Strongest look first so a small
    /// remaining budget still reaches real shots.
    func unrepresentedLookAuditIDs() -> [Int] {
        let verified = records.values.filter { $0.isExportVerified && $0.descriptor.isUsable }
        let candidates = records.values.filter {
            !isConfirmedCardTime($0.pts.seconds) && $0.descriptor.isUsable
                && $0.descriptor.qualityEvidence?.state == .observed
                && $0.descriptor.personObservationState == .notEvaluated
                && $0.descriptor.textObservationState != .failed
        }
        let threshold: Float = 0.25
        let distinct = candidates.filter { candidate in
            !verified.contains {
                FrameVisualSimilarity.lookDistance($0.descriptor, candidate.descriptor) < threshold
            }
        }.sorted { lhs, rhs in
            lhs.descriptor.qualityScore == rhs.descriptor.qualityScore
                ? lhs.pts.seconds < rhs.pts.seconds
                : lhs.descriptor.qualityScore > rhs.descriptor.qualityScore
        }
        var chosen: [FrameDescriptor] = []
        for candidate in distinct
        where !chosen.contains(where: {
            FrameVisualSimilarity.lookDistance($0, candidate.descriptor) < threshold
        }) {
            chosen.append(candidate.descriptor)
        }
        return chosen.map(\.id)
    }

    mutating func auditCoverageCandidates(limit: Int) async throws {
        let ids = coverageAuditIDs(limit: min(limit, policy.semanticRequestLimit - semanticChecks))
        AutomaticFrameDiagnostics.write("coverage-audit limit=\(limit) budget=\(semanticChecks)/\(policy.semanticRequestLimit) requested=\(ids.count) times=\(ids.compactMap { records[$0]?.pts.seconds }.map { String(format: "%.2f", $0) }.joined(separator: ",")) looks=\(unrepresentedLookAuditIDs().count)")
        try await auditCandidates(ids)
        semanticChecks += ids.count
        performance.increment(.coverageAudits, by: ids.count)
        applyLocalFocusComparisons()
    }

    func recoveryPlan(selected: [FrameDescriptor], round: Int, remaining: Int) -> AutomaticRecoveryPlan {
        guard remaining > 0 else { return AutomaticRecoveryPlan() }
        let deficit = max(0, policy.targetCount - selected.count)
        let missing = missingContentBuckets().filter { deficit > 0 || !searchedCoverageBuckets.contains($0) }
        let coverage = missing.map { (Double($0) + 0.5) * policy.duration / Double(policy.targetCount) }
        let hasPeople = records.values.contains { $0.isSemanticallyVerified && $0.descriptor.peopleScore >= 0.08 }
        var focus: [Int: Double] = [:]
        var people: [Int: Double] = [:]
        for descriptor in selected where !isConfirmedCardTime(descriptor.time) {
            let bucket = coverageBucket(for: descriptor.time)
            let lowFocus = (descriptor.qualityEvidence?.subjectFocusScore ?? descriptor.qualityEvidence?.focusScore ?? 1) < 0.15
            if lowFocus && focusSearchesByBucket[bucket, default: 0] < 2 { focus[bucket] = descriptor.time }
            if hasPeople && descriptor.peopleScore < 0.08 && !searchedPersonBuckets.contains(bucket) {
                people[bucket] = descriptor.time
            }
        }
        let probePersonFree = !hasPeople && !didProbePersonFreeContent && !selected.isEmpty
        if probePersonFree {
            // One distributed probe is a chance to discover missed subjects, not
            // a rule requiring every landscape or diagram to contain a person.
            let probeCount = min(selected.count, max(3, policy.targetCount / 3))
            for index in 0..<probeCount {
                let position = probeCount == 1 ? 0 : index * (selected.count - 1) / (probeCount - 1)
                let descriptor = selected[position]
                let bucket = coverageBucket(for: descriptor.time)
                if !searchedPersonBuckets.contains(bucket) { people[bucket] = descriptor.time }
            }
        }
        let centres = coverage + focus.sorted { $0.key < $1.key }.map(\.value)
            + people.sorted { $0.key < $1.key }.map(\.value)
        // Preserve the maximum budget. If the last round is still short of K,
        // spend the remaining allowance; a full result only searches actual gaps
        // and untried soft improvements rather than unconditionally spending it.
        let desired = deficit * 3 + coverage.count * 2 + focus.count * 3 + people.count * 2
        let requestLimit = round > 0 && deficit > 0 ? remaining : min(remaining, max(12, desired))
        AutomaticFrameDiagnostics.write("recovery-plan round=\(round) selected=\(selected.count) deficit=\(deficit) missingContent=\(coverage.count) focus=\(focus.count) person=\(people.count) requestLimit=\(requestLimit)")
        return AutomaticRecoveryPlan(centres: centres, requestLimit: requestLimit,
            focusBuckets: Set(focus.keys), personBuckets: Set(people.keys), probesPersonFree: probePersonFree)
    }

    mutating func recordRecoveryAttempt(plan: AutomaticRecoveryPlan, requests: [AutomaticFrameTimeRequest]) {
        let submittedBuckets = Set(requests.map { coverageBucket(for: $0.time.seconds) })
        searchedCoverageBuckets.formUnion(submittedBuckets)
        searchedPersonBuckets.formUnion(plan.personBuckets.intersection(submittedBuckets))
        for bucket in plan.focusBuckets.intersection(submittedBuckets) { focusSearchesByBucket[bucket, default: 0] += 1 }
        didProbePersonFreeContent = didProbePersonFreeContent
            || (plan.probesPersonFree && plan.personBuckets.isSubset(of: submittedBuckets))
    }

}

struct AutomaticRecoveryPlan {
    var centres: [Double] = []
    var requestLimit = 0
    var focusBuckets = Set<Int>()
    var personBuckets = Set<Int>()
    var probesPersonFree = false
}

enum AutomaticFrameDiagnostics {
    private static let enabled = ProcessInfo.processInfo.environment["SHOTMAP_FRAME_DIAGNOSTICS"] == "1"
    static func write(_ message: @autoclosure () -> String) {
        if enabled { print("[AutomaticFrameV2] " + message()) }
    }
}

/// Developer-only, per-analysis measurements. Parent wall intervals include
/// child work; their totals must never be added together as pipeline duration.
/// The normal path neither reads a clock nor builds a diagnostic payload.
final class AutomaticFramePerformance: @unchecked Sendable {
    enum Stage: String {
        case discoveryDecode, detailedDecode, openingDecode, finalDecode, semanticAudit, semanticBatch
        case pixelMetrics, initialQuality, subjectQuality, finalQuality
        case personAndTextRegions, fastOCR, accurateOCR, fullTextCoverage, fullTextRegions, fullFastOCR, detailedAudit, previewJPEG, finalJPEG
        case verifiedSelection, semanticSelection, provisionalSelection, visualDuplicateFeature
    }
    enum Counter: String {
        case discoveryDecoded, finalDecoded, uniqueCandidates, semanticAudits, rawCacheEvictions, finalRawCacheHits
        case semanticQualitySkips, semanticReuses, fullQualityReuses, coverageAudits
        case visualDuplicateFeatures, visualDuplicateReplacements
        case detailedMainThreadAudits, detailedBackgroundAudits
        case detailedTextFailureFallbacks, detailedTextFallbackRejections
    }
    private struct Measurement { var seconds: Double = 0; var count = 0 }
    private let enabled: Bool
    private let started: Double?
    private let lock = NSLock()
    private var measurements: [Stage: Measurement] = [:]
    private var counters: [Counter: Int] = [:]

    init(enabled: Bool = ProcessInfo.processInfo.environment["SHOTMAP_FRAME_PERFORMANCE"] == "1") {
        self.enabled = enabled
        started = enabled ? ProcessInfo.processInfo.systemUptime : nil
    }

    func begin() -> Double? { enabled ? ProcessInfo.processInfo.systemUptime : nil }

    func finish(_ stage: Stage, since start: Double?, count: Int = 1) {
        guard let start else { return }
        let elapsed = max(0, ProcessInfo.processInfo.systemUptime - start)
        lock.lock()
        var value = measurements[stage] ?? Measurement()
        value.seconds += elapsed
        value.count += count
        measurements[stage] = value
        lock.unlock()
    }

    func measure<T>(_ stage: Stage, _ body: () throws -> T) rethrows -> T {
        let start = begin()
        defer { finish(stage, since: start) }
        return try body()
    }

    func increment(_ counter: Counter, by count: Int = 1) {
        guard enabled else { return }
        lock.lock()
        counters[counter, default: 0] += count
        lock.unlock()
    }

    func recordDetailedThread() {
        guard enabled else { return }
        increment(Thread.isMainThread ? .detailedMainThreadAudits : .detailedBackgroundAudits)
    }

    func emit() {
        guard let started else { return }
        let wall = max(0, ProcessInfo.processInfo.systemUptime - started)
        lock.lock()
        let stages = Dictionary(uniqueKeysWithValues: measurements.map { ($0.key.rawValue, ["seconds": $0.value.seconds, "count": Double($0.value.count)]) })
        let counts = Dictionary(uniqueKeysWithValues: counters.map { ($0.key.rawValue, $0.value) })
        lock.unlock()
        let payload: [String: Any] = ["wallSeconds": wall, "stages": stages, "counters": counts,
            "timingSemantics": "Nested wall and synchronous work overlap; do not sum stages."]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
           let text = String(data: data, encoding: .utf8) { print("[AutomaticFramePerformance] " + text) }
    }
}
