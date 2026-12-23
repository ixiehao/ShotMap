import CoreGraphics
import Foundation

struct AutomaticRecognizedTextLine {
    let text: String
    let confidence: Float
    let region: CGRect
}

enum AutomaticTextCardEvidence {
    static func fullImageRegion(_ region: CGRect, roi: CGRect) -> CGRect {
        CGRect(x: roi.minX + region.minX * roi.width, y: roi.minY + region.minY * roi.height,
               width: region.width * roi.width, height: region.height * roi.height)
    }

    /// Production roles are corroborating semantics, not single-word keyword
    /// bans. Normal bottom subtitles are excluded by the caller, and a credible
    /// on-screen person protects ordinary dialogue. No movie or crew names are
    /// encoded in this local rule.
    static func hasProductionCreditPhrases(_ lines: [String], hasSubject: Bool, layoutScore: Float) -> Bool {
        guard !hasSubject, !lines.isEmpty, layoutScore >= 0.04 else { return false }
        let text = lines.joined(separator: " ").lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
        let compact = text.filter { !$0.isWhitespace && $0.isLetter }
        let strongPhrases = ["directedby", "writtenanddirected", "writtenby", "producedby", "directorofphotography",
            "musicandsound", "visualeffectsby",
            "directeurdelaphotographie", "realisepar", "direcciondefotografia", "dirigidopor",
            "withsupportfrom", "supportedby", "withthesupportof", "fundedby", "filmfund"]
        if lines.count >= 2 && strongPhrases.contains(where: compact.contains) { return true }
        if layoutScore >= 0.1 && compact.contains("vfx") && (compact.contains("allcg") || compact.contains("created")) { return true }
        let roleSets = [
            ["lighting", "animation", "compositing", "rendering", "editing", "sound", "music", "camera", "casting", "costume", "crew", "supervisor"],
            ["导演", "编剧", "摄影", "剪辑", "制片", "配乐", "出品"],
            ["監督", "脚本", "撮影", "編集", "制作", "音楽"],
            ["감독", "각본", "촬영", "편집", "제작", "음악"],
            ["режиссер", "оператор", "сценарий", "монтаж", "продюсер", "музыка"],
            ["realisation", "photographie", "montage", "production", "musique"],
            ["direccion", "fotografia", "montaje", "produccion", "musica"]
        ]
        return lines.count >= 2 && roleSets.contains { roles in roles.filter { compact.contains($0) }.count >= 2 }
    }

    /// A complete production/funding relation, never a bare director, fund,
    /// support, or institution keyword. Real subtitles may use those words too.
    static func hasExplicitFilmFundingSentence(_ lines: [String]) -> Bool {
        let text = lines.joined(separator: " ").lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
        let compact = text.filter { !$0.isWhitespace && $0.isLetter }
        let phrases = ["thisfilmissupportedby", "thisfilmwassupportedby", "thisfilmwasfundedby",
            "thisfilmismadepossibleby", "thisfilmwasmadepossibleby", "thisproductionissupportedby",
            "cefilmestrealiseaveclesoutiende", "cefilmaetefinancepar", "estapeliculafuefinanciadapor"]
        return phrases.contains { compact.hasPrefix($0) }
    }

    /// A workflow heading over several narrower centred lines is production
    /// evidence only inside independently observed card context. A tutorial
    /// mentioning software pipelines in isolation is not a credit card.
    static func hasWorkflowCreditLayout(_ lines: [AutomaticRecognizedTextLine], hasSubject: Bool,
                                        hasIndependentCardContext: Bool) -> Bool {
        guard !hasSubject, hasIndependentCardContext, lines.count >= 3 else { return false }
        for heading in lines where heading.confidence >= 0.75 {
            let compact = heading.text.lowercased().filter { $0.isLetter }
            guard compact.contains("studiopipeline") && (compact.contains("development") || compact.contains("scripting")) else { continue }
            let below = lines.filter { $0.confidence >= 0.75 && $0.region.maxY < heading.region.minY
                && abs($0.region.midX - heading.region.midX) < 0.08
                && $0.region.width <= heading.region.width * 0.7 && $0.region.midY > 0.22 }
            if below.count >= 2 { return true }
        }
        return false
    }

    static func lineCount(_ regions: [CGRect]) -> Int {
        var baselines: [CGFloat] = []
        for region in regions.sorted(by: { $0.midY < $1.midY }) where region.midY > 0.22 && region.midY < 0.92 {
            if !baselines.contains(where: { abs($0 - region.midY) <= max(0.015, region.height * 0.6) }) {
                baselines.append(region.midY)
            }
        }
        return baselines.count
    }

    /// Normal bottom subtitles and corner watermarks do not define a title card.
    /// Sparse cards need less text evidence than a detailed cinematic frame.
    static func score(regions: [CGRect], sparse: Bool, hasSubject: Bool) -> Float {
        let content = regions.filter { $0.midY > 0.22 && $0.midY < 0.92 && $0.width > 0.08 }
        let area = content.reduce(CGFloat.zero) { $0 + $1.width * $1.height }
        // A face on a poster does not immunize an overwhelmingly textual card.
        // Ordinary subtitles are outside this central region and stay eligible.
        if content.count >= 6 && area >= 0.38 { return 0.95 }
        let broadText = content.contains { $0.width >= 0.28 && $0.height >= 0.04 }
        if sparse && !hasSubject && (broadText || area >= 0.025 || content.count >= 2) { return 0.9 }
        if !hasSubject && ((content.count >= 3 && area >= 0.075) || (content.count >= 6 && area >= 0.06)) { return 0.85 }
        if !hasSubject {
            // A small role above a larger aligned name is a common credit/title
            // layout even when text occupies only 2–4% of a detailed backdrop.
            for upper in content {
                for lower in content where upper.minY > lower.maxY {
                    let gap = upper.minY - lower.maxY
                    let aligned = abs(upper.minX - lower.minX) < 0.035 || abs(upper.midX - lower.midX) < 0.035
                    if aligned && gap < 0.14 && lower.width > 0.25
                        && lower.height > upper.height * 1.45 && lower.height >= 0.045 { return 0.85 }
                }
            }
        }
        return min(0.6, Float(area * 2 + CGFloat(content.count) * 0.035))
    }
}

/// Low-cost evidence for a narrowly scheduled opening review. Existing OCR
/// fragments provide location; separated, aligned high-frequency row bands
/// confirm layout without interpreting low-confidence recognition as words.
enum AutomaticOpeningOverlayEvidence {
    static func hasAlignedLowerLeftRows(image: CGImage, regions: [CGRect]) -> Bool {
        let fragments = regions.filter { $0.minX < 0.35 && $0.maxX < 0.60 && $0.midY > 0.10
            && $0.midY < 0.35 && $0.height < 0.18 && $0.width < 0.50 }
        guard fragments.count >= 2 else { return false }
        let bounds = fragments.reduce(CGRect.null) { $0.union($1) }
        guard bounds.minX < 0.18, bounds.width >= 0.15, bounds.height >= 0.06 else { return false }
        let roi = CGRect(x: 0.05, y: 0.10, width: 0.45, height: 0.20)
        let cropRect = CGRect(x: roi.minX * CGFloat(image.width), y: (1 - roi.maxY) * CGFloat(image.height),
            width: roi.width * CGFloat(image.width), height: roi.height * CGFloat(image.height)).integral
        guard let crop = image.cropping(to: cropRect) else { return false }
        let scale = min(1, 240 / Double(crop.width))
        let width = max(1, Int(Double(crop.width) * scale)), height = max(1, Int(Double(crop.height) * scale))
        guard width >= 40, height >= 12 else { return false }
        var gray = [UInt8](repeating: 0, count: width * height)
        let rendered = gray.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .low
            context.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard rendered else { return false }
        var bands: [(start: Int, end: Int, left: Int)] = []
        var start: Int?, left = width
        for row in 0..<height {
            var hits = 0, first = width
            for column in 1..<width where abs(Int(gray[row * width + column]) - Int(gray[row * width + column - 1])) > 36 {
                hits += 1; first = min(first, column)
            }
            if Double(hits) / Double(width) > 0.12 {
                if start == nil { start = row; left = first } else { left = min(left, first) }
            } else if let began = start {
                if row - began >= 2 { bands.append((began, row, left)) }
                start = nil
            }
        }
        if let began = start, height - began >= 2 { bands.append((began, height, left)) }
        for (index, upper) in bands.enumerated() {
            for lower in bands.dropFirst(index + 1) where lower.start - upper.end >= 1
                && abs(lower.left - upper.left) <= max(3, width / 12)
                && upper.end - upper.start < height / 2 && lower.end - lower.start < height / 2 { return true }
        }
        return false
    }
}
