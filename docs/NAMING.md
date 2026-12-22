# Product naming

Use the following names in all new user-facing copy, screenshots, installers,
and release notes. Keep the English name first when the three languages appear
together.

| Document language | Product name |
| --- | --- |
| English | `ShotMap` |
| 简体中文 | `视频一键拼图（ShotMap）` |
| 日本語 | `ShotMap（動画ワンクリック・モンタージュ）` |

## Project identifiers

Use the same project identity in source, packaging, and public links:

- Bundle identifier: `com.ixiehao.shotmap`
- Swift package, executable, and module: `ShotMap` / `ShotMapApp`
- Repository and releases: `ixiehao/ShotMap`
- Distributed application: `ShotMap.app`

## Releases and downloads

- Release title: `ShotMap v<version>`.
- Apple Silicon (M-series): `ShotMap-<version>-Mac-AppleSilicon.dmg`.
- Intel Mac: `ShotMap-<version>-Mac-Intel.dmg`.
- Universal Mac build: `ShotMap-<version>-Mac-Universal.dmg`.
- Windows portable build for Intel and AMD PCs: `ShotMap-<version>-Windows-IntelAMD-Portable.zip`.
- Each checksum uses the complete installer filename followed by `.sha256`.

GitHub defaults to showing the filename. If the release sets an asset label,
include the complete filename with the product, version, platform, device and
extension. For example:

```text
ShotMap-<version>-Mac-AppleSilicon.dmg
ShotMap-<version>-Mac-AppleSilicon.dmg.sha256
ShotMap-<version>-Mac-Intel.dmg
ShotMap-<version>-Mac-Intel.dmg.sha256
```

Older releases use their original filenames and checksums.

The [IINA](https://github.com/iina/iina/releases/latest) and
[LocalSend](https://github.com/localsend/localsend/releases/latest) release pages
are examples of displaying complete product/version filenames.
