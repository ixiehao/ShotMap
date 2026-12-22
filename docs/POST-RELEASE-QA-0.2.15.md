# ShotMap v0.2.15 — independent post-release QA

On 2026-10-25 the released macOS DMG for v0.2.15 (build 25) passed 127 automated
tests. The test scope included package integrity, installation layout, ad-hoc
signature, both binary architectures, seven bundled languages and export decoding.
Runtime checks used Apple Silicon and isolated synthetic fixtures.

The tested workflows covered mixed-file batches, pause and cancellation, VFR
playback and manual selection, failed writes, persistence, and PNG and JPEG
export. A non-video file renamed to `.mp4` could incorrectly receive conversion
advice. The queue continued processing its valid videos.

## Source-fix follow-up — 2026-10-26

Regression tests cover unreadable files, unsupported video codecs, localized
failure guidance, and completing later jobs in a mixed batch. The complete
suite passed 129 tests. The universal release build passed and both binary
architectures retained macOS 13.0 as the minimum. The fix shipped in v0.2.16
(build 26).
