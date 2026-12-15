#!/usr/bin/env python3
"""Cut the panda sheet (art/panda-sheet.png, 4 x 4 poses on white) into frames for the Pal.

    python3 art/panda/cut.py art/panda-sheet.png ../shared/Pal/Resources/Panda

Each cell gets a transparent background: the white around the panda is filled from the cell's edges, so the
white of its face and belly, inside the outline, stays. The frames are then placed on one canvas so that the
feet stand on the same floor line and the body keeps the same middle, and the canvas is scaled to 480 pixels
high. panda.json says the canvas size and how many frames there are.
"""
import json
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

GRID = 4
WHITE = 228      # brighter than this on all three channels counts as background, when reached from the edge
SEAL = 6         # pixels: gaps in the outline up to twice this wide are closed
HEIGHT = 480     # canvas height of the frames


def flood(free: np.ndarray) -> np.ndarray:
    """The free pixels that the cell's edges reach."""
    h, w = free.shape
    seen = np.zeros((h, w), bool)
    q = deque((y, x) for y in range(h) for x in (0, w - 1) if free[y, x])
    q.extend((y, x) for x in range(w) for y in (0, h - 1) if free[y, x])
    for y, x in q: seen[y, x] = True
    while q:
        y, x = q.popleft()
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= ny < h and 0 <= nx < w and free[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True; q.append((ny, nx))
    return seen


def grow(mask: np.ndarray, r: int) -> np.ndarray:
    img = Image.fromarray(mask.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(2 * r + 1))
    return np.array(img) > 127


def clear_background(cell: Image.Image) -> Image.Image:
    a = np.array(cell.convert("RGBA"))
    light = (a[:, :, 0] > WHITE) & (a[:, :, 1] > WHITE) & (a[:, :, 2] > WHITE)
    # the sketchy fur outline has gaps: thicken the drawing first, so the fill cannot run into the face,
    # then let the background grow back over the light pixels it lost along the outline
    sealed = grow(~light, SEAL)
    outside = grow(flood(~sealed), SEAL + 1) & light
    a[outside, 3] = 0
    h, w = outside.shape
    # soften the rim: a light pixel next to the cleared background gets partly see-through
    rim = grow(outside, 1) & ~outside
    bright = a[:, :, :3].min(axis=2).astype(float)
    soft = rim & (bright > 170)
    a[soft, 3] = np.clip((255 - bright[soft]) / (255 - 170) * 255, 0, 255).astype(np.uint8)
    return Image.fromarray(a)


def main(sheet_path: str, out_dir: str) -> None:
    sheet = Image.open(sheet_path).convert("RGBA")
    cw, ch = sheet.width // GRID, sheet.height // GRID
    frames, boxes = [], []
    for r in range(GRID):
        for c in range(GRID):
            cell = clear_background(sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)))
            alpha = np.array(cell)[:, :, 3]
            ys, xs = np.nonzero(alpha > 40)
            # the middle of the body: the columns of the lowest third (the sitting body and feet), not the arms
            low = ys > ys.min() + (ys.max() - ys.min()) * 2 / 3
            mid = (xs[low].min() + xs[low].max()) / 2
            frames.append(cell); boxes.append((xs.min(), ys.min(), xs.max(), ys.max(), mid))
    # one canvas for all: wide enough for the widest reach left and right of the middle, tall enough for all
    left = max(mid - x0 for x0, _, _, _, mid in boxes) + 6
    right = max(x1 - mid for _, _, x1, _, mid in boxes) + 6
    up = max(y1 - y0 for _, y0, _, y1, _ in boxes) + 6
    W, H = int(left + right), int(up + 4)
    scale = HEIGHT / H
    out = Path(out_dir); out.mkdir(parents=True, exist_ok=True)
    for i, (cell, (x0, y0, x1, y1, mid)) in enumerate(zip(frames, boxes)):
        canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        # feet on the floor line (2 pixels above the bottom), body middle on the canvas middle
        canvas.alpha_composite(cell, (int(round(left - mid)), int(round(H - 2 - y1))))
        canvas = canvas.resize((round(W * scale), HEIGHT), Image.LANCZOS)
        canvas.save(out / f"frame-{i:02d}.png", optimize=True)
    json.dump({"canvas": [round(W * scale), HEIGHT], "frames": len(frames)},
              open(out / "panda.json", "w"), indent=1)
    print(f"{len(frames)} frames, canvas {round(W * scale)} x {HEIGHT}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
