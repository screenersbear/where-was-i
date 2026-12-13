#!/usr/bin/env python3
"""Airplane-mode check: only App/FlagSender.swift may reach the internet.

Everything else (packs, pictures, answers, voice) must work with no connection, so no other Swift file may
use a network API or a web address. Prints each problem and exits 1 if any.
"""
import re
import sys
from pathlib import Path

ALLOWED = {"App/FlagSender.swift"}
NETWORK = re.compile(r"URLSession|URLRequest|NWConnection|AsyncImage|WKWebView|SFSafariViewController|"
                     r"https?://|requiresOnDeviceRecognition\s*=\s*false")

root = Path(__file__).resolve().parent.parent
problems = []
for path in sorted(list(root.glob("App/**/*.swift")) + list(root.glob("Core/Sources/**/*.swift"))):
    rel = path.relative_to(root).as_posix()
    if rel in ALLOWED:
        continue
    for n, line in enumerate(path.read_text().splitlines(), 1):
        if NETWORK.search(line):
            problems.append("%s:%d uses the network: %s" % (rel, n, line.strip()))
speech = (root / "App/SpeechInput.swift").read_text()
if "requiresOnDeviceRecognition = true" not in speech:
    problems.append("App/SpeechInput.swift must ask for on-device speech recognition")
for p in problems:
    print("FAIL", p)
print("Works offline: %s" % ("only the flag sender uses the internet" if not problems else "%d problems" % len(problems)))
sys.exit(1 if problems else 0)
