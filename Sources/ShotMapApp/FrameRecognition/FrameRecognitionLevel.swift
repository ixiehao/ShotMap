import Foundation

enum FrameRecognitionLevel: String, CaseIterable, Identifiable, Sendable {
    case fast
    case standard
    case longVideo
    case vision

    var id: String { rawValue }
    var labelKey: String { "settings.recognition.\(rawValue)" }
    var detailKey: String { "\(labelKey).detail" }

    static var supportsVisionReview: Bool {
        if #available(macOS 14, *) { return true }
        return false
    }

    static func resolve(_ selection: String?, legacyVisionEnabled: Bool,
                        supportsVision: Bool = supportsVisionReview) -> Self {
        let level: Self
        if let selection, !selection.isEmpty {
            level = Self(rawValue: selection) ?? .standard
        } else {
            level = legacyVisionEnabled ? .vision : .standard
        }
        return level == .vision && !supportsVision ? .standard : level
    }

    static func current(in defaults: UserDefaults) -> Self {
        resolve(defaults.string(forKey: AppPreferenceKey.frameRecognitionLevel),
                legacyVisionEnabled: defaults.bool(forKey: AppPreferenceKey.visionDuplicateReview))
    }

    func usesLongVideoSampling(duration: Double) -> Bool {
        self == .longVideo && duration >= 600
    }

    /// Fast mode skips optional follow-up searches only after every slot has
    /// an audited candidate. Incomplete sheets keep the normal recovery budget.
    var optionalRecoveryRounds: Int { self == .fast ? 1 : 2 }
}
