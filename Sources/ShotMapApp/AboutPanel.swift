import AppKit
import SwiftUI
#if NFP_LIBMPV_COMPATIBILITY
import NextFramePlayerKit
#endif

struct AboutVersion {
    let version: String
    let build: String?

    init?(info: [String: Any]) {
        func value(_ key: String) -> String? {
            guard let text = (info[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { return nil }
            return text
        }
        let bundleBuild = value("CFBundleVersion")
        guard let version = value("CFBundleShortVersionString") ?? bundleBuild else { return nil }
        self.version = version
        build = bundleBuild == version ? nil : bundleBuild
    }

    func clipboardText(product: String) -> String {
        let description = "\(product) \(version)"
        return build.map { "\(description) (\($0))" } ?? description
    }

    @MainActor
    func copy(product: String, to pasteboard: NSPasteboard) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(clipboardText(product: product), forType: .string)
    }
}

enum AboutLicense: String, CaseIterable, Identifiable {
    case shotMap = "MIT-LICENSE.txt"
    case mediaPlayback = "MediaPlayback-LICENSE.txt"
    case libwebp = "libwebp-COPYING.txt"
    case libwebpPatents = "libwebp-PATENTS.txt"
    case noto = "NotoSansCJK-OFL-1.1.txt"
    case tabler = "TablerIcons-MIT.txt"
    case notice = "NOTICE.md"

    var id: Self { self }

    func title(in language: AppLanguage) -> String {
        switch self {
        case .shotMap: "ClipArray · MIT"
        case .mediaPlayback: "MediaPlayback · MIT"
        case .libwebp: "libwebp · BSD"
        case .libwebpPatents: language.text("about.libwebpPatents")
        case .noto: "Noto Sans CJK SC · SIL OFL 1.1"
        case .tabler: "Tabler Icons Outline · MIT"
        case .notice: language.text("about.thirdPartyNotices")
        }
    }

    func text(bundle: Bundle = .main) -> String? {
        guard let url = bundle.url(forResource: rawValue, withExtension: nil, subdirectory: "Licenses") else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}

@MainActor
final class AboutPanel: NSPanel {
    init(language: AppLanguage) {
        super.init(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = language.text("about.menu")
        isReleasedWhenClosed = false
        isRestorable = false

        let view = NSHostingView(rootView: AboutPanelContent { [weak self] title in
            guard let self else { return }
            self.title = title
            Task { @MainActor [weak self] in
                guard let self, let host = self.contentView as? NSHostingView<AboutPanelContent> else { return }
                self.setContentSize(host.fittingSize)
            }
        })
        contentView = view
        setContentSize(view.fittingSize)
        center()
    }

    override func cancelOperation(_ sender: Any?) {
        if attachedSheet == nil { close() }
    }
}

private struct AboutPanelContent: View {
    @AppStorage("appLanguage") private var languageCode = AppLanguage.followSystem
    @AppStorage("appAppearance") private var appearanceCode = AppAppearance.system.rawValue
    @State private var showingLicenses = false
    @State private var copied = false
    let updateTitle: (String) -> Void

    private let version = AboutVersion(info: Bundle.main.infoDictionary ?? [:])
    private var language: AppLanguage { AppLanguage.resolve(languageCode) }
    private var appearance: AppAppearance { AppAppearance(rawValue: appearanceCode) ?? .system }
    private let product = "ClipArray"

    var body: some View {
        VStack(spacing: 15) {
            VStack(spacing: 6) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                Text(product)
                    .font(.system(size: 24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                if let version {
                    versionRow(version)
                }
            }

            Text(language.text("about.description"))
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 15) { projectLinks }
                VStack(spacing: 6) { projectLinks }
            }

            Divider()

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { credits }
                VStack(spacing: 6) { credits }
            }
            .font(.caption)
        }
        .font(.callout)
        .multilineTextAlignment(.center)
        .padding(22)
        .frame(width: 366)
        .preferredColorScheme(appearance.preferredColorScheme)
        .onChange(of: language) { updateTitle($0.text("about.menu")) }
        .sheet(isPresented: $showingLicenses) {
            AboutLicensesView(language: language)
                .preferredColorScheme(appearance.preferredColorScheme)
        }
    }

    @ViewBuilder private var projectLinks: some View {
        Link(language.text("about.website"), destination: ProjectLinks.website(for: language))
        Link(language.text("about.source"), destination: ProjectLinks.repository)
        Link(language.text("about.feedback"), destination: ProjectLinks.issues)
    }

    @ViewBuilder private var credits: some View {
        HStack(spacing: 5) {
            Text(language.text("about.developer")).foregroundStyle(.secondary)
            Link("ixiehao", destination: ProjectLinks.author)
        }
        Button(language.text("about.licenses")) { showingLicenses = true }
            .buttonStyle(.link)
    }

    private func versionRow(_ version: AboutVersion) -> some View {
        let display = version.build.map { language.text("about.versionBuild", version.version, $0) }
            ?? language.text("about.version", version.version)
        return HStack(spacing: 8) {
            Text(display).foregroundStyle(.secondary)
            Button(language.text(copied ? "about.versionCopied" : "about.copyVersion")) {
                copied = version.copy(product: product, to: .general)
            }
            .controlSize(.small)
            .accessibilityLabel(language.text("about.copyVersion"))
            .accessibilityValue(copied ? language.text("about.versionCopied") : "")
        }
        .task(id: copied) {
            if copied, (try? await Task.sleep(nanoseconds: 1_800_000_000)) != nil {
                copied = false
            }
        }
    }
}

private struct AboutLicensesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selection: AboutLicense = .shotMap
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(language.text("about.licenses"))
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            Picker(language.text("about.licenses"), selection: $selection) {
                ForEach(AboutLicense.allCases) { license in
                    Text(license.title(in: language)).tag(license)
                }
            }
            .labelsHidden()

            ScrollView {
                Text(selection.text() ?? language.text("about.licenseUnavailable"))
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .id(selection)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))

            #if NFP_LIBMPV_COMPATIBILITY
            CompatibilityLicenseNotice(language: PlayerText.systemLanguage(preferences: [language.rawValue]))
            #endif
            Button(language.text("button.close")) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(18)
        .frame(width: 350, height: 340)
    }
}
