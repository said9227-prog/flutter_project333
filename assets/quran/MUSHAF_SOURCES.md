# Mushaf Page Images — Source, Attribution, and Offline Behavior

## Page artwork
The page-by-page reader uses the 604 compact PNG page files published in:

- Repository: https://github.com/Miftah-Fentaw/Quran_webp
- Page pattern: https://raw.githubusercontent.com/Miftah-Fentaw/Quran_webp/main/png/{page}.png
- Published format: Madani Mushaf page images, pages 1–604
- Published repository licence: MIT (retain copyright and licence notice)
- Published source attribution: original high-resolution pages attributed by that repository to Quran-PNG / quran.com-images.

The app does not ship all 604 images inside the APK. It downloads a page on first viewing and stores it in the app's private support directory. Download all pages retrieves missing/corrupt pages sequentially and validates each PNG signature. Cached pages are available without network. This avoids adding roughly 32 MB to every APK and limits decoded-image memory use.

Review image provenance and applicable upstream terms before commercial/public distribution. Preserve attribution and applicable terms; do not edit Quran artwork.

## Quran text and page mapping
The bundled assets/quran/quran_uthmani.json is used for verse references, page-to-ayah navigation and playback references. It is not drawn over or substituted for the scanned page image. The app currently has a 604-page Hafs/Uthmani mapping.

## Audio and synchronization
Audio is streamed/downloaded per ayah through configured EveryAyah reciter folders. The player's current audio-source index identifies the active ayah, enabling ayah-level synchronization by track boundaries. No validated word-level timing dataset or per-word page-coordinate dataset is currently bundled. Word-by-word highlighting and exact geometric ayah outlines remain NOT IMPLEMENTED until a matching, licensed, verified timing/coordinate source is integrated and tested.

## Offline scope
- Page image: offline after that page is cached; all 604 pages offline after Download all pages finishes.
- Quran text and current translation assets: bundled.
- Audio: offline only for recitations downloaded by the user; streamed tracks require connectivity.
- Download errors are shown; failed downloads are not counted as cached pages.