#!/usr/bin/env python3
"""Keep ClipArray's public entry points consistent without network access.

The repository page, README files, and Pages site are the first product
experience for most people. This lightweight check guards the links and assets
that are easy to overlook during a release.
"""

from __future__ import annotations

import re
import posixpath
import sys
import json
import plistlib
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit


ROOT = Path(__file__).resolve().parent.parent
RELEASE_VERSION = plistlib.loads((ROOT / "Packaging/Info.plist").read_bytes())["CFBundleShortVersionString"]
REPOSITORY = "https://github.com/ixiehao/ClipArray"
RELEASE_LIST = REPOSITORY + "/releases"
MACOS_RELEASE = REPOSITORY + "/releases/latest"
WINDOWS_PREVIEW = REPOSITORY + "/releases/tag/windows-v0.1.0-preview.2"
WEBSITE = "https://ixiehao.github.io/ClipArray/"
LANGUAGES = {"en": "en", "zh": "zh-CN", "fr": "fr", "ru": "ru", "es": "es", "ja": "ja", "ko": "ko"}
READMES = (
    "README.md",
    "docs/i18n/README.zh-CN.md",
    "docs/i18n/README.fr.md",
    "docs/i18n/README.ru.md",
    "docs/i18n/README.es.md",
    "docs/i18n/README.ja.md",
    "docs/i18n/README.ko.md",
)


class PublicPage(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.elements: list[tuple[str, dict[str, str]]] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.elements.append((tag, dict(attrs)))


def verify_local_target(source: Path, target: str) -> None:
    parsed = urlsplit(target)
    if parsed.scheme or parsed.netloc or not parsed.path:
        return
    resolved = (source.parent / unquote(parsed.path)).resolve()
    if not resolved.exists():
        fail(f"{source.relative_to(ROOT)} links to missing {target}")


def verify_release_links(source: Path, targets: list[str]) -> None:
    expected = {MACOS_RELEASE, WINDOWS_PREVIEW}
    actual = {target for target in targets if "/releases/" in target}
    if actual != expected:
        fail(f"unexpected release links in {source.relative_to(ROOT)}: "
             f"missing={sorted(expected - actual)}, extra={sorted(actual - expected)}")


def verify_page(path: Path, locale: str) -> None:
    text = require_text(path, f'<html lang="{LANGUAGES[locale]}"', WEBSITE)
    page = PublicPage()
    page.feed(text)
    elements = page.elements
    links = [attrs for tag, attrs in elements if tag == "link"]
    canonical = next(attrs["href"] for attrs in links if attrs.get("rel") == "canonical")
    expected_url = WEBSITE + (locale + "/" if locale != "en" else "")
    if canonical != expected_url:
        fail(f"wrong canonical URL in {path.relative_to(ROOT)}")
    alternates = {attrs["hreflang"]: attrs.get("href") for attrs in links if attrs.get("rel") == "alternate" and attrs.get("hreflang")}
    expected_alternates = {language: WEBSITE + (key + "/" if key != "en" else "") for key, language in LANGUAGES.items()}
    expected_alternates["x-default"] = WEBSITE
    if alternates != expected_alternates:
        fail(f"incomplete hreflang links in {path.relative_to(ROOT)}")
    menu = [attrs for tag, attrs in elements if tag == "a" and "data-lang" in attrs]
    if [link["data-lang"] for link in menu] != list(LANGUAGES):
        fail(f"incomplete language menu in {path.relative_to(ROOT)}")
    if [link["data-lang"] for link in menu if link.get("aria-current") == "page"] != [locale]:
        fail(f"incorrect current language in {path.relative_to(ROOT)}")
    for tag, attrs in elements:
        target = attrs.get("src") or attrs.get("href")
        if target:
            verify_local_target(path, target)
        for candidate in attrs.get("srcset", "").split(","):
            if candidate.strip():
                verify_local_target(path, candidate.split()[0])
    verify_share_metadata(path, page, locale)
    if not re.search(r'<p[^>]*data-i18n="formerName"[^>]*>[^<]*ClipArray[^<]*ShotMap', text):
        fail(f"missing former product name in {path.relative_to(ROOT)}")
    credit = re.search(r'<p[^>]*data-i18n-html="tablerCredit"[^>]*>(.*?)</p>', text, re.S)
    license_link = ("" if locale == "en" else "../") + "assets/tabler-icons-LICENSE.txt"
    if credit is None or not all(snippet in credit.group(1) for snippet in (
        "Paweł Kuna", 'href="https://github.com/tabler/tabler-icons"',
        f'href="{license_link}" rel="license"',
    )):
        fail(f"missing Tabler Icons credit or local license link in {path.relative_to(ROOT)}")
    anchors = [attrs for tag, attrs in elements if tag == "a" and attrs.get("href")]
    verify_release_links(path, [attrs["href"] for attrs in anchors])
    if [attrs["href"] for attrs in anchors if attrs.get("data-download") == "release-list"] != [RELEASE_LIST]:
        fail(f"wrong header download link in {path.relative_to(ROOT)}")
    if [attrs["href"] for attrs in anchors if attrs.get("data-i18n") == "windowsPreview"] != [WINDOWS_PREVIEW] * 2:
        fail(f"wrong Windows preview buttons in {path.relative_to(ROOT)}")
    if [attrs["href"] for attrs in anchors if attrs.get("data-download") == "windows-preview"] != [WINDOWS_PREVIEW]:
        fail(f"wrong bottom Windows preview link in {path.relative_to(ROOT)}")
    for schema in re.findall(r'<script[^>]+type="application/ld\+json"[^>]*>(.*?)</script>', text, re.S):
        value = json.loads(schema)
        if value.get("@type") == "SoftwareApplication":
            if value.get("name") != "ClipArray" or value.get("alternateName") != "ShotMap":
                fail(f"incorrect product naming metadata in {path.relative_to(ROOT)}")
            if value.get("softwareVersion") != RELEASE_VERSION:
                fail(f"stale software version in {path.relative_to(ROOT)}")
            if value.get("downloadUrl") != MACOS_RELEASE:
                fail(f"wrong macOS download metadata in {path.relative_to(ROOT)}")
            if value.get("url") != expected_url or value.get("inLanguage") != ["en", "zh-Hans", "fr", "ru", "es", "ja", "ko"]:
                fail(f"incorrect software metadata in {path.relative_to(ROOT)}")


def fail(message: str) -> None:
    print(f"public-project check failed: {message}", file=sys.stderr)
    raise SystemExit(1)


def require_text(path: Path, *snippets: str) -> str:
    if not path.is_file():
        fail(f"missing {path.relative_to(ROOT)}")
    text = path.read_text(encoding="utf-8")
    for snippet in snippets:
        if snippet not in text:
            fail(f"{path.relative_to(ROOT)} is missing {snippet!r}")
    return text


def jpeg_size(path: Path) -> tuple[int, int]:
    data = path.read_bytes()
    if not data.startswith(b"\xff\xd8"):
        fail(f"{path.relative_to(ROOT)} is not a JPEG")

    offset = 2
    sof_markers = set(range(0xC0, 0xC4)) | set(range(0xC5, 0xC8)) | set(range(0xC9, 0xCC)) | set(range(0xCD, 0xD0))
    while offset + 9 < len(data):
        if data[offset] != 0xFF:
            offset += 1
            continue
        while offset < len(data) and data[offset] == 0xFF:
            offset += 1
        marker = data[offset]
        offset += 1
        if marker in {0xD8, 0xD9} or 0xD0 <= marker <= 0xD7:
            continue
        if offset + 2 > len(data):
            break
        segment_length = int.from_bytes(data[offset : offset + 2], "big")
        if segment_length < 2 or offset + segment_length > len(data):
            break
        if marker in sof_markers:
            return (
                int.from_bytes(data[offset + 5 : offset + 7], "big"),
                int.from_bytes(data[offset + 3 : offset + 5], "big"),
            )
        offset += segment_length
    fail(f"could not read dimensions from {path.relative_to(ROOT)}")


def verify_share_metadata(path: Path, page: PublicPage, locale: str) -> None:
    card = WEBSITE + f"assets/share-highlights-{locale}.png"
    tags = {attrs.get("property", attrs.get("name")): attrs.get("content")
            for tag, attrs in page.elements if tag == "meta"}
    expected = {"og:image": card, "og:image:secure_url": card, "og:image:type": "image/png",
                "og:image:width": "1200", "og:image:height": "630",
                "twitter:card": "summary_large_image", "twitter:image": card}
    for key, value in expected.items():
        if tags.get(key) != value:
            fail(f"wrong {key} in {path.relative_to(ROOT)}")
    if not tags.get("og:image:alt") or tags.get("og:image:alt") != tags.get("twitter:image:alt") or "ShotMap" not in tags["og:image:alt"]:
        fail(f"missing or inconsistent sharing image description in {path.relative_to(ROOT)}")


def main() -> None:
    website_license = ROOT / "website/assets/tabler-icons-LICENSE.txt"
    bundled_license = ROOT / "ThirdPartyLicenses/TablerIcons-MIT.txt"
    if not website_license.is_file() or website_license.read_bytes() != bundled_license.read_bytes():
        fail("website Tabler Icons license must match the bundled MIT license")
    for locale, readme in zip(LANGUAGES, READMES, strict=True):
        text = require_text(ROOT / readme, "ClipArray", REPOSITORY, WEBSITE)
        if not re.search(r"^> .*ClipArray.*ShotMap", text, re.M):
            fail(f"{readme} is missing the former-name announcement")
        readme_dir = posixpath.dirname(readme) or "."
        for sibling in READMES:
            sibling_link = posixpath.relpath(sibling, readme_dir)
            if f"]({sibling_link})" not in text:
                fail(f"{readme} is missing a link to {sibling_link}")
        targets = re.findall(r"\]\(([^\s)]+)\)", text)
        page = PublicPage()
        page.feed(text)
        share = posixpath.relpath(f"website/assets/share-highlights-{locale}.png", readme_dir)
        if not any(tag == "img" and attrs.get("src") == share and attrs.get("alt")
                   for tag, attrs in page.elements):
            fail(f"{readme} is missing its localized share card")
        targets.extend(attrs["src"] for tag, attrs in page.elements if tag == "img")
        targets.extend(attrs["href"] for tag, attrs in page.elements if tag == "a")
        for target in targets:
            verify_local_target(ROOT / readme, target)
        verify_release_links(ROOT / readme, targets)

    metadata = require_text(ROOT / "docs/GITHUB_METADATA.md", "Repository description", "ClipArray")
    description_match = re.search(r"`(ClipArray[^`]+)`", metadata)
    if description_match is None or len(description_match.group(1)) > 160:
        fail("GitHub repository description is absent or longer than 160 characters")

    site = require_text(
        ROOT / "website/index.html",
        WEBSITE,
        "SoftwareApplication",
        "og:image",
        "twitter:image",
    )
    for locale in LANGUAGES:
        verify_page(ROOT / "website" / ("" if locale == "en" else locale) / "index.html", locale)
    for path in (ROOT / "website").glob("**/tutorials/*/index.html"):
        page = PublicPage()
        page.feed(path.read_text(encoding="utf-8"))
        relative = path.relative_to(ROOT / "website")
        locale = "en" if relative.parts[0] == "tutorials" else relative.parts[0]
        verify_share_metadata(path, page, locale)

    for locale in LANGUAGES:
        card_path = ROOT / f"website/assets/share-highlights-{locale}.png"
        data = card_path.read_bytes()
        expected_header = b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR"
        if not data.startswith(expected_header):
            fail(f"{card_path.name} must be a PNG")
        if (int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")) != (1200, 630):
            fail(f"{card_path.name} must be exactly 1200 × 630 px")

    sitemap = ET.parse(ROOT / "website/sitemap.xml")
    indexed_urls = {node.text for node in sitemap.findall("{*}url/{*}loc")}
    expected_urls = {WEBSITE + (locale + "/" if locale != "en" else "") for locale in LANGUAGES}
    if not expected_urls.issubset(indexed_urls):
        fail("sitemap must include all seven language URLs")

    social_preview = ROOT / "docs/assets/social-preview-v2.jpg"
    if social_preview.stat().st_size >= 1_000_000:
        fail("social preview is too large for GitHub's 1 MB recommendation")
    if jpeg_size(social_preview) != (1280, 640):
        fail("social preview must be exactly 1280 × 640 px")

    for template in ("bug_report.yml", "feature_request.yml"):
        require_text(ROOT / ".github/ISSUE_TEMPLATE" / template, "name:", "description:")

    print("Public project materials are consistent.")


if __name__ == "__main__":
    main()
