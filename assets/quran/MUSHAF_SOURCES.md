# Mushaf Page Images — Provenance, Attribution, and Offline Behavior

## Current page-image source

The Flutter reader currently downloads the 604 individual PNG files published by:

- Publisher: [Miftah-Fentaw/Quran_webp](https://github.com/Miftah-Fentaw/Quran_webp)
- File pattern: `https://raw.githubusercontent.com/Miftah-Fentaw/Quran_webp/main/png/{page}.png`
- Published repository licence: MIT for that repository's published package; retain its copyright and licence notice.
- Publisher's stated upstream attribution: the original high-resolution page artwork is attributed to [GovarJabbar/Quran-PNG](https://github.com/GovarJabbar/Quran-PNG), which in turn describes its images as generated from [quran.com-images](https://github.com/quran/quran.com-images).

The upstream `quran.com-images` project states that its generator uses older Madani page fonts supplied by the King Fahd Quran Complex, and that the fonts/pages belong to the Complex. This is useful provenance evidence for the calligraphic source, but it is **not proof that the current 604 PNG files are a pixel-identical scan of one specified current Madinah print edition**. The upstream page-image repository does not provide a complete, independently verifiable per-page source manifest and SHA-256 record for this app's exact downloaded files.

### Verification status — important

- 604-page numbering and the first/last page landmarks are described by the image publisher; the app has not independently verified every page's artwork against an official 604-page master.
- The exact print revision/edition of every current PNG is **not yet independently verified**.
- The absence of English translation or other unintended content has **not yet been automatically checked across all 604 images**.
- No official KFGQPC grant or explicit licence for redistributing these exact raster files inside this application has been obtained. The MIT licence of a downstream packaging repository must not be treated as overriding KFGQPC rights in the underlying Quran artwork.

Accordingly, the app must not advertise this image set as an officially certified, exact facsimile of a named KFGQPC edition until those checks and permissions are documented. Do not silently replace the set with ayah-crop APIs: ayah crops are not full printed pages and do not preserve the page as a complete image.

## Better verified upstream reference

The official [King Fahd Glorious Qur'an Printing Complex](https://qurancomplex.gov.sa/) is the rights-holder/source authority. Its public [quran.com-images generator repository](https://github.com/quran/quran.com-images) documents the use of Complex-supplied older Madani fonts and page-generation scripts. This establishes a meaningful upstream relationship, but it does not by itself establish that the downstream PNGs in the current app are the exact current 1441H/V4 page edition.

Before changing the production source to a different edition, obtain or identify:
1. A complete official or rights-authorized source for pages 1–604 of the same named Hafs edition.
2. Written reuse/redistribution terms suitable for this app.
3. A manifest with per-page dimensions and SHA-256 hashes.
4. A visual review of page 1, page 2, representative middle pages, and page 604, followed by an automated inventory check for all 604 pages.

## App caching and offline behavior

The app does not bundle all 604 images in the APK. It downloads a page on first viewing and stores it in the app's private support directory. Download-all retrieves missing/corrupt pages sequentially and checks the PNG signature. Cached pages remain available offline. This avoids adding roughly 32 MB to every APK and limits decoded-image memory use.

The current PNG set has variable page dimensions; consumers must read each image's own dimensions and must not assume a single fixed aspect ratio. The reader decodes only the visible page (with Flutter's image cache), rather than eagerly decoding all 604 pages.

## Quran text and page mapping

The bundled `assets/quran/quran_uthmani.json` is used for verse references, page-to-ayah navigation, and playback references. It is not drawn over or substituted for the scanned page image. The app's page mapping must match the exact image edition before precise ayah-to-page synchronization is claimed.

## Audio and synchronization

Audio is streamed/downloaded per ayah through configured EveryAyah reciter folders. The player's current audio-source index identifies the active ayah, enabling ayah-level synchronization by track boundaries. No validated word-level timing dataset or per-word page-coordinate dataset is currently bundled. Word-by-word highlighting and exact geometric ayah outlines remain **NOT IMPLEMENTED** until a matching, licensed, verified timing/coordinate source is integrated and tested.

## Offline scope

- Page image: offline after that page is cached; all 604 pages offline after Download all pages finishes.
- Quran text and current translation assets: bundled separately; translation is not drawn on the page image.
- Audio: offline only for recitations downloaded by the user; streamed tracks require connectivity.
- Download errors are shown; failed downloads are not counted as cached pages.
