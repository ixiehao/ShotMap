import Foundation

enum FrameSelection {
    static func sceneRanges(in frames: [FrameDescriptor], threshold: Float = 0.22) -> [Range<Int>] {
        guard !frames.isEmpty else { return [] }
        var ranges: [Range<Int>] = []
        var start = 0

        for index in 1..<frames.count {
            let previous = frames[index - 1]
            let current = frames[index]
            let changedEnough = FrameVisualSimilarity.histogramDistance(previous.histogram, current.histogram) >= threshold
            let hasRoom = current.time - frames[start].time >= 0.7
            if changedEnough && hasRoom {
                ranges.append(start..<index)
                start = index
            }
        }
        ranges.append(start..<frames.count)
        return ranges
    }

    static func chooseFrames(
        from frames: [FrameDescriptor], count: Int,
        onDiversityReplacement: ((FrameDescriptor, FrameDescriptor, FrameDescriptor) -> Void)? = nil,
        // The final automatic sheet explicitly opts in. Other callers use
        // the earlier ranking for sampling plans or manual suggestions.
        spreadCrowdedMoments: Bool = false
    ) -> [FrameDescriptor] {
        guard count > 0, !frames.isEmpty else { return [] }
        let usablePool = frames.filter(\.isUsable)
        // A grid of black or excessively blurry cards is not a useful storyboard.
        // The analyzer turns this empty result into a clear user-facing error.
        guard !usablePool.isEmpty else { return [] }
        // Only a high-confidence text card is a hard rejection. Never make "no
        // detected person", a dark scene, or a sparse composition a hard rule:
        // Vision deliberately examines only a compact subset of a video, and an
        // absent signal is not proof of non-content. This keeps establishing shots
        // and action beats available while still removing real covers/warnings.
        // Quality exclusions are irreversible for this candidate. In particular,
        // an all-title clip must not restore its rejected pool just to fill tiles.
        // The score ranks frames that already passed the quality gate.
        // Prefer positive scores, but keep usable dark frames in reserve.
        let positiveQuality = usablePool.filter { $0.qualityScore > 0 }
        let pool = positiveQuality.isEmpty ? usablePool : positiveQuality
        let ranges = sceneRanges(in: pool)
        let sceneIndexByID = sceneIndexMap(ranges: ranges, frames: pool)

        // Pick representatives from stable shots first. This replaces the old
        // fixed time buckets: a weak intro, credit card, or empty landscape no
        // longer receives a tile solely because it occupies part of the runtime.
        var candidates: [FrameDescriptor] = []
        for range in ranges {
            let shot = Array(pool[range])
            guard !shot.isEmpty else { continue }
            let stable = stableCandidates(in: shot)
            candidates.append(contentsOf: stable.prefix(2))
        }

        // Preserve the useful narrative coverage of the V0.2.6 time buckets,
        // but use them as optional anchors rather than reserved slots. A weak
        // opening card is therefore available only as a last resort, while a
        // meaningful quiet or dark scene retains a route into the final sheet.
        candidates.append(contentsOf: temporalAnchors(in: pool, count: min(count * 2, pool.count)))
        candidates = uniqueCandidates(candidates)

        // Long, low-cut scenes need more than two options for a large grid. Add
        // the remaining video frames only as a candidate reservoir; the final
        // MMR pass below still rejects near-identical moments.
        if candidates.count < count * 2 {
            candidates.append(contentsOf: pool)
            candidates = uniqueCandidates(candidates)
        }

        let selected = selectStoryDiverse(
            from: candidates,
            sceneIndexByID: sceneIndexByID,
            count: count
        )
        let coverageAdjusted = improveTimelineCoverage(
            selected,
            candidates: candidates,
            count: count,
            sceneIndexByID: sceneIndexByID
        )
        let spread = spreadCrowdedMoments
            ? spreadingRepeatedMoments(coverageAdjusted, pool: pool, count: count)
            : coverageAdjusted
        // A very static clip can legitimately have few visually distinct frames.
        // Complete the requested grid without reintroducing unusable/title frames.
        var filled = spread.count < count
            ? spread + relaxedBucketFill(from: pool, current: spread, count: count)
            : spread
        if filled.count < count && usablePool.count > pool.count {
            filled += relaxedBucketFill(from: usablePool, current: filled, count: count)
        }
        var ids = Set<Int>()
        let distinctTimestamps = filled.filter { ids.insert($0.id).inserted }
        let diverse = improveVisualDiversity(Array(distinctTimestamps.prefix(count)), pool: pool, count: count,
            onReplacement: onDiversityReplacement)
        let chronological = preservingSubjectReveal(in: diverse, pool: pool, sceneIndexByID: sceneIndexByID)
            .sorted { $0.time < $1.time }
        if ranges.count == 1 {
            return coveringSingleShotEnd(chronological, pool: pool)
        }
        return chronological
    }

    /// A single shot can show different actions without crossing a scene cut.
    /// A tightly grouped closing pair can give one slot to a later clear pose.
    private static func coveringSingleShotEnd(_ selection: [FrameDescriptor], pool: [FrameDescriptor]) -> [FrameDescriptor] {
        guard selection.count >= 3, let first = pool.first, let tail = pool.last,
              let last = selection.last else { return selection }
        let prior = selection[selection.count - 2]
        let interval = (tail.time - first.time) / Double(selection.count)
        guard last.time - prior.time < interval * 0.5, tail.time - last.time >= interval * 0.8,
              tail.qualityScore >= last.qualityScore * 0.92,
              (observedReadability(tail) ?? 0) >= max(0.50, (observedReadability(last) ?? 0) * 0.90)
        else { return selection }
        return Array(selection.dropLast()) + [tail]
    }

    /// A clear object and the subsequent face reveal can both tell the story
    /// even when their colour distribution stays similar. Give the earlier
    /// beat a slot only when another shot already has a second representative.
    private static func preservingSubjectReveal(
        in selection: [FrameDescriptor], pool: [FrameDescriptor], sceneIndexByID: [Int: Int]
    ) -> [FrameDescriptor] {
        let groups = Dictionary(grouping: selection.indices.compactMap { index in
            sceneIndexByID[selection[index].id].map { (scene: $0, index: index) }
        }, by: \.scene)
        let spareIndices = groups.values.compactMap { group in
            group.count > 1 ? group.min { selection[$0.index].qualityScore < selection[$1.index].qualityScore }?.index : nil
        }
        guard let spare = spareIndices.min(by: {
            let left = selection[$0], right = selection[$1]
            if left.qualityScore != right.qualityScore { return left.qualityScore < right.qualityScore }
            return left.time > right.time
        }) else { return selection }
        let kept = selection.enumerated().filter { $0.offset != spare }.map(\.element)
        for reveal in kept where reveal.faceScore >= 0.50 && (reveal.qualityEvidence?.subjectDetailScore ?? 0) >= 0.25 {
            guard let scene = sceneIndexByID[reveal.id],
                  kept.filter({ sceneIndexByID[$0.id] == scene }).count == 1 else { continue }
            let earlier = pool.filter { frame in
                let gap = reveal.time - frame.time
                return sceneIndexByID[frame.id] == scene && gap >= 0.7 && gap <= 4
                    && frame.personObservationState == .observed && frame.faceScore < 0.08
                    && (frame.qualityEvidence?.focusScore ?? 0) >= 0.42
                    && FrameVisualSimilarity.lookDistance(frame, reveal) >= 0.10
                    && !kept.contains(where: { isVisualDuplicate(frame, $0, strict: true) })
            }.max { $0.qualityScore < $1.qualityScore }
            if let earlier {
                var improved = selection
                improved[spare] = earlier
                return improved
            }
        }
        return selection
    }

    static func evenlySpaced(_ frames: [FrameDescriptor], count: Int) -> [FrameDescriptor] {
        guard count > 0 else { return [] }
        guard frames.count > count else { return frames }
        if count == 1 {
            return [frames[frames.count / 2]]
        }
        return (0..<count).map { slot in
            let position = Double(slot) * Double(frames.count - 1) / Double(count - 1)
            return frames[Int(position.rounded())]
        }
    }

    private static func isVisualDuplicate(_ lhs: FrameDescriptor, _ rhs: FrameDescriptor, strict: Bool) -> Bool {
        if abs(lhs.time - rhs.time) < (strict ? 0.35 : 0.08) { return true }
        let hamming = FrameVisualSimilarity.hammingDistance(lhs.fingerprint, rhs.fingerprint)
        if hamming < (strict ? 7 : 3) { return true }
        guard hamming < (strict ? 18 : 8) else { return false }
        let histDistance = FrameVisualSimilarity.histogramDistance(lhs.histogram, rhs.histogram)
        // Average hashes alone can miss same-stage frames with small motion. Combine
        // them with histogram distance for a less brittle near-duplicate signal.
        return histDistance < (strict ? 0.035 : 0.012)
    }

    private static func sceneIndexMap(
        ranges: [Range<Int>],
        frames: [FrameDescriptor]
    ) -> [Int: Int] {
        var output: [Int: Int] = [:]
        for (scene, range) in ranges.enumerated() {
            for frame in frames[range] { output[frame.id] = scene }
        }
        return output
    }

    private static func stableCandidates(in shot: [FrameDescriptor]) -> [FrameDescriptor] {
        guard shot.count > 2 else { return shot.sorted { $0.qualityScore > $1.qualityScore } }
        // Boundary samples frequently land on edits. Retain the entire shot when
        // it is short, otherwise prefer its interior while leaving a fallback.
        let inset = shot.count >= 5 ? 1 : 0
        let interior = Array(shot.dropFirst(inset).dropLast(inset))
        return interior.sorted { $0.qualityScore > $1.qualityScore }
    }

    private static func uniqueCandidates(_ candidates: [FrameDescriptor]) -> [FrameDescriptor] {
        var output: [FrameDescriptor] = []
        for candidate in candidates.sorted(by: { $0.qualityScore > $1.qualityScore }) {
            guard !output.contains(where: { $0.id == candidate.id }) else { continue }
            if !output.contains(where: { isVisualDuplicate($0, candidate, strict: true) }) {
                output.append(candidate)
            }
        }
        return output
    }

    private static func temporalAnchors(in pool: [FrameDescriptor], count: Int) -> [FrameDescriptor] {
        guard count > 0, let first = pool.first, let last = pool.last else { return [] }
        let span = max(0.001, last.time - first.time)

        return (0..<count).compactMap { bucket in
            let lower = first.time + span * Double(bucket) / Double(count)
            let upper = first.time + span * Double(bucket + 1) / Double(count)
            return pool
                .filter { $0.time >= lower && ($0.time < upper || bucket == count - 1) }
                .max { $0.qualityScore < $1.qualityScore }
        }
    }

    /// The first pass deliberately favors quality and visual novelty. If that
    /// produces a cluster of similarly timed frames, replace only the redundant
    /// member with a sufficiently good temporal anchor. This restores story
    /// coverage without returning to mandatory, low-quality time buckets.
    static func improveTimelineCoverage(
        _ selected: [FrameDescriptor],
        candidates: [FrameDescriptor],
        count: Int,
        sceneIndexByID: [Int: Int] = [:]
    ) -> [FrameDescriptor] {
        guard selected.count > 1, count > 1 else { return selected }
        let orderedCandidates = candidates.sorted { $0.time < $1.time }
        guard let first = orderedCandidates.first, let last = orderedCandidates.last else { return selected }

        let desiredGap = max(0.001, (last.time - first.time) / Double(count))
        let qualityCeiling = max(0.001, candidates.map(\.qualityScore).max() ?? 0.001)
        var output = selected

        for anchor in temporalAnchors(in: orderedCandidates, count: count) {
            guard anchor.isUsable, !output.contains(where: { $0.id == anchor.id }) else { continue }

            let crowded = output.enumerated().compactMap { index, frame -> (index: Int, gap: Double)? in
                let nearestGap = output.enumerated()
                    .filter { $0.offset != index }
                    .map { abs(frame.time - $0.element.time) }
                    .min() ?? .infinity
                return nearestGap < desiredGap * 0.75 ? (index, nearestGap) : nil
            }
            let replacements = crowded.sorted(by: { lhs, rhs in
                if lhs.gap == rhs.gap {
                    return output[lhs.index].qualityScore < output[rhs.index].qualityScore
                }
                return lhs.gap < rhs.gap
            })
            for replacement in replacements {
                let original = output[replacement.index]
                // A well-exposed, readable establishing shot can score below
                // 70% of the best close-up and still improve a weak crowded
                // sample. Use direct observed evidence for that relative route;
                // legacy/manual descriptors retain the established threshold.
                let improvesObservedQuality: Bool
                if let anchorDetail = observedReadability(anchor),
                   let originalDetail = observedReadability(original) {
                    improvesObservedQuality = anchor.qualityScore >= original.qualityScore
                        && anchorDetail >= originalDetail
                } else {
                    improvesObservedQuality = false
                }
                guard anchor.qualityScore >= qualityCeiling * 0.70 || improvesObservedQuality else { continue }
                // Temporal spacing must not cost a distinct visual scene its
                // only representative. Swapping within the same scene stays valid.
                if let originalScene = sceneIndexByID[original.id], let anchorScene = sceneIndexByID[anchor.id],
                   originalScene != anchorScene,
                   output.filter({ sceneIndexByID[$0.id] == originalScene }).count == 1,
                   output.contains(where: { $0.id != original.id && sceneIndexByID[$0.id] == anchorScene }) {
                    continue
                }
                var comparison = output
                comparison.remove(at: replacement.index)
                guard !comparison.contains(where: { isVisualDuplicate(anchor, $0, strict: true) }) else { continue }
                let anchorGap = comparison.map { abs(anchor.time - $0.time) }.min() ?? .infinity
                guard anchorGap > replacement.gap else { continue }
                output[replacement.index] = anchor
                break
            }
        }
        return output
    }

    private static func observedReadability(_ frame: FrameDescriptor) -> Float? {
        guard let evidence = frame.qualityEvidence, evidence.state == .observed,
              evidence.rejection == nil else { return nil }
        return min(1, max(0, evidence.subjectDetailScore ?? evidence.focusScore))
    }

    /// Spread the final sheet across the verified samples from a long video.
    /// Prefer readable frames without rewarding extreme quality scores.
    static func chooseLongVideoFrames(
        from verified: [FrameDescriptor], duration: Double, count: Int
    ) -> [FrameDescriptor]? {
        guard count > 0, verified.count >= count else { return nil }
        let qualityScores = verified.map(\.qualityScore).sorted()
        let upperQuality = max(0.001, qualityScores[qualityScores.count * 3 / 4])
        let slot = duration / Double(count)
        var remaining = verified.sorted { $0.time < $1.time }
        var selected: [FrameDescriptor] = []

        func score(_ frame: FrameDescriptor) -> Float {
            let detail = frame.qualityEvidence?.subjectDetailScore ?? frame.qualityEvidence?.focusScore ?? 0
            let quality = 0.5 * min(1, max(0, frame.qualityScore) / upperQuality) + 0.5 * min(1, max(0, detail))
            guard !selected.isEmpty else { return quality }
            let gap = selected.map { abs($0.time - frame.time) }.min() ?? 0
            let novelty = selected.map { FrameVisualSimilarity.lookDistance($0, frame) }.min() ?? 0
            return 0.48 * quality + 0.40 * Float(min(1, gap / slot)) + 0.12 * novelty
        }

        while selected.count < count {
            let eligible = remaining.indices.filter { index in
                let frame = remaining[index]
                return selected.allSatisfy {
                    abs($0.time - frame.time) >= slot * 0.22
                        && (FrameVisualSimilarity.histogramDistance($0.histogram, frame.histogram) >= 0.035
                            || FrameVisualSimilarity.hammingDistance($0.fingerprint, frame.fingerprint) >= 7)
                }
            }
            let options = eligible.isEmpty ? Array(remaining.indices) : eligible
            guard let winner = options.map({ (index: $0, score: score(remaining[$0])) }).max(by: {
                if $0.score != $1.score { return $0.score < $1.score }
                return $0.index > $1.index
            }) else { return nil }
            selected.append(remaining.remove(at: winner.index))
        }
        return selected.sorted { $0.time < $1.time }
    }

    /// A distant shot can share a coarse fingerprint with a kept frame even
    /// when their tone distributions disagree. Spend at most one tightly
    /// clustered slot on such a shot. The caller supplies export-ready images.
    static func longVideoCoverageReplacement(
        in selection: [FrameDescriptor], from pool: [FrameDescriptor], duration: Double
    ) -> (index: Int, frame: FrameDescriptor)? {
        guard duration >= 600, selection.count > 3, !pool.isEmpty else { return nil }
        let slot = duration / Double(selection.count)
        let crowded = selection.indices.filter { index in
            selection.indices.contains { other in
                other != index && abs(selection[other].time - selection[index].time) < slot * 0.20
            }
        }
        guard let index = crowded.min(by: { selection[$0].qualityScore < selection[$1].qualityScore }),
              let readability = observedReadability(selection[index]) else { return nil }
        let kept = selection.enumerated().filter { $0.offset != index }.map(\.element)
        let occupied = Set(selection.map(\.id))
        let quality = selection.map(\.qualityScore).sorted()
        let floor = max(selection[index].qualityScore * 0.70, quality[quality.count / 2] * 0.55)
        let readabilityFloor = max(0.40, readability * 0.85)
        var best: (frame: FrameDescriptor, rank: (Float, Float, Double, Double))?
        for candidate in pool where !occupied.contains(candidate.id)
            && candidate.isUsable && candidate.qualityScore >= floor {
            guard let detail = observedReadability(candidate), detail >= readabilityFloor,
                  let gap = kept.map({ abs($0.time - candidate.time) }).min(),
                  gap >= slot * 0.20 else { continue }
            let matches = kept.filter { isVisualDuplicate(candidate, $0, strict: true) }
            guard !matches.isEmpty, matches.allSatisfy({
                abs($0.time - candidate.time) >= slot
                    && FrameVisualSimilarity.hammingDistance($0.fingerprint, candidate.fingerprint) >= 3
                    && FrameVisualSimilarity.histogramDistance($0.histogram, candidate.histogram) >= 0.10
            }) else { continue }
            let rank = (detail, candidate.qualityScore, gap, -candidate.time)
            if best.map({ rank > $0.rank }) ?? true { best = (candidate, rank) }
        }
        return best.map { (index, $0.frame) }
    }

    /// One slot describes one moment, so two slots on nearly the same instant
    /// waste one of them however different those frames look. Sparse sampling
    /// also makes detected scene cuts land about a second apart inside a single
    /// continuous action, which is why the scene guards above cannot repair such
    /// a pair: the redundant frame is often the only member of its "scene".
    /// This pass therefore spends a genuinely repeated moment on good frames
    /// from an uncovered stretch of the clip, and stops as soon as the sheet no
    /// longer repeats itself. It never removes a moment the sheet still needs:
    /// the removed frame already sits within a third of a slot of a kept one.
    static func spreadingRepeatedMoments(
        _ selection: [FrameDescriptor],
        pool: [FrameDescriptor],
        count: Int
    ) -> [FrameDescriptor] {
        guard count > 3, selection.count == count, pool.count > selection.count else { return selection }
        let first = pool.map(\.time).min() ?? 0
        let last = pool.map(\.time).max() ?? first
        let desiredGap = max(0.001, (last - first) / Double(count))
        // A single unusually bright or text-heavy frame sets the sheet maximum
        // far above every ordinary frame, and a bar taken from that outlier is
        // never met. The median describes what this clip actually looks like, so
        // the newcomer is judged against it and against the frame it displaces.
        let sortedQuality = selection.map(\.qualityScore).sorted()
        let medianQuality = max(0.001, sortedQuality[sortedQuality.count / 2])
        var output = selection

        func nearestGaps() -> [Double] {
            output.indices.map { index in
                let time = output[index].time
                return output.enumerated().filter { $0.offset != index }
                    .map { abs(time - $0.element.time) }.min() ?? .infinity
            }
        }

        // One repair is enough for a small sheet: every slot already carries a
        // moment there, so a second swap mostly trades one moment for another.
        // A large sheet describes a long runtime, where several sections can be
        // missing at once.
        let repairLimit = count <= 9 ? 1 : max(1, count / 4)
        for _ in 0..<repairLimit {
            let gaps = nearestGaps()
            // Among equally repeated moments, the weaker frame is the one whose
            // slot is worth spending elsewhere.
            guard let victimIndex = gaps.indices.min(by: { lhs, rhs in
                    if gaps[lhs] != gaps[rhs] { return gaps[lhs] < gaps[rhs] }
                    return output[lhs].qualityScore < output[rhs].qualityScore
                  }),
                  gaps[victimIndex] < desiredGap * 0.35 else { break }
            let victimGap = gaps[victimIndex]
            let kept = output.enumerated().filter { $0.offset != victimIndex }.map(\.element)
            let occupied = Set(output.map(\.id))
            // A frame almost on top of another is worth replacing with a merely
            // adequate one; a slot that is only mildly crowded is not.
            let floor = max(output[victimIndex].qualityScore * 0.70,
                medianQuality * (victimGap < desiredGap * 0.2 ? 0.55 : 0.70))
            // The swap has to buy real coverage instead of shuffling two
            // crowded slots, so the newcomer must clear both bars.
            let requiredDistance = max(victimGap * 1.5, desiredGap * 0.5)
            var best: (frame: FrameDescriptor, score: Float)?
            for candidate in pool where !occupied.contains(candidate.id)
                && candidate.isUsable && candidate.qualityScore >= floor {
                let distance = kept.map { abs(candidate.time - $0.time) }.min() ?? .infinity
                guard distance >= requiredDistance else { continue }
                let novelty = kept.map { FrameVisualSimilarity.lookDistance(candidate, $0) }.min() ?? 1
                let score = Float(min(1, distance / desiredGap)) * 0.55
                    + min(1, candidate.qualityScore / max(0.001, output[victimIndex].qualityScore)) * 0.30
                    + novelty * 0.15
                if best == nil || score > best!.score
                    || (score == best!.score && candidate.time < best!.frame.time) {
                    best = (candidate, score)
                }
            }
            guard let best else { break }
            output[victimIndex] = best.frame
        }
        return output.sorted { $0.time < $1.time }
    }

    /// A bright flash/pan can change its histogram while retaining the same
    /// composition. This is a soft, local duplicate signal, never an eligibility
    /// gate. It is applied only when an audited replacement actually exists.
    private static func isLocalNearDuplicate(_ lhs: FrameDescriptor, _ rhs: FrameDescriptor) -> Bool {
        if isVisualDuplicate(lhs, rhs, strict: true) { return true }
        guard lhs.qualityEvidence?.state == .observed, rhs.qualityEvidence?.state == .observed,
              abs(lhs.time - rhs.time) <= 2 else { return false }
        return FrameVisualSimilarity.hammingDistance(lhs.fingerprint, rhs.fingerprint) <= 10
            && FrameVisualSimilarity.histogramDistance(lhs.histogram, rhs.histogram) <= 0.30
    }

    static func improveVisualDiversity(
        _ selected: [FrameDescriptor], pool: [FrameDescriptor], count: Int,
        reviewDuplicate: ((FrameDescriptor, FrameDescriptor) -> Bool)? = nil,
        onReplacement: ((FrameDescriptor, FrameDescriptor, FrameDescriptor) -> Void)? = nil
    ) -> [FrameDescriptor] {
        guard selected.count == count, pool.count > count,
              selected.contains(where: { $0.qualityEvidence?.state == .observed }) else { return selected }
        var result = selected
        let first = pool.map(\.time).min() ?? 0
        let span = max(1, (pool.map(\.time).max() ?? first) - first)
        let desiredGap = span / Double(max(1, count))
        for _ in 0..<min(count, 8) {
            var duplicatePairs: [(Int, Int)] = []
            for left in result.indices {
                for right in result.indices where right > left {
                    let knownDuplicate = isLocalNearDuplicate(result[left], result[right])
                    let duplicate = reviewDuplicate.map { !knownDuplicate && $0(result[left], result[right]) } ?? knownDuplicate
                    if duplicate { duplicatePairs.append((left, right)) }
                }
            }
            guard !duplicatePairs.isEmpty else { break }
            var replaced = false
            for (left, right) in duplicatePairs {
                let weaker = result[left].qualityScore < result[right].qualityScore ? left : right
                let original = result[weaker]
                let others = result.enumerated().filter { $0.offset != weaker }.map(\.element)
                let occupied = Set(result.map(\.id))
                let alternatives = pool.filter { candidate in
                    !occupied.contains(candidate.id) && candidate.qualityScore >= original.qualityScore * 0.70
                        && !others.contains(where: { isLocalNearDuplicate(candidate, $0) })
                }
                func utility(_ frame: FrameDescriptor) -> Float {
                    frame.qualityScore - Float(min(1, abs(frame.time - original.time) / max(1, desiredGap))) * 0.12
                }
                let replacement: FrameDescriptor?
                if let reviewDuplicate {
                    // Start with the strongest viable alternate, so the
                    // optional feature budget is not spent on poor candidates.
                    replacement = alternatives.sorted { utility($0) > utility($1) }.first { candidate in
                        !others.contains { reviewDuplicate(candidate, $0) }
                    }
                } else {
                    replacement = alternatives.max { utility($0) < utility($1) }
                }
                if let replacement {
                    onReplacement?(original, result[weaker == left ? right : left], replacement)
                    result[weaker] = replacement
                    replaced = true
                    break
                }
            }
            if !replaced { break }
        }
        return result
    }

    static func selectStoryDiverse(
        from candidates: [FrameDescriptor],
        sceneIndexByID: [Int: Int],
        count: Int
    ) -> [FrameDescriptor] {
        guard count > 0 else { return [] }
        let maxQuality = max(0.001, candidates.map(\.qualityScore).max() ?? 0.001)
        var remaining = candidates.map { DiversityCandidate(frame: $0, quality: $0.qualityScore / maxQuality) }
        var selected: [FrameDescriptor] = []
        var sceneUseCount: [Int: Int] = [:]

        while selected.count < count, !remaining.isEmpty {
            // Every visual scene gets its turn before a scene already on the
            // sheet earns a second slot. A brighter crop or exposure variant of
            // a selected shot must never displace a scene that is still missing.
            let unrepresented = remaining.filter { candidate in
                guard let scene = sceneIndexByID[candidate.frame.id] else { return true }
                return sceneUseCount[scene, default: 0] == 0
            }
            let eligible = unrepresented.isEmpty ? remaining : unrepresented
            // Novelty is the minimum distance to the selected set. Updating
            // that minimum once per winner avoids re-measuring every previous
            // winner inside every comparator, without changing the score.
            let winner = eligible.max { lhs, rhs in
                selectionUtility(lhs, hasSelection: !selected.isEmpty, sceneIndexByID: sceneIndexByID, sceneUseCount: sceneUseCount)
                    < selectionUtility(rhs, hasSelection: !selected.isEmpty, sceneIndexByID: sceneIndexByID, sceneUseCount: sceneUseCount)
            }!.frame
            selected.append(winner)
            if let scene = sceneIndexByID[winner.id] { sceneUseCount[scene, default: 0] += 1 }
            remaining.removeAll { $0.frame.id == winner.id || isVisualDuplicate($0.frame, winner, strict: true) }
            guard selected.count < count else { break }
            for index in remaining.indices {
                let frame = remaining[index].frame
                remaining[index].novelty = min(remaining[index].novelty, FrameVisualSimilarity.lookDistance(frame, winner))
            }
        }
        return selected
    }

    private struct DiversityCandidate {
        let frame: FrameDescriptor
        let quality: Float
        var novelty: Float = 1
    }

    private static func selectionUtility(
        _ candidate: DiversityCandidate,
        hasSelection: Bool,
        sceneIndexByID: [Int: Int],
        sceneUseCount: [Int: Int]
    ) -> Float {
        guard hasSelection else { return candidate.quality }
        let sameScenePenalty: Float
        if let scene = sceneIndexByID[candidate.frame.id] {
            switch sceneUseCount[scene, default: 0] {
            case 0: sameScenePenalty = 0
            // Repeating a scene already on the sheet must clearly beat the
            // best frame of a scene that is still missing; otherwise distinct
            // shots such as a brief dark establishing scene lose their slot to
            // a second close-up from a high-scoring person scene.
            case 1: sameScenePenalty = 0.24
            default: sameScenePenalty = 0.40
            }
        } else {
            sameScenePenalty = 0
        }
        // Novelty describes a different look, not content worth showing, so it
        // is damped for very low quality frames instead of ranking them highly.
        let contentConfidence = min(1, max(0, candidate.frame.qualityScore) / 0.15)
        return candidate.quality * 0.72 + candidate.novelty * 0.48 * contentConfidence - sameScenePenalty
    }

    private static func relaxedBucketFill(
        from pool: [FrameDescriptor],
        current: [FrameDescriptor],
        count: Int
    ) -> [FrameDescriptor] {
        guard let first = pool.first, let last = pool.last else { return [] }
        let span = max(0.001, last.time - first.time)
        var output: [FrameDescriptor] = []
        var occupied = current

        for bucket in 0..<count where occupied.count < count {
            let lower = first.time + span * Double(bucket) / Double(count)
            let upper = first.time + span * Double(bucket + 1) / Double(count)
            let candidates = pool
                .filter { $0.time >= lower && ($0.time < upper || bucket == count - 1) }
                .sorted { $0.qualityScore > $1.qualityScore }
            if let choice = candidates.first(where: { candidate in
                !occupied.contains(where: { isVisualDuplicate($0, candidate, strict: false) })
            }) {
                if !occupied.contains(where: { $0.id == choice.id }) {
                    output.append(choice)
                    occupied.append(choice)
                }
            }
        }

        // A bucket with only duplicates must not take a slot before another
        // bucket's distinct content. Search the complete pool first.
        for candidate in pool.sorted(by: { $0.qualityScore > $1.qualityScore }) where occupied.count < count {
            if !occupied.contains(where: { isVisualDuplicate($0, candidate, strict: false) }) {
                output.append(candidate)
                occupied.append(candidate)
            }
        }
        // Static clips still need all their unique PTS. Only relax visual
        // similarity after all genuinely different alternatives are exhausted.
        var remaining = pool.filter { candidate in !occupied.contains(where: { $0.id == candidate.id }) }
        while occupied.count < count, !remaining.isEmpty {
            // Once visual alternatives are exhausted, spread the remaining
            // distinct timestamps instead of taking many adjacent copies of
            // whichever static scene happens to be marginally sharper.
            let winner = remaining.max { lhs, rhs in
                let leftGap = occupied.map { abs($0.time - lhs.time) }.min() ?? .infinity
                let rightGap = occupied.map { abs($0.time - rhs.time) }.min() ?? .infinity
                if leftGap != rightGap { return leftGap < rightGap }
                if lhs.qualityScore != rhs.qualityScore { return lhs.qualityScore < rhs.qualityScore }
                return lhs.time > rhs.time
            }!
            output.append(winner)
            occupied.append(winner)
            remaining.removeAll { $0.id == winner.id }
        }
        return output
    }
}
