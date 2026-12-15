# mac-apps

Small macOS menu-bar apps, one folder each. Each builds on its own with Swift (macOS 14 or later): `cd <app> && ./make_app.sh`. Everything they keep stays on your Mac.

| App | What it does |
|---|---|
| [Focus Board](focus-board/) | An Eisenhower matrix for your tasks, a Today list, your calendar of today and the coming week, and a Day timeline to give tasks a time. Tasks in a local file, or in your own markdown checklists. Optional parts: a Pomodoro timer with a tomato mascot, the Posture Pal nudges, and plugins such as a photo of the day. Also as an [iPhone widget](focus-board/ios-widget/). |
| [Posture Pal](posture-pal/) | Every 20 minutes of real work, a grizzly in a white gi steps in at the bottom right of the screen, bows, stands up tall and reminds you to do the same. |

<img src="posture-pal/docs/app-icon.png" width="96" alt="Posture Pal app icon">

`shared/Pal` holds the Pal that both apps show: the bear and the character sheets (two pandas; add your own without rebuilding).

MIT licence, see [LICENSE](LICENSE).
