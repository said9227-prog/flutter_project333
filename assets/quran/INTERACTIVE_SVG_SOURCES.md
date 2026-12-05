# Interactive Madinah Mushaf sources

## Page artwork and ayah hit regions

- Project: https://github.com/quran-ws/quran-svg
- Immutable CDN release: `v1.1.1`
- Edition: `hafs-kfqc` — Madinah Hafs, King Fahd Complex
- Per-page artwork: `https://cdn.quran.ws/svg/pages/v1.1.1/hafs-kfqc/NNN.svg`
- Per-page ayah geometry: `https://cdn.quran.ws/svg/pages/v1.1.1/hafs-kfqc/NNN.json`
- Quran.ws-authored geometry and metadata: CC BY 4.0; attribution is waived for use inside an app/product.
- Original page artwork: King Fahd Complex, under its published digital-use terms.

The Flutter reader loads one page and its small hit-map on demand, caches both
inside app support storage, and downloads the 604 pages sequentially when the
user requests full offline access. It reads the SVG viewBox for every page;
the opening pages have a different viewBox origin, so hit geometry is
transformed using the page's own coordinates rather than guessed offsets.

## Interaction and audio synchronization

The per-page JSON provides one polygon region per ayah. A tap inside a region
resolves to its exact surah/ayah reference and starts the existing ayah-level
audio player. While audio is active, the reader follows the player's surah and
ayah, highlights that ayah on the printed page, and turns pages when needed.

Word-level highlighting is not claimed as complete: word geometry alone does
not provide reciter-specific audio timestamps. The app must obtain and validate
word timing data before offering synchronized word highlighting.

## Taratil reference

`abdelrahman-samy-dev/taratil-quran` was reviewed as a product/UX reference
for page turning, recitation follow-along, and offline reading. No Taratil
source code or unlicensed assets are copied into this Flutter application.
