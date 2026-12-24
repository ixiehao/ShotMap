# ShotMap website maintenance

[Documentation index](README.md) · [Development](DEVELOPMENT.md)

## Source and public URL

- Source: [`website/`](../website/), not the repository root or `docs/`.
- Public URL: https://ixiehao.github.io/ShotMap/
- Deployment: [`.github/workflows/pages.yml`](../.github/workflows/pages.yml).
- Website, README and app languages: English, Simplified Chinese, French, Russian,
  Spanish, Japanese and Korean. The website uses `/`, `/zh/`, `/fr/`, `/ru/`,
  `/es/`, `/ja/` and `/ko/`; each README links to all seven translations.
- Keep English first in language menus and documentation links, without explaining
  that implementation detail in product copy. Keep supported languages visible
  near the main download button and at the top of each README.

`website/` is a source directory, not part of the public URL. Keep the public address and existing external links unchanged.

## Copy and localization

Lead with the problem of finding the right video among many clips. Show the real 3 × 3 export of Tears of Steel beside the introduction. Explain how users can choose highlight frames on the timeline and browse one contact sheet per video, with filenames and timecodes to help them return to the original footage. Show automatic frame selection, batch processing, and PNG/JPG/WebP export. Link to Video Locator for users who want to tag and search scenes in their private video library.

Keep claims within the released Mac app's capabilities. Smart Select can preserve the user's selected frames while filling the remaining slots; it does not guarantee the best expression or identify a personally meaningful event. Do not advertise the proposed iPhone app, semantic search, blink/smile detection, full-resolution individual-photo export, or measured speed advantages as shipped features. Avoid obscure metaphors, keyword stuffing, and literal translations that sound unnatural. Keep product facts and user control consistent across locales; localize sentence structure naturally.

Use real app screenshots and describe what they show. The seven homepages and READMEs share the same localized workspace and manual frame editor captures. Check image rights and keep the *Tears of Steel* attribution visible. Keep page titles, descriptions, social metadata, schema, and visible content aligned.

The homepage sample ships as 480, 720 and 1280 px WebP. The workspace, editor and tutorial views use 720 and 1280 px WebP. The responsive views of photographic screenshots use high-quality WebP to keep transfer sizes down. Their existing full-resolution captures are linked for reading interface details. Each README uses a 1280 px preview and links to the animation for readers who want to see the full interaction. Keep the original image and animation URLs for existing links. In narrow viewports the homepage introduces the app, shows the sample and then presents download options. Explanations precede workspace and editor images, and the tutorial image follows the steps it illustrates.

All website share metadata uses the same text-independent sRGB 1200 × 630 PNG with localized alternative text. To regenerate, run `swift scripts/create_social_preview.swift website/assets/tears-of-steel-storyboard.webp --website /tmp/shotmap-share.png` and use a lossless PNG optimizer before replacing `website/assets/shotmap-share.png`. Keep the GitHub repository's 1280 × 640 JPEG and the old website sharing URL for their existing uses.

## Tutorials

The English, Simplified Chinese and Japanese homepages link to the same three
task-based articles. Keep their steps, screenshot captions and alt text in
[`website/tutorial-copy.mjs`](../website/tutorial-copy.mjs). Run
`npm run build:website` to regenerate the articles, sitemap and reading files.

`website/assets/tutorials/` contains the original synthetic example
`Color Trail.mp4` (960 × 540, 24 fps, 36 seconds), direct ShotMap exports and
localized window-content captures. The captures were rendered offscreen from
the v0.2.20 SwiftUI/AppKit views in an isolated temporary harness. The harness
used the real storyboard generation, manual selection and export paths and
never captured the desktop or a file picker. The manual JPG was identical across
the three runs. Screenshot WebPs retain no EXIF, XMP or ICC payload. The
published JPEGs retain their JFIF and color profile with the other metadata
removed without re-encoding. Link each
embedded screenshot to its original-size file and use the same input and settings
in every translation.

## Icons

Website pictograms follow the app's Tabler Icons Outline v3.57.0 set. Use the original local or inline SVG paths with the same outline treatment; do not substitute Unicode symbols or mix in another icon library. The ShotMap logo and favicon are project artwork, not UI pictograms. Keep decorative SVGs hidden from assistive technology and preserve the MIT attribution in [`NOTICE.md`](../NOTICE.md).

## Local preview

Run from the repository root:

```sh
python3 -m http.server 8000 --bind 127.0.0.1 --directory website
```

Open <http://127.0.0.1:8000/>. Use HTTP rather than opening files directly, especially when testing fetched resources.

## Validation

```sh
node --check website/script.js
node --check website/navigation.js
node website/build-static-pages.mjs --check
python3 scripts/verify_public_project.py
git diff --check
```

`website/locales/*.js` is the copy source for all seven languages. `website/script.js` registers their URLs and assets; `website/index.html` supplies the shared layout. After editing, regenerate all seven static pages and the sitemap with `node website/build-static-pages.mjs`, review the generated changes, and run `--check` again. Do not hand-edit localized pages as separate sources of truth. Every locale must have exactly the same nonempty translation keys.

Language switching uses native links in a compact, keyboard-accessible disclosure menu. It works without JavaScript. The URL determines the language, including English at the root; a saved preference must never silently translate a different locale URL. `navigation.js` only handles legacy `?lang=` links and closing the menu. Keep reciprocal hreflang links, localized canonical URLs, Open Graph locales, and sitemap entries consistent across all pages.

Check images, favicon, navigation, official download destinations, desktop and narrow layouts, keyboard focus, language switching, localized metadata and download/signing wording. Check canonical and share URLs, robots and sitemap where present. A path-only migration should preserve site content.

The header's Download button opens `https://github.com/ixiehao/ShotMap/releases`.
Keep macOS download links pointed at `https://github.com/ixiehao/ShotMap/releases/latest`.
Verify the redirect and DMG assets against GitHub's latest-release response before
publishing. Both Windows preview buttons link to its specific GitHub prerelease,
where users can find the ZIP, checksum, and setup notes. Update its tag in the
homepage template, all README translations, and `scripts/verify_public_project.py`
when shipping a newer preview. Keep the platform, architecture, dependencies, and
signing status in the product copy consistent with the actual package.
SoftwareApplication metadata describes the stable macOS app and its seven app
languages. Each page retains its own HTML language and locale links.

## Automated responsive checks

Website changes and pull requests run Playwright before Pages deployment. CI reads the actual language list from `website-test.config.mjs`, runs Chromium and WebKit for each language, and publishes only when every matrix job passes. Pull requests never deploy; a failure keeps the existing public site.

From the repository root:

```sh
npm ci --ignore-scripts
npx playwright install chromium webkit
npm run check:website
npm run test:website
# Reproduce one CI job (choose a language supported by this website):
SITE_TEST_LANGUAGE=en npm run test:website -- --project=webkit
npm run test:website:report
```

The checks cover phone portrait/landscape, tablet and desktop sizes, both sides of this site's CSS breakpoints, actual mobile viewport width, local image decoding and aspect ratios, content overflow, overlapping controls, component bounds and column counts. They also check static HTML without JavaScript, language navigation. Test fixtures deliberately inject overflow to verify that the guard rejects broken layouts. Intentional horizontal navigation/code scrolling and text ellipses are treated separately from unintended clipping.

The test server uses the public URL prefix and starts/stops with Playwright. Set `SITE_TEST_PORT` if port 4173 is occupied. External requests are blocked for deterministic layout checks; upstream download availability still needs separate verification. Mobile browser emulation does not replace real-device review.

The public workflow records the result of each browser/language job and any failure message. Reproduce a failure locally with the same language, browser and viewport to collect screenshots, traces and geometry. The local HTML and JSON reports are generated by `npm run test:website`. Keep those reports and attachments in the controlled maintenance directory.

## SEO and AI reading files

The existing static generator remains the source of translated product facts. `search-content.config.json` points to the actual language source and published directory. Python 3 standard-library tools generate an `index.md` beside each canonical HTML page and an `llms.txt` reading index from the rendered page, including installation notes and media credits. No runtime dependency, analytics, account or tracking is added.

```sh
npm run build:website
npm run check:website
npm run test:website
# Only after successful deployment and the public ownership file is reachable:
npm run notify:search
```

`scripts/search-content.py --check` checks canonical/hreflang and sharing metadata, real static body text, schema, sitemap language coverage, Markdown parity and AI reading links. `--self-test` verifies text/link extraction and rejection of empty or stale content. Pages still requires all responsive browser checks before deployment. Generated reading files under `website/` are committed with their source, so stale content can be rejected before publication.

A separate, project-scoped IndexNow ownership file is published at `indexnow-key.txt`. The deployment-dependent notification job first reads that public file, then submits only this site's canonical pages. HTTP 200 means received; 202 means received with ownership verification pending. A failed external notification warns and can be retried; core checks and deployment gates remain strict. Acceptance is not indexing or an AI citation.

Read back every language's raw HTML and Markdown, llms.txt, sitemap, assets and ownership file after deployment. Effective robots rules are managed at `https://ixiehao.github.io/robots.txt`; child project files do not replace the domain-root policy. Keep useful no-JavaScript content and language links. `llms.txt` is an optional reading aid, not an indexing guarantee. No Search Console or Bing Webmaster account submission is implied.

## Deployment

The workflow uploads `website/` and deploys it as the site root. It runs on relevant changes to `main` and supports manual dispatch. Pages should be configured to use **GitHub Actions**; moving the source directory must be accompanied by the matching workflow path update.

Only publish when authorized. After deployment, read the public URL back and verify resources, navigation and downloads. A successful local preview is not proof that the public site has updated.
