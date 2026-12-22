# Automatic frame-selection quality benchmark

This benchmark is a reproducible, generated-media check for the automatic
selection path. It quantifies how well `FrameQualityAnalyzer` rejects black and
blurred moments, how `FrameSelection` avoids near-duplicate shots and poor
candidates, and whether the complete automatic pipeline keeps those guarantees
after real H.264 encoding and decoding. The static-opening case also reports
analysis time separately from fixture encoding and storyboard export.

No video or image files are added to the repository. Every fixture is drawn at
runtime from deterministic code in
[`Tests/ShotMapCoreTests/FrameQualityBenchmarkTests.swift`](../Tests/ShotMapCoreTests/FrameQualityBenchmarkTests.swift).

## Commands

Run from the repository root:

```sh
# Deterministic analyzer and selection gate (always-on test)
swift test --filter FrameQualityBenchmarkTests

# Also encode two synthetic H.264 clips and run the complete automatic pipeline
SHOTMAP_RUN_FRAME_QUALITY_BENCHMARK=1 swift test --filter FrameQualityBenchmarkTests
```

On 2026-12-19 the recorded runs used Swift 6.4.2 (swiftlang-6.4.2.1.9) on
macOS 27.3 (26C62), arm64. The terminal sandbox on that host denied SwiftPM's
`sandbox-exec` helper, so the same tests were invoked with
`swift test --disable-sandbox ...`; the repository scripts and CI keep the
normal commands. See [DEVELOPMENT.md](DEVELOPMENT.md#validation) for the full
verification gate.

The benchmark prints machine-readable summary lines:

```text
FRAME_QUALITY_BENCHMARK clear_rejected=... black_rejected=... blur_rejected=... motion_blur_rejected=... valid_guard_rejected=... selection_black=... selection_blur=... duplicate_pairs=... unique_scenes=...
FRAME_QUALITY_BENCHMARK_E2E selected=9 black=0 blur=0 near_representatives=... duplicate_pairs=0 unique_scenes=9 picks=[...]
```

## Generated corpus

| Group | Source | Ground truth |
| --- | --- | --- |
| Clear | 12 deterministic detailed 320×180 scenes (bands, checker patch, circles, bars) | Must stay eligible; no quality rejection |
| Black | 9 uniform frames from 0 to 1.2% gray in 0.4% steps | Must be rejected as blank |
| Isotropic blur | 8 scenes × radii 6, 10, 14, 20 (three CPU box-blur passes) | Must be rejected as severely blurred or blank |
| Directional motion blur | 8 scenes × 2 axes: 45-tap three-pass blur on one axis and the minimal 3-tap box on the other | Must be rejected as severely blurred or blank |
| Valid guards | Smooth sky/horizon gradient, sharp horizon with a bright rectangle, crisp vertical and horizontal stripe patterns | Must not be rejected |
| Selection pool | 12 scenes × (original, +0.02 exposure variant, 12×6 px pan variant) plus 6 isotropic-blur and 6 black candidates; 3×3 grid | 9 selected, 0 black, 0 blurred, 0 duplicate base scenes, 9 distinct scenes |
| End-to-end clip | 480×270, 15 fps, 24 frames per 1.6 s segment, 3 Mbit/s H.264 in MOV: 9 clear scenes each followed by an inserted black, blurred, or near-duplicate (+0.03 exposure) segment depending on scene index | 9 selected, 0 black, 0 blurred, 0 duplicate base scenes, 9 distinct scenes |

The end-to-end pass runs `VideoStoryboardAnalyzer().analyze` with a 3×3 grid and
maps each returned timestamp back to the generated segment timeline. The
`near_representatives` count is informational: a near-duplicate exposure variant
can legitimately represent its base scene instead of the original segment, as
long as the same base scene does not fill two slots.

## Worst case found and fix

**Worst case: directional motion blur.** Under the original broad-blur gate,
isotropic blur was rejected 32/32, but directional motion blur was rejected only
**6/16**. Smearing one axis keeps perpendicular edges crisp, so the frame keeps a
higher `edgeAcuity` and `strongEdgeFraction` while `focusScore` is still low.
The previous thresholds (`edgeAcuity < 0.24`, `strongEdgeFraction < 0.025`) were
calibrated on uniformly blurred frames and missed that shape.

**Fix:**
[`FrameQualityAnalyzer.swift`](../Sources/ShotMapApp/FrameQualityAnalyzer.swift)
now uses `edgeAcuity < 0.32` and `strongEdgeFraction < 0.10` inside the same
broad-blur gate. The other safeguards are unchanged: significant contrast and
dynamic range, low focus and mean gradient, `gradientBalance > 0.18`, low
information coverage, and placement in `activeArea`. The gradient-balance gate
continues to protect smooth one-axis compositions such as the sky/horizon guard,
and sharp subjects or crisp stripes still exceed the acuity and strong-edge
limits.

## Before and after

Measured with the same generated corpus and test code. "Before" is the analyzer
revision prior to this change (`edgeAcuity < 0.24`, `strongEdgeFraction <
0.025`); "after" is the current source.

| Metric | Before | After |
| --- | --- | --- |
| Clear scenes rejected | 0/12 | 0/12 |
| Black frames rejected as blank | 9/9 | 9/9 |
| Isotropic blur rejected | 32/32 | 32/32 |
| Directional motion blur rejected | **6/16** | **16/16** |
| Valid guard scenes rejected | 0/4 | 0/4 |
| Selection: black / blur / duplicate pairs / unique scenes | 0 / 0 / 0 / 9 | 0 / 0 / 0 / 9 |
| End-to-end: selected / black / blur / duplicate pairs / unique scenes | 9 / 0 / 0 / 0 / 9 | 9 / 0 / 0 / 0 / 9 |
| End-to-end: near representatives (informational) | 2 | 2 |

Before-fix end-to-end picks were
`clear:0@0.00, clear:1@3.27, clear:2@6.87, clear:3@11.07, clear:4@13.20,
near:5@17.67, clear:6@19.47, clear:7@22.47, near:8@27.27`.
After-fix picks were
`clear:0@0.00, clear:1@3.93, clear:2@6.87, clear:3@10.47, clear:4@13.20,
near:5@18.87, clear:6@19.47, clear:7@22.47, near:8@28.67`.
The exact decoded timestamps are decoder- and sampling-dependent; the
categories and counts are the regression contract.

## Short shots inside a wider time bucket

A 36 second film was labelled into ten segments: an establishing caption, a
hologram, a console, a person, a wide lab, a brain reveal, an unusable title
card, a city view, ruins, and a package close-up. Nine of them are valid, so a
3×3 sheet can cover every scene exactly once.

The coarse pass sampled 48 times about 0.75 seconds apart and the static-run
pass added 20 probes. The semantic pass then audited one representative per 4
second time bucket. Both the city view (24.9–29.1 s) and the ruins (29.1–34.4 s)
were inside bucket 7 (28–32 s), and the package shared bucket 8 with the ruins
tail. The bucket representative was always the brighter city or package frame,
so no ruins frame ever received person or text evidence. Without evidence it
cannot be exported, however clearly it differs, and the sheet kept two frames of
the brain-reveal scene instead.

**Fix:**
[`AutomaticFramePipeline.swift`](../Sources/ShotMapApp/AutomaticFramePipeline.swift)
now also measures coverage by look, not only by time. A look is the colour
histogram distance combined with the fingerprint Hamming distance
(`FrameSelection.lookDistance`), which separates two dark scenes that a
histogram alone calls identical. One representative of every look that no
export-verified frame represents is audited, strongest first, within the
existing semantic budget. Neighbouring frames of the same look are not audited
again, and confirmed credit intervals are excluded.

[`FrameSelection.swift`](../Sources/ShotMapApp/FrameSelection.swift) then spends
a second slot on a scene only after every scene has a representative. A sharper
crop or exposure variant of a chosen shot can no longer displace a scene that is
still missing.

Labelled corpus, 3×3 and 1,920 px, Release, Vision duplicate review off. "Before"
is the revision that only audited per time bucket; "after" is the current
source. Six clips per run; scene counts, repeated slots, and unusable picks are
the regression contract.

| Metric | Before (runs 1–3) | After (run 5) |
| --- | ---: | ---: |
| 36 s film: distinct scenes | 8/9, ruins missing | **9/9** |
| 36 s film: repeated slots | 1 (brain reveal twice) | **0** |
| 36 s film: printed ids | `[8,0,1,2,3,4,4,5,7]` | `[8,0,1,2,3,4,5,6,7]` |
| Variant clip: distinct scenes | 9/9 | 8/9 |
| Corpus: covered / minimum replacements / repeats / unusable | 47 / 1 / 7 / 0 | 47 / 1 / 7 / 0 |
| Batch seconds for six clips | 10.7–29.0 | 6.7–10.4 |

The 36 s film now exports `0.375, 1.875, 5.875, 6.375, 10.875, 16.5, 26.25,
34.125, 34.875`, one frame per scene. 34.125 is the brightest, clearest ruins
frame and sits just before the labelled 34.375 package boundary; the package is
34.875.

The variant clip trades one scene for another: its 12.8–14.8 s and 14.8–19.2 s
labels show the same holographic brain shot under a crop and exposure change, so
the verified pool groups them as one visual scene. An earlier run reached nine
scene labels by spending two slots inside that group. Forbidding a second slot
before every scene is represented costs one of those labels: the run now drops
13.40, which carries the next label, and spends the freed slot on 10.933, a
crop of the 9.0 s shot. Both runs still need one manual replacement, so the
corpus total is unchanged; the change is which slot needs a human, from the
ruins slot in the film clip to the variant clip's missing label. Distinguishing
a crop/exposure variant from its base shot is not a visual coverage goal, and no
histogram or fingerprint threshold in this revision does it reliably.

These two clips therefore need two readings of the same run. By scene label the
corpus covers 47/48 and needs one manual replacement. By what a viewer sees it
covers 48/48 with no replacement, because the missing label in the variant clip
is the same shot as the frame two slots later and only its crop and exposure
differ. That reading is the delivery decision: the variant clip ships as is, with
a per-slot annotation naming the label each frame belongs to and the one swap
(10.933 s to 13.40 s) that would align it with the labels. The repeated slots,
seven in total, all come from the two clips whose nine cells cannot be filled by
six distinct scenes.

## Short scenes inside a static opening
The second H.264 clip is 32 seconds at 480×270 and 15 fps. Its first 16 seconds
repeat one shot, with three five-frame inserts near 4, 8, and 12 seconds. The
middle insert darkens a sharp source by 70%. The later segments include five more
clear scenes, one black segment, and one directional-blur segment. An exposure
variant of the opening shares its base scene, so the clip has exactly nine
usable scene identities for the 3×3 sheet.

Run just this case with:

```sh
SHOTMAP_RUN_FRAME_QUALITY_BENCHMARK=1 swift test \
  --filter FrameQualityBenchmarkTests.testEncodedShortScenesDuringStaticOpening
```

The coarse pass requested 48 times about 0.67 seconds apart. The five-frame
inserts fell between those samples. Verified footage from the static shot
satisfied the time-bucket coverage check and filled the grid with repeats, so
recovery saw no missing buckets. The sampling policy now probes the midpoints
inside sustained runs of similar usable samples and at their neighboring
transitions. That lets previously unseen inserts enter the same quality,
semantic, diversity, and exact-PTS gates. The probes use at most half of the
existing additional-request allowance and half the initial probe count, so the
remaining allowance can still search other gaps.

### Static-opening comparison

Three runs per revision on macOS 27.3 arm64 with Swift 6.4.2, using Debug XCTest,
3×3 and 1,920 px, with identical generated inputs and motion-blur thresholds.
Analysis time starts after H.264 encoding and ends when the analyzer returns
the nine frames. It excludes bitmap composition and file export.

| Metric | Before | After |
| --- | ---: | ---: |
| Distinct useful scenes | 6/9 | 9/9 |
| Missed scenes | 3, including the dark insert | 0 |
| Same-scene pairs | 6 | 0 |
| Black / blurred selections | 0 / 0 | 0 / 0 |
| Minimum manual replacements to reach nine scenes | 3 | 0 |
| Median analysis time | 5.08 s | 10.20 s |
| Observed range | 3.45–7.62 s | 5.40–10.86 s |

Same-scene pairs count every pair sharing a ground-truth scene ID. Manual
replacements are the number of slots that would need changing to reach full
coverage on this fixture; no human editing time is included. The measured
case used 24 additional midpoint requests. The original encoded quality case
did not trigger the static-run pass and retained nine distinct scenes with no
black or blurred selections.

### Reuse the corpus on Windows

Set `SHOTMAP_FRAME_QUALITY_MEDIA_DIR` to a writable directory and run the
two-case command. It retains both MOV files in unique subdirectories beside
JSON manifests containing scene labels, scene IDs, and start-inclusive,
end-exclusive ranges in seconds. Copy the same two MOVs and their manifests
to the Windows 11 x64 preview. Use 3×3, 1,920 px, and visible timecodes, and
compare selected frames against the manifests. If a whole-second timecode
straddles a short insert boundary, use the image or the more precise manual
timeline position to identify the scene. Windows preview execution and
quality comparison remain unverified.

## Local Vision duplicate-review experiment

Keep the labelled input videos together in a dedicated media directory.
Run the same Release test binary in alternating arms, using the same input
bytes and queue order. The test copies sources to a temporary folder and
exercises the application's normal queue, composition, and saving paths.

```sh
# A: existing selection
SHOTMAP_VISION_AB_MEDIA_DIR=/path/to/labelled-videos SHOTMAP_FRAME_DIAGNOSTICS=1 \
  SHOTMAP_FRAME_PERFORMANCE=1 SHOTMAP_EXPERIMENT_VISION_DEDUP=0 \
  swift test -c release --filter testExportLabelledCorpusWithCurrentVisionSetting

# B: optional feature review (macOS 14 or later)
SHOTMAP_VISION_AB_MEDIA_DIR=/path/to/labelled-videos SHOTMAP_FRAME_DIAGNOSTICS=1 \
  SHOTMAP_FRAME_PERFORMANCE=1 SHOTMAP_EXPERIMENT_VISION_DEDUP=1 \
  swift test -c release --skip-build --filter testExportLabelledCorpusWithCurrentVisionSetting
```

Map each `export-times` line to the corresponding clip's labelled intervals.
Count distinct valid scenes, repeated slots, and the minimum number of
manual replacements needed to cover up to nine scene labels. A recorded
`legacy-replacement` or `vision-replacement` is a false merge when its removed
and retained frames have different scene labels. B also logs its provisional
`vision-baseline-times` from the same verified candidate pool, to distinguish
effects of the review from ordinary differences in decoding and recovery.
`VISION_AB_BATCH` times the queue through completion and includes rendering
and saving. Keep the raw logs outside the public repository.

The flag is off by default. The experimental pass uses macOS Vision revision 2
only at the final diversity review, on nearly matching candidates already
verified for export. It is limited to 24 feature attempts per video; missing
features leave the normal score unchanged. Candidates still need an acceptable
alternate before any slot changes. Sampling, black/blur/title checks, manual
choices, and final exact-timestamp validation use their existing paths.

## Scope and limits

- Procedural shapes are not film footage: they verify black, blur, motion-blur,
  and near-duplicate gates without claiming aesthetic or semantic quality. They
  do not exercise faces, bodies, credits, subtitles, or OCR.
- A fade carrying more than about 2% residual scene detail is deliberately not
  classified as a blank black frame; the blank gate remains conservative so a
  genuinely dark scene is not discarded. This benchmark treats black as solid
  or near-solid frames only.
- Exemplar near-duplicates are exposure drift and small pan; other real-world
  similarity changes are covered by selection unit tests and were not claimed
  here.
- The end-to-end pass depends on AVFoundation H.264 encoding and decoding being
  available on the test Mac. It is opt-in so CI hosts without that media service
  still run the deterministic gate.
- A single midpoint probe can still miss a very short insert away from the midpoint, especially in long clips or after the request cap is reached.
- Thresholds are heuristic. Re-measure with authorised real footage before
  changing them further; do not add private or unlicensed clips to the
  repository.
