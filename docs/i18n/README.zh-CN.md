<p><img src="../../website/assets/web-icon.webp" width="72" height="72" alt="ClipArray" /></p>

# ClipArray — 视频截图，拼成一张图

> ClipArray 原名 ShotMap。旧版安装包和演示截图可能仍显示原名。

[![最新版本](https://img.shields.io/github/v/release/ixiehao/ClipArray?display_name=tag&label=release&color=2563eb)](https://github.com/ixiehao/ClipArray/releases/latest)
[![自动验证](https://img.shields.io/github/actions/workflow/status/ixiehao/ClipArray/ci.yml?branch=main&label=verify)](https://github.com/ixiehao/ClipArray/actions/workflows/ci.yml)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111827?logo=apple)](https://github.com/ixiehao/ClipArray/releases/latest)
[![许可证：MIT](https://img.shields.io/badge/license-MIT-059669)](../../LICENSE)

[English](../../README.md) · [简体中文](README.zh-CN.md) · [Français](README.fr.md) · [Русский](README.ru.md) · [Español](README.es.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

<img src="../../website/assets/share-highlights-zh.png" width="820" alt="ClipArray (原名 ShotMap) — 通过精华帧快速找到视频，九格分镜图附带时间码。" />

**macOS 应用界面支持七种语言：**English · 简体中文 · Français · Русский · Español · 日本語 · 한국어。一个安装包，全部包含。

**视频太多，该打开哪一段？** ClipArray 是免费开源的 Mac 视频分镜图工具。先自动挑出一组代表画面，再在时间轴上手动选定并保留你认定的精华帧。

每段视频导出一张分镜图，可加上文件名和时间码。找素材时先对比分镜图，就能知道该打开哪段视频、跳到哪一刻。支持批量导出 PNG、JPG 或 WebP，处理在 Mac 本机完成。

想给原视频里的片段打标签，之后按标签或画面查找？用 [ClipLocate](https://ixiehao.github.io/ClipLocate/zh/) 管理私人素材库。

> **从这里开始：**[下载 macOS 版](https://github.com/ixiehao/ClipArray/releases/latest) · Apple Silicon / Intel 独立安装包 · macOS 13 或更高版本 · 支持 Apple Silicon 与 Intel Mac

> **[Windows 预览版 2](https://github.com/ixiehao/ClipArray/releases/tag/windows-v0.1.0-preview.2)** · 适用于 Windows 11 x64。完整解压 ZIP 后打开 `ShotMap.exe`。已内置 .NET 10 桌面运行时、FFmpeg 和 ffprobe，无需另行安装。此预览版未签名。

<a href="../../website/assets/tears-of-steel-storyboard.webp"><img src="../../website/assets/contact-sheet-1280.webp" width="820" alt="ClipArray 从《Tears of Steel》导出的 9 格截图拼图，带时间码" /></a>

> **演示视频署名：**《Tears of Steel》（2012）© Blender Foundation / Blender Institute，采用 [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 许可。下方的软件截图和动图均使用该视频制作。

## 一堆剪辑素材，先看截图拼图再决定打开哪段

把一批素材拖进 ClipArray，每段各生成一张图。先扫一遍拼图，把需要的片段交给剪辑软件。显示时间码，方便在原视频中定位同一画面。

- **家庭与个人影像：**不用逐个打开文件，也能找到生日、旅行、日落或孩子成长的片段。
- **整理视频文件夹：**为每段原片保存一张易读的分镜图；需要时还可显示时间码和文件名。

## 三步生成分镜图

| 1. 添加视频 | 2. 选择关键画面 | 3. 保存分镜图 |
| --- | --- | --- |
| 拖入一个或多个视频。 | 先用智能选帧，再按需手动替换。 | 在原视频旁导出 PNG、JPG 或 WebP。 |

<a href="../../website/assets/workspace-zh.webp"><img src="../../website/assets/workspace-zh-1280.webp" width="900" alt="ClipArray 中文工作区正在处理《Tears of Steel》并生成分镜图" /></a>

## 画面与排版，都按你的需要调整

- **自动先选一遍：**优先选择清晰、有变化的画面，尽量减少黑屏、模糊和近似重复的镜头。
- **想留哪帧，自己决定：**在视频预览或时间轴缩略图条上，用鼠标滚轮或触控板找画面，按住 Option 可细调。智能补选会保留你已选中的帧。
- **多段视频，一次整理：**支持批量处理、逐张显示预览，也可在当前视频处理完后暂停，再继续。
- **导出图片，方便查看和分享：**保存为 PNG、JPG 或 WebP，可加上文件名、时间码，方便回到原视频查找。
- **画面与排版都能调整：**选择 3 × 3 至 8 × 8 网格，调整比例、图片宽度和底色。
- **原生 Mac 应用：**内置七种界面语言，支持浅色、深色或跟随系统外观。

支持 MP4、MOV、MPEG 等当前 macOS 支持的视频格式。

### 看看真实操作

下方动画由真实操作画面整理而成：从已完成的分镜图进入手动选帧窗口，在可视化时间轴上定位画面，再从候选区选择更合适的一帧后保存。

<a href="../../website/assets/manual-zh.webp"><img src="../../website/assets/manual-zh-1280.webp" width="900" alt="ClipArray 手动选帧窗口中的时间轴和候选画面" /></a>

[查看动图演示](../assets/video-to-storyboard-demo.gif)

## 下载与安装

打开[最新版本页面](https://github.com/ixiehao/ClipArray/releases/latest)，Apple 芯片 Mac（如 M 系列）选择 **Apple Silicon**，Intel Mac 选择 **Intel**。打开 `.dmg`，将 **ClipArray.app**（旧版为 **ShotMap.app**） 拖进“应用程序”文件夹。两种安装包均包含全部七种语言。

版本页面附有 SHA-256 校验文件，供需要验证下载的用户使用。ClipArray 暂未经过 Apple 公证。若 macOS 提示无法验证开发者，请在“应用程序”中按住 Control 点按应用，选择“打开”，再确认一次“打开”。无需降低 macOS 的系统级安全设置。

### 选择界面语言

在 macOS 菜单栏的「语言」中切换。首次启动默认跟随系统，手动选择会记忆，也可以随时重新选「跟随系统」。切换立即生效，队列保留。

## 隐私优先

视频始终保留在你的 Mac 上。ClipArray 不需要账号，没有跟踪或云上传，也不包含 Electron、FFmpeg 或 Python 运行时。可选的更新检查只读取 GitHub 公开版本信息，不会上传视频或使用数据。

## 帮助、反馈与社区

- **第一次使用？**访问[官网](https://ixiehao.github.io/ClipArray/zh/)查看简洁的产品介绍与真实运行截图。
- **需要帮助、发现问题或有功能建议？**请先看[支持与反馈](../SUPPORT.md)，可复现的问题和明确的功能建议请使用 [Issue 表单](https://github.com/ixiehao/ClipArray/issues/new/choose)。
- **想提问或分享经验？**欢迎加入 [GitHub Discussions](https://github.com/ixiehao/ClipArray/discussions)。
- **想参与开发？**请阅读 [CONTRIBUTING.md](../CONTRIBUTING.md)。安全问题请通过私密的[漏洞报告通道](https://github.com/ixiehao/ClipArray/security/advisories/new)提交。
- **项目资料：**[CHANGELOG.md](../CHANGELOG.md) · [PRIVACY.md](../PRIVACY.md) · [开发者：ixiehao](https://github.com/ixiehao)

## 权利与许可

- ClipArray 的 Swift 源码、文档和 应用图标均为本项目原创内容，按 [MIT License](../../LICENSE) 发布。
- 应用使用 libwebp 编码 WebP；不包含分析 SDK 或 MoviePrint 素材。第三方许可详见 [NOTICE.md](../NOTICE.md)。
- 内置的 [Tabler Icons Outline](https://github.com/tabler/tabler-icons) SVG 保持原样，按 [MIT License](../../ThirdPartyLicenses/TablerIcons-MIT.txt) 使用；内置 Noto Sans CJK 字体采用 [SIL Open Font License 1.1](../../ThirdPartyLicenses/NotoSansCJK-OFL-1.1.txt)。详情见 [NOTICE.md](../NOTICE.md)。
- 文档演示视频《Tears of Steel》（2012）© Blender Foundation / Blender Institute，采用 [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 许可。
- 请仅处理你拥有或获授权分析的视频。生成分镜图并不授予发布或再分发原视频的权限。

## 开发与维护文档

[文档索引](../README.md) · [开发与验证](../DEVELOPMENT.md) · [官网维护](../WEBSITE.md)。

官网源码统一位于 `website/`，`docs/` 用于开发与维护文档。
