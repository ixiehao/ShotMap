# Releasing

This checklist is for maintainers; end users only need the DMG in GitHub
Releases.

1. Update `CFBundleShortVersionString` and `CFBundleVersion` in
   `Packaging/Info.plist`, then update `docs/CHANGELOG.md`.
2. Run the same verification gate used by CI with the default build, then repeat
   the full test suite and both strict native builds with the frozen
   Kit revision from `ClipGlanceKit.lock.json`. Official
   macOS installers from 0.2.28 must include that Kit. Use a clean Git checkout
   at the exact locked commit or a Git archive of that commit; verify the
   published Kit tag resolves to it. Set `SHOTMAP_CLIPGLANCE_PATH` for
   a frozen `ClipGlanceKit` checkout or `SHOTMAP_NEXTFRAMEPLAYER_PATH` for the
   historical `NextFramePlayerKit` checkout. For source archives, set the
   matching `*_SOURCE_COMMIT` variable to the full locked commit. The current
   renamed lock still records the existing frozen 0.x product. Use
   independent SwiftPM scratch paths for the two configurations.

   Default verification commands:

   ```sh
   swift test --disable-sandbox --manifest-cache local --scratch-path .build/release-legacy-tests
   python3 scripts/test_native_packaging.py
   swift build --disable-sandbox --manifest-cache local -c release --arch arm64 --scratch-path .build/release-legacy-arm64 \
     -Xswiftc -strict-concurrency=complete -Xswiftc -warnings-as-errors
   swift build --disable-sandbox --manifest-cache local -c release --arch x86_64 --scratch-path .build/release-legacy-x86_64 \
     -Xswiftc -strict-concurrency=complete -Xswiftc -warnings-as-errors
   ```

   This catches strict-concurrency regressions before each native DMG is
   assembled. The release build must complete without project warnings; inspect
   any toolchain-level architecture warning rather than suppressing it.
3. Keep the verified Kit environment enabled when running
   `./scripts/package_dmg.sh` for both official native installers. Check the
   Kit commit in each `build-info.json`, the Kit resource bundle and the three
   Kit license texts (project MIT, MediaPlayback MIT, Tabler MIT) in each mounted
   final DMG against the frozen source. Exercise the installed editor with an
   authorized video, including playback, seeking, scrubbing, replay, and export.

   The packaging script derives the filename from `Packaging/Info.plist`,
   verifies the signature and DMG, remounts the final compressed artifact,
   checks its Finder metadata and `/Applications` link, confirms each native
   package contains exactly its requested CPU slice with macOS 13.0 minimum,
   and writes a matching `.sha256` file. The default command creates separate
   Apple Silicon (`arm64`) and Intel (`x86_64`) output directories; see
   [INSTALLER-BUILD.md](INSTALLER-BUILD.md) for options and safe rebuilds. Before
   signing, it strips debug and local symbol tables from the binary copied into
   the app. This removes no executable code,
   Swift runtime metadata, fonts, or supported features. Keep the matching
   `dist/ShotMap-<version>-<platform>/ShotMap.app.dSYM` with the matching source
   commit and release artifacts for crash investigation. It is generated before
   stripping, survives build
   cache cleanup, and is not included in the DMG. The unstripped binary also
   remains in `.build`. Both font and Tabler Icons license texts
   are included in the app's `Contents/Resources/Licenses` directory.
4. Create a release with concise English, 中文, 日本語, and 한국어 notes, in that
   order. Use the same notes in the new changelog entry. Existing three-language
   documentation keeps English first, followed by Chinese and Japanese.
   Attach both native DMGs and both SHA-256 checksums. Follow the
   [download naming rules](NAMING.md#releases-and-downloads): keep the full
   product/version/architecture filename visible, with Apple Silicon or Intel
   in parentheses on each DMG. Checksum labels retain the full `.dmg.sha256`
   filename. Update the website's download resolution and
   localized READMEs in the same release; do not remove the previous universal
   asset while public links still target it. Do not advertise macOS 28 testing
   until acceptance has actually run on that OS. Packaging locally does not
   authorize uploading or replacing a public release.
5. Keep every stable release available. A rebuild of an existing stable tag is
   only appropriate for a packaging correction, and must retain clear notes.
