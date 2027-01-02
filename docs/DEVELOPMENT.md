# Developing ShotMap

[Documentation index](README.md) · [Architecture](ARCHITECTURE.md)

## Repository layout

- `Package.swift`, `Sources/`, `Tests/` — native application package and tests.
- `scripts/` — packaging and public-project checks; use the exact lowercase directory name.
- `website/` — official website and localized page generation.
- `docs/` — architecture, naming, verification and publishing guides.

Use macOS and the Swift toolchain required by `Package.swift`. Keep the product name, Swift package, executable and bundle identifier consistent with [NAMING.md](NAMING.md); do not globally replace identifiers based on the displayed app name.

## Validation

From the repository root:

```sh
swift test
python3 scripts/test_native_packaging.py
swift build -c release --arch arm64 --scratch-path .build/package-arm64 -Xswiftc -strict-concurrency=complete -Xswiftc -warnings-as-errors
swift build -c release --arch x86_64 --scratch-path .build/package-x86_64 -Xswiftc -strict-concurrency=complete -Xswiftc -warnings-as-errors
python3 scripts/verify_public_project.py
```

For media-pipeline changes, manually export an authorized H.264/HEVC sample, cancel an active task, retry an output-folder error, and inspect manual frame selection. Check all seven interface languages: English, Simplified Chinese, French, Russian, Spanish, Japanese, and Korean. Confirm English appears first and long labels fit the minimum window size. Synthetic/API tests do not prove that the complete decode-to-export workflow works.

Automatic frame-selection quality baseline: `swift test --filter FrameQualityBenchmarkTests` checks generated black, blur, motion-blur, near-duplicate, and guard scenes plus a 3×3 selection sheet. Set `SHOTMAP_RUN_FRAME_QUALITY_BENCHMARK=1` to add a synthetic H.264 encode/decode pass through the full automatic pipeline. See [FRAME-QUALITY-BENCHMARK.md](FRAME-QUALITY-BENCHMARK.md) for the corpus, metrics, and recorded before/after data.

Website-only changes use [WEBSITE.md](WEBSITE.md); documentation-only edits need link and whitespace checks. Neither requires an application release.

### Large queues

Run `swift test --filter LargeQueueLogicTests` for 5,000-path import/deduplication,
ordered drop completion, retry isolation and cancelled provider callbacks. These
are logic tests, not video throughput measurements.

For a local decode-to-export stress run, put at least two authorized H.264/HEVC
videos in a dedicated source folder, then run:

```sh
SHOTMAP_STRESS_MEDIA_DIR=/path/to/licensed-videos \
SHOTMAP_STRESS_OUTPUT_DIR=/path/to/qa-results \
swift test --filter QueueMediaStressTests
```

This creates a unique output subfolder, processes 24 linked video paths mixed
with four invalid files, changes export settings while paused, and cancels an
active decoder in a 1,000-path queue before importing a new queue. The source
files are preserved. Result files remain in the output folder for inspection.
Record the number of distinct source videos separately from the number of
paths. Also check a real large list in the app: complete row ordinals, first and
last entries, scrolling, duplicate import, clear, and window reset. Sample the
Release app's memory separately from the compiler and XCTest process.

## Shared player integration

The default checkout uses ShotMap's existing native player and has no external package dependency. To test the shared player transport with an authorized local ClipGlance checkout, set `SHOTMAP_CLIPGLANCE_PATH` to its absolute path. The existing Manual Frame Editor automatically uses `ClipGlanceKit.PlaybackSession` for a playable source when this build is enabled. The original native player remains the fallback for failed or unavailable media; the editor owns all candidate extraction, intelligent selection, source timeline and output. The original theme-aware monitor and seven localized controls remain unchanged.

Use separate build directories for the two configurations:

```sh
swift test --disable-sandbox --manifest-cache local --scratch-path .build/legacy-tests
SHOTMAP_CLIPGLANCE_PATH=/absolute/path/ClipGlance \
  swift test --disable-sandbox --manifest-cache local --scratch-path .build/clipglance-tests
```

The new local override selects `ClipGlanceKit` and takes precedence if both overrides are set. For a historical checkout that exports `NextFramePlayerKit`, keep using `SHOTMAP_NEXTFRAMEPLAYER_PATH`; an ordinary checkout still builds without either Kit.

The Kit-enabled media tests verify the same ready session and native player through playback, pause, scrubbing, exact seek, natural completion, and replay. They also exercise replacing distinct media, pending intents, fallback, and release while loading or playing. The still-frame comparison captures the confirmed player position from the current item's source and checks it against ShotMap's own extraction at the requested time. Missing-file transport tests exercise the Legacy fallback in both configurations.

To build a Kit-enabled installer for testing or release, set the same environment variable before invoking `scripts/package_dmg.sh` with a new `--output-dir`. The script includes the Kit resource bundle, the selected Kit MIT license and its vendored MediaPlayback license. The Tabler license stays inside the Kit bundle. The dependency checkout commit and dirty state are recorded in `build-info.json`.

For a Git archive of a known source commit, set `SHOTMAP_CLIPGLANCE_SOURCE_COMMIT` for the new local product or `SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT` for a historical source archive to the exact archive commit. The frozen Native `Kit-v1.0.0` archive (`92baea2e2f44f698a836cbd85bd1483eeab93bb3`) contains the project root `LICENSE`, the MediaPlayback license and the Tabler license. The historical `Kit-v0.2.2` archive (`07faf3a`) contains the same three license types. The older `Kit-v0.2.1` archive (`9ab121e`) predates the root `LICENSE` file. For that older archive, supply the official NextFramePlayer MIT license from the authorized checkout using `SHOTMAP_NEXTFRAMEPLAYER_LICENSE_PATH=/absolute/path/to/NextFramePlayer/LICENSE`. Packaging rejects missing or empty license files. `scripts/test_native_packaging.py` verifies these resource and provenance paths as well as the default build.

Verify the frozen Kit inputs and the host lock using ClipGlance's `Scripts/kit-status.sh` and integration specification before endorsing a new lock. From ShotMap 0.2.28, official macOS installers use the verified frozen Kit revision from `ClipGlanceKit.lock.json`. The current source targets the published Native ClipGlanceKit 1.0.0 revision from the host lock. ClipArray 0.2.30, the previously published app release, uses the historical lightweight native Kit 0.2.2 for manual playback. The host lock selects the `native` update channel, whose approved baseline is tracked separately in ClipGlance’s `KitVersion.json`. Automatic frame selection uses AVFoundation and Vision. The macOS distribution contains no external compatibility runtime. The default source build remains dependency-free. Follow [RELEASING.md](RELEASING.md) for the exact release dependency and verification gates.

## Packaging and assets

[RELEASING.md](RELEASING.md) is the release entry point. Keep the matching source commit, tag, version, DMG and checksum together. Preserve [demo asset provenance](assets/README_DEMO_ASSET.md); use real application outputs rather than fabricated UI screenshots.

## Native builds and future macOS SDKs

Apple Silicon and Intel use the same quality, selection and export policies.
`MediaImageGenerator` owns shared decoder configuration; `VisionComputeSupport`
is the availability-checked device fallback boundary. AVFoundation chooses the
available decoder for the codec and Mac. Vision retains automatic device
selection; a supported CPU retry is reserved for inference-context failures.
Neither the CPU name nor an OS version implies every request has a GPU or Neural
Engine implementation. Do not add parallel generators or weaken frame checks
merely to differentiate the two downloads.

Compile each native target with complete concurrency checking and warnings as
errors. Retain macOS 13.0 deployment compatibility and verify the resulting
Mach-O, rather than inferring the minimum OS from the SDK or build log.
Cross-compiling x86_64 on Apple Silicon does not prove execution on an Intel Mac;
Rosetta testing is also distinct from physical Intel acceptance.

macOS 28 readiness is a validation plan, not a compatibility claim. When its SDK
and test OS are available, add an Apple Silicon test lane for clean launch,
window fitting, seven languages, H.264/HEVC/VFR and rotated video, manual seek,
selection retention, cancellation, export and peak memory. Repeat native Intel
acceptance on a supported Intel OS. Keep newer framework calls behind
availability/capability checks; do not raise the deployment target to match a
new SDK. A native arm64 release must not depend on Rosetta.

Apple's [Rosetta transition notice](https://developer.apple.com/news/?id=w5ngl9k2)
identifies macOS 27 as its final general release. The [asynchronous image
sequence](https://developer.apple.com/documentation/avfoundation/creating-images-from-a-video-asset)
remains the shared decoding interface; no macOS 28-only API is assumed here.
