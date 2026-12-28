# Where Was I: notes for Claude

Offline iPhone companion (see README). Public repo, **code only**: game packs live in the private
`screenersbear/where-was-i-packs`, and `tools/check_public.py` fails if game art, guide text or a key
lands here.

## Checks from a cloud session (Linux, plain Python, no installs)

    python3 tools/check_pack.py Packs/demo/pack.json checks/spots-demo.json
    python3 tools/check_pack.py Packs/demo-chapters/pack.json checks/spots-demo-chapters.json
    python3 tools/check_offline.py
    python3 tools/check_public.py

`swift test --package-path Core` needs a Swift toolchain (GitHub's macOS job runs it). After changing
files the Xcode project lists, run `python3 tools/make_xcodeproj.py` and commit the result.

## Stays on the Mac

The iPhone build, simulator screen tests (GitHub's free macOS runner does these), and the weekly
free-Apple-ID refresh onto the phone.

Cloud sessions are the backup for when the Mac is off.

## Rules every game follows (Starky's, Dec 14; new packs too)

- Each playthrough keeps its own story place. A second playthrough starts at chapter 1; only the parts
  before the one he's on count as done, whatever the first run finished.
- The main story is tracked by chapter and part in every playthrough, and side quests open from that place.
- The card showing his current chapter is the way in: a tap opens that chapter's main story parts in the
  log, with his part picked, and Done on its panel moves him to the next part.
  The chapter name at the top of the menu does the same; changing chapter is the small button beside it.
- The story log is one line a chapter: the chapter he's in starts open, finished chapters and ones ahead
  start folded, and any heading folds or opens with a tap. Games without chapters fold finished arcs.
- A second tap on an open quest card closes it; a third opens it again.
- Every quest card has a picture (a pack's `_missing.tsv` lists any still without one).
- A game that has no chapters is never asked about them. Its pack sets `story` (its own word for a stretch of the
  story, and what Find my spot asks) and a `label` on every entry in `chapters`; `check_pack.py` fails if any text
  in that pack says "chapter". Worlds visited more than once say which visit it is (`cue`).
