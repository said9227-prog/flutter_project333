#!/usr/bin/env python3
"""Rebuilds the bundled Quran / tafsir / translation / hadith assets.

The script downloads *unmodified* text from the sources below and re-packs it
into compact JSON (arrays instead of verbose objects). The Arabic text is
never edited, generated or normalised; the only change is dropping an invisible
byte-order-mark that precedes the very first character of the file.

Sources (see assets/data/sources.json for licences and verification status):
  * Quran (Uthmani script), Saheeh International translation, Tafsir
    Al-Muyassar and Tafsir Al-Jalalayn -> https://api.alquran.cloud
  * Forty Hadith of an-Nawawi (+ section tables of the six collections)
    -> https://github.com/fawazahmed0/hadith-api (via jsDelivr)

Usage:  python3 tool/build_data_assets.py
Requires only the Python 3 standard library.
"""
import json
import os
import urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
API = "https://api.alquran.cloud/v1/quran/"
HADITH = "https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/"


def get(url):
    with urllib.request.urlopen(url, timeout=120) as r:
        return json.loads(r.read().decode("utf-8-sig"))


def write(path, obj):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, separators=(",", ":"))
    print("wrote", path, os.path.getsize(full), "bytes")


def clean(t):
    return t.lstrip("\ufeff")


def build_quran():
    d = get(API + "quran-uthmani")["data"]
    surahs = []
    total = 0
    for s in d["surahs"]:
        ayahs = [
            [clean(a["text"]), a["page"], a["juz"], a["hizbQuarter"], 1 if a["sajda"] else 0]
            for a in s["ayahs"]
        ]
        total += len(ayahs)
        surahs.append({
            "n": s["number"], "name": s["name"], "en": s["englishName"],
            "tr": s["englishNameTranslation"], "type": s["revelationType"],
            "ayahs": ayahs,
        })
    assert len(surahs) == 114 and total == 6236, (len(surahs), total)
    write("assets/quran/quran_uthmani.json",
          {"edition": "quran-uthmani", "source": "api.alquran.cloud (Tanzil Uthmani text)",
           "ayahCount": total, "surahs": surahs})


def build_text_edition(edition, out, name):
    d = get(API + edition)["data"]
    surahs = [[clean(a["text"]) for a in s["ayahs"]] for s in d["surahs"]]
    assert len(surahs) == 114
    assert sum(len(s) for s in surahs) == 6236
    write(out, {"edition": edition, "name": name, "surahs": surahs})


def build_nawawi():
    ar = get(HADITH + "ara-nawawi.json")["hadiths"]
    en = {h["hadithnumber"]: h["text"] for h in get(HADITH + "eng-nawawi.json")["hadiths"]}
    items = [{"n": h["hadithnumber"], "ar": h["text"], "en": en.get(h["hadithnumber"], "")}
             for h in ar if h["hadithnumber"] >= 1]
    write("assets/data/hadith/nawawi40.json",
          {"collection": "nawawi", "title": "Forty Hadith of an-Nawawi", "hadiths": items})


def build_sections():
    out = {}
    for key in ["bukhari", "muslim", "abudawud", "tirmidhi", "nasai", "ibnmajah", "malik"]:
        en = get(HADITH + "eng-%s.min.json" % key)["metadata"]
        try:
            ar = get(HADITH + "ara-%s.min.json" % key)["metadata"]
        except Exception:
            ar = {"sections": {}}
        secs = []
        for n, title in en["sections"].items():
            det = en.get("section_details", {}).get(n)
            if n == "0" or not det or not title:
                continue
            secs.append({"n": int(n), "en": title, "ar": ar.get("sections", {}).get(n, ""),
                         "first": det["hadithnumber_first"], "last": det["hadithnumber_last"]})
        out[key] = {"en": en["name"], "sections": secs}
    write("assets/data/hadith/hadith_sections.json", out)


if __name__ == "__main__":
    build_quran()
    build_text_edition("en.sahih", "assets/translations/en_sahih.json", "Saheeh International")
    build_text_edition("ar.muyassar", "assets/quran/tafsir_muyassar.json", "Tafsir Al-Muyassar")
    build_text_edition("ar.jalalayn", "assets/quran/tafsir_jalalayn.json", "Tafsir Al-Jalalayn")
    build_nawawi()
    build_sections()
