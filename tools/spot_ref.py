#!/usr/bin/env python3
"""Reference version of the app's engine, in plain Python.

The Swift engine (Core/Sources/WhereCore/Engine.swift) must give the same answers. Both run the same
cases in checks/*.json, so a bug in one shows up as a disagreement. Run:
    python3 tools/spot_ref.py PACK.json CASES.json
"""
import json
import re
import sys

STATES = ("notYet", "started", "done")
SIDE_KINDS = ("side", "canvas")
KIND_ORDER = ["side", "canvas", "quest-chain", "intel", "cards", "challenge", "minigame", "collectible"]


def minutes(hhmm):
    h, m = hhmm.split(":")
    return int(h) * 60 + int(m)


def in_window(time, hours):
    """True when time ("HH:MM") is inside hours {"from","to"}; windows can cross midnight."""
    if not hours or time is None:
        return True
    t, a, b = minutes(time), minutes(hours["from"]), minutes(hours["to"])
    return a <= t < b if a <= b else (t >= a or t < b)


class Engine:
    def __init__(self, pack):
        self.pack = pack
        self.steps = {s["id"]: s for s in pack["steps"]}
        self.quests = {q["id"]: q for q in pack["quests"]}
        self.records = {**self.steps, **self.quests}
        self.chain_index = {c["id"]: i for i, c in enumerate(pack["chains"])}

    def chain_steps(self, chain_id):
        return sorted((s for s in self.pack["steps"] if s["chain"] == chain_id), key=lambda s: s["order"])

    # ---- Find my spot -------------------------------------------------------------------------
    def find_spot(self, answers):
        """answers: {"day", "chains": {id: {"status", "pick", "pieces"}}} -> {"done": [...], "active": [...]}"""
        done, active = set(), set()

        def mark_done(rid):
            if rid in done or rid not in self.records:
                return
            done.add(rid)
            for req in self.records[rid].get("requires", []):
                mark_done(req["id"])

        for chain in self.pack["chains"]:
            ans = answers.get("chains", {}).get(chain["id"], {})
            status = ans.get("status", "notYet")
            steps = self.chain_steps(chain["id"])
            if status == "done":
                for s in steps:
                    mark_done(s["id"])
            elif status == "started" and chain["ask"] == "pieces":
                for sid in ans.get("pieces", []):
                    mark_done(sid)
            elif status == "started" and steps:
                pick_step = self.steps.get(ans.get("pick") or "", steps[0])
                pick = pick_step["id"]
                for s in steps:
                    if s["order"] < pick_step["order"]:
                        mark_done(s["id"])
                for req in pick_step.get("requires", []):
                    mark_done(req["id"])
                active.add(pick)
        for sid in self.pack.get("startDone", []):
            mark_done(sid)
        active -= done
        return {"done": sorted(done), "active": sorted(active)}

    # ---- What's open ---------------------------------------------------------------------------
    def met(self, req, done, active):
        return req["id"] in done or (req["state"] == "active" and req["id"] in active)

    def next_up(self, progress, day, time=None):
        """Main-story steps he can do now, best first: the step he's on, then what's open at this hour,
        then chains he has already started, then the game's own order."""
        done, active = set(progress["done"]), set(progress["active"])
        touched = {self.records[i].get("chain") for i in done | active if i in self.steps}
        out = []
        for s in self.pack["steps"]:
            if s["id"] in done:
                continue
            if not all(self.met(r, done, active) for r in s.get("requires", [])):
                continue
            if s.get("fromDay") and day < s["fromDay"]:
                continue
            open_now = in_window(time, s.get("hours"))
            chain = self.chain_index.get(s["chain"], len(self.chain_index))
            started = s["chain"] is None or s["chain"] in touched
            out.append(((s["id"] not in active, not open_now, not started, chain, s["order"]), s["id"]))
        return [sid for _, sid in sorted(out)]

    def previously_on(self, progress, limit=3):
        """Recaps of the last finished step in each chain he has touched, current chains first."""
        done, active = set(progress["done"]), set(progress["active"])
        touched = sorted({self.steps[a]["chain"] for a in active if a in self.steps},
                         key=lambda c: self.chain_index.get(c, 99))
        others = [c["id"] for c in self.pack["chains"] if c["id"] not in touched]
        if "linear" in self.pack.get("features", []):
            others.reverse()  # chapter games: the most recent chapters first
        lines = []
        for cid in touched + others:
            finished = [s for s in self.chain_steps(cid) if s["id"] in done and s.get("recap")]
            if finished:
                lines.append(finished[-1]["id"])
        return lines[:limit]

    def stat_ok(self, need, stats, done):
        stat = next((s for s in self.pack["stats"] if s["id"] == need["stat"]), None)
        if stat is None:
            return True
        options = stat.get("options", [])
        want = options.index(need["atLeast"]) if need["atLeast"] in options else 0
        have = options.index(stats[need["stat"]]) if stats.get(need["stat"]) in options else 0
        for level, sid in stat.get("impliedBy", {}).items():
            if sid in done and level in options:
                have = max(have, options.index(level))
        return have >= want

    def side_quests(self, progress, area, day, stats=None, time=None):
        """{"ready": [ids], "later": [[id, reason]]} for one area, quests he hasn't finished."""
        done, active = set(progress["done"]), set(progress["active"])
        stats = stats or {}
        ready, later = [], []
        for q in sorted(self.pack["quests"], key=lambda q: q["title"].lower()):
            if q["kind"] not in SIDE_KINDS or q["area"] != area or q["id"] in done:
                continue
            days = q.get("days") or {}
            if days.get("to") and day > days["to"]:
                continue
            reason = None
            missing = [r for r in q.get("requires", []) if not self.met_now(r, progress)]
            now = self.current_chapter(progress)
            part = self.part_state(q, now, self.story_step(progress)) if now is not None and self.open_in(q, now) else None
            if missing:
                step = self.steps.get(missing[0]["id"])
                story = self.pack.get("chapters") and step and step.get("chapter") is not None
                reason = ("story:" if story else "after:") + missing[0]["id"]
            elif days.get("from") and day < days["from"]:
                reason = "day:%d" % days["from"]
            elif q.get("fromChapter") and self.current_chapter(progress) is not None \
                    and self.current_chapter(progress) < q["fromChapter"]:
                reason = "chapter:%d" % q["fromChapter"]
            elif self.current_chapter(progress) is not None \
                    and not self.open_in(q, self.current_chapter(progress)):
                now = self.current_chapter(progress)
                reason = "only:%d" % (q.get("fromChapter") or 1) if q.get("chapterOnly") else "closed:%d" % now
            elif part:
                reason = "%s:%d" % ("part" if part[0] == "before" else "shut", part[1])
            else:
                for need in q.get("needs", []):
                    if not self.stat_ok(need, stats, done):
                        reason = "needs:%s:%s" % (need["stat"], need["atLeast"])
                        break
            if reason:
                later.append([q["id"], reason])
            else:
                ready.append(q["id"])
        return {"ready": ready, "later": later}

    # ---- Chapters and replays -------------------------------------------------------------------
    def current_chapter(self, progress):
        """First run: chapter of the step he's on, else of the first story step not done.
        Replay: the chapter he loaded with Chapter Select, or None after the credits."""
        if not self.pack.get("chapters"):
            return None
        if progress.get("mode") == "replay":
            return progress.get("replayChapter")
        ordered = sorted(self.pack["steps"], key=lambda s: s["order"])
        on = [s for s in ordered if s["id"] in set(progress["active"])]
        if on and on[-1].get("chapter") is not None:
            return on[-1]["chapter"]
        nxt = [s for s in ordered if s["id"] not in set(progress["done"])]
        return (nxt[0].get("chapter") if nxt else None) or self.pack["chapters"][-1]["number"]

    def remaining(self, q, progress):
        if q["id"] in set(progress["done"]):
            return 0
        return max(0, (q.get("count") or 1) - progress.get("counts", {}).get(q["id"], 0))

    def open_in(self, q, chapter):
        start = q.get("fromChapter") or 1
        if q.get("chapterOnly"):
            return chapter == start
        c = next((c for c in self.pack.get("chapters", []) if c["number"] == chapter), None)
        return chapter >= start and c is not None and q["area"] in c["openAreas"]

    # ---- Main story parts (Story.swift) ------------------------------------------------------------
    def chapter_steps(self, n):
        return sorted((s for s in self.pack["steps"] if s.get("chapter") == n), key=lambda s: s["order"])

    def story_step(self, progress):
        if not self.pack.get("chapters"):
            return None
        if progress.get("mode") == "replay":
            n = progress.get("replayChapter")
            if n is None:
                return None
            parts = self.chapter_steps(n)
            pick = [s for s in parts if s["id"] == progress.get("replayStep")]
            return pick[0] if pick else (parts[0] if parts else None)
        ordered = sorted(self.pack["steps"], key=lambda s: s["order"])
        on = [s for s in ordered if s["id"] in set(progress["active"])]
        if on and on[-1].get("chapter") is not None:
            return on[-1]
        nxt = [s for s in ordered if s["id"] not in set(progress["done"])]
        return nxt[0] if nxt else None

    def story_passed(self, step, progress, reached=False):
        if progress.get("mode") != "replay" or not self.pack.get("chapters") or step.get("chapter") is None:
            return step["id"] in set(progress["done"]) or (reached and step["id"] in set(progress["active"]))
        chapter = progress.get("replayChapter")
        if chapter is None:
            return True
        on = self.story_step(progress)
        if on is None:
            return (step.get("chapter") or 0) < chapter
        return step["order"] <= on["order"] if reached else step["order"] < on["order"]

    def met_now(self, req, progress):
        if req["id"] in self.steps and progress.get("mode") == "replay":
            return self.story_passed(self.steps[req["id"]], progress, req["state"] == "active")
        return self.met(req, set(progress["done"]), set(progress["active"]))

    def spans(self, q, chapter):
        """Story-order spans of the chapter's roam windows that cover the quest's area; None = whole chapter."""
        if q.get("chapterOnly"):
            return None
        c = next((c for c in self.pack.get("chapters") or [] if c["number"] == chapter), None)
        if not c or not c.get("roam"):
            return None
        out = []
        for w in c["roam"]:
            if q["area"] not in (w.get("areas") or c["openAreas"]):
                continue
            a, b = self.steps.get(w["from"]), self.steps.get(w["until"])
            out.append((a["order"], b["order"]) if a and b and a["order"] <= b["order"] else None)
        return out or None

    def part_state(self, q, chapter, step):
        """None (open to the chapter's end), ("before", part) or ("shut", part); inside a window that closes
        early counts as open here."""
        windows = self.spans(q, chapter) if step and step.get("chapter") == chapter else None
        spans = sorted(w for w in windows or [] if w)
        if not spans:
            return None
        parts = self.chapter_steps(chapter)
        part_of = lambda order: next((i for i, s in enumerate(parts) if s["order"] >= order), 0) + 1
        if any(a <= step["order"] <= b for a, b in spans):
            return None
        later = [a for a, _ in spans if a > step["order"]]
        if later:
            return ("before", part_of(later[0]))
        return ("shut", part_of(spans[-1][1]))

    def reachable_now(self, q, progress):
        chapter = self.current_chapter(progress)
        if chapter is None:
            return not q.get("chapterOnly")
        return self.open_in(q, chapter) and self.part_state(q, chapter, self.story_step(progress)) is None

    def missed(self, progress):
        """Replay: {area: [ids not done]}, what's open in the loaded chapter first."""
        chapter = self.current_chapter(progress)
        out = {}
        for area in self.pack["areas"]:
            items = []
            for q in self.pack["quests"]:
                if q["area"] != area["id"] or self.remaining(q, progress) == 0:
                    continue
                open_now = self.reachable_now(q, progress)
                kind = KIND_ORDER.index(q["kind"]) if q["kind"] in KIND_ORDER else len(KIND_ORDER)
                blocked = not all(self.met_now(r, progress) for r in q.get("requires", []))
                key = (not open_now, not q.get("chapterOnly"), blocked, q.get("fromChapter") or 0, kind, q["title"].lower())
                items.append((key, q["id"]))
            if items:
                out[area["id"]] = [i for _, i in sorted(items)]
        return out

    # ---- Checks ---------------------------------------------------------------------------------
    def spoilers(self):
        words = self.pack.get("spoilerWords", [])
        pats = [re.compile(r"\b" + re.escape(w) + r"\b", re.I) for w in words]
        hits = []
        fields = ("directions", "recap", "scene", "place", "meet", "boss", "chainNote", "requiresText", "reward",
                  "places", "hard")
        for rec in self.records.values():
            for f in fields:
                val = rec.get(f)
                for text in (val if isinstance(val, list) else [val]):
                    for p in pats:
                        if text and p.search(text):
                            hits.append([rec["id"], f, p.pattern])
        # The "How the game works" notes show on screen too.
        for fact in self.pack.get("facts", []):
            for f in ("title", "text"):
                for p in pats:
                    if fact.get(f) and p.search(fact[f]):
                        hits.append([fact["id"], f, p.pattern])
        return hits


def run_cases(pack, cases):
    eng = Engine(pack)
    failures = []
    for case in cases:
        prog = eng.find_spot(case["answers"])
        if "replay" in case:
            r = case["replay"]
            prog = {"done": sorted(set(s["id"] for s in pack["steps"]) | set(r.get("done", []))), "active": [],
                    "mode": "replay", "counts": r.get("counts", {}), "replayChapter": r.get("chapter"),
                    "replayStep": r.get("step")}
        day, time = case["answers"].get("day", 1), case.get("time")
        exp = case["expect"]
        nxt = eng.next_up(prog, day, time)
        missed = eng.missed(prog)
        side = eng.side_quests(prog, exp.get("area", ""), day, case.get("stats"), time) if "area" in exp else None
        checks = [
            ("active", lambda: sorted(exp["active"]) == prog["active"], prog["active"]),
            ("doneIncludes", lambda: set(exp["doneIncludes"]) <= set(prog["done"]), prog["done"]),
            ("notDone", lambda: not set(exp["notDone"]) & set(prog["done"]), prog["done"]),
            ("nextUpFirst", lambda: nxt[:1] == [exp["nextUpFirst"]], nxt[:3]),
            ("readyIncludes", lambda: set(exp["readyIncludes"]) <= set(side["ready"]), side and side["ready"]),
            ("laterReasons", lambda: all(dict(side["later"]).get(i) == r for i, r in exp["laterReasons"].items()),
             side and side["later"]),
            ("notReady", lambda: not set(exp["notReady"]) & set(side["ready"]), side and side["ready"]),
            ("laterIncludes", lambda: set(exp["laterIncludes"]) <= {i for i, _ in side["later"]}, side and side["later"]),
            ("previouslyOn", lambda: eng.previously_on(prog) == exp["previouslyOn"], eng.previously_on(prog)),
            ("chapter", lambda: eng.current_chapter(prog) == exp["chapter"], eng.current_chapter(prog)),
            ("missedIncludes", lambda: set(exp["missedIncludes"]) <= {i for v in missed.values() for i in v}, None),
            ("notMissed", lambda: not set(exp["notMissed"]) & {i for v in missed.values() for i in v}, None),
            ("missedFirstIn", lambda: all(missed.get(a, [None])[0] == i for a, i in exp["missedFirstIn"].items()),
             {a: v[:3] for a, v in missed.items()}),
        ]
        for key, ok, got in checks:
            if key in exp and not ok():
                failures.append("%s: %s expected %s, got %s" % (case["name"], key, exp[key], got))
    return failures


if __name__ == "__main__":
    pack = json.load(open(sys.argv[1]))
    cases = json.load(open(sys.argv[2]))["cases"]
    bad = run_cases(pack, cases)
    for line in bad:
        print("FAIL", line)
    print("%d of %d find-my-spot cases pass" % (len(cases) - len({b.split(':')[0] for b in bad}), len(cases)))
    sys.exit(1 if bad else 0)
