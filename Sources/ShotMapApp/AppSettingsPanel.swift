import AppKit
import SwiftUI

struct AppSettingsPanel: View {
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.displayScale) private var displayScale
    @FocusState private var focusedLevel: FrameRecognitionLevel?
    @AppStorage("appLanguage") private var languageCode = AppLanguage.followSystem
    @AppStorage("appAppearance") private var appearanceCode = AppAppearance.system.rawValue
    @AppStorage(AppPreferenceKey.automaticUpdateChecks) private var automaticUpdates = true
    @AppStorage(AppPreferenceKey.frameRecognitionLevel) private var recognitionCode = ""
    @AppStorage(AppPreferenceKey.visionDuplicateReview) private var legacyVisionEnabled = false
    let updateWindow: (String, AppAppearance) -> Void

    private var language: AppLanguage { AppLanguage.resolve(languageCode) }
    private var appearance: AppAppearance { AppAppearance(rawValue: appearanceCode) ?? .system }
    private var colorScheme: ColorScheme { appearance.preferredColorScheme ?? systemColorScheme }
    private var palette: StudioPalette { StudioPalette(isLight: colorScheme == .light) }
    private var recognition: FrameRecognitionLevel {
        .resolve(recognitionCode, legacyVisionEnabled: legacyVisionEnabled)
    }
    private var availableLevels: [FrameRecognitionLevel] {
        FrameRecognitionLevel.allCases.filter { $0 != .vision || FrameRecognitionLevel.supportsVisionReview }
    }

    private func t(_ key: String) -> String { language.text(key) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                recognitionSection
                Rectangle()
                    .fill(palette.divider.opacity(0.72))
                    .frame(height: 1 / max(1, displayScale))
                    .accessibilityHidden(true)
                generalSection
            }
            .padding(20)
            .frame(maxWidth: 580)
            .frame(maxWidth: .infinity)
        }
        .background(palette.panel)
        .environment(\.colorScheme, colorScheme)
        .environment(\.locale, language.locale)
        .preferredColorScheme(appearance.preferredColorScheme)
        .onAppear { updateWindow(t("app.settings"), appearance) }
        .onChange(of: languageCode) { _ in updateWindow(t("app.settings"), appearance) }
        .onChange(of: appearanceCode) { _ in updateWindow(t("app.settings"), appearance) }
    }

    private var recognitionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("settings.recognition.title")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    ForEach(availableLevels) { level in
                        recognitionButton(level, columns: availableLevels.count)
                            .frame(minWidth: 106)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                    ForEach(availableLevels) { level in recognitionButton(level, columns: 2) }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(t("settings.recognition.level"))
            .accessibilityIdentifier("settings-frame-recognition")

            VStack(alignment: .leading, spacing: 5) {
                // Keep the next section in place when the description changes.
                ZStack(alignment: .topLeading) {
                    ForEach(availableLevels) { level in
                        Text(t(level.detailKey))
                            .opacity(level == recognition ? 1 : 0)
                            .accessibilityHidden(level != recognition)
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(t("settings.recognition.scope"))
                if !FrameRecognitionLevel.supportsVisionReview {
                    Text(t("settings.recognition.visionUnavailable"))
                }
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func recognitionButton(_ level: FrameRecognitionLevel, columns: Int) -> some View {
        let selected = level == recognition
        return Button {
            recognitionCode = level.rawValue
            focusedLevel = level
        } label: {
            Text(t(level.labelKey))
                .font(.system(size: 12, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(GridChoiceStyle(isSelected: selected))
        .focusable()
        .focused($focusedLevel, equals: level)
        .onMoveCommand { direction in
            let offset: Int
            switch direction {
            case .left: offset = -1
            case .right: offset = 1
            case .up: offset = -columns
            case .down: offset = columns
            @unknown default: return
            }
            let levels = availableLevels
            guard let index = levels.firstIndex(of: level), levels.indices.contains(index + offset) else { return }
            let next = levels[index + offset]
            recognitionCode = next.rawValue
            focusedLevel = next
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings-recognition-\(level.rawValue)")
    }

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading("settings.general")
            StudioSettingsChoiceRow(
                title: t("app.language"),
                options: [AppLanguage.followSystem] + AppLanguage.allCases.map(\.rawValue),
                selection: Binding(
                    get: { languageCode == AppLanguage.followSystem ? languageCode : language.rawValue },
                    set: { languageCode = $0 }
                )
            ) { code in
                code == AppLanguage.followSystem ? t("language.followSystem") : AppLanguage.resolve(code).displayName
            }
            StudioSettingsChoiceRow(title: t("app.theme"), options: AppAppearance.allCases, selection: Binding(
                get: { appearance }, set: { appearanceCode = $0.rawValue }
            )) { option in
                option.displayName(in: language)
            }
            StudioSwitchRow(title: t("settings.automaticUpdates"), isOn: $automaticUpdates)
        }
    }

    private func heading(_ key: String) -> some View {
        Text(t(key))
            .font(.system(size: 13, weight: .semibold))
            .accessibilityAddTraits(.isHeader)
    }
}

private struct StudioSettingsChoiceRow<Value: Hashable>: View {
    let title: String
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        let fieldWidth: CGFloat = 178
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .accessibilityHidden(true)
            Spacer(minLength: 12)
            StudioSettingsPopUp(title: title, items: options.map(label), selectedIndex: options.firstIndex(of: selection) ?? 0) { index in
                if options.indices.contains(index) {
                    selection = options[index]
                }
            }
            .frame(width: fieldWidth, height: StudioLayout.controlHeight)
            .overlay {
                StudioValueControl(value: Text(label(selection)), width: fieldWidth)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// AppKit owns menu focus, key navigation, and the selected item. The shared
/// value control paints the button in the same style as the inspector.
private struct StudioSettingsPopUp: NSViewRepresentable {
    let title: String
    let items: [String]
    let selectedIndex: Int
    let select: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.isBordered = false
        button.target = context.coordinator
        button.action = #selector(Coordinator.selectItem(_:))
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.select = select
        button.setAccessibilityLabel(title)
        if button.itemTitles != items {
            button.removeAllItems()
            button.addItems(withTitles: items)
        }
        if button.indexOfSelectedItem != selectedIndex { button.selectItem(at: selectedIndex) }
    }

    final class Coordinator: NSObject {
        var select: ((Int) -> Void)?

        @MainActor @objc func selectItem(_ sender: NSPopUpButton) {
            select?(sender.indexOfSelectedItem)
        }
    }
}
