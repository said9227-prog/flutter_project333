# Interactive Madinah Mushaf data sources

The Quran reader fetches the following version-pinned datasets after installation.
They are cached in the application's private support directory; they are not
embedded in the APK.

## Ayah-level vector pages and hit regions

- Project: https://github.com/quran-ws/quran-svg
- Dataset: `hafs-kfqc` (KFGQPC Madani Hafs)
- CDN release: `v1.1.1`
- Files: `https://cdn.quran.ws/svg/pages/v1.1.1/hafs-kfqc/NNN.svg`
- Project contribution (ayah geometry and metadata): CC BY 4.0; project states
  attribution is waived for use inside a product.
- Artwork: KFGQPC digital artwork, under its published digital-use terms.

## Word-level page decomposition and word boxes

- Project: https://github.com/quran-ws/quran-svg-elements
- Dataset: Hafs (KFGQPC), words edition
- CDN release: `v2.0.0`
- Page SVG: `https://cdn.quran.ws/svg/elements/v2.0.0/words/pages/NNN.svg`
- Per-page word index: `https://cdn.quran.ws/svg/elements/v2.0.0/words/index/by-page/NNN.json`
- Project contribution: CC BY 4.0; artwork remains subject to KFGQPC terms.

The app downloads one page's three files on demand, or all 604 pages (1,812
files) when the user taps the full-download button. Requests are sequential,
temporary files are validated before being renamed, and the downloaded cache
survives app restarts. Versions are pinned to immutable CDN releases rather
than following a moving `latest` alias.

## Synchronization limitation

The player currently reports exact surah/ayah changes because its audio files
are ayah-level MP3s. This geometry supports highlighting the active ayah and
user-selected words at their printed locations. Automatic word-by-word
highlighting synchronized to the reciter requires word timing timestamps; the
SVG word boxes alone do not contain audio timing, so this feature must not be
represented as completed until a timing source is integrated and tested.
