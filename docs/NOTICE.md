# Third-party notices / 第三方声明 / 第三者に関する通知

## English

### MediaPlayback

The app includes MediaPlayback, a shared macOS module for timeline navigation
and playback. Its [MIT license](../Vendor/MediaPlayback/LICENSE) is bundled with the app.

### ClipGlanceKit (NextFramePlayerKit 0.x)

Builds that opt in to the local Kit include NextFramePlayer (MIT, © 2026 NextFramePlayer contributors) and its MediaPlayback snapshot. Their complete license texts are included as `NextFramePlayer-MIT-LICENSE.txt` and `NextFramePlayer-MediaPlayback-LICENSE.txt` in `Contents/Resources/Licenses`; the Kit resource bundle also includes its Tabler license.

### libwebp

ShotMap includes libwebp 1.6.0 to encode WebP images. The [BSD-style license](../Sources/CWebP/COPYING) and [patent grant](../Sources/CWebP/PATENTS) are included with the app. Upstream: https://github.com/webmproject/libwebp.

### FFmpeg (Windows builds)

Windows builds bundle FFmpeg 9.1 — `ffmpeg.exe`, `ffprobe.exe` and their shared libraries — in `ffmpeg/bin`. ShotMap runs them as separate programs to read video metadata, extract frames and encode lossless WebP. This software uses libraries from the [FFmpeg project](https://ffmpeg.org/) under the LGPLv2.1 or later. The bundled build disables the GPL, version 3, nonfree, network and device components; libwebp and zlib are linked in statically and stay under their own licenses.

The complete license texts ship in `LICENSES/FFmpeg`. The exact corresponding source, build script, FFmpeg configuration and archive checksums are published beside each Windows ZIP as `ShotMap-<version>-ffmpeg-source.zip`. The libraries are unmodified upstream sources built as DLLs, so you can replace them with your own build; the source ZIP includes `PORTABLE-MEDIA.md` with the rebuild steps. macOS builds do not bundle FFmpeg.

### Noto Sans CJK SC Bold

- File: `Sources/ShotMapApp/Resources/Fonts/NotoSansCJKsc-Bold.otf`
- Version: 2.004
- Upstream release: <https://github.com/notofonts/noto-cjk/releases/tag/Sans2.004>
- SHA-256: `b5f0d1a190a7f9b43c310a8850630af12553df32c4c050543f9059732d9b4c0a`
- Copyright: © 2014–2021 Adobe. “Noto” is a trademark of Google.
- License: SIL Open Font License, Version 1.1

The font file is an unmodified upstream copy. It is bundled only so exported title watermarks render consistently; it is registered for the app process and is not installed into the user's system font library. The complete license text is provided in [ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt](../ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt).

### Tabler Icons Outline

- Files: `Sources/ShotMapApp/Resources/tabler-*.svg`, `website/assets/tabler-icons.svg`
- Version: 3.57.0
- Upstream release: <https://github.com/tabler/tabler-icons/tree/v3.57.0>
- Copyright: © 2020–2026 Paweł Kuna
- License: MIT License

ShotMap bundles unmodified Tabler Icons Outline SVGs and renders them as native template images, so their strokes adopt the active light or dark appearance. The website uses original Tabler paths inline for check marks and in `website/assets/tabler-icons.svg` for download and GitHub actions. The complete license text is provided in [ThirdPartyLicenses/TablerIcons-MIT.txt](../ThirdPartyLicenses/TablerIcons-MIT.txt).

### Build-only packaging tools

- `dmgbuild` 1.6.7 — MIT License
- `ds-store` 1.3.3 — MIT License
- `mac-alias` 2.2.3 — MIT License

These tools generate and verify the DMG during a local release build only. They are not bundled with, linked into, or executed by the distributed app.

## 中文

### MediaPlayback

应用内置共享的 macOS 播放与定位模块 MediaPlayback，[MIT 许可证](../Vendor/MediaPlayback/LICENSE)随应用提供。

### ClipGlanceKit (NextFramePlayerKit 0.x)

启用本地 Kit 的构建包含 NextFramePlayer（MIT，© 2026 NextFramePlayer contributors）及其 MediaPlayback 源码快照。完整许可证分别随应用存放在 `Contents/Resources/Licenses/NextFramePlayer-MIT-LICENSE.txt` 和 `NextFramePlayer-MediaPlayback-LICENSE.txt`，Kit 资源 bundle 内也包含其 Tabler 许可证。

### libwebp

ShotMap 内置 libwebp 1.6.0，用于 WebP 编码。[BSD 风格许可证](../Sources/CWebP/COPYING)和[专利授权](../Sources/CWebP/PATENTS)随应用一并提供。项目地址：https://github.com/webmproject/libwebp。

### FFmpeg（仅 Windows 构建）

Windows 版在 `ffmpeg/bin` 内置 FFmpeg 9.1，即 `ffmpeg.exe`、`ffprobe.exe` 及其动态库。ShotMap 以独立进程调用它们，用于读取视频信息、取帧和无损 WebP 编码。本软件使用了 [FFmpeg 项目](https://ffmpeg.org/)的库，许可为 LGPLv2.1 或更新版本。随包构建已关闭 GPL、version 3、nonfree、网络和设备相关组件；libwebp 与 zlib 以静态方式链入，继续遵循各自的许可证。

完整许可证原文随应用存放在 `LICENSES/FFmpeg`。对应的确切源码、构建脚本、FFmpeg 编译配置和压缩包校验值，随每个 Windows ZIP 以 `ShotMap-<版本>-ffmpeg-source.zip` 一并发布。这些库是未经修改的上游源码编译出的 DLL，可以替换为自己的构建，重建步骤见源码包内的 `PORTABLE-MEDIA.md`。macOS 构建不包含 FFmpeg。

### Noto Sans CJK SC Bold

- 文件：`Sources/ShotMapApp/Resources/Fonts/NotoSansCJKsc-Bold.otf`
- 版本：2.004
- 上游发布：<https://github.com/notofonts/noto-cjk/releases/tag/Sans2.004>
- SHA-256：`b5f0d1a190a7f9b43c310a8850630af12553df32c4c050543f9059732d9b4c0a`
- 版权：© 2014–2021 Adobe。“Noto”是 Google 的商标。
- 许可证：SIL Open Font License，Version 1.1

该字体文件为未经修改的上游副本，仅用于使导出的标题水印保持一致。它只为应用进程注册，不会安装到用户的系统字体库。完整许可证原文见 [ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt](../ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt)。

### Tabler Icons Outline

- 文件：`Sources/ShotMapApp/Resources/tabler-*.svg`、`website/assets/tabler-icons.svg`
- 版本：3.57.0
- 上游发布：<https://github.com/tabler/tabler-icons/tree/v3.57.0>
- 版权所有：© 2020–2026 Paweł Kuna
- 许可证：MIT License

ShotMap 原样内置 Tabler Icons Outline SVG，并以原生模板图像进行渲染，使描边能随浅色或深色外观自动适配。官网将原始 Tabler 图标路径用于功能清单的勾选符号，并保存在 `website/assets/tabler-icons.svg` 供下载和 GitHub 操作使用。完整许可证原文见 [ThirdPartyLicenses/TablerIcons-MIT.txt](../ThirdPartyLicenses/TablerIcons-MIT.txt)。

### 仅构建时使用的打包工具

- `dmgbuild` 1.6.7 — MIT License
- `ds-store` 1.3.3 — MIT License
- `mac-alias` 2.2.3 — MIT License

这些工具仅在本地发布构建期间生成和验证 DMG；它们不会被打包、链接或在发行版应用中执行。

## 日本語

### MediaPlayback

macOS の再生と位置指定を共通化する MediaPlayback を使用しています。[MIT ライセンス](../Vendor/MediaPlayback/LICENSE)はアプリに同梱されています。

### ClipGlanceKit (NextFramePlayerKit 0.x)

ローカル Kit を有効にしたビルドには、NextFramePlayer（MIT、© 2026 NextFramePlayer contributors）とその MediaPlayback ソーススナップショットが含まれます。完全なライセンスは `Contents/Resources/Licenses` 内の `NextFramePlayer-MIT-LICENSE.txt` と `NextFramePlayer-MediaPlayback-LICENSE.txt` にあり、Kit のリソースバンドルには Tabler のライセンスも含まれます。

### libwebp

ShotMap は WebP のエンコードに libwebp 1.6.0 を使用します。[BSD 形式のライセンス](../Sources/CWebP/COPYING)と[特許許諾](../Sources/CWebP/PATENTS)はアプリに同梱されています。配布元：https://github.com/webmproject/libwebp。

### FFmpeg（Windows ビルドのみ）

Windows 版は `ffmpeg/bin` に FFmpeg 9.1（`ffmpeg.exe`、`ffprobe.exe` と各共有ライブラリ）を同梱しています。ShotMap はこれらを別プロセスとして起動し、動画情報の読み取り、フレーム抽出、可逆 WebP エンコードに使います。本ソフトウェアは [FFmpeg プロジェクト](https://ffmpeg.org/)のライブラリを LGPLv2.1 以降で使用しています。同梱ビルドでは GPL、version 3、nonfree、ネットワーク、デバイス関連のコンポーネントを無効にし、libwebp と zlib は静的リンクのまま各自のライセンスに従います。

完全なライセンス原文は `LICENSES/FFmpeg` に同梱しています。対応する正確なソース、ビルドスクリプト、FFmpeg の configure 設定、アーカイブのチェックサムは、各 Windows ZIP と並べて `ShotMap-<バージョン>-ffmpeg-source.zip` として公開します。ライブラリは未改変の上流ソースを DLL としてビルドしたものなので、独自ビルドに差し替えられます。再ビルド手順はソース ZIP 内の `PORTABLE-MEDIA.md` にあります。macOS ビルドには FFmpeg を含みません。

### Noto Sans CJK SC Bold

- ファイル：`Sources/ShotMapApp/Resources/Fonts/NotoSansCJKsc-Bold.otf`
- バージョン：2.004
- アップストリームリリース：<https://github.com/notofonts/noto-cjk/releases/tag/Sans2.004>
- SHA-256：`b5f0d1a190a7f9b43c310a8850630af12553df32c4c050543f9059732d9b4c0a`
- 著作権：© 2014–2021 Adobe。“Noto”は Google の商標です。
- ライセンス：SIL Open Font License, Version 1.1

このフォントファイルは改変していないアップストリームのコピーです。書き出したタイトルウォーターマークを一貫して描画するためだけに同梱しています。アプリケーションプロセスにのみ登録され、ユーザーのシステムフォントライブラリにはインストールされません。完全なライセンス原文は [ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt](../ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt) にあります。

### Tabler Icons Outline

- ファイル：`Sources/ShotMapApp/Resources/tabler-*.svg`、`website/assets/tabler-icons.svg`
- バージョン：3.57.0
- アップストリームリリース：<https://github.com/tabler/tabler-icons/tree/v3.57.0>
- 著作権：© 2020–2026 Paweł Kuna
- ライセンス：MIT License

ShotMap には未改変の Tabler Icons Outline SVG が同梱されており、ネイティブのテンプレート画像として描画されます。これにより、アウトラインはライト／ダーク外観に自動的に適応します。ウェブサイトでは、機能一覧のチェックマークにオリジナルのパスをインラインで使用し、ダウンロードと GitHub の操作用アイコンは `website/assets/tabler-icons.svg` に収録しています。完全なライセンス原文は [ThirdPartyLicenses/TablerIcons-MIT.txt](../ThirdPartyLicenses/TablerIcons-MIT.txt) にあります。

### ビルド時のみ使用するパッケージングツール

- `dmgbuild` 1.6.7 — MIT License
- `ds-store` 1.3.3 — MIT License
- `mac-alias` 2.2.3 — MIT License

これらのツールはローカルのリリースビルド時にのみ DMG を生成・検証します。配布アプリには同梱、リンク、実行されません。
