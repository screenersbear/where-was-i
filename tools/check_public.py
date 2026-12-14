#!/usr/bin/env python3
"""This repo is public, so it must hold code only: no game art, no guide text, no keys.

Checks every file git tracks. Prints each problem and exits 1 if any.
- Packs/ holds only the made-up demo packs (real packs live in the private where-was-i-packs repo).
- No pictures, video or sound anywhere, except the app icon and the demo maps that our own tools draw.
- No game-world names or guide sites that would only come from copied guide text.
- Nothing that looks like a key or token.
"""
import re
import subprocess
import sys

MEDIA = re.compile(r"\.(jpe?g|png|gif|webp|heic|tiff?|bmp|mp4|mov|m4v|mp3|m4a|wav|zip)$", re.I)
GUIDE = re.compile(r"Luxerion|Yusnaan|Wildlands|Dead Dunes|Chocolina|Ruffian|gamerguides|strategywiki|"
                   r"finalfantasy\.fandom|supercheats|gamefaqs|Gongaga|Cosmo Canyon|Nibelheim|Junon|Kalm\b|Queen's Blood|Chadley|"
                   r"Remnawave|Protorelic|powerpyx|game8|samurai-gamers", re.I)
SECRET = re.compile(r"gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|-----BEGIN [A-Z ]*PRIVATE KEY|"
                     r"AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9]{20,}")
TEXT_ALLOWED = {"README.md", "tools/check_public.py"}
OUR_OWN_ART = {"App/Assets.xcassets/AppIcon.appiconset/Icon-1024.png",  # drawn by tools/make_icon.py
               # the made-up demo book's region maps, drawn by tools/make_demo_maps.py
               "Packs/demo/maps/town.png", "Packs/demo/maps/valley.png", "Packs/demo/maps/south.png"}

files = subprocess.run(["git", "ls-files"], capture_output=True, text=True, check=True).stdout.split()
problems = []
for f in files:
    if f.startswith("Packs/") and not f.startswith(("Packs/demo/", "Packs/demo-chapters/")):
        problems.append("%s: only the demo pack may be in this public repo" % f)
    if MEDIA.search(f) and f not in OUR_OWN_ART:
        problems.append("%s: no pictures or media in this public repo" % f)
        continue
    if MEDIA.search(f):
        continue
    try:
        text = open(f, encoding="utf-8").read()
    except (UnicodeDecodeError, IsADirectoryError, FileNotFoundError):
        continue
    for n, line in enumerate(text.splitlines(), 1):
        if SECRET.search(line):
            problems.append("%s:%d looks like a key or token" % (f, n))
        if f not in TEXT_ALLOWED and GUIDE.search(line):
            problems.append("%s:%d names a game place or guide site: %s" % (f, n, line.strip()[:80]))
for p in problems:
    print("FAIL", p)
print("Public repo: %s" % ("code only, %d files" % len(files) if not problems else "%d problems" % len(problems)))
sys.exit(1 if problems else 0)
