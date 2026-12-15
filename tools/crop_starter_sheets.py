#!/usr/bin/env python3
"""Crop the three starter concept sheets into the in-game sprite slots.

The painted sheets in concept-art/ are the source. Each sheet is three
creatures on white. This knocks out only the background that touches the
edge, splits the sheet on the vertical gaps, and writes:

- assets/sprites/battle/front/<id>.png and back/<id>.png at 96x96
- assets/battle/NNN.png, the same front, used by the starter and evolution screens
- overworld idle (64x24), walk (128x24), and walk3 (192x24) sheets

Colors are snapped to data/palette.json. Back sprites are the front mirrored,
which is the same step tools/layout_assets.py uses.
"""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CONCEPT = ROOT / "concept-art"
PALETTE = json.loads((ROOT / "data" / "palette.json").read_text(encoding="utf-8"))["colors"]
INK = tuple(int(PALETTE["ink"][i : i + 2], 16) for i in (1, 3, 5)) + (255,)

LINES = [
    ("starter-planta.jpg", ["mosslet", "slothbloom", "canopoth"], [1, 2, 3]),
    ("starter-fuego.jpg", ["xolspark", "xolblaze", "xolwraith"], [4, 5, 6]),
    ("starter-agua.jpg", ["capybub", "capyrill", "capycascade"], [7, 8, 9]),
]


def palette_rgb() -> np.ndarray:
    colors = []
    for hex_color in PALETTE.values():
        colors.append(tuple(int(hex_color[i : i + 2], 16) for i in (1, 3, 5)))
    return np.array(colors, dtype=np.int16)


PAL = palette_rgb()


def knock_out_background(im: Image.Image, thresh: int = 246) -> Image.Image:
    """Clear near-white pixels that connect to the canvas edge. Interior whites stay."""
    im = im.convert("RGBA")
    arr = np.array(im)
    height, width = arr.shape[:2]
    rgb = arr[:, :, :3]
    bg = (rgb[:, :, 0] >= thresh) & (rgb[:, :, 1] >= thresh) & (rgb[:, :, 2] >= thresh)
    seen = np.zeros((height, width), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(width):
        if bg[0, x]:
            q.append((x, 0))
        if bg[height - 1, x]:
            q.append((x, height - 1))
    for y in range(height):
        if bg[y, 0]:
            q.append((0, y))
        if bg[y, width - 1]:
            q.append((width - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= width or y >= height or seen[y, x] or not bg[y, x]:
            continue
        seen[y, x] = True
        arr[y, x, 3] = 0
        q.append((x + 1, y))
        q.append((x - 1, y))
        q.append((x, y + 1))
        q.append((x, y - 1))
    return Image.fromarray(arr)


def _components(opaque: np.ndarray) -> list[dict]:
    height, width = opaque.shape
    seen = np.zeros_like(opaque, dtype=bool)
    found: list[dict] = []
    ys, xs = np.where(opaque)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if seen[y, x]:
            continue
        q: deque[tuple[int, int]] = deque([(x, y)])
        seen[y, x] = True
        pixels: list[tuple[int, int]] = []
        minx = maxx = x
        miny = maxy = y
        while q:
            cx, cy = q.popleft()
            pixels.append((cx, cy))
            minx = min(minx, cx)
            maxx = max(maxx, cx)
            miny = min(miny, cy)
            maxy = max(maxy, cy)
            for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                if 0 <= nx < width and 0 <= ny < height and opaque[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    q.append((nx, ny))
        found.append(
            {
                "n": len(pixels),
                "pixels": pixels,
                "box": (minx, miny, maxx, maxy),
                "cx": (minx + maxx) / 2,
                "cy": (miny + maxy) / 2,
            }
        )
    return found


def _box_distance(cx: float, cy: float, box: tuple[int, int, int, int], pad: int = 36) -> float:
    minx, miny, maxx, maxy = box
    minx -= pad
    miny -= pad
    maxx += pad
    maxy += pad
    dx = 0 if minx <= cx <= maxx else min(abs(cx - minx), abs(cx - maxx))
    dy = 0 if miny <= cy <= maxy else min(abs(cy - miny), abs(cy - maxy))
    return dx + dy


def split_three(im: Image.Image) -> list[Image.Image]:
    """The three creatures are the largest blobs. Bubbles and splashes join the nearest one.

    Bounding boxes can overlap when a mane or splash crosses a neighbor, so the
    cut is by connected pixels rather than a vertical slice.
    """
    arr = np.array(im)
    opaque = arr[:, :, 3] > 16
    parts = [part for part in _components(opaque) if part["n"] > 40]
    if len(parts) < 3:
        raise SystemExit(f"expected at least 3 creatures, found {len(parts)}")
    parts.sort(key=lambda part: part["n"], reverse=True)
    bodies = parts[:3]
    for extra in parts[3:]:
        nearest = min(bodies, key=lambda body: _box_distance(extra["cx"], extra["cy"], body["box"]))
        if _box_distance(extra["cx"], extra["cy"], nearest["box"]) <= 80:
            nearest["pixels"].extend(extra["pixels"])
            minx, miny, maxx, maxy = nearest["box"]
            ex0, ey0, ex1, ey1 = extra["box"]
            nearest["box"] = (min(minx, ex0), min(miny, ey0), max(maxx, ex1), max(maxy, ey1))
    bodies.sort(key=lambda body: body["box"][0])
    pieces = []
    for body in bodies:
        minx, miny, maxx, maxy = body["box"]
        pad = 2
        minx = max(0, minx - pad)
        miny = max(0, miny - pad)
        maxx = min(im.width - 1, maxx + pad)
        maxy = min(im.height - 1, maxy + pad)
        crop = arr[miny : maxy + 1, minx : maxx + 1].copy()
        mask = np.zeros(crop.shape[:2], dtype=bool)
        for x, y in body["pixels"]:
            mask[y - miny, x - minx] = True
        crop[:, :, 3] = np.where(mask, crop[:, :, 3], 0)
        pieces.append(Image.fromarray(crop))
    return pieces


def snap_colors(im: Image.Image) -> Image.Image:
    arr = np.array(im.convert("RGBA"))
    rgb = arr[:, :, :3].astype(np.int16)
    alpha = arr[:, :, 3]
    flat = rgb.reshape(-1, 3)
    # 96x96 is small. Distance to the master palette, then the nearest color.
    dist = np.abs(flat[:, None, :] - PAL[None, :, :]).sum(axis=2)
    nearest = PAL[dist.argmin(axis=1)]
    out = np.zeros_like(arr)
    out[:, :, :3] = nearest.reshape(arr.shape[0], arr.shape[1], 3).astype(np.uint8)
    out[:, :, 3] = np.where(alpha > 32, 255, 0).astype(np.uint8)
    return Image.fromarray(out)


def fit(im: Image.Image, size: int, margin: int) -> Image.Image:
    snapped = snap_colors(im)
    box = snapped.getbbox()
    if box is not None:
        snapped = snapped.crop(box)
    limit = size - margin * 2
    scale = min(limit / snapped.width, limit / snapped.height)
    resized = snapped.resize(
        (max(1, int(round(snapped.width * scale))), max(1, int(round(snapped.height * scale)))),
        Image.Resampling.BOX,
    )
    # BOX blends the palette. Snap again so every pixel is a palette color.
    resized = snap_colors(resized)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(resized, ((size - resized.width) // 2, (size - resized.height) // 2), resized)
    return outline(canvas)


def outline(im: Image.Image) -> Image.Image:
    arr = np.array(im)
    alpha = arr[:, :, 3] > 16
    padded = np.pad(alpha, 1, constant_values=False)
    neighbor = (
        padded[:-2, 1:-1]
        | padded[2:, 1:-1]
        | padded[1:-1, :-2]
        | padded[1:-1, 2:]
    )
    edge = neighbor & ~alpha
    arr[edge] = INK
    return Image.fromarray(arr)


def fit_actor(im: Image.Image) -> Image.Image:
    """One 16x24 overworld frame, feet on the bottom row."""
    frame = fit(im, 24, 1)
    box = frame.getbbox()
    if box is None:
        return Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    body = frame.crop(box)
    limit_w, limit_h = 14, 22
    scale = min(limit_w / body.width, limit_h / body.height)
    body = body.resize(
        (max(1, int(round(body.width * scale))), max(1, int(round(body.height * scale)))),
        Image.Resampling.NEAREST,
    )
    body = snap_colors(body)
    cell = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    x = (16 - body.width) // 2
    y = 24 - body.height
    cell.paste(body, (x, y), body)
    return cell


def shift(im: Image.Image, dx: int, dy: int) -> Image.Image:
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im, (dx, dy), im)
    return out


def overworld_sheets(body: Image.Image) -> tuple[Image.Image, Image.Image, Image.Image]:
    down = fit_actor(body)
    # The sheets only show one view. Left is that view; right is the mirror.
    # Up reuses the same pose shifted so a turn still changes the frame.
    up = shift(down, 0, -1)
    left = down
    right = down.transpose(Image.FLIP_LEFT_RIGHT)
    idle = Image.new("RGBA", (64, 24), (0, 0, 0, 0))
    for index, frame in enumerate((down, up, left, right)):
        idle.paste(frame, (index * 16, 0), frame)
    walk = Image.new("RGBA", (128, 24), (0, 0, 0, 0))
    pairs = (
        (down, shift(down, 0, -1)),
        (up, shift(up, 0, 1)),
        (left, shift(left, -1, -1)),
        (right, shift(right, 1, -1)),
    )
    cursor = 0
    for still, step in pairs:
        walk.paste(still, (cursor, 0), still)
        cursor += 16
        walk.paste(step, (cursor, 0), step)
        cursor += 16
    walk3 = Image.new("RGBA", (192, 24), (0, 0, 0, 0))
    # 12 frames: down x3, up x3, left x3, right x3. Side frames start at 6 and 9.
    sequence = []
    for base in (down, up, left, right):
        sequence.append(shift(base, -1, 0))
        sequence.append(base)
        sequence.append(shift(base, 1, -1))
    for index, frame in enumerate(sequence):
        walk3.paste(frame, (index * 16, 0), frame)
    return idle, walk, walk3


def save(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def main() -> None:
    for filename, ids, numbers in LINES:
        sheet = knock_out_background(Image.open(CONCEPT / filename))
        pieces = split_three(sheet)
        print(filename, [piece.size for piece in pieces])
        for creature_id, number, piece in zip(ids, numbers, pieces):
            front = fit(piece, 96, 4)
            back = front.transpose(Image.FLIP_LEFT_RIGHT)
            save(front, ROOT / "assets" / "sprites" / "battle" / "front" / f"{creature_id}.png")
            save(back, ROOT / "assets" / "sprites" / "battle" / "back" / f"{creature_id}.png")
            save(front, ROOT / "assets" / "battle" / f"{number:03d}.png")
            idle, walk, walk3 = overworld_sheets(piece)
            base = ROOT / "assets" / "sprites" / "overworld"
            save(idle, base / f"{creature_id}.png")
            save(walk, base / f"{creature_id}_walk.png")
            save(walk3, base / f"{creature_id}_walk3.png")
    print("starter sprites written")


if __name__ == "__main__":
    main()
