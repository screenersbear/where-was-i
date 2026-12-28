#!/usr/bin/env python3
"""Checks a game pack before it ships. Mechanical checks only; prints each problem and exits 1 if any.

    python3 tools/check_pack.py PACK.json [CASES.json]

1. Every id is unique and every "requires" points at something real.
2. Every chain, area and stat a record names exists.
3. No text on any screen trips the pack's spoiler words.
4. Side quest gates match the guide text ("After main quest 3-2" must be a real gate).
   A pack that says where you are in its own words (story) never says "chapter".
5. Find my spot lands where the test points say (CASES.json).
6. Region maps and their pins: real files, known quests and steps, positions inside the picture.
"""
import json
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from spot_ref import Engine, run_cases  # noqa: E402

HHMM = re.compile(r"^([01]\d|2[0-3]):[0-5]\d$")


def integrity(pack):
    problems = []
    ids = [r["id"] for r in pack["steps"] + pack["quests"]]
    dupes = {i for i in ids if ids.count(i) > 1}
    problems += ["duplicate id %s" % i for i in sorted(dupes)]
    known, areas = set(ids), {a["id"] for a in pack["areas"]}
    chains, stats = {c["id"] for c in pack["chains"]}, {s["id"]: s for s in pack["stats"]}
    for rec in pack["steps"] + pack["quests"]:
        for req in rec.get("requires", []):
            if req["id"] not in known:
                problems.append("%s requires unknown %s" % (rec["id"], req["id"]))
            if req.get("state") == "active" and req["id"] not in {s["id"] for s in pack["steps"]}:
                problems.append("%s waits on %s being under way, but only story steps are ever under way"
                                % (rec["id"], req["id"]))
            if req.get("state") not in ("done", "active"):
                problems.append("%s has a requirement with state %r" % (rec["id"], req.get("state")))
        if rec["area"] not in areas:
            problems.append("%s is in unknown area %s" % (rec["id"], rec["area"]))
        if rec in pack["steps"] and rec.get("chain") and rec["chain"] not in chains:
            problems.append("%s is in unknown chain %s" % (rec["id"], rec["chain"]))
        for need in rec.get("needs", []):
            stat = stats.get(need["stat"])
            if not stat or need["atLeast"] not in stat.get("options", []):
                problems.append("%s needs unknown %s" % (rec["id"], need))
        hours = rec.get("hours")
        if hours and not (HHMM.match(hours["from"]) and HHMM.match(hours["to"])):
            problems.append("%s has hours %s" % (rec["id"], hours))
        for n, st in enumerate(rec.get("questSteps") or [], 1):
            if not st.get("text"):
                problems.append("%s step %d has no text" % (rec["id"], n))
            h = st.get("hours")
            if h and not (HHMM.match(h["from"]) and HHMM.match(h["to"])):
                problems.append("%s step %d has hours %s" % (rec["id"], n, h))
            if st.get("area") and st["area"] not in areas and st["area"] != "other":
                problems.append("%s step %d is in unknown area %s" % (rec["id"], n, st["area"]))
        if not rec.get("title"):
            problems.append("%s has no title" % rec["id"])
    steps = {s["id"]: s for s in pack["steps"]}
    for c in pack.get("chapters") or []:
        for w in c.get("roam") or []:
            a, b = steps.get(w.get("from")), steps.get(w.get("until"))
            if not a or not b:
                problems.append("chapter %s roam window names unknown parts %s..%s" % (c["number"], w.get("from"), w.get("until")))
                continue
            if a.get("chapter") != c["number"] or b.get("chapter") != c["number"]:
                problems.append("chapter %s roam window %s..%s reaches outside the chapter" % (c["number"], a["id"], b["id"]))
            if a["order"] > b["order"]:
                problems.append("chapter %s roam window %s..%s runs backwards" % (c["number"], a["id"], b["id"]))
            for area in w.get("areas") or []:
                if area not in c["openAreas"]:
                    problems.append("chapter %s roam window opens %s, which the chapter never opens" % (c["number"], area))
    levels = pack.get("difficulties")
    fact_ids = set()
    for f in pack.get("facts", []):
        if f["id"] in fact_ids:
            problems.append("fact %s is listed twice" % f["id"])
        fact_ids.add(f["id"])
        if not f.get("text"):
            problems.append("fact %s has no text" % f["id"])
        for level in f.get("difficulty") or []:
            if not levels or level not in levels:
                problems.append("fact %s is for difficulty %s, which the pack doesn't offer" % (f["id"], level))
    for sid in pack.get("startDone", []):
        if sid not in known:
            problems.append("startDone names unknown %s" % sid)
    log = pack.get("log")
    if log:
        kinds = {q["kind"] for q in pack["quests"]} | {"story"}
        shown = set()
        for tab in log.get("tabs", []):
            for kind in tab.get("show", []):
                if kind not in kinds:
                    problems.append("log tab %s shows unknown kind %s" % (tab.get("id"), kind))
                shown.add(kind)
        for kind in sorted(kinds - shown):
            if kind != "story" or pack["steps"]:
                problems.append("log has no tab for %s, so those would be missing from the log" % kind)
    return problems


def guides(pack):
    """Boss, build and gear pages: each points at a real step, quest and area, has something to read, and
    keeps clear of the pack's spoiler words."""
    problems, seen = [], set()
    steps = {s["id"] for s in pack["steps"]}
    quests = {q["id"] for q in pack["quests"]}
    areas = {a["id"] for a in pack.get("areas", [])}
    words = [w.lower() for w in pack.get("spoilerWords") or []]
    for g in pack.get("guides") or []:
        gid = g.get("id")
        if gid in seen:
            problems.append("guide %s is listed twice" % gid)
        seen.add(gid)
        if g.get("kind") not in ("boss", "build", "gear"):
            problems.append("guide %s has kind %r" % (gid, g.get("kind")))
        for key, ids in (("step", steps), ("quest", quests), ("area", areas)):
            if g.get(key) and g[key] not in ids:
                problems.append("guide %s names unknown %s %s" % (gid, key, g[key]))
        sections = g.get("sections") or []
        if not g.get("title") or not sections or any(not s.get("lines") for s in sections):
            problems.append("guide %s has an empty title or section" % gid)
        text = " ".join([g.get("title", "")] + [s["title"] + " " + " ".join(s["lines"]) for s in sections]).lower()
        for w in words:
            if re.search(r"(?<!\w)" + re.escape(w) + r"(?!\w)", text):
                problems.append("spoiler word %r in guide %s" % (w, gid))
    return problems


def hints(pack):
    """Don't-miss hints: a known kind, known step, quest and area, a short clue, no spoiler words."""
    problems, seen = [], set()
    ids = {s["id"] for s in pack["steps"]} | {q["id"] for q in pack["quests"]}
    quests = {q["id"] for q in pack["quests"]}
    areas = {a["id"] for a in pack.get("areas", [])}
    words = [w.lower() for w in pack.get("spoilerWords") or []]
    for h in pack.get("hints") or []:
        hid = h.get("id")
        if hid in seen:
            problems.append("hint %s is listed twice" % hid)
        seen.add(hid)
        if h.get("kind") not in ("hidden-fight", "missable", "locked-after", "come-back"):
            problems.append("hint %s has kind %r" % (hid, h.get("kind")))
        if h.get("area") and h["area"] not in areas:
            problems.append("hint %s names unknown area %s" % (hid, h["area"]))
        if h.get("quest") and h["quest"] not in quests:
            problems.append("hint %s names unknown quest %s" % (hid, h["quest"]))
        for key in ("from", "until"):
            if h.get(key) and h[key] not in ids:
                problems.append("hint %s names unknown %s %s" % (hid, key, h[key]))
        clue = h.get("clue") or ""
        if not clue or len(clue.split()) > 26:
            problems.append("hint %s needs a clue of 26 words or fewer" % hid)
        text = " ".join([clue] + (h.get("how") or [])).lower()
        for w in words:
            if re.search(r"(?<!\w)" + re.escape(w) + r"(?!\w)", text):
                problems.append("spoiler word %r in hint %s" % (w, hid))
    return problems


def maps(pack, folder):
    """Region maps: unique ids, a known area, a picture that's there (when the pack's map folder came with it);
    pins on known maps for known quests and steps, inside the picture, one per id per map."""
    problems, seen = [], set()
    areas = {a["id"] for a in pack.get("areas", [])}
    for m in pack.get("maps") or []:
        mid = m.get("id")
        if mid in seen:
            problems.append("map %s is listed twice" % mid)
        seen.add(mid)
        if m.get("area") not in areas:
            problems.append("map %s is in unknown area %s" % (mid, m.get("area")))
        rel = m.get("file") or ""
        if not rel or rel.startswith("/") or ".." in rel.split("/"):
            problems.append("map %s has file %r (it must be a path inside the pack folder)" % (mid, rel))
        elif os.path.isdir(os.path.join(folder, os.path.dirname(rel) or ".")) and \
                not os.path.isfile(os.path.join(folder, rel)):
            problems.append("map %s: %s is missing" % (mid, rel))
        for key in ("w", "h"):
            if m.get(key) is not None and not (isinstance(m[key], (int, float)) and m[key] > 0):
                problems.append("map %s has %s %r" % (mid, key, m[key]))
    ids = {r["id"] for r in pack["steps"] + pack["quests"]}
    placed = set()
    for pin in pack.get("pins") or []:
        pid, mid = pin.get("id"), pin.get("map")
        if mid not in seen:
            problems.append("pin %s is on unknown map %s" % (pid, mid))
        if pid not in ids:
            problems.append("pin on %s names unknown quest or step %s" % (mid, pid))
        for key in ("x", "y"):
            v = pin.get(key)
            if not isinstance(v, (int, float)) or not 0 <= v <= 1:
                problems.append("pin %s on %s has %s %r (it must be 0 to 1)" % (pid, mid, key, v))
        if pin.get("sure") not in ("place", "area"):
            problems.append("pin %s on %s has sure %r (place or area)" % (pid, mid, pin.get("sure")))
        if (mid, pid) in placed:
            problems.append("%s has two pins on map %s" % (pid, mid))
        placed.add((mid, pid))
    return problems


def gates_match_text(pack):
    """The guide wrote "After main quest 3-2" or "After ... 'Some Quest'": the pack must gate on it."""
    parts = {s["part"]: s["id"] for s in pack["steps"] if s.get("part")}
    titles = {q["title"].lower(): q["id"] for q in pack["quests"]}
    problems = []
    has_chocobo = any(s["id"] == "chocobo" for s in pack["stats"])
    for q in pack["quests"]:
        text = q.get("requiresText") or ""
        have = {r["id"] for r in q.get("requires", [])}
        if text.lower().startswith("after"):
            want = [parts[m] for m in re.findall(r"main quest (\d-\d)", text, re.I) if m in parts]
            want += [titles[t.lower()] for t in re.findall(r"'([^']+)'", text) if t.lower() in titles]
            for w in want:
                if w not in have and w != q["id"]:
                    problems.append("%s: guide says %r but the pack has no gate on %s" % (q["id"], text, w))
        if has_chocobo and re.search(r"\bglid", text, re.I) and not q.get("needs"):
            problems.append("%s: guide mentions gliding but the pack has no chocobo need" % q["id"])
    return problems


def own_words(pack):
    """A game told by worlds, say, has no chapters: no text he reads may call anything one."""
    words = pack.get("story")
    if not words:
        return []
    problems = ["story has no %s" % k for k in ("unit", "ask", "typeField", "typeHelp") if not words.get(k)]
    names = [c.get("label") for c in pack.get("chapters") or []]
    if not all(names) or len(set(names)) != len(names):
        problems.append("a pack with story words needs a different label on every chapter")

    def walk(value, path):
        if isinstance(value, dict):
            for k, v in value.items():
                walk(v, path + "." + k)
        elif isinstance(value, list):
            for v in value:
                walk(v, path)
        elif isinstance(value, str) and re.search(r"\bchapters?\b", value, re.I):
            problems.append("%s says chapter, but this game has none: %r" % (path, value[:80]))
    walk({k: v for k, v in pack.items() if k != "features"}, "pack")
    return problems


def main():
    pack = json.load(open(sys.argv[1]))
    problems = integrity(pack) + gates_match_text(pack) + own_words(pack) + guides(pack) + hints(pack)
    problems += maps(pack, os.path.dirname(os.path.abspath(sys.argv[1])))
    problems += ["spoiler word %r in %s.%s" % (w, i, f) for i, f, w in Engine(pack).spoilers()]
    if len(sys.argv) > 2 and os.path.exists(sys.argv[2]):
        problems += run_cases(pack, json.load(open(sys.argv[2]))["cases"])
    for p in problems:
        print("FAIL", p)
    counts = (len(pack["steps"]), len(pack["quests"]), len(pack.get("facts", [])))
    extra = ", %d boss, build and gear pages" % len(pack["guides"]) if pack.get("guides") else ""
    extra += ", %d maps, %d pins, %d hints" % (len(pack.get("maps") or []), len(pack.get("pins") or []), len(pack.get("hints") or []))
    print("%s: %d steps, %d quests, %d facts%s, %d problems" % ((pack["title"],) + counts + (extra, len(problems))))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
