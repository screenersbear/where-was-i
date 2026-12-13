#!/usr/bin/env python3
"""Prints the team id of the free Apple ID he added in Xcode (Settings > Accounts), or nothing."""
import plistlib
import re
import subprocess

raw = subprocess.run(["defaults", "export", "com.apple.dt.Xcode", "-"], capture_output=True).stdout
prefs = plistlib.loads(raw) if raw else {}
teams = [t for ts in prefs.get("IDEProvisioningTeamByIdentifier", prefs.get("IDEProvisioningTeams", {})).values()
         for t in ts]
free = [t for t in teams if t.get("isFreeProvisioningTeam")] or teams
team = free[0].get("teamID", "") if free else ""

if not team:
    # Some Xcode versions keep the team list elsewhere. A signing certificate names the team too.
    pem = subprocess.run(["security", "find-certificate", "-a", "-c", "Apple Development", "-p"],
                         capture_output=True, text=True).stdout
    for block in pem.split("-----END CERTIFICATE-----"):
        if "BEGIN CERTIFICATE" not in block:
            continue
        subject = subprocess.run(["openssl", "x509", "-noout", "-subject"], input=block + "-----END CERTIFICATE-----\n",
                                 capture_output=True, text=True).stdout
        m = re.search(r"OU\s*=\s*([A-Z0-9]{10})", subject)
        if m:
            team = m.group(1)
            break

if team:
    print(team)
