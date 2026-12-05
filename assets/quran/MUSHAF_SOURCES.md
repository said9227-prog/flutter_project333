# Official Madinah Mushaf — source, conversion, and delivery

## Authoritative source

The reader's page artwork is built from the official King Fahd Glorious Quran Printing Complex (KFGQPC) digital vector edition, Hafs narration:

- Official product page: https://qurancomplex.gov.sa/mushaf-printing
- Official archive: https://qurancomplex.gov.sa/files/downloads/1441-mushaf-hafs-ai.zip
- Published archive SHA-256: `C2FA8D93A7C4F689B58EB32756E1AE56CD1B7CE4826F63E09723BE8B092224FB`
- The Complex states that the full digital vector edition is reviewed, matched page-by-page to the original Mushaf, and may be used free of charge in computer programs, websites, educational software, and other digital uses. Quranic content must not be altered.

## Reproducible GitHub Actions pipeline

Run **Build official Madinah Mushaf pages** manually from GitHub Actions, or push changes to the workflow/script.

1. Downloads the official archive directly from KFGQPC.
2. Verifies the complete ZIP against the SHA-256 published on the official product page before extraction.
3. Requires exactly one `001___Hafs39__DM.ai` through `604___Hafs39__DM.ai` file; missing or duplicate pages fail the job.
4. Uses Inkscape to rasterize each vector page at 1800 px width, then converts it to WebP quality 92. No Quranic text is retyped, reflowed, translated, or overlaid.
5. Creates a manifest with page number, byte size, and SHA-256 for every WebP page.
6. Publishes the 604 page assets as individual GitHub Release assets under tag `mushaf-kfgqpc-hafs-1441-v1`.

The application downloads only the requested page, validates the WebP container signature, and caches pages privately. Download-all remains sequential to avoid memory spikes on mobile devices.

## Important verification boundary

The upstream archive's official checksum authenticates the downloaded ZIP. The workflow additionally validates page inventory and generated image containers. It does not claim a cryptographic per-page signature issued by KFGQPC; the generated manifest records hashes of the exact app-delivered raster outputs. Rasterization is a format conversion, not an edit to the Quranic artwork.

## Attribution

Madinah Mushaf digital vector artwork © King Fahd Glorious Quran Printing Complex (KFGQPC), Al-Madinah Al-Munawwarah. Used under the Complex's published digital usage terms. Source: https://qurancomplex.gov.sa/mushaf-printing
