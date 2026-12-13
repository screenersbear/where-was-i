#!/usr/bin/env python3
"""Prints the team id of the free Apple ID he added in Xcode (Settings > Accounts), or nothing.

Xcode has kept the team list under different names over the years, so this looks in three places:
1. Xcode's settings: any entry anywhere that carries a team id (the personal team preferred).
2. Signing certificates in the login keychain ("Apple Development: ..."), whose OU is the team id.
3. Provisioning profiles Xcode has downloaded, which name their team.
When nothing turns up, it says what it looked at (names and counts only) on stderr, so the next fix is easy.
"""
import glob
import os
import plistlib
import re
import subprocess
import sys

TEAM_ID = re.compile(r"^[A-Z0-9]{10}$")


def run(args, data=None):
    try:
        return subprocess.run(args, input=data, capture_output=True, timeout=30).stdout
    except Exception:  # noqa: BLE001
        return b""


def from_xcode_settings(seen):
    raw = run(["defaults", "export", "com.apple.dt.Xcode", "-"])
    try:
        prefs = plistlib.loads(raw) if raw else {}
    except Exception:  # noqa: BLE001
        prefs = {}
    keys = sorted(k for k in prefs if re.search(r"team|account|provision", k, re.I))
    seen.append("Xcode settings (%s)" % (", ".join(keys) or "no team entries"))
    found = []

    def walk(node):
        if isinstance(node, dict):
            tid = next((node[k] for k in ("teamID", "teamId", "TeamIdentifier", "teamIdentifier")
                        if isinstance(node.get(k), str)), None)
            if tid and TEAM_ID.match(tid):
                personal = bool(node.get("isFreeProvisioningTeam")) or "Personal Team" in str(node.get("teamName", ""))
                found.append((0 if personal else 1, tid))
            for v in node.values():
                walk(v)
        elif isinstance(node, list):
            for v in node:
                walk(v)
        elif isinstance(node, (bytes, bytearray)):
            try:
                walk(plistlib.loads(node))   # some entries are plists kept inside the settings
            except Exception:  # noqa: BLE001
                pass

    walk(prefs)
    return [t for _, t in sorted(found)]


def from_certificates(seen):
    pem = run(["security", "find-certificate", "-a", "-c", "Apple Development", "-p"]).decode("utf-8", "replace")
    teams = []
    for block in pem.split("-----END CERTIFICATE-----"):
        if "BEGIN CERTIFICATE" not in block:
            continue
        subject = run(["openssl", "x509", "-noout", "-subject"],
                      (block.strip() + "\n-----END CERTIFICATE-----\n").encode()).decode("utf-8", "replace")
        m = re.search(r"OU\s*=\s*([A-Z0-9]{10})", subject)
        if m:
            teams.append(m.group(1))
    seen.append("%d Apple Development certificates" % len(teams))
    return teams


def from_profiles(seen):
    teams = []
    folders = ["~/Library/Developer/Xcode/UserData/Provisioning Profiles",
               "~/Library/MobileDevice/Provisioning Profiles"]
    files = [f for d in folders for f in glob.glob(os.path.join(os.path.expanduser(d), "*.mobileprovision"))]
    for f in sorted(files, key=os.path.getmtime, reverse=True):
        try:
            for tid in plistlib.loads(run(["security", "cms", "-D", "-i", f])).get("TeamIdentifier", []):
                if TEAM_ID.match(tid):
                    teams.append(tid)
        except Exception:  # noqa: BLE001
            pass
    seen.append("%d provisioning profiles" % len(files))
    return teams


def main():
    seen = []
    for source in (from_xcode_settings, from_certificates, from_profiles):
        teams = source(seen)
        if teams:
            print(teams[0])
            return
    print("Looked in: " + "; ".join(seen), file=sys.stderr)


if __name__ == "__main__":
    main()
