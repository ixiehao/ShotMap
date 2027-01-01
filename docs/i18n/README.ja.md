<p><img src="../../website/assets/web-icon.webp" width="72" height="72" alt="ClipArray" /></p>

# ClipArray

> ClipArray の旧称は ShotMap です。以前のインストーラやスクリーンショットには旧名称が表示されることがあります。

[![最新リリース](https://img.shields.io/github/v/release/ixiehao/ClipArray?display_name=tag&label=release&color=2563eb)](https://github.com/ixiehao/ClipArray/releases/latest)
[![検証](https://img.shields.io/github/actions/workflow/status/ixiehao/ClipArray/ci.yml?branch=main&label=verify)](https://github.com/ixiehao/ClipArray/actions/workflows/ci.yml)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111827?logo=apple)](https://github.com/ixiehao/ClipArray/releases/latest)
[![MITライセンス](https://img.shields.io/badge/license-MIT-059669)](../../LICENSE)

[English](../../README.md) · [简体中文](README.zh-CN.md) · [Français](README.fr.md) · [Русский](README.ru.md) · [Español](README.es.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

<img src="../../website/assets/share-highlights-ja.png" width="820" alt="ClipArray (旧称 ShotMap) — 見どころから動画を探す。選んだ9コマの一覧画像にタイムコードを表示。" />

**macOS 版は7言語に対応：** English · 简体中文 · Français · Русский · Español · 日本語 · 한국어。ひとつのダウンロードにすべて含まれています。

**動画がたくさんあるとき、どれを開けばいい？** ClipArray は、動画のコマを一枚に並べる無料・オープンソースの Mac アプリです。自動で選ばれた候補から始め、タイムラインで残したい見どころのコマを選びます。

動画ごとに一覧画像を一枚保存し、必要に応じてファイル名とタイムコードを表示します。一覧を見比べるだけで、開く動画と見たい時刻がわかります。PNG・JPG・WebP に一括でも書き出せます。処理は Mac 上で完結します。

元動画にタグを付けて、個人用ライブラリからタグや場面を検索するなら [ClipLocate](https://ixiehao.github.io/ClipLocate/ja/) を使えます。

> **ここから始める：** [macOS 版をダウンロード](https://github.com/ixiehao/ClipArray/releases/latest) · Apple Silicon / Intel 別の DMG · macOS 13以降 · Apple Silicon / Intel Mac対応

> **[Windows プレビュー版 2](https://github.com/ixiehao/ClipArray/releases/tag/windows-v0.1.0-preview.2)** · Windows 11 x64 向けです。ZIP をすべて展開し、`ShotMap.exe` を起動します。.NET 10 Desktop Runtime、FFmpeg、ffprobe は同梱されており、別途インストールは不要です。プレビュー版は未署名です。

<a href="../../website/assets/tears-of-steel-storyboard.webp"><img src="../../website/assets/contact-sheet-1280.webp" width="820" alt="ClipArray で書き出した Tears of Steel の9コマとタイムコード" /></a>

> **デモ映像のクレジット：** *Tears of Steel*（2012）© Blender Foundation / Blender Institute、[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) ライセンス。この文書のスクリーンショットと操作デモに使用しています。

## 編集素材が多いときは、開く動画をコマ一覧で選ぶ。

素材ごとのコマ一覧を見比べ、開く動画を決めます。タイムコードを表示すれば、元の動画で同じ場面を探せます。

- **家族や個人の記録：** ファイルを一つずつ開かずに、誕生日、旅行、夕日、子どもの成長の場面を探せます。
- **動画フォルダの整理：** 各動画と同じフォルダに、場面を一覧できる画像を保存。必要ならタイムコードとファイル名も表示できます。

## 3ステップで場面を一枚に

| 1. 動画を追加 | 2. 場面を選ぶ | 3. 画像を保存 |
| --- | --- | --- |
| 動画を一つ、または複数まとめてドラッグします。 | 自動選択した候補から、必要なコマだけ手動で調整します。 | 元動画と同じフォルダにPNG・JPG・WebPで保存します。 |

<a href="../../website/assets/workspace-ja.webp"><img src="../../website/assets/workspace-ja-1280.webp" width="900" alt="Tears of Steelの場面を一枚にまとめるClipArrayの日本語ワークスペース" /></a>

## 場面もレイアウトも、自分で調整

- **まずは自動で選択：**鮮明で変化のある場面を優先し、黒い画面、ぼやけたコマ、よく似た場面をできるだけ減らします。
- **最後は自分で選べる：**動画プレビューやサムネイル列をマウスホイールやトラックパッドでスクロールして、好みのコマを探せます。Option キーで細かく調整できます。自動選択で追加するときも、すでに選んだコマは残ります。
- **複数の動画をまとめて整理：**一括処理に対応。準備できたコマからプレビューに表示し、処理中の動画が終わったところで一時停止できます。
- **見返しや共有がしやすい画像に：**PNG・JPG・WebPで保存。ファイル名やタイムコードを表示すれば、元動画の場面を探すときにも役立ちます。
- **レイアウトも調整：**3 × 3から8 × 8のグリッド、縦横比、画像の幅、背景色を選べます。
- **Macのためのアプリ：**ネイティブ設計で7言語に対応。ライト、ダーク、システムに合わせた外観を選べます。

MP4、MOV、MPEGなど、macOSが対応する動画形式を扱えます。

### 実際の操作を見る

完成した画像から手動コマ選択画面を開き、タイムラインで場面を探して候補を選び、保存する流れです。

<a href="../../website/assets/manual-ja.webp"><img src="../../website/assets/manual-ja-1280.webp" width="900" alt="タイムラインと候補を表示した ClipArray の手動コマ選択画面" /></a>

[操作デモ（アニメーション）を見る](../assets/video-to-storyboard-demo.gif)

## ダウンロードとインストール

[最新リリース](https://github.com/ixiehao/ClipArray/releases/latest)で、Apple製チップ（Mシリーズなど）搭載のMacは **Apple Silicon**、Intel Macは **Intel** を選んでください。`.dmg` を開き、**ClipArray.app**（旧バージョンは **ShotMap.app**）を「アプリケーション」へドラッグします。どちらにも7言語すべてが含まれています。

リリースページには、ダウンロードしたファイルを確認するためのSHA-256チェックサムもあります。ClipArrayはまだAppleの公証を受けていません。macOSに開発元の確認を求められた場合は、「アプリケーション」でControlキーを押しながらアプリをクリックし、「開く」を選んで、もう一度「開く」を確認してください。macOS全体のセキュリティ設定を下げる必要はありません。

### 表示言語を選ぶ

macOS のメニューバーの **言語** から変更できます。初期設定は **システムに従う** で、手動で選んだ言語は次回起動時も使われます。いつでもシステム設定に戻せます。変更はすぐに反映され、動画のキューも保持されます。

## 動画は手元に

動画はMacに残ります。ClipArrayはアカウント、追跡、クラウドアップロードを使わず、Electron、FFmpeg、Pythonランタイムも含みません。任意のアップデート確認ではGitHubの公開リリース情報だけを読み取り、動画や利用データを送信しません。

## ヘルプ、フィードバック、コミュニティ

- **初めての方へ：** [公式サイト](https://ixiehao.github.io/ClipArray/ja/)で製品紹介と実際の画面をご覧いただけます。
- **ヘルプ、不具合、機能の提案：** まず[サポート](../SUPPORT.md)をご確認ください。再現できる不具合や具体的な機能提案は[Issueフォーム](https://github.com/ixiehao/ClipArray/issues/new/choose)から送れます。
- **質問や使い方の共有：** [GitHub Discussions](https://github.com/ixiehao/ClipArray/discussions)へどうぞ。
- **開発に参加する：** [CONTRIBUTING.md](../CONTRIBUTING.md)をお読みください。セキュリティ上の問題には非公開の[脆弱性報告窓口](https://github.com/ixiehao/ClipArray/security/advisories/new)をご利用ください。
- **プロジェクト情報：** [CHANGELOG.md](../CHANGELOG.md) · [PRIVACY.md](../PRIVACY.md) · [開発者：ixiehao](https://github.com/ixiehao)

## 権利とライセンス

- ClipArrayのSwiftソース、文書、アプリアイコンは本プロジェクトのオリジナルであり、[MITライセンス](../../LICENSE)で公開しています。
- WebPのエンコードにはlibwebpを使用しています。分析SDKやMoviePrint素材は含みません。第三者のライセンスは[NOTICE.md](../NOTICE.md)をご覧ください。
- 同梱の[Tabler Icons Outline](https://github.com/tabler/tabler-icons) SVGは未改変で、[MITライセンス](../../ThirdPartyLicenses/TablerIcons-MIT.txt)に基づいて使用しています。Noto Sans CJKフォントは[SIL Open Font License 1.1](../../ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt)に基づきます。詳細は[NOTICE.md](../NOTICE.md)をご覧ください。
- 文書内のデモ映像は*Tears of Steel*（2012）© Blender Foundation / Blender Institute、[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)ライセンスです。
- 所有している、または解析の許可を得た動画だけを扱ってください。画像の生成は、元動画を公開・再配布する権利を付与しません。

## 開発・保守ドキュメント

[ドキュメント一覧](../README.md) · [開発と検証](../DEVELOPMENT.md) · [公式サイトの保守](../WEBSITE.md)

公式サイトのソースは `website/` に、開発・保守ドキュメントは `docs/` にあります。
