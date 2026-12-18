import SwiftUI

/// Use SwiftUI's intrinsic sizes for localized controls, including while the
/// playhead causes frequent editor updates.
struct ManualEditorToolbarLayout: Layout {
    private let gap = ManualEditorLayout.toolbarGap

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let working = subviews[0].sizeThatFits(.unspecified)
        let commit = subviews[1].sizeThatFits(.unspecified)
        let singleRowWidth = working.width + commit.width + 2 * gap + ManualEditorLayout.toolbarCommitGap
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? singleRowWidth
        let height = width < singleRowWidth ? working.height + gap + commit.height : max(working.height, commit.height)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let working = subviews[0].sizeThatFits(.unspecified)
        let commit = subviews[1].sizeThatFits(.unspecified)
        let singleRowWidth = working.width + commit.width + 2 * gap + ManualEditorLayout.toolbarCommitGap
        let commitTop = bounds.width < singleRowWidth
            ? bounds.minY + working.height + gap
            : bounds.midY - commit.height / 2
        subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(working))
        subviews[1].place(
            at: CGPoint(x: bounds.maxX, y: commitTop), anchor: .topTrailing, proposal: ProposedViewSize(commit)
        )
    }
}

/// The two visible time labels reserve space on either side of the add button.
struct ManualTimelineNavigationLayout: Layout {
    let time: Double
    let duration: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? subviews.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width } + 16
        return CGSize(width: width, height: ManualEditorLayout.navigationHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let start = subviews[0].sizeThatFits(.unspecified)
        let end = subviews[1].sizeThatFits(.unspecified)
        let button = subviews[2].sizeThatFits(.unspecified)
        let endpointY = bounds.minY + ManualEditorLayout.scrubberHeight + ManualEditorLayout.rulerTopGap
            + ManualEditorLayout.rulerHeight + ManualEditorLayout.endpointTopGap
            + ManualEditorLayout.endpointHeight / 2
        subviews[0].place(at: CGPoint(x: bounds.minX, y: endpointY), anchor: .leading, proposal: ProposedViewSize(start))
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: endpointY), anchor: .trailing, proposal: ProposedViewSize(end))
        let x = ManualTimelineGeometry.insertionOrigin(
            time: time, duration: duration, width: bounds.width,
            buttonWidth: button.width, endpointWidth: ceil(max(start.width, end.width)) + 8
        )
        subviews[2].place(
            at: CGPoint(x: bounds.minX + x, y: bounds.minY + ManualEditorLayout.floatingAddTop),
            anchor: .topLeading, proposal: ProposedViewSize(button)
        )
    }
}

struct ManualFrameTimeField: View {
    let duration: Double
    @Binding var text: String
    let label: String

    var body: some View {
        Text(TimestampFormatter.editableString(for: duration))
            .font(ManualFrameEditorTextFieldStyle.font)
            .fixedSize()
            .padding(.horizontal, ManualFrameEditorTextFieldStyle.horizontalInset)
            .frame(height: ManualEditorLayout.compactControlHeight)
            .hidden()
            .accessibilityHidden(true)
            .overlay {
                TextField("00:00:00.000", text: $text)
                    .textFieldStyle(ManualFrameEditorTextFieldStyle())
                    .accessibilityIdentifier("manual-frame-time-field")
                    .accessibilityLabel(label)
            }
    }
}

/// Separate the value from its localized unit without parsing translated text.
/// Keep the same hit area and align the smaller, secondary unit to the baseline.
struct ManualFrameStepLabel: View {
    let frames: Int
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(frames > 0 ? "+\(frames)" : "−\(abs(frames))")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
            Text(unit)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// Manual controls use the same neutral surfaces, blue accent and corner
/// geometry as the main workspace. Apply remains the only solid primary action.
struct ManualFrameEditorTextFieldStyle: TextFieldStyle {
    static let font = Font.system(size: 18, weight: .semibold, design: .monospaced)
    static let horizontalInset: CGFloat = 8

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    func _body(configuration: TextField<Self._Label>) -> some View {
        let palette = StudioPalette(isLight: colorScheme == .light)
        return configuration
            .textFieldStyle(.plain)
            .font(Self.font)
            .foregroundStyle(.primary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Self.horizontalInset)
            .frame(height: ManualEditorLayout.compactControlHeight)
            .background(
                palette.control,
                in: RoundedRectangle(cornerRadius: StudioLayout.controlCornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: StudioLayout.controlCornerRadius, style: .continuous)
                    .strokeBorder(palette.divider, lineWidth: 1 / max(1, displayScale))
            }
    }
}

struct ManualFrameEditorActionButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.displayScale) private var displayScale
    enum Role {
        case primary
        case secondary
        case toolbarPrimary
        case toolbarSecondary
    }

    let role: Role
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: StudioLayout.controlCornerRadius, style: .continuous)
        let palette = StudioPalette(isLight: colorScheme == .light)
        let pressedOpacity = (configuration.isPressed ? 0.80 : 1.0) * (isEnabled ? 1.0 : 0.45)

        switch role {
        case .primary:
            configuration.label
                .foregroundStyle(Color.white)
                .background(
                    SelectionPalette.active,
                    in: shape
                )
                .overlay {
                    shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 1 / max(1, displayScale))
                }
                .opacity(pressedOpacity)

        case .secondary, .toolbarSecondary:
            configuration.label
                .foregroundStyle(.primary)
                .background(
                    palette.control,
                    in: shape
                )
                .overlay {
                    shape.strokeBorder(palette.divider, lineWidth: 1 / max(1, displayScale))
                }
                .opacity(pressedOpacity)

        case .toolbarPrimary:
            configuration.label
                .foregroundStyle(palette.accent)
                .background(palette.accent.opacity(0.08), in: shape)
                .overlay { shape.strokeBorder(palette.accent.opacity(0.14), lineWidth: 1 / max(1, displayScale)) }
                .opacity(pressedOpacity)
        }
    }
}
