# Changelog

All notable user-facing changes are recorded here. Stable releases remain
available on the [GitHub Releases page](https://github.com/ixiehao/ShotMap/releases).

## v0.2.30 — 2027-01-01

### English

- The macOS manual frame editor uses the lightweight native NextFramePlayerKit 0.2.2 for playback, precise seeking, scrubbing, and frame stepping. Automatic storyboard selection and export continue to use the native media pipeline.

### 中文

- macOS 手动选帧编辑器采用轻量原生 NextFramePlayerKit 0.2.2，支持播放、精确定位、拖动与逐帧浏览；自动分镜选帧与导出继续使用原生媒体流程。

### 日本語

- macOS の手動フレームエディタは軽量なネイティブ NextFramePlayerKit 0.2.2 を使用し、再生、正確なシーク、スクラブ、コマ送りに対応します。自動コンタクトシートの選定と書き出しはネイティブの処理を引き続き利用します。

### 한국어

- macOS 수동 프레임 편집기는 경량 네이티브 NextFramePlayerKit 0.2.2를 사용하여 재생, 정확한 탐색, 스크러빙 및 프레임 이동을 지원합니다. 자동 스토리보드 선택 및 내보내기는 기존 네이티브 미디어 처리 방식을 사용합니다.

macOS 13 or later. Separate Apple Silicon and Intel DMGs, signed with Developer ID and Apple-notarized.

## v0.2.28 — 2026-12-26

### English

- The Manual Frame Editor now uses NextFramePlayerKit 0.2.2 for playback, precise seeking and frame-by-frame navigation. Playback, the preview and timecode stay synchronized, including when scrubbing or replaying from the end.
- Improved handling of media changes, loading, playback errors and unsupported sources. ShotMap retains its automatic frame selection and storyboard export workflow.

### 中文

- 手动选帧编辑器采用 NextFramePlayerKit 0.2.2 处理播放、精确定位与逐帧浏览，改进拖动定位及片尾重播时画面、播放状态与时间码的同步。
- 改善换片、加载、播放错误与不支持媒体的处理。ShotMap 保留自动选帧与分镜图导出流程。

### 日本語

- 手動フレームエディタに NextFramePlayerKit 0.2.2 を採用し、再生、正確なシーク、コマ送りを改善しました。スクラブ時や動画末尾からの再生時も、プレビュー、再生状態、タイムコードが連動します。
- 動画の切り替え、読み込み、再生エラー、非対応メディアへの対応を改善しました。自動コマ選択とコンタクトシートの書き出しは引き続き利用できます。

### 한국어

- 수동 프레임 편집기에 NextFramePlayerKit 0.2.2를 적용해 재생, 정확한 탐색 및 프레임 단위 이동을 개선했습니다. 스크러빙하거나 영상 끝에서 다시 재생할 때도 미리보기, 재생 상태, 타임코드가 동기화됩니다.
- 동영상 전환, 로딩, 재생 오류 및 지원하지 않는 미디어의 처리를 개선했습니다. 자동 프레임 선택과 스토리보드 내보내기 기능은 계속 제공됩니다.

macOS 13 or later. Separate Apple Silicon and Intel DMGs. Ad-hoc signed, not notarized.

## v0.2.27 — 2026-12-24

### English

- Use the mouse wheel or trackpad over the video preview or timeline filmstrip to seek. Hold Option for finer control. The video preview, playhead and timecode stay in sync.

### 中文

- 在视频预览或时间轴缩略图条上，用鼠标滚轮或触控板前进、后退，按住 Option 可细调。画面、播放头和时间码同步更新。

### 日本語

- 動画プレビューやタイムラインのサムネイル列をマウスホイールやトラックパッドでスクロールして移動できます。Option キーを押すと細かく調整でき、映像・再生ヘッド・タイムコードが連動します。

### 한국어

- 동영상 미리보기나 타임라인 썸네일 위에서 마우스 휠 또는 트랙패드로 앞뒤로 이동합니다. Option 키를 누르면 미세 조정할 수 있으며, 영상과 재생 헤드, 타임코드가 함께 바뀝니다.

macOS 13 or later. Separate Apple Silicon and Intel DMGs. Ad-hoc signed, not notarized.

## v0.2.26 — 2026-12-23

### English

Choose a recognition level in **ShotMap → Settings**.

- **Fast** skips an extra search when every slot already has a verified frame.
- **Standard** is the default and uses the full search to balance coverage, sharpness, and speed.
- **Long Video** speeds up selection for videos of 10 minutes or longer. It falls back to Standard if it cannot fill the grid.
- **Vision Enhanced** compares nearby, similar-looking frames to reduce duplicates. It can take longer and requires macOS 14 or later.

Separate Apple Silicon and Intel DMGs for macOS 13 or later. Ad-hoc signed, not notarized.

### 中文

在 **ShotMap → 设置** 中选择帧识别等级。

- **快速**适合快速浏览。每格已有核验画面时，省去一轮补查。
- **标准（默认）**使用完整搜索，兼顾场景覆盖、清晰度和耗时。
- **长片优化**加快 10 分钟及以上视频的选帧。画面不足以填满网格时，自动回退到标准档。
- **Vision 增强**额外比较时间接近、画面相似的帧以减少重复。可能更耗时，需要 macOS 14 或更新版本。

Apple Silicon 和 Intel 独立安装包支持 macOS 13 或更新版本，采用 ad-hoc 签名，未公证。

### 日本語

**ShotMap → 設定**で認識レベルを選べます。

- **高速**では、すべての枠に確認済みのフレームがあれば追加の検索を省きます。
- **標準（既定）**では全段階の検索を使い、場面の網羅性、鮮明さ、処理時間のバランスを取ります。
- **長尺優先**では10分以上の動画の選択を高速化し、必要な枚数がそろわなければ標準に切り替えます。
- **Vision 強化**では時間が近く似たフレームを追加比較し、重複を減らします。処理に時間がかかる場合があり、macOS 14以降が必要です。

macOS 13以降向けのApple Silicon版とIntel版を個別に提供。ad-hoc署名済み、公証なし。

### 한국어

**ShotMap → 설정**에서 인식 수준을 선택할 수 있습니다.

- **빠르게**는 모든 칸에 검증한 프레임이 있으면 추가 검색을 생략합니다.
- **표준(기본값)**은 전체 검색을 실행해 장면 범위, 선명도, 처리 시간의 균형을 맞춥니다.
- **긴 영상**은 10분 이상 영상의 프레임 선택을 가속합니다. 필요한 프레임이 부족하면 표준으로 다시 선택합니다.
- **Vision 향상**은 시간상 가깝고 비슷한 프레임을 추가로 비교해 중복을 줄입니다. 더 오래 걸릴 수 있으며 macOS 14 이상이 필요합니다.

macOS 13 이상용 Apple Silicon 및 Intel DMG를 각각 제공합니다. ad-hoc 서명으로 배포되며 공증은 받지 않았습니다.

## v0.2.21 — 2026-12-18

### English

- Fixed an occasional crash in the Manual Frame Editor.

### 中文

- 修复手动选帧界面偶发崩溃。

### 日本語

- 手動フレーム選択画面でまれにクラッシュする問題を修正しました。

### 한국어

- 수동 프레임 선택 화면에서 간헐적으로 앱이 종료되는 문제를 수정했습니다.

macOS 13+ · Apple Silicon / Intel · Ad-hoc signed, without Apple notarization.

## v0.2.20 — 2026-11-20

### English

- Improved automatic update checks. Help keeps a separate command to check for updates.
- Added a dedicated Language menu with Follow System and refreshed the About panel.

### 中文

- 修复自动更新检查。「帮助」菜单保留独立的「检查更新…」。
- 新增独立的「语言」菜单和「跟随系统」选项，并更新「关于」面板。

### 日本語

- 自動更新確認を改善し、「ヘルプ」に手動で確認する項目を設けました。
- 独立した「言語」メニューに「システムに従う」を追加し、「このアプリについて」を更新しました。

### 한국어

- 자동 업데이트 확인을 개선하고 도움말 메뉴에 수동 확인 항목을 마련했습니다.
- 별도 언어 메뉴에 시스템 설정 사용 옵션을 추가하고 정보 창을 개선했습니다.

macOS 13+ · Apple Silicon / Intel · 7 languages

## v0.2.19 — 2026-11-20

### English

- Export storyboards as WebP.
- Optionally show video details on the storyboard.

### 中文

- 支持导出 WebP 分镜图。
- 可在分镜图中显示视频信息。

### 日本語

- WebP 形式で分鏡画像を書き出せるようになりました。
- 動画の情報を分鏡画像に表示できます。

### 한국어

- 스토리보드를 WebP로 내보낼 수 있습니다.
- 스토리보드에 동영상 정보를 표시할 수 있습니다.

macOS 13+ · Apple Silicon / Intel · 7 languages

## v0.2.18 — 2026-11-06

### English

- Separate installers for Apple Silicon and Intel.
- Improved batch processing, frame selection, and saving.
- Fixed queue numbering and window size after clearing the queue.

### 中文

- 分别提供 Apple Silicon 和 Intel 安装包。
- 提升批量处理、选帧与保存的稳定性。
- 修复列表序号显示及清空后窗口尺寸恢复问题。

### 日本語

- Apple Silicon／Intel 別のインストーラを提供。
- 一括処理、コマ選択、保存の安定性を改善。
- キューの連番表示と、クリア後のウインドウサイズを修正。

### 한국어

- Apple Silicon과 Intel용 설치 파일을 각각 제공합니다.
- 일괄 처리, 프레임 선택과 저장의 안정성을 개선했습니다.
- 목록 번호 표시와 목록을 비운 뒤 창 크기 복원 문제를 수정했습니다.

macOS 13+ · Apple Silicon / Intel · 7 languages

## v0.2.17 — 2026-11-01

### English

- New workspace, frame editor, and logo.
- Timeline markers; Smart Select keeps your manual choices.
- Improved frame selection; exports use your latest settings.

macOS 13+ · Apple Silicon and Intel.

### 中文

- 更新工作区、手动选帧界面与 Logo。
- 新增时间轴标记，智能选帧保留手动选择。
- 改进取帧，导出使用最新设置。

macOS 13+ · 支持 Apple Silicon 与 Intel。

### 日本語

- ワークスペース、手動コマ選択画面、ロゴを刷新。
- 選択位置をタイムラインに表示。自動選択でも手動の選択を保持。
- コマ選択を改善し、最新の設定で書き出し。

macOS 13 以降 · Apple Silicon / Intel 対応。

### 한국어

- 작업 화면, 수동 프레임 선택 화면과 로고를 새롭게 바꿨습니다.
- 타임라인에 선택 위치를 표시하고, 자동 선택 시 수동 선택을 유지합니다.
- 프레임 선택을 개선하고, 최신 설정으로 내보냅니다.

macOS 13 이상 · Apple Silicon 및 Intel 지원.

## v0.2.16 — 2026-10-26

### English

- Seven interface languages; English appears first in the language menu.
- Fixed unnecessary conversion advice for invalid or damaged video files.

macOS 13+ · Apple Silicon and Intel.

### 中文

- 支持七种界面语言，语言菜单中 English 排在首位。
- 修复无效或损坏的视频文件被错误建议转码的问题。

macOS 13+ · 支持 Apple Silicon 与 Intel。

### 日本語

- 7 言語に対応。言語メニューは English を先頭に表示します。
- 無効・破損した動画ファイルに不要な変換案内を表示する問題を修正しました。

macOS 13 以降 · Apple Silicon / Intel 対応。

### 한국어

- 7개 인터페이스 언어를 지원하며, 언어 메뉴 맨 위에 English를 표시합니다.
- 유효하지 않거나 손상된 동영상 파일에 불필요한 변환을 안내하던 문제를 수정했습니다.

macOS 13 이상 · Apple Silicon 및 Intel 지원.

## v0.2.15 — 2026-10-25

### English

- Now in seven languages, adding French, Russian, Spanish, and Korean. English appears first in the language menu.
- Faster manual frame capture, smoother previews and playback, more reliable batch imports, and a smaller app.

macOS 13+ · Apple Silicon and Intel.

### 中文

- 新增法语、俄语、西班牙语、韩语，现已支持七种语言；语言菜单中 English 排在首位。
- 手动取帧更快，预览与播放更流畅，批量导入更稳定，应用体积更小。

macOS 13+ · 支持 Apple Silicon 与 Intel。

### 日本語

- フランス語、ロシア語、スペイン語、韓国語を追加し、7 言語に対応。言語メニューは English を先頭に表示します。
- 手動のフレーム取得を高速化し、プレビューと再生、動画の一括読み込みを改善。アプリ容量も削減しました。

macOS 13 以降 · Apple Silicon / Intel 対応。

### 한국어

- 프랑스어, 러시아어, 스페인어, 한국어를 추가해 7개 언어를 지원합니다. 언어 메뉴에서 English가 맨 위에 표시됩니다.
- 수동 프레임 추출 속도, 미리보기와 재생, 동영상 일괄 가져오기를 개선하고 앱 용량을 줄였습니다.

macOS 13 이상 · Apple Silicon 및 Intel 지원.

## v0.2.14 — 2026-10-17

### English

- Reduced repeated frame decoding and selection calculations while preserving existing selection rules.
- Improved image memory management, task cancellation, and saving reliability.
- Fixed repeated frame stepping, manual editor window lifecycle, and status messages after language changes.
- Refined the in-app ShotMap mark, grid-choice outline, and background-colour selection ring for cleaner small-control edges.
- Kept the Canvas row inside narrow English settings panels and reduced its background palette to five useful colours, ordered light to dark.

### 中文

- 减少重复取帧与筛选计算，保留现有选帧规则。
- 优化图片内存管理、任务取消与保存可靠性。
- 修复连续逐帧定位、手动窗口生命周期及语言切换后的状态提示。
- 细化应用内 ShotMap 标识、分镜网格选中边框与底色选择环的小尺寸边缘表现。
- 修复英文窄侧栏中“底色”选项越界；底色精简为 5 种实用颜色，并按从浅到深排列。

### 日本語

- 既存の選択ルールを維持しながら、重複するフレーム取得と選択処理を削減しました。
- 画像のメモリ管理、タスクのキャンセル、保存処理の信頼性を改善しました。
- 連続したコマ送り、手動選択ウインドウの開閉、言語切り替え後のステータス表示を修正しました。
- アプリ内の ShotMap マーク、グリッド選択の枠線、背景色選択リングを、小さな操作部でも滑らかに見えるよう整えました。
- 英語表示の狭い設定パネルでキャンバス色の行がはみ出す問題を修正し、背景色を明るい順に並べた 5 色へ絞りました。

## v0.2.13

### English

- Refreshed the workspace and Manual Frame Editor for a clearer, more focused workflow in Light and Dark mode.
- Made grid choices, queue controls, and the ShotMap icon easier to recognise at a glance.
- Updated the website and three README files with real *Tears of Steel* captures and shorter installation guidance. Demo footage is credited under CC BY 3.0.

### 中文

- 优化主工作区与手动选帧窗口，浅色、深色模式下的操作层级更清晰、更专注。
- 网格选择、队列操作和 ShotMap 图标更容易一眼识别。
- 官网与三语 README 更新为真实的《Tears of Steel》运行截图，并保留更简洁的安装说明；演示视频采用 CC BY 3.0 许可。

### 日本語

- ワークスペースと手動フレーム選択を改善し、ライト／ダークの両方で、より見やすく集中できる操作画面にしました。
- グリッド選択、キュー操作、ShotMap アイコンをひと目で認識しやすくしました。
- 公式サイトと 3 言語の README を実際の *Tears of Steel* キャプチャへ更新し、インストール案内を簡潔にしました。デモ映像は CC BY 3.0 です。

## v0.2.12

### English

- Consolidated the product identity under **ShotMap**, with the Chinese product label **视频一键拼图**.
- Updated the app name, About and Help views, DMG installer, README files, website, and public product imagery in English, Chinese, and Japanese. GitHub links, update checks, and the official Pages address use the ShotMap URLs.
- Refreshed the existing real product captures with the new name while preserving their original footage and workflows.
- Batch-complete messages now follow the current app language when you switch languages after a run.

### 中文

- 产品标识统一为 **ShotMap**；中文产品名调整为 **视频一键拼图**。
- 已同步更新应用名称、“关于”与帮助界面、DMG 安装器、README、官网及公开产品截图，覆盖英文、中文和日文；GitHub 链接、应用内更新检查和官网地址均使用 ShotMap URL。
- 在保留原始演示视频内容与操作流程的前提下，更新现有真实产品截图中的品牌文字。
- 批处理结束后再切换语言，完成提示也会立即显示为当前界面语言。

### 日本語

- プロダクトの表記を **ShotMap** に統一しました。中国語の製品名も **视频一键拼图** に更新しています。
- アプリ名、「情報」とヘルプ、DMG インストーラ、README、Web サイト、公開プロダクト画像を英語・中国語・日本語で更新しました。GitHub リンク、アプリ内の更新確認、公式 Pages の URL は ShotMap URL を使用します。
- 元の映像素材と操作フローはそのままに、既存の実機キャプチャ内のブランド表記を更新しました。
- バッチ処理後に表示言語を切り替えた場合も、完了メッセージが現在の言語にすぐ切り替わります。

## v0.2.11

### English

- Refreshed the whole workspace with a consistent Tabler Icons Outline system, including the queue, preview, settings, batch controls, and Manual Frame Editor.
- Improved the visual hierarchy of icon labels, section badges, and action controls in both Light and Dark appearance modes, so common tasks are easier to find at a glance.
- Bundled the local icon assets and added their MIT attribution to the app's notices.

### 中文

- 全面采用统一的 Tabler Icons Outline 图标系统，覆盖视频队列、预览、设置、批处理控制和手动选帧窗口。
- 优化浅色与深色模式下的图标标签、分区标识和操作控件层级，让常用功能更易识别。
- 内置本地图标资源，并在项目声明中补充相应的 MIT 致谢。

### 日本語

- キュー、プレビュー、設定、バッチ操作、手動フレーム選択を含むワークスペース全体を、統一した Tabler Icons Outline のアイコン体系へ刷新しました。
- ライト／ダーク表示の両方で、アイコン付きラベル、セクションバッジ、操作コントロールの情報階層を改善し、よく使う機能を見つけやすくしました。
- ローカルのアイコン素材を同梱し、プロジェクトの表記に MIT ライセンスの帰属情報を追加しました。

## v0.2.10

### English

- Made the first storyboard preview progressive: a stable grid appears immediately, representative frames fill their final positions in order, then sharper captures replace them in place.
- Made Manual Frame Editor candidate loading and Apply faster by decoding the chosen moment first and expanding to nearby frames only when motion blur, a dissolve, or a decode failure needs recovery.
- Kept action-heavy material protected: low-clarity and movement-risk frames still use the full local sharpness search instead of trading image quality for speed.
- Improved Manual Frame Editor reliability and accessibility: it remembers its size and position, no longer offers an unrecoverable minimise action, keeps selections when appearance changes, and supports Escape / Command–Return shortcuts.
- Improved media-error guidance and added stricter universal-build, concurrency, and release verification gates for contributors.

### 中文

- 首次生成分镜图改为渐进预览：网格会立即出现，代表性画面按最终位置依次填入，随后在原位替换为更清晰的精修画面。
- 手动选帧候选区与“应用并保存”改为先取目标时刻；仅在运动模糊、转场或取帧失败时才扩展到相邻帧，减少不必要的解码等待。
- 动作素材继续受到保护：清晰度不足或存在运动风险的画面仍会执行完整局部清晰度搜索，不以速度牺牲画质。
- 提升手动选帧窗口的可靠性与辅助功能：记住位置和尺寸，移除无法恢复的最小化操作，切换外观时保留选择，并支持 Escape / Command–Return 快捷键。
- 改进媒体错误提示，并为贡献者增加更严格的通用构建、并发与发布验证流程。

### 日本語

- 最初の絵コンテ表示を段階的にしました。安定したグリッドをすぐに表示し、代表フレームを最終位置へ順に配置した後、より鮮明なフレームへその場で置き換えます。
- 手動フレーム選択の候補読み込みと「適用して保存」を高速化しました。まず指定時刻を取得し、モーションブラー、ディゾルブ、取得失敗時だけ近傍フレームを追加で調べます。
- 動きの多い素材の品質は維持します。低鮮明度または動きのリスクがあるフレームでは、速度優先で画質を落とさず、従来どおり局所的な鮮明度検索を行います。
- 手動フレーム選択ウインドウの信頼性とアクセシビリティを改善しました。位置とサイズを記憶し、復元不能な最小化操作をなくし、表示モード変更時も選択を保持し、Escape / Command–Return に対応します。
- メディアエラーの案内を改善し、貢献者向けに Universal Build、並行性、リリース検証をより厳格にしました。

## v0.2.9

### English

- Hotfix: corrected appearance switching so text, settings, and controls immediately use the matching semantic colours in Light and Dark mode, including the Manual Frame Editor.
- Optimised the AVFoundation and Vision pipeline for macOS 27: batch precise frame extraction, reuse Vision previews, and avoid redundant decoding.
- Added adaptive 3 × 3 / 4 × 4 low-resolution broad scans with full-resolution final-frame retrieval, while preserving the existing visual-quality rules.
- Added text-region-first screening with OCR fallback to keep title cards and warnings out without penalising ordinary subtitles.

### 中文

- 热修复：修正显示模式切换；浅色与深色模式下的文字、设置项和控件会立即使用匹配的语义颜色，“手动选择画面”窗口也已同步。
- 借助 macOS 27 的 AVFoundation 与 Vision 调度能力优化处理管线：批量精确取帧、复用 Vision 预览，并减少重复解码。
- 为 3 × 3 / 4 × 4 增加自适应低分辨率粗筛与最终高分辨率回读，同时保持既有画质判断规则。
- 新增“文字区域优先、OCR 回退”的筛选方式：继续拦截封面和警告图，不误伤普通字幕。

### 日本語

- 修正：表示モード切り替えを修正しました。ライト／ダークで文字・設定項目・コントロールが直ちに正しいセマンティックカラーへ切り替わり、手動フレーム選択画面にも適用されます。
- macOS 27 の AVFoundation と Vision の実行特性を活かし、精密フレーム抽出のバッチ化、Vision プレビューの再利用、重複デコードの削減を行いました。
- 3 × 3 / 4 × 4 では低解像度の粗い走査と最終フレームの高解像度取得を適応的に行い、既存の画質判定を維持します。
- テキスト領域の検出を優先し、必要時のみ OCR にフォールバックすることで、通常の字幕を避けつつ表紙・警告画面を除外します。

## v0.2.8

### English

- Improved the manual frame-selection window with a redesigned player, timeline, and candidate gallery layout.
- Added storyboard background-colour selection to Frame settings.

### 中文

- 优化手动选帧窗口：重做整体布局为“播放器 + 时间线 + 候选画廊”。
- 在“画面”设置中增加“底色”选择。

### 日本語

- 手動フレーム選択ウインドウを、プレーヤー、タイムライン、候補ギャラリーの構成に再設計しました。
- 「画面」設定に絵コンテの背景色選択を追加しました。

## v0.2.7

### English

- Refined the Batch Studio’s three-column layout, spacing, minimum window size, and queue scrolling.
- Redrew the original vector icon system and improved preview-navigation contrast in Light and Dark modes.

### 中文

- 全面重构批处理工作台的三栏布局、间距、最小窗口尺寸与队列滚动体验。
- 重绘全套原创矢量界面图标；提升浅色与深色模式下预览翻页按钮的辨识度。

### 日本語

- バッチ作業画面の 3 カラム構成、余白、最小ウインドウサイズ、キューのスクロール体験を改善しました。
- オリジナルのベクターアイコンを再設計し、ライト／ダーク表示でのプレビュー移動ボタンの視認性を高めました。

## v0.2.6

### English

- Added Light, Dark, and System appearance modes; improved window restoration and three-language layouts.
- Improved large-batch reliability with background saves, low-memory history, and clearer failure handling.

### 中文

- 新增浅色、深色与跟随系统外观；优化窗口恢复和三语言布局。
- 提升超大批次稳定性：后台保存、低内存历史预览与更准确的失败处理。

### 日本語

- ライト、ダーク、システム連動表示を追加し、ウインドウ復元と 3 言語レイアウトを改善しました。
- バックグラウンド保存、省メモリ履歴、明確な失敗処理で大規模バッチを安定化しました。

## v0.2.5

### English

- Added GitHub update reminders in the main window, About panel, and Help menu.
- Update checks read public release metadata only; no video or usage data is sent.

### 中文

- 新增 GitHub 更新提醒：主界面、关于与帮助均可直接前往下载新版本。
- 更新检查仅读取公开版本信息，不上传视频或使用数据。

### 日本語

- メイン画面、情報画面、ヘルプメニューに GitHub の更新通知を追加しました。
- 更新確認は公開リリース情報のみを読み取り、動画や利用データを送信しません。

## v0.2.4

### English

- Batch runs can safely pause/resume or stop with confirmation; a pause takes effect after the current video is saved.
- A failed video no longer stops the queue; review its error and retry only failed items afterward.

### 中文

- 批处理新增安全暂停/继续与停止确认；暂停会在当前影片保存后生效，可调整未处理影片的配置。
- 单个影片失败不会中断队列；结束后可查看失败原因并仅重试失败项。

### 日本語

- バッチ処理に確認付きの安全な一時停止・再開・停止を追加。停止は現在の動画を保存した後に反映されます。
- 1 本の失敗でキュー全体は止まらず、終了後に原因を確認して失敗分だけ再試行できます。

## v0.2.3

### English

- Added manual frame selection: browse candidates, use Smart Select, then fine-tune before creating the storyboard.
- Browse batch results with previous/next controls and open the saved image’s folder directly.
- Improved batch reliability and memory protection for large exports.
- Redesigned the DMG with an aligned drag-to-Applications layout and automatic final-package and universal-binary validation.
- Replaced the synthetic README sample with an owner-shot real-world result and refreshed the three-language visual install guides.

### 中文

- 新增手动选择画面：可浏览候选截图、智能一键选帧，再按需微调后生成。
- 批量结果支持左右切换；保存后可直接打开所在目录。
- 优化批处理稳定性与大尺寸导出的内存保护。
- 重新设计 DMG 安装器：应用、箭头与“应用程序”对齐，并自动校验最终安装包与双架构。
- README 改用项目所有者自摄视频的真实生成案例，并更新三语图文安装指南。

### 日本語

- 手動フレーム選択を追加：候補を確認し、スマート選択後に調整してから生成できます。
- バッチ結果を前後に切り替えられ、保存後は画像のフォルダを直接開けます。
- バッチ処理の安定性と大きな出力時のメモリ保護を改善しました。
- DMG を再設計し、アプリ・矢印・「アプリケーション」を整列。最終 DMG と Universal Binary を自動検証します。
- README を所有者撮影の実例に更新し、3 言語の画像付きインストールガイドを刷新しました。

## v0.2.2 — Stable

### English

- Universal DMG for Apple Silicon and Intel Macs.
- English, 中文, and 日本語 interfaces with an easier language selector.
- Source, landscape, square, portrait, and common aspect layouts; aspect and
  width use matching dropdown panels.
- Batch processing, live previews, PNG/JPG, timecodes, and filename titles.
- The About panel links to developer ixiehao, the project, and feedback.

### 中文

- 同时支持 Apple Silicon 与 Intel Mac 的通用 DMG。
- 支持 English、中文、日本語；语言选择更易点击。
- 支持横屏、方屏、竖屏及常见比例；比例和宽度均使用统一的下拉选择面板。
- 支持批量视频、实时预览、PNG/JPG、时间码和文件标题水印。
- “关于”页提供开发者 ixiehao、项目主页和反馈入口。

### 日本語

- Apple Silicon / Intel Mac 向け Universal DMG。
- English、中文、日本語に対応し、言語選択を操作しやすく改善。
- 元動画、横長、正方形、縦長などの比率に対応。比率と幅を統一した
  ドロップダウンで選択可能。
- 複数動画、リアルタイムプレビュー、PNG/JPG、時刻表示、ファイル名タイトルに対応。
- 「情報」画面から開発者 ixiehao、プロジェクト、フィードバックを確認可能。
