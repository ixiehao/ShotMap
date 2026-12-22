import Vision

/// Reviews only ambiguous pairs in the final, already audited shortlist.
/// Feature prints stay local to this analysis and never affect eligibility.
@available(macOS 14, *)
final class AutomaticVisualDuplicateReview {
    private let state: AutomaticFrameAnalysisState
    private let featureLimit = 24
    private var attempted = Set<Int>()
    private var features: [Int: VNFeaturePrintObservation] = [:]

    init(state: AutomaticFrameAnalysisState) {
        self.state = state
    }

    func confirmsDuplicate(_ left: FrameDescriptor, _ right: FrameDescriptor) -> Bool {
        // A local timing window and coarse resemblance protect reframings
        // that happen to look similar to Vision. Keep borderline matches.
        guard !Task.isCancelled, abs(left.time - right.time) <= 4,
              FrameSelection.hammingDistance(left.fingerprint, right.fingerprint) <= 16,
              FrameSelection.histogramDistance(left.histogram, right.histogram) <= 0.48,
              let leftFeature = feature(for: left.id), let rightFeature = feature(for: right.id)
        else { return false }

        var distance: Float = 0
        guard (try? leftFeature.computeDistance(&distance, to: rightFeature)) != nil else { return false }
        return distance.isFinite && distance <= 0.36
    }

    private func feature(for id: Int) -> VNFeaturePrintObservation? {
        if let cached = features[id] { return cached }
        guard !Task.isCancelled, attempted.count < featureLimit,
              let record = state.records[id], record.isExportVerified, let image = record.image,
              attempted.insert(id).inserted else { return nil }

        let request = VNGenerateImageFeaturePrintRequest()
        request.revision = VNGenerateImageFeaturePrintRequestRevision2
        let observation = state.performance.measure(.visualDuplicateFeature) {
            autoreleasepool { () -> VNFeaturePrintObservation? in
                let handler = VNImageRequestHandler(cgImage: image)
                guard (try? state.cancellation.perform([request], using: handler)) != nil else { return nil }
                return request.results?.first
            }
        }
        features[id] = observation
        if observation != nil { state.performance.increment(.visualDuplicateFeatures) }
        return observation
    }
}
