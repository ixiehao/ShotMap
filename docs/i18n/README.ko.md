<p><img src="../../website/assets/web-icon.webp" width="72" height="72" alt="ClipArray" /></p>

# ClipArray

> ClipArray의 이전 이름은 ShotMap입니다. 이전 설치 파일이나 스크린샷에는 옛 이름이 표시될 수 있습니다.

[![최신 릴리스](https://img.shields.io/github/v/release/ixiehao/ClipArray?display_name=tag&label=release&color=2563eb)](https://github.com/ixiehao/ClipArray/releases/latest)
[![검증](https://img.shields.io/github/actions/workflow/status/ixiehao/ClipArray/ci.yml?branch=main&label=verify)](https://github.com/ixiehao/ClipArray/actions/workflows/ci.yml)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111827?logo=apple)](https://github.com/ixiehao/ClipArray/releases/latest)
[![MIT 라이선스](https://img.shields.io/badge/license-MIT-059669)](../../LICENSE)

[English](../../README.md) · [简体中文](README.zh-CN.md) · [Français](README.fr.md) · [Русский](README.ru.md) · [Español](README.es.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

<img src="../../website/assets/share-highlights-ko.png" width="820" alt="ClipArray (이전 이름 ShotMap) — 하이라이트로 영상 찾기, 타임코드가 포함된 9개 프레임의 스토리보드." />

**macOS 앱은 7개 언어를 지원합니다:** English · 简体中文 · Français · Русский · Español · 日本語 · 한국어. 하나의 설치 파일에 모두 포함되어 있습니다.

**영상이 이렇게 많은데 어떤 파일을 열어야 할까요?** ClipArray은 영상의 프레임을 한 장에 모으는 무료 오픈 소스 Mac 앱입니다. 자동으로 제안된 프레임을 살펴보고 타임라인에서 남길 하이라이트를 직접 고르세요.

영상마다 스토리보드를 한 장씩 저장하세요. 파일 이름과 타임코드를 표시하면 원본 영상과 원하는 시점을 찾기 쉽습니다. PNG, JPG, WebP로 개별 또는 일괄 내보낼 수 있으며 처리는 Mac에서 이뤄집니다.

원본 영상의 장면에 태그를 달고 개인 라이브러리에서 태그나 장면을 검색하려면 [ClipLocate](https://ixiehao.github.io/ClipLocate/)를 사용하세요.

> **시작하기:** [macOS용 다운로드](https://github.com/ixiehao/ClipArray/releases/latest) · Apple Silicon / Intel용 DMG · macOS 13 이상 · Apple Silicon 및 Intel Mac

> **[Windows 프리뷰 2](https://github.com/ixiehao/ClipArray/releases/tag/windows-v0.1.0-preview.2)** · Windows 11 x64용입니다. ZIP 전체를 압축 해제하고 `ShotMap.exe`를 실행하세요. .NET 10 Desktop Runtime, FFmpeg, ffprobe가 포함되어 있어 별도로 설치할 필요가 없습니다. 이 프리뷰는 서명되지 않았습니다.

<a href="../../website/assets/tears-of-steel-storyboard.webp"><img src="../../website/assets/contact-sheet-1280.webp" width="820" alt="ClipArray으로 내보낸 Tears of Steel의 아홉 장면과 타임코드" /></a>

> **데모 영상 출처:** *Tears of Steel*(2012) © Blender Foundation / Blender Institute, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). 이 문서의 스크린샷과 동작 예시에 사용한 영상입니다.

## 편집할 영상이 많다면, 한 장에 모은 화면을 보고 열 영상을 고르세요.

클립별 이미지를 비교해 열 파일을 고르세요. 타임코드를 표시하면 원본 영상에서 그 장면으로 돌아갈 수 있습니다.

- **가족 영상과 개인 기록:** 파일을 하나씩 열지 않고 생일, 여행, 노을, 아이의 첫걸음이 담긴 동영상을 찾아보세요.
- **동영상 폴더 정리:** 원본마다 한눈에 볼 수 있는 스토리보드를 저장하세요. 필요하면 타임코드와 파일 이름도 표시할 수 있습니다.

## 세 단계로 스토리보드 만들기

| 1. 동영상 추가 | 2. 장면 선택 | 3. 이미지 저장 |
| --- | --- | --- |
| 동영상 하나 또는 여러 개를 드래그하세요. | 스마트 선택으로 시작하고 필요한 프레임을 직접 바꾸세요. | 원본 동영상과 같은 폴더에 PNG, JPG 또는 WebP로 저장하세요. |

<a href="../../website/assets/workspace-ko.webp"><img src="../../website/assets/workspace-ko-1280.webp" width="900" alt="Tears of Steel의 장면을 스토리보드로 만드는 ClipArray 한국어 작업 화면" /></a>

## 장면과 레이아웃을 원하는 대로

- **먼저 자동으로 선택:** 선명하고 다양한 장면을 우선 고르고, 검은 화면과 흐리거나 거의 같은 프레임을 최대한 줄입니다.
- **마지막 선택은 직접:** 동영상 미리보기나 타임라인 썸네일에서 마우스 휠이나 트랙패드로 스크롤하세요. Option 키를 누르면 미세 조정할 수 있습니다. 자동 선택으로 나머지를 채워도 이미 고른 프레임은 유지됩니다.
- **여러 동영상을 한 번에 정리:** 일괄 처리하고 준비된 프레임부터 미리 볼 수 있습니다. 현재 동영상 처리가 끝나면 일시 정지할 수도 있습니다.
- **보기 쉽고 공유하기 편한 이미지:** PNG, JPG 또는 WebP로 저장하세요. 파일 이름과 타임코드를 표시하면 원본 동영상에서 해당 장면을 찾는 데 도움이 됩니다.
- **원하는 레이아웃:** 3 × 3부터 8 × 8까지의 격자, 화면 비율, 이미지 너비, 배경색을 선택할 수 있습니다.
- **Mac을 위한 앱:** 네이티브 앱으로 7개 언어를 지원하며 라이트, 다크, 시스템 화면 모드를 제공합니다.

MP4, MOV, MPEG 등 macOS에서 지원하는 동영상 형식을 처리합니다.

### 실제 사용 모습

완성된 스토리보드에서 프레임 선택 화면을 열고, 타임라인에서 원하는 순간을 찾아 후보를 고른 뒤 저장하는 과정입니다.

<a href="../../website/assets/manual-ko.webp"><img src="../../website/assets/manual-ko-1280.webp" width="900" alt="타임라인과 후보 프레임이 표시된 ClipArray 수동 프레임 선택 화면" /></a>

[움직이는 데모 보기](../assets/video-to-storyboard-demo.gif)

## 다운로드 및 설치

[최신 릴리스](https://github.com/ixiehao/ClipArray/releases/latest)에서 Apple 칩(M 시리즈 등)이 탑재된 Mac은 **Apple Silicon**, Intel Mac은 **Intel**을 선택하세요. `.dmg`를 열고 **ClipArray.app** (이전 버전은 **ShotMap.app**)을 **응용 프로그램** 폴더로 드래그하세요. 두 설치 파일 모두 7개 언어를 포함합니다.

릴리스 페이지에는 다운로드 파일을 확인할 수 있는 SHA-256 체크섬이 있습니다. ClipArray은 아직 Apple의 공증을 받지 않았습니다. macOS가 개발자 확인을 요청하면 응용 프로그램 폴더에서 Control 키를 누른 채 앱을 클릭하고 **열기**를 선택한 뒤 다시 **열기**를 눌러 확인하세요. 시스템 전체의 보안 설정을 낮출 필요는 없습니다.

### 인터페이스 언어 선택

macOS 메뉴 막대에서 언어를 바꿀 수 있습니다. 앱을 재시작할 필요가 없으며 작업 목록도 유지됩니다. 처음 실행할 때는 지원하는 시스템 언어를 사용하고, 해당 언어가 없으면 영어로 표시합니다. 이후에는 선택한 언어를 기억합니다.

## 동영상은 내 Mac에만

ClipArray은 계정, 추적, 클라우드 업로드를 사용하지 않습니다. Electron, FFmpeg, Python 런타임도 포함하지 않습니다. 선택 사항인 업데이트 확인은 GitHub의 공개 릴리스 정보만 읽으며, 동영상이나 사용 데이터를 전송하지 않습니다.

## 도움말, 의견 및 커뮤니티

- **처음 사용하시나요?** [공식 웹사이트](https://ixiehao.github.io/ClipArray/ko/)에서 제품 소개와 실제 화면을 확인하세요.
- **도움이 필요하거나 버그·기능을 제안하고 싶으신가요?** [지원 안내](../SUPPORT.md)를 먼저 확인하세요. 재현 가능한 문제나 구체적인 기능 제안은 [Issue 양식](https://github.com/ixiehao/ClipArray/issues/new/choose)으로 보내 주세요.
- **질문이나 활용법을 나누고 싶으신가요?** [GitHub Discussions](https://github.com/ixiehao/ClipArray/discussions)에 참여하세요.
- **개발에 기여하고 싶으신가요?** [CONTRIBUTING.md](../CONTRIBUTING.md)를 읽어 주세요. 보안 문제는 비공개 [취약점 신고](https://github.com/ixiehao/ClipArray/security/advisories/new)를 이용하세요.
- **프로젝트 정보:** [CHANGELOG.md](../CHANGELOG.md) · [PRIVACY.md](../PRIVACY.md) · [개발자: ixiehao](https://github.com/ixiehao)

## 권리 및 라이선스

- ClipArray의 Swift 소스, 문서, 앱 아이콘은 이 프로젝트의 창작물이며 [MIT 라이선스](../../LICENSE)로 배포합니다.
- WebP 인코딩에 libwebp를 사용하며, 분석 SDK나 MoviePrint 에셋은 포함하지 않습니다. 타사 라이선스는 [NOTICE.md](../NOTICE.md)를 참조하세요.
- 포함된 [Tabler Icons Outline](https://github.com/tabler/tabler-icons) SVG는 수정 없이 [MIT 라이선스](../../ThirdPartyLicenses/TablerIcons-MIT.txt)에 따라 사용합니다. Noto Sans CJK 글꼴은 [SIL Open Font License 1.1](../../ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt)을 따릅니다. 자세한 내용은 [NOTICE.md](../NOTICE.md)를 참조하세요.
- 문서의 데모 영상은 *Tears of Steel*(2012) © Blender Foundation / Blender Institute이며, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)에 따라 사용합니다.
- 직접 소유하거나 분석할 권한이 있는 동영상만 처리하세요. 스토리보드를 만들었다고 원본 동영상을 게시하거나 재배포할 권리가 생기는 것은 아닙니다.

## 개발 문서

[문서 목록](../README.md) · [개발 및 검증](../DEVELOPMENT.md) · [웹사이트 유지 관리](../WEBSITE.md)

공식 웹사이트 소스는 `website/`에, 개발자용 문서는 `docs/`에 있습니다.
