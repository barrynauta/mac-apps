# mac-apps

[![License](https://img.shields.io/github/license/barrynauta/mac-apps)](LICENSE) ![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey?logo=apple) ![Swift](https://img.shields.io/badge/Swift-5.10-F05138?logo=swift&logoColor=white)

Small macOS apps, one folder each. The menu-bar apps build on their own with Swift (macOS 14 or later): `cd <app> && ./make_app.sh`. Focus Board, Posture Pal and Quack now live in their own repos, [barrynauta/focus-board](https://github.com/barrynauta/focus-board), [barrynauta/posture-pal](https://github.com/barrynauta/posture-pal) and [barrynauta/quack](https://github.com/barrynauta/quack). Everything they keep stays on your Mac.

| App | What it does |
|---|---|
| [Focus Board](https://github.com/barrynauta/focus-board) (moved to its own repo) | An Eisenhower matrix for your tasks, a Today list, your calendar of today and the coming week, and a Day timeline to give tasks a time. Tasks in a local file, or in your own markdown checklists. Optional parts: a Pomodoro timer with a tomato mascot, the Posture Pal nudges, and plugins such as a photo of the day. Also as an [iPhone widget](focus-board/ios-widget/). |
| [Posture Pal](https://github.com/barrynauta/posture-pal) (moved to its own repo) | Every 20 minutes of real work, a grizzly in a white gi steps in at the bottom right of the screen, bows, stands up tall and reminds you to do the same. |
| [Quack](https://github.com/barrynauta/quack) (moved to its own repo) | Rubber-duck debugging, except the duck talks back: talk to the Claude Code CLI and hear its replies, hands-free. Local Whisper in, Kokoro voice out, macOS echo cancellation so you can talk over a reply. |

`shared/Pal` holds the Pal that both apps show: the bear and the character sheets. Focus Board and Posture Pal each carry their own copy now.

MIT licence, see [LICENSE](LICENSE).
