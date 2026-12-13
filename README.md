# Where Was I

An offline iPhone companion for picking a game back up after months away. It doesn't walk you through the
game. It works out where you are, gives a short spoiler-safe "previously", says where to go next, and shows
the side quests nearby. The first game pack is Lightning Returns: Final Fantasy XIII (PC).

This repo is public and holds **code only**. Game packs (guide data and game pictures) live in the private
repo `screenersbear/where-was-i-packs` and are copied in on the Mac at install time. `tools/check_public.py`
fails the build if game art, guide text or a key ever lands here.

## Replay mode

For games told in chapters (like the second pack), the home page has a switch: First playthrough or Replaying.
Replaying is for a game you've finished: tell it which chapter you loaded with Chapter Select and tick what
you've already done (side quests, plus counts for things like towers), and it lists only what you missed,
by region, with which chapter to load. Spoilers are relaxed there, since you know the story.

## Put it on your iPhone

1. Plug the iPhone into the Mac and unlock it.
2. In Terminal: `cd ~/Developer/where-was-i && bash Setup.command`
3. First time only: on the iPhone, Settings > General > VPN & Device Management > your Apple ID > Trust.
   Developer Mode must be on (Settings > Privacy & Security > Developer Mode).

Free Apple ID installs stop opening after 7 days, so run step 2 about once a week. It installs over the app and
keeps your progress.

## Your progress is safe

- Saved in the app's Documents folder after every tap, written in one step so a crash can't damage it. It is
  kept when the app is reinstalled over itself and is included in the iPhone backup.
- A copy in the Keychain, and up to 20 dated copies in Files > On My iPhone > Where Was I > Backups.
- An extra copy in a folder you pick in Files (for example iCloud Drive), from the gear on the shelf.
- If the main file is ever damaged, the app opens from the newest good copy and says so. Any backup can be
  restored from the gear on the shelf; what you had is kept as a backup first.
- Don't delete the app: reinstalling over it keeps everything. If it is ever deleted, restore the extra copy.

## How it's built

| Part | Where |
| --- | --- |
| Find my spot, next up, side quests, spoiler check, search | `Core/Sources/WhereCore` (Swift, tested with `swift test --package-path Core`) |
| Screens | `App/` (SwiftUI, iOS 26) |
| The same rules in Python, used to check packs | `tools/spot_ref.py`, `tools/check_pack.py` |
| Made-up demo pack and its test points | `Packs/demo`, `checks/spots-demo.json` |
| Xcode project (made by a script, no extra tools) | `tools/make_xcodeproj.py` |
| Cloud build and tests | `.github/workflows/ci.yml` |
| Second Look check set | `secondlook.json` |

The Swift and Python versions of find my spot run the same test points, so they can't drift apart.
Answers to typed or spoken questions come from the pack, worded by Apple's on-device model when the phone has
it (iPhone 15 Pro or newer), and are dropped for the plain answer if they trip a spoiler word. Only the flag
button uses the internet; `tools/check_offline.py` checks that.

## Flags

Every page has a flag button: missing quest, wrong info, app bug, feature idea or other, with an optional
typed or spoken note. Flags wait on the phone and become labelled issues in `where-was-i-packs` when there is
a connection and a GitHub key is set (gear on the shelf). Without a key, each flag opens GitHub's new-issue
page already filled in.
