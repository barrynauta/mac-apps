# Posture Pal

<img src="docs/app-icon.png" width="128" align="right" alt="Posture Pal app icon">

A tiny macOS menu-bar app. Every 20 minutes of real work at your Mac, a grizzly in a white gi and black belt steps in at the bottom right of the screen, bows, stands up tall and reminds you to do the same. Then it leaves by itself. No sound, no notifications, no clicks needed. Prefer a panda that eats bamboo and cheers? Pick it in the menu.

<img src="docs/bow.gif" width="160" alt="The Pal bowing and standing tall">

![Arrive, bow, stand tall](docs/poses.png)

Also part of [Focus Board](../focus-board/): with `"posture": true` in its config, Focus Board does the same nudges, so you need only one app.

## What it does

- Counts only **active** time: lock the screen, let the Mac sleep or step away for two minutes, and the count starts again.
- Waits while you are **in a call**: if any app uses the camera or a microphone, the Pal holds back until the call ends.
- Stays out of your way: it never takes keyboard focus, and a click sends it away early.
- Menu-bar menu: next nudge countdown, *Show Pal now*, *Snooze 1 hour*, *Snooze until tomorrow*, *Character* (Bear or Panda), interval (10 to 60 minutes), *Open at login*.

## Install

Needs macOS 14 or later and the Swift toolchain (Xcode or the Command Line Tools).

```sh
git clone https://github.com/barrynauta/mac-apps.git
cd mac-apps/posture-pal
./make_app.sh
open ~/Applications/PosturePal.app
```

The build script signs the app with a local code-signing certificate when you have one (`SIGN_IDENTITY`, see Focus Board's [Build](../focus-board/README.md#build) section for how to make one), and ad hoc otherwise. Either way it runs on the Mac that built it.

It builds with `../shared/Pal`, the package with the bear, the panda and their pictures, which Focus Board uses too. Keep the two folders side by side.

## Bear or panda

![The panda eats bamboo, waves, and cheers while it talks](docs/panda.png)

The panda sits at the bottom right, eats its bamboo, waves and cheers while its bubble shows, then goes back to eating. Choose who comes in the menu-bar menu, under *Character*. The choice is saved, so it stays after a restart. Without the menu:

```sh
defaults write io.github.barrynauta.posturepal character panda   # or bear
open -a PosturePal --args --show panda                             # one visit now, then quit
```

## Privacy

Posture Pal reads three things, all locally: how long since the last keyboard or mouse event, whether the screen is locked, and whether a camera or microphone is *running* (the device's "in use" flag). It never opens the camera or microphone, needs no permissions, and sends nothing anywhere.

A headset that plays music can count as "microphone in use" on some devices; the Pal then waits until it stops.

## Pictures and icons

`PosturePal --snapshot <folder>` renders the poses, the strip `poses.png` and the panda strip `panda.png` (copy them to `docs/`); `./make_icon.sh` renders the app icon and the menu-bar head and rebuilds `Resources/AppIcon.icns`.

## The bear, and making it your own

The bear is drawn artwork (made with Gemini, in `art/`), animated as a cut-out puppet: one pair of legs that stays still, and the body above the knees in 40 frames from upright to the deepest bow.

The frames are computed from seven drawings of the upper body. The first one stands straight (ear over shoulder over hip) and the bow keeps the back straight, bending only at the hips, as a proper rei does. The head moves at an even pace along one curve, each drawing is bent at the knees to follow it (knees, belt, jacket hem and the back of the hips stay in place), and between two drawings the frames are optical-flow morphs, so folds and paws move instead of jumping.

![Nine of the 40 frames, from upright to the deepest bow](docs/puppet-frames.png)

To put in your own figure (a different animal, a person, another outfit): get four to eight drawings of it bowing, side view, then cut, prepare and compute the frames with the three small tools in `art/puppet/`. The app reads everything about the figure from `../shared/Pal/Resources/Bear`, so no code changes are needed. [art/puppet/README.md](art/puppet/README.md) has the steps, the prompt that made the grizzly, and how to change the app icon.

The panda comes from one sheet of 16 drawings (`art/panda-sheet.png`). `python3 art/panda/cut.py art/panda-sheet.png ../shared/Pal/Resources/Panda` clears the white around each drawing, puts all of them on one floor line and writes `frame-00.png` ... `frame-15.png` and `panda.json`. The visit plays them in order, so any sheet of 4 x 4 drawings that starts and ends in the same pose works.

## Licence

MIT, see [LICENSE](LICENSE). The Pal, a brown bear martial artist, is an original character.
