# The puppet bear, and how to put in your own

The Pal is drawn artwork, animated as a cut-out puppet. One pair of legs stays still, and the body above
the knees comes from a series of frames, from upright to the deepest bow. The frames are computed from
a handful of drawings, so the bow flows instead of jumping from picture to picture.

![The parts: the legs, and seven upper bodies from standing straight to the deepest bow](../../docs/puppet-parts.png)

![Nine of the 40 frames the app plays, from upright to the deepest bow](../../docs/puppet-frames.png)

What is in this folder:

| File | What it is |
|---|---|
| `legs.png`, `upper-1.png` ... `upper-7.png` | the parts of the grizzly, on one canvas, facing left: frames 1, 2, 3, 4, 6, 7 and 9 of `../gemini-bow-sheet-straight.png`, from standing straight to the deepest bow (2 to 7 widened a little at the knee to meet the legs) |
| `parts.json` | canvas size, knee point and (optional) corrections per drawing: jacket hem rows, back of the hips |
| `cut.swift` | cuts every figure out of a sprite sheet |
| `prepare.swift` | turns cut-out figures into parts: one floor line, the same legs, the bodies above the knees |
| `morph.swift` | computes the frames and `puppet.json` from the parts |

The app reads `../shared/Pal/Resources/Bear` (the Pal package that Posture Pal and Focus Board share): `legs.png`, `upper-00.png` ... `upper-39.png` and `puppet.json`. Nothing
about the bear is in the code, so new art needs no code changes.

## Your own figure, step by step

Every command runs from the `posture-pal` folder. Compile a tool once with `swiftc -O`, for example
`swiftc -O art/puppet/cut.swift -o /tmp/cut`.

### 1. Get the drawings

You need four to eight pictures of one figure, side view, from standing (or a slight bow) to a deep bow,
the same size and style in every picture, on a plain background. Draw them, or ask an image model. The
grizzly came from Gemini (`../gemini-bow-sheet-straight.png`): a new conversation, one picture of the bear
standing straight attached as the reference, and this prompt (asking for 16 frames gave a 4 x 4 sheet
that bows down in frames 1 to 9 and comes back up in 10 to 16):

> Use the attached [character] as the character reference: same character, same clothes, same style,
> same proportions. Make a sprite sheet of 8 frames of it performing a standing judo bow (ritsu-rei).
> Side view, facing LEFT. Exactly the same size and proportions in every frame. The bow is done
> correctly: it bends only at the hips. The back stays STRAIGHT and flat from the hips to the back of the
> head, like a plank: no rounded upper back, no hunched shoulders. The neck stays in line with the spine,
> the chin does not poke forward, the eyes look at the floor a little ahead of the feet. The arms hang
> naturally and the hands slide down the front of the thighs. Frame 1 stands perfectly upright: ear above
> shoulder, shoulder above hip, hip above ankle, chest open. The bend increases evenly: 0, 4, 8, 13, 18,
> 23, 27 and 30 degrees from vertical. The legs and feet stay exactly the same in all frames, as if
> traced; only the body above the hips tilts forward. The figure stands in the same spot in every cell.
> One image, 2048 x 2048 pixels, 2 rows of 4 equal cells, read left to right, top row first. Plain flat
> white background, no floor shadows, no text, no numbers, no grid lines.

Ask for the straight back explicitly: the first grizzly sheet (`../gemini-bow-sheet.png`) had a rounded
back and a forward head, and the Pal slouched even when standing still.

Tips from making the grizzly:

- Image models rarely keep the size and the legs exactly the same. That is fine: `prepare.swift` puts all
  figures on the same legs, and the frames are bent and morphed afterwards.
- Asking for a correction in the same conversation tends to return almost the same picture. For a real
  redo, start a new conversation and attach only one frame you like as the character reference.
- If the figure faces right, `cut.swift --mirror` flips it. Mind details that mirroring gets wrong, like a
  judo jacket closing right over left.

### 2. Cut the figures out

    /tmp/cut my-sheet.png /tmp/bear/cut --mirror --rows 2

This writes `frame-01.png`, `frame-02.png`, ... in reading order (top row first), each figure cut out
with Apple's subject lifting and one pixel of edge removed. Look at them and pick the frames that make
an even, deepening bow; drop the ones that are out of line.

### 3. Make the parts

    /tmp/prepare /tmp/bear/parts 0.18 /tmp/bear/cut/frame-02.png /tmp/bear/cut/frame-05.png ...

The first frame you list gives the legs for all of them; list the frames from the least to the deepest
bow. `0.18` is the knee height as a fraction of the first figure's height, measured from the floor: pick
a height below the lowest point the hands (or paws) reach, where the clothing is plain, because that is
where the upper bodies are joined to the legs. If one figure is drawn bigger or wider than the rest, give
it a scale: `frame-06.png@0.95` (smaller) or `frame-06.png@w0.92` (narrower only).

This writes `legs.png`, `upper-1.png` ... and `parts.json` to `/tmp/bear/parts`.

### 4. Optional: keep the belt, jacket and hips steady

The belt is found and held on one row automatically (a near-black band in the middle of the figure;
without one, this step is skipped). If a drawing's jacket hangs further below the belt than in the others,
the belt seems to slide up or down during the bow. Measure the row where the jacket ends in each
`upper-N.png` (in an image editor) and add them to `parts.json`:

    { "canvas": [325, 498], "knee": [190.0, 405], "hems": [342, 332, 330, 332, 327] }

The frames then keep the jacket's length below the belt the same throughout.

A drawing can also put the back of the hips higher than the others (the grizzly's deepest drawing does,
by about 25 pixels): in the bow it looks as if the figure throws its backside up. `"backs"` pushes the back
of the hips of a drawing down, in pixels (strongest at the back edge, fading out toward the front, the
knees and the shoulders):

    { ..., "hems": [342, 332, 330, 332, 327], "backs": [0, 0, 0, 0, 22] }

To see where to correct, compare the drawings side by side in an image editor, or look at `motion.png`
(step 6): the belt and the jacket should stay at the same height from frame to frame.

### 5. Compute the frames

    /tmp/morph /tmp/bear/parts ../shared/Pal/Resources/Bear 40

It prints the head and belt rows it found and writes `legs.png`, `upper-00.png` ... `upper-39.png` and
`puppet.json` into `../shared/Pal/Resources/Bear` (remove the old files first if you use fewer frames). Options:
`--upright 4.4` is how many degrees the first drawing swings back to stand upright, `--tall 6.8` how far
back the figure leans when standing tall. The grizzly's first drawing already stands straight, so it runs with
`--upright 0 --tall 2`. Choose the first drawing with care: a figure that slouches in it slouches at rest
and when standing tall, because those poses are made from it.

What happens: the head moves at an even pace along one smooth curve through the heads of your drawings.
Every frame is a drawing bent at the knees until its head is on the curve (the knees, the belt and the
jacket hem stay on their rows, the back of the hips where `"backs"` puts it), and between two drawings the
frames are optical-flow morphs (Apple Vision).

### 6. Check and install

    swift build && PAL_STEPS=24 .build/debug/PosturePal --snapshot /tmp/check

This writes the four key poses, `poses.png`, and `motion.png`: the figure at 25 angles side by side
(`PAL_STEPS` + 1, default 13) and standing tall, to check the motion frame by frame. Copy `poses.png` to `docs/`. Then `./make_app.sh`
installs the app. To watch one whole visit on screen (arrive, bow, stand tall, leave) without waiting 20
minutes: `.build/debug/PosturePal --show`. Focus Board shows the same figure from its own copy of Pal: copy `Resources/Bear` to `Pal/Resources/Bear` in the [focus-board](https://github.com/barrynauta/focus-board) repository.

## The app icon

The icon is a square crop of `../gemini-kamae.png`, set in `Sources/PosturePal/Icons.swift`
(`AppIconView.crop`, in pixels of that picture). Put in your own picture, change the crop, and run
`./make_icon.sh`: it renders `docs/app-icon.png` and rebuilds `Resources/AppIcon.icns`.
