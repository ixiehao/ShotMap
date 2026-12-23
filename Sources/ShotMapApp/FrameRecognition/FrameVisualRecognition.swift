import AVFoundation
import CoreGraphics
import Foundation
import Vision

/// Reviews a single decoded frame. The pipeline owns the timeline, audit
/// budgets and commit of evidence. This service cannot seek or select frames.
enum FrameVisualRecognition {
    typealias TextReader = (VNRequestTextRecognitionLevel, CGRect) throws -> [AutomaticRecognizedTextLine]

    static func audit(
        _ original: AutomaticFrameRecord, duration: Double,
        cancellation: AutomaticVisionCancellation, performance: AutomaticFramePerformance
    ) throws -> AutomaticFrameRecord {
        try Task.checkCancellation()
        var record = original
        // A same-PTS candidate already audited once keeps its evidence. Images
        // rejected by the base gate cannot reach output and need no Vision work.
        if record.descriptor.personObservationState == .observed && record.descriptor.textObservationState == .observed {
            performance.increment(.semanticReuses)
            return record
        }
        guard record.descriptor.qualityEvidence?.state == .observed,
              record.descriptor.qualityEvidence?.rejection == nil else {
            performance.increment(.semanticQualitySkips)
            return record
        }
        let semanticStarted = performance.begin()
        defer { performance.finish(.semanticAudit, since: semanticStarted) }
        performance.increment(.semanticAudits)
        guard let image = record.image ?? record.encodedPreview.flatMap({ ImageCodec.cgImage(from: $0) }) else {
            record.descriptor.personObservationState = .failed
            record.descriptor.textObservationState = .failed
            return record
        }
        let faces = VNDetectFaceRectanglesRequest()
        let bodies = VNDetectHumanRectanglesRequest()
        bodies.upperBodyOnly = true
        let text = VNDetectTextRectanglesRequest()
        text.reportCharacterBoxes = false
        do {
            try performance.measure(.personAndTextRegions) { try cancellation.perform([faces, bodies, text], using: VNImageRequestHandler(cgImage: image, options: [:])) }
            record.descriptor.personObservationState = .observed
            record.descriptor.textObservationState = .observed
            let faceObservations = (faces.results ?? []).filter { $0.confidence >= 0.4 }
            let bodyObservations = (bodies.results ?? []).filter { $0.confidence >= 0.45 }
            // A large body rectangle includes background. Judge the principal
            // face first so a sharp wall cannot hide an out-of-focus face.
            let primaryFace = faceObservations.max { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }
            let primaryBody = bodyObservations.max { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }
            record.subjectRegions = primaryFace.map { [$0.boundingBox] } ?? primaryBody.map { [$0.boundingBox] } ?? []
            let faceArea = faceObservations.map { Float($0.boundingBox.width * $0.boundingBox.height) }.max() ?? 0
            let bodyArea = bodyObservations.map { Float($0.boundingBox.width * $0.boundingBox.height) }.max() ?? 0
            record.descriptor.faceScore = min(1, faceArea * 11)
            record.descriptor.bodyScore = min(1, bodyArea * 4)
            record.descriptor.faceCount = faceObservations.count
            record.descriptor.peopleScore = max(record.descriptor.faceScore, record.descriptor.bodyScore)
            if record.subjectRegions.isEmpty {
                // The original image at this PTS already has full-frame quality
                // evidence. No new ROI means no second grayscale/statistics pass.
                performance.increment(.fullQualityReuses)
            } else {
                record.descriptor.qualityEvidence = performance.measure(.subjectQuality) { FrameQualityAnalyzer.assess(image: image, subjectRegions: record.subjectRegions) }
            }
            let regions = (text.results ?? []).map(\.boundingBox)
            record.textRegions = regions
            var textScore = AutomaticTextCardEvidence.score(
                regions: regions, sparse: record.descriptor.qualityEvidence?.isSparseGraphic ?? false,
                hasSubject: !record.subjectRegions.isEmpty)
            // Keep OCR for title-card and credit contexts, even when the
            // region detector found nothing. In the middle of a textured shot
            // with no text signal, region detection is enough for this pass.
            let time = record.pts.seconds
            let boundaryContext = time < min(5, duration * 0.2) || time >= duration * 0.5
            let textLayout = record.descriptor.qualityEvidence
            let needsTextRead = boundaryContext || !regions.isEmpty
                || textLayout?.isSparseGraphic == true || (textLayout?.denseTextLayoutScore ?? 1) >= 0.4
            if record.subjectRegions.isEmpty && textScore < 0.65 && needsTextRead {
                let recognition = VNRecognizeTextRequest()
                recognition.recognitionLevel = .fast
                recognition.usesLanguageCorrection = false
                recognition.minimumTextHeight = 0.008
                try performance.measure(.fastOCR) { try cancellation.perform([recognition], using: VNImageRequestHandler(cgImage: image, options: [:])) }
                let observations = (recognition.results ?? []).filter { !$0.topCandidates(1).isEmpty }
                let recognized = observations.map(\.boundingBox)
                record.textRegions += recognized
                textScore = max(textScore, AutomaticTextCardEvidence.score(
                    regions: recognized, sparse: record.descriptor.qualityEvidence?.isSparseGraphic ?? false,
                    hasSubject: false))
                let paidLines = observations.compactMap { observation -> String? in
                    guard observation.boundingBox.midY > 0.22,
                          let candidate = observation.topCandidates(1).first, candidate.confidence >= 0.85 else { return nil }
                    return candidate.string
                }
                if AutomaticTextCardEvidence.hasProductionCreditPhrases(paidLines, hasSubject: false, layoutScore: textScore)
                    || AutomaticTextCardEvidence.hasExplicitFilmFundingSentence(paidLines) { textScore = max(textScore, 0.9) }
                record.openingLayoutCandidate = AutomaticOpeningOverlayEvidence.hasAlignedLowerLeftRows(image: image, regions: record.textRegions)
            }
            record.descriptor.textOverlayScore = textScore
            record.independentTextScore = max(record.independentTextScore, textScore)
            record.needsDetailedTextCheck = record.hasIndependentDetailedTextRisk
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            AutomaticFrameDiagnostics.write("semantic-failure pts=\(record.pts.seconds) error=\(error)")
            record.descriptor.personObservationState = .failed
            record.descriptor.textObservationState = .failed
        }
        return record
    }

    static func auditDetailedText(
        _ original: AutomaticFrameRecord, image: CGImage, forOpening: Bool,
        workflowContext: Bool, cancellation: AutomaticVisionCancellation,
        performance: AutomaticFramePerformance, textReader: TextReader?
    ) throws -> AutomaticFrameRecord {
        var record = original
        record.detailedTextChecked = false
        record.detailedTextCoveredFullFrame = false
        performance.recordDetailedThread()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        let hasSubject = record.descriptor.faceScore >= 0.05
        let sparse = record.descriptor.qualityEvidence?.isSparseGraphic ?? false
        func read(_ level: VNRequestTextRecognitionLevel, roi: CGRect) throws -> [AutomaticRecognizedTextLine] {
            // Internal dependency boundary also permits deterministic failures
            // without swizzling Vision or changing global compute preferences.
            if let textReader { return try textReader(level, roi) }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = level
            request.usesLanguageCorrection = false
            request.minimumTextHeight = 0.006
            request.regionOfInterest = roi
            try performance.measure(level == .accurate ? .accurateOCR : .fastOCR) {
                try cancellation.perform([request], using: handler)
            }
            return (request.results ?? []).compactMap { observation in
                guard let result = observation.topCandidates(1).first else { return nil }
                return AutomaticRecognizedTextLine(text: result.string, confidence: result.confidence,
                    region: AutomaticTextCardEvidence.fullImageRegion(observation.boundingBox, roi: roi))
            }
        }
        func textScore(_ lines: [AutomaticRecognizedTextLine]) -> Float {
            let regions = lines.map(\.region)
            var value = AutomaticTextCardEvidence.score(regions: regions, sparse: sparse, hasSubject: hasSubject)
            let central = lines.filter { $0.region.midY > 0.22 }
            if AutomaticTextCardEvidence.hasProductionCreditPhrases(central.map(\.text), hasSubject: hasSubject, layoutScore: value)
                || AutomaticTextCardEvidence.hasWorkflowCreditLayout(central, hasSubject: hasSubject, hasIndependentCardContext: workflowContext) {
                value = max(value, 0.9)
            }
            if forOpening && !hasSubject && AutomaticTextCardEvidence.hasExplicitFilmFundingSentence(
                lines.filter { $0.confidence >= 0.85 }.map(\.text)) { value = max(value, 0.9) }
            return value
        }
        var fullFastLines: [AutomaticRecognizedTextLine]?
        do {
            let started = performance.begin()
            let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
            let central = CGRect(x: 0.15, y: 0.35, width: 0.7, height: 0.3)
            let bounds = record.textRegions.reduce(CGRect.null) { $0.union($1) }
            let padded = bounds.isNull ? central : bounds.insetBy(dx: -0.05, dy: -0.12).intersection(unit)
            let roi: CGRect
            if forOpening { roi = CGRect(x: 0.03, y: 0.07, width: 0.55, height: 0.30) }
            else if hasSubject && record.descriptor.qualityEvidence?.denseTextLayout == true { roi = unit }
            else { roi = padded.width * padded.height <= 0.45 ? padded : central }
            var lines = try read(.accurate, roi: roi)
            var score = textScore(lines)
            var coveredFullFrame = roi == unit
            var fallbackROI: CGRect?
            // A local zero says nothing about text outside that region. Cover
            // the same image cheaply, then accurately read at most one bounded
            // region containing newly located text (or the independent centre).
            if !forOpening && score < 0.65 && !coveredFullFrame {
                let regions = VNDetectTextRectanglesRequest()
                regions.reportCharacterBoxes = false
                let fast = VNRecognizeTextRequest()
                fast.recognitionLevel = .fast
                fast.usesLanguageCorrection = false
                fast.minimumTextHeight = 0.006
                try performance.measure(.fullTextCoverage) {
                    try performance.measure(.fullTextRegions) { try cancellation.perform([regions], using: handler) }
                    try performance.measure(.fullFastOCR) { try cancellation.perform([fast], using: handler) }
                }
                let fullLines = (fast.results ?? []).compactMap { observation -> AutomaticRecognizedTextLine? in
                    guard let result = observation.topCandidates(1).first else { return nil }
                    return AutomaticRecognizedTextLine(text: result.string, confidence: result.confidence, region: observation.boundingBox)
                }
                fullFastLines = fullLines
                let fullRegions = (regions.results ?? []).map(\.boundingBox)
                score = max(score, textScore(fullLines), AutomaticTextCardEvidence.score(regions: fullRegions, sparse: sparse, hasSubject: hasSubject))
                coveredFullFrame = true
                let outside = (fullRegions + fullLines.map(\.region)).filter { region in
                    let area = region.width * region.height
                    let overlap = roi.intersection(region)
                    return area > 0 && (overlap.isNull || overlap.width * overlap.height < area * 0.8)
                }
                let newBounds = outside.reduce(CGRect.null) { $0.union($1) }
                let localized = newBounds.isNull ? central : newBounds.insetBy(dx: -0.035, dy: -0.05).intersection(unit)
                let alternate = localized.width * localized.height <= 0.45 ? localized : central
                if score < 0.65 && (alternate != roi || !outside.isEmpty) {
                    fallbackROI = alternate
                    let more = try read(.accurate, roi: alternate)
                    score = max(score, textScore(more))
                    lines += more
                }
                // Dense layout with no recognised text remains uncertain; do
                // not turn a detector miss into a trusted person-free boundary.
                if score == 0 && record.descriptor.qualityEvidence?.denseTextLayout == true { coveredFullFrame = false }
            }
            record.detailedTextChecked = score >= 0.65 || coveredFullFrame || forOpening
            record.detailedTextCoveredFullFrame = coveredFullFrame
            record.detailedTextObservedScore = score
            record.descriptor.textOverlayScore = max(record.descriptor.textOverlayScore, score)
            record.independentTextScore = max(record.independentTextScore, score)
            record.descriptor.textObservationState = .observed
            performance.finish(.detailedAudit, since: started)
            AutomaticFrameDiagnostics.write("detailed pts=\(record.pts.seconds) roi=\(roi) fallbackROI=\(String(describing: fallbackROI)) fullCoverage=\(coveredFullFrame) mainThread=\(Thread.isMainThread) boxes=\(lines.count) score=\(score)")
        } catch is CancellationError { throw CancellationError() }
        catch {
            record.descriptor.textObservationState = .failed
            record.detailedTextFailureFallbackUsed = true
            performance.increment(.detailedTextFailureFallbacks)
            // An unavailable precise OCR model must not erase positive credit
            // evidence obtainable by the cheaper model. Inspect the whole same
            // image once. A negative/failed fast read NEVER clears HD risk or
            // creates a trusted content boundary; only positive rejection is
            // accepted. Reuse an already observed full-frame fast read if the
            // later precise ROI request was the operation that failed.
            do {
                let lines = try cancellation.withActiveRequests([]) {
                    try fullFastLines ?? read(.fast, roi: CGRect(x: 0, y: 0, width: 1, height: 1))
                }
                let score = textScore(lines)
                if score >= 0.65 {
                    record.detailedTextChecked = true
                    record.detailedTextCoveredFullFrame = true
                    record.detailedTextObservedScore = score
                    record.descriptor.textOverlayScore = max(record.descriptor.textOverlayScore, score)
                    record.independentTextScore = max(record.independentTextScore, score)
                    record.descriptor.textObservationState = .observed
                    performance.increment(.detailedTextFallbackRejections)
                }
                AutomaticFrameDiagnostics.write("detailed-failure-fallback pts=\(record.pts.seconds) score=\(score) rejected=\(score >= 0.65)")
            } catch is CancellationError { throw CancellationError() }
            catch { AutomaticFrameDiagnostics.write("detailed-failure-fallback pts=\(record.pts.seconds) error=\(error)") }
        }
        return record
    }
}
