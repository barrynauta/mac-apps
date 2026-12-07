# Posture Pal

<img src="docs/app-icon.png" width="128" align="right" alt="Posture Pal app icon">

A tiny macOS menu-bar app. Every 20 minutes of real work at your Mac, a grizzly in a white gi and black belt steps in at the bottom right of the screen, bows, stands up tall and reminds you to do the same. Then it leaves by itself. No sound, no notifications, no clicks needed.

<img src="docs/bow.gif" width="160" alt="The Pal bowing and standing tall">

![Arrive, bow, stand tall](docs/poses.png)

## What it does

- Counts only **active** time: lock the screen, let the Mac sleep or step away for two minutes, and the count starts again.
- Waits while you are **in a call**: if any app uses the camera or a microphone, the Pal holds back until the call ends.
- Stays out of your way: it never takes keyboard focus, and a click sends it away early.
- Menu-bar menu: next nudge countdown, *Show Pal now*, *Snooze 1 hour*, *Snooze until tomorrow*, interval (10 to 60 minutes), *Open at login*.

## Install

Needs macOS 14 or later and the Swift toolchain (Xcode or the Command Line Tools).

```sh
git clone https://github.com/barrynauta/posture-pal.git
cd posture-pal
./make_app.sh
open ~/Applications/PosturePal.app
```

The app is ad-hoc signed by the build script, so it runs on the Mac that built it.

## Privacy

Posture Pal reads three things, all locally: how long since the last keyboard or mouse event, whether the screen is locked, and whether a camera or microphone is *running* (the device's "in use" flag). It never opens the camera or microphone, needs no permissions, and sends nothing anywhere.

A headset that plays music can count as "microphone in use" on some devices; the Pal then waits until it stops.

## Pictures and icons

The bear is drawn artwork (made with Gemini, in `art/`), animated as a cut-out puppet: fixed legs and 40 upper-body frames from upright to the deepest bow, the in-betweens morphed with optical flow (`art/puppet/`, with how to rebuild them). `PosturePal --snapshot <folder>` renders the poses and the strip `poses.png` (copy it to `docs/`); `./make_icon.sh` renders the app icon and the menu-bar head and rebuilds `Resources/AppIcon.icns`.

## Licence

MIT, see [LICENSE](LICENSE). The Pal, a brown bear martial artist, is an original character.
