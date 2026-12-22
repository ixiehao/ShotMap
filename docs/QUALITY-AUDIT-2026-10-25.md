# Quality and localization audit — 2026-10-25

This audit tested an isolated macOS build based on `3bb3612` (0.2.14, build 24).
The validated changes shipped in v0.2.15 (build 25). Release preparation
passed 127 automated tests and rebuilt the universal DMG.

## Scope and results

- Verified exact VFR frame requests, batched sharpness refinement, thumbnail
  memory bounds, ordered imports, history recovery and manual playback.
- Checked all seven interface languages and the packaged app on Apple Silicon.
  Intel and the macOS 13 minimum were checked in the build and package.
- Compared the warmed serial and batched refinement paths over six alternating
  rounds on generated H.264 and HEVC clips. Both paths chose the same source
  timestamps. Batched refinement was faster in this test. The measurement
  covered one-frame refinement and excluded composition and file writing.

To reproduce the optional benchmark with a generated fixture, run
`SHOTMAP_RUN_FRAME_BENCHMARK=1 swift test -c release --filter MediaPipelineIntegrationTests/testSingleFrameBatchBenchmarkWhenRequested`.
See the [separate post-release check](POST-RELEASE-QA-0.2.15.md) for packaged
workflow results and the later invalid-media fix.
