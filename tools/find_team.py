#!/usr/bin/env python3
"""Prints the team id of the free Apple ID he added in Xcode (Settings > Accounts), or nothing."""
import plistlib
import subprocess

raw = subprocess.run(["defaults", "export", "com.apple.dt.Xcode", "-"], capture_output=True).stdout
prefs = plistlib.loads(raw) if raw else {}
teams = [t for ts in prefs.get("IDEProvisioningTeamByIdentifier", prefs.get("IDEProvisioningTeams", {})).values()
         for t in ts]
free = [t for t in teams if t.get("isFreeProvisioningTeam")] or teams
if free:
    print(free[0].get("teamID", ""))
