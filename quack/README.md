# claude-talk

Talk to the Claude Code CLI instead of typing, and hear the replies. Hands-free: no key to hold.

```
claude-talk            # in any project folder; arguments go to claude, e.g. claude-talk --continue
```

This opens tmux with Claude Code on top and a small voice pane below it:

- **You talk.** The mic stays open. A voice detector (webrtcvad) hears when you start and stop, Whisper
  (`mlx-whisper`, `whisper-large-v3-turbo`, local on Apple silicon) turns it into text, and the text is typed
  into Claude Code with Enter. Talking and typing mix freely.
- **Claude answers out loud.** The Stop hook `~/.claude/hooks/speak.py` speaks a short version of each reply
  (`claude-talk` switches `claude-voice on`).
- **Talk over a reply to stop it.** While a reply is spoken, you have to talk louder than its echo for 0.45 s;
  then the reply stops and your words go through. What the mic hears of the reply itself is recognised and dropped.
- **Echo cancellation.** The mic goes through `build/claude-talk-audio` (`audio/main.swift`), which switches on
  macOS voice processing, the FaceTime echo canceller: what the Mac plays is removed from what the mic hears, so
  a spoken reply no longer reaches Whisper as if you said it. Kokoro also plays through it
  (`~/.cache/claude-speak/audio.sock`). `claude-talk` builds it with `swiftc` the first time and after a change;
  without it (or with `--no-aec`) the listener uses the plain mic and the loudness rules alone.
- **"Pause listening"** stops sending; **"resume listening"** starts again.

Nothing leaves the Mac for speech: Whisper and the voice detector run locally, and replies are spoken by Kokoro.

## Voice: Kokoro af_heart

Replies are spoken by Kokoro (Kokoro-82M, local, voice `af_heart`, the same voice as the spec factory demo video).
`claude_talk/kokoro_speaker.py` keeps the model loaded and speaks sentence by sentence, so a reply starts
about one second after Claude finishes. It runs with the Kokoro venv (`~/.venvs/kokoro`), listens on
`~/.cache/claude-speak/kokoro.sock`, and quits after 30 minutes without work.

- `claude-talk` starts it at launch; the Stop hook `~/.claude/hooks/speak.py` starts it when it is not running
  (about 5 s for the first reply), and falls back to macOS `say` when Kokoro is missing.
- While it speaks, `~/.cache/claude-speak/speaking` exists; the listener watches that to let you talk over a reply.
- Other voice or speed: `CLAUDE_SPEAK_VOICE=bf_emma`, `CLAUDE_SPEAK_SPEED=1.1` in the speaker's environment.
- `claude-voice off` also stops it mid-sentence.

## Install

```
cd ~/src/claude-talk && uv sync
ln -s ~/src/claude-talk/bin/claude-talk ~/.local/bin/claude-talk
```

The first run downloads the Whisper model (about 1.6 GB, to `~/.cache/huggingface`). The terminal app needs
microphone access (macOS asks once).

## Options

Set `CLAUDE_TALK_OPTS` for the voice pane, or run the listener on its own next to a Claude Code tmux pane:

```
uv run --project ~/src/claude-talk claude-talk-listen --target %3      # tmux pane id of Claude Code
  --language en       force a language (default: detect; Dutch works too)
  --no-barge-in       don't listen while a reply is spoken (speakers without headphones, if echo slips through)
  --dry-run           print instead of sending
  --file test.wav     test with an audio file instead of the mic
```

## Limits

- `claude-talk` runs its own tmux server (`tmux -L claude-talk`). macOS gives the microphone to the app that started
  the tmux server; in an older server started elsewhere the mic records silence without an error.

- Permission prompts in Claude Code still need the keyboard: "yes" by voice is typed as text, not chosen.
- Built-in speakers and mic: interrupting works, but headphones make it more reliable.
- Replies are spoken after Claude finishes, not sentence by sentence while it writes.
