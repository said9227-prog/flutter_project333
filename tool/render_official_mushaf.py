#!/usr/bin/env python3
"""Render the official KFGQPC Hafs vector master into app-ready WebP pages."""
# Reproducible conversion: archive checksum is pinned to the official KFGQPC product page.
import hashlib, os, re, subprocess, sys, zipfile
from pathlib import Path

archive=Path("work/1441-mushaf-hafs-ai.zip")
root=Path("work/extracted")
out=Path("work/pages")
expected="C2FA8D93A7C4F689B58EB32756E1AE56CD1B7CE4826F63E09723BE8B092224FB"
def sha256(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda:f.read(1024*1024),b""): h.update(chunk)
    return h.hexdigest().upper()

if not archive.is_file(): sys.exit("Official archive missing")
actual=sha256(archive)
if actual != expected: sys.exit(f"OFFICIAL ARCHIVE SHA256 MISMATCH: {actual}")
root.mkdir(parents=True,exist_ok=True); out.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(archive) as z:
    bad=z.testzip()
    if bad: sys.exit(f"ZIP integrity failure: {bad}")
    z.extractall(root)
files={}
for p in root.rglob("*.ai"):
    m=re.match(r"^(\d{3})___Hafs39__DM\.ai$",p.name,re.I)
    if m:
        n=int(m.group(1))
        if n in files: sys.exit(f"Duplicate page {n}")
        files[n]=p
missing=sorted(set(range(1,605))-set(files))
if missing or len(files)!=604: sys.exit(f"Expected exactly 604 Hafs39 pages; got {len(files)}, missing={missing[:20]}")
for n in range(1,605):
    stem=f"{n:03d}"
    png=out/f"{stem}.png"; webp=out/f"{stem}.webp"
    subprocess.run(["inkscape",str(files[n]),"--export-area-page","--export-width=1800",f"--export-filename={png}"],check=True)
    subprocess.run(["cwebp","-quiet","-q","92","-m","6",str(png),"-o",str(webp)],check=True)
    png.unlink()
    if not webp.is_file() or webp.stat().st_size<1000: sys.exit(f"Invalid rendered page {n}")
    print(f"Rendered {n}/604 ({webp.stat().st_size} bytes)",flush=True)
manifest=[]
for n in range(1,605):
    p=out/f"{n:03d}.webp"
    manifest.append({"page":n,"file":p.name,"bytes":p.stat().st_size,"sha256":sha256(p)})
import json
Path("work/mushaf-manifest.json").write_text(json.dumps({
 "edition":"KFGQPC Madinah Mushaf — Hafs, official 1441 digital vector master",
 "source":"https://qurancomplex.gov.sa/mushaf-printing",
 "source_archive_sha256":actual,
 "render":"Inkscape page export 1800px wide; WebP quality 92",
 "page_count":604,"pages":manifest
},ensure_ascii=False,indent=2)+"\n")
print("PASS: 604 pages rendered and SHA-256 manifest generated")
