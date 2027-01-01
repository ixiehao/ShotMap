<p><img src="website/assets/web-icon.webp" width="72" height="72" alt="ClipArray" /></p>

# ClipArray — Video Contact Sheet Maker for Mac

> ClipArray was formerly known as ShotMap. Earlier installers and screenshots may still show the original name.

[![Latest release](https://img.shields.io/github/v/release/ixiehao/ClipArray?display_name=tag&label=release&color=2563eb)](https://github.com/ixiehao/ClipArray/releases/latest)
[![Verify](https://img.shields.io/github/actions/workflow/status/ixiehao/ClipArray/ci.yml?branch=main&label=verify)](https://github.com/ixiehao/ClipArray/actions/workflows/ci.yml)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111827?logo=apple)](https://github.com/ixiehao/ClipArray/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-059669)](LICENSE)

[English](README.md) · [简体中文](docs/i18n/README.zh-CN.md) · [Français](docs/i18n/README.fr.md) · [Русский](docs/i18n/README.ru.md) · [Español](docs/i18n/README.es.md) · [日本語](docs/i18n/README.ja.md) · [한국어](docs/i18n/README.ko.md)

<img src="website/assets/share-highlights-en.png" width="820" alt="ClipArray (formerly ShotMap) — Find videos by their highlights; combine nine selected frames into a contact sheet with timecodes." />

**macOS app interface in 7 languages:** English · 简体中文 · Français · Русский · Español · 日本語 · 한국어. Included in both installers.

**Which clip should you open?** ClipArray is a free, open-source video contact sheet maker for Mac. Let it suggest representative frames, then use the timeline to choose and keep the highlights you want.

Save one contact sheet per video and enable filenames and timecodes to find the source clip and return to a moment. Export PNG, JPG or WebP beside the originals and process multiple clips in a batch. Everything runs on your Mac.

Want to tag moments in your original videos and search a personal library by tag or scene? Try [ClipLocate](https://ixiehao.github.io/ClipLocate/).

> **Start here:** [Download for macOS](https://github.com/ixiehao/ClipArray/releases/latest) · Apple Silicon / Intel DMGs · macOS 13 or later · Apple Silicon and Intel

> **[Windows preview 2](https://github.com/ixiehao/ClipArray/releases/tag/windows-v0.1.0-preview.2)** · For Windows 11 x64. Extract the entire ZIP and open `ShotMap.exe`. The package includes the .NET 10 Desktop Runtime, FFmpeg and ffprobe. No separate installation is needed. The preview is unsigned.

<a href="website/assets/tears-of-steel-storyboard.webp"><img src="website/assets/contact-sheet-1280.webp" width="820" alt="Nine frames from Tears of Steel with timecodes, exported by ClipArray" /></a>

> **Demo footage:** *Tears of Steel* (2012) © Blender Foundation / Blender Institute, licensed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The screenshots and animation below use this footage.

## Lots of footage? Preview the contact sheets before opening a clip.

Compare the contact sheets from a batch of clips to decide which files to open. Turn on timecodes to come back to the exact moment.

- **Family and personal archives:** locate a birthday, trip, sunset, or first step without opening every file.
- **Organising a video folder:** save an easy-to-scan storyboard beside each original video, with optional timecodes and filenames.

## From video to storyboard in three steps

| 1. Add videos | 2. Choose the moments | 3. Save the storyboard |
| --- | --- | --- |
| Drop in one video or queue several. | Start with Smart Select, then adjust any frame yourself. | Export a PNG, JPG, or WebP beside the original video. |

<a href="website/assets/workspace-en.webp"><img src="website/assets/workspace-en-1280.webp" width="900" alt="ClipArray&#x27;s real English workspace creating a storyboard from Tears of Steel" /></a>

## Choose the frames and layout that work for you

- **Automatic selection to get you started:** prioritises clear, varied frames while aiming to reduce black, blurry, and near-duplicate shots.
- **The final choice is yours:** scroll over the video preview or timeline filmstrip with your mouse or trackpad to find a frame. Hold Option for finer movements. Smart Select keeps your selected frames and fills the remaining slots.
- **Organise several videos at once:** batch processing, progress previews, and a pause after the current video help you work through a collection.
- **Images you can open and share:** export PNG, JPG, or WebP, with optional filenames and timecodes to help you return to the source.
- **A layout that fits your footage:** choose 3 × 3 to 8 × 8 grids, aspect ratio, image width, and background colour.
- **Made for Mac:** a native app with seven interface languages and Light, Dark, or System appearance.

Supports MP4, MOV, MPEG, and other video formats supported by macOS.

### See the real workflow

This short demo shows the real app moving from a completed storyboard to the Manual Frame Editor, where you can find a moment on the visual timeline and choose a better candidate before saving.

<a href="website/assets/manual-en.webp"><img src="website/assets/manual-en-1280.webp" width="900" alt="ClipArray’s Manual Frame Editor with the timeline and candidate frames" /></a>

[Watch the animated demo](docs/assets/video-to-storyboard-demo.gif)

## Download and install

Open the [latest release](https://github.com/ixiehao/ClipArray/releases/latest) and choose the **Apple Silicon** installer for a Mac with an Apple chip (such as M-series) or the **Intel** installer for an Intel Mac. Open the `.dmg` and drag **ClipArray.app** (or **ShotMap.app** in earlier releases) to **Applications**. Both installers include all seven languages.

The release page includes a SHA-256 checksum for people who want to verify their download. ClipArray is not Apple-notarized yet. If macOS asks you to confirm the developer, Control-click the app in Applications, choose **Open**, then choose **Open** again. You do not need to lower system-wide security settings.

### Choose your language

Use **Language** in the macOS menu bar to switch instantly. **Follow System** is the default and can be selected again later. A manually selected language is remembered, and changing it preserves the queue.

## Private by design

Your videos stay on your Mac. ClipArray has no account, tracking, cloud upload, Electron, FFmpeg, or Python runtime. Its optional update check reads public GitHub release metadata only; it never sends video or usage data.

## Help, feedback, and community

- **New to ClipArray?** Visit the [website](https://ixiehao.github.io/ClipArray/) for a concise product tour and real screenshots.
- **Need help, found a bug, or have an idea?** Start with [Support](docs/SUPPORT.md), then use an [issue form](https://github.com/ixiehao/ClipArray/issues/new/choose) for reproducible problems and focused feature requests.
- **Want to ask or share?** Join [GitHub Discussions](https://github.com/ixiehao/ClipArray/discussions) for questions and workflow ideas.
- **Want to contribute?** Read [CONTRIBUTING.md](docs/CONTRIBUTING.md). Security concerns belong in the private [security reporting flow](https://github.com/ixiehao/ClipArray/security/advisories/new).
- **Project details:** [CHANGELOG.md](docs/CHANGELOG.md) · [PRIVACY.md](docs/PRIVACY.md) · [Developer: ixiehao](https://github.com/ixiehao)

## Rights and license

- ClipArray’s Swift source, documentation, and app icon are original project work released under the [MIT License](LICENSE).
- ClipArray uses libwebp for WebP encoding. It includes no analytics SDKs or MoviePrint assets. See [NOTICE.md](docs/NOTICE.md) for third-party licenses.
- The bundled [Tabler Icons Outline](https://github.com/tabler/tabler-icons) SVGs are used unmodified under the [MIT License](ThirdPartyLicenses/TablerIcons-MIT.txt). The bundled Noto Sans CJK font is licensed under the [SIL Open Font License 1.1](ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt). See [NOTICE.md](docs/NOTICE.md) for details.
- Documentation demo footage is *Tears of Steel* (2012) © Blender Foundation / Blender Institute, used under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).
- Process only videos you own or are authorised to analyse. Creating a storyboard does not grant rights to publish or redistribute the source video.

## Development documentation

[Documentation index](docs/README.md) · [Development and validation](docs/DEVELOPMENT.md) · [Website maintenance](docs/WEBSITE.md).

The official website source lives in `website/`; `docs/` is reserved for maintainer documentation.
