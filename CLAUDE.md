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
