# assets/audio

Audio is **not bundled**: recitations are streamed/downloaded from EveryAyah and radio is streamed.

## Optional Adhan sound
Place a licensed file named `adhan.mp3` here (recommended length 30 seconds or less) before running the
GitHub workflow. `tool/configure_android.py` copies it to `android/app/src/main/res/raw/adhan.mp3` and the
"Full Adhan" alert style becomes usable after enabling "Adhan audio file is installed" in *Prayer alerts*.
Do not add recordings you do not have the right to redistribute.
