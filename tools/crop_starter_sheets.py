#!/usr/bin/env python3
"""Crop every playable creature out of its concept sheet into a battle sprite.

Sheets live in concept-art/ and are not loaded at runtime. Each creature is
cut out by its connected pixels, the white margin is cleared, and the body is
placed on a 128x128 transparent canvas. The downscale is a box filter (one
sample per destination pixel) so edges stay sharp. The game draws these with
nearest-neighbor filtering and no mipmaps.

Front: assets/sprites/battle/front/<id>.png
Back:  assets/sprites/battle/back/<id>.png  (front, mirrored)
Menu:  assets/battle/NNN.png  (same front; starter choice and evolution)
"""

from __future__ import annotations

import json
import re
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CONCEPT = ROOT / "concept-art"
SIZE = 128
SKIP = {
    "starters-lineup.jpg",
    "starters-compare.jpg",
    "new-water-lines-preview.jpg",
    "new-creatures-preview.jpg",
    "polish2-compare.jpg",
}


def knock_out_background(im: Image.Image, thresh: int = 246) -> Image.Image:
    """Clear near-white pixels that touch the canvas edge. Eyes and teeth stay."""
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


def _components(opaque: np.ndarray, min_pixels: int = 40) -> list[dict]:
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
        if len(pixels) >= min_pixels:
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


def _box_distance(cx: float, cy: float, box: tuple[int, int, int, int], pad: int = 40) -> float:
    minx, miny, maxx, maxy = box
    minx -= pad
    miny -= pad
    maxx += pad
    maxy += pad
    dx = 0 if minx <= cx <= maxx else min(abs(cx - minx), abs(cx - maxx))
    dy = 0 if miny <= cy <= maxy else min(abs(cy - miny), abs(cy - maxy))
    return dx + dy


def split_creatures(im: Image.Image, count: int) -> list[Image.Image]:
    arr = np.array(im)
    opaque = arr[:, :, 3] > 16
    parts = _components(opaque)
    if len(parts) < count:
        raise SystemExit(f"expected {count} creatures, found {len(parts)}")
    parts.sort(key=lambda part: part["n"], reverse=True)
    bodies = parts[:count]
    for extra in parts[count:]:
        nearest = min(bodies, key=lambda body: _box_distance(extra["cx"], extra["cy"], body["box"]))
        if _box_distance(extra["cx"], extra["cy"], nearest["box"]) <= 90:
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


def fit(im: Image.Image, size: int = SIZE) -> Image.Image:
    box = im.getbbox()
    if box is None:
        return Image.new("RGBA", (size, size), (0, 0, 0, 0))
    body = im.crop(box)
    limit = size - 4
    scale = min(limit / body.width, limit / body.height)
    # Box filter averages each destination pixel. It keeps the drawing sharp
    # without the smear of a linear filter, then the game samples nearest.
    resized = body.resize(
        (max(1, int(round(body.width * scale))), max(1, int(round(body.height * scale)))),
        Image.Resampling.BOX,
    )
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(resized, ((size - resized.width) // 2, size - resized.height - 2), resized)
    return canvas


def sheet_map(english: list[str]) -> dict[str, tuple[Path, int, int]]:
    """English name -> (sheet, index on the sheet, creature count).

    The numbers in a filename are the design roster, which is not the same
    order as data/creatures.json. Match creatures by name.
    """
    found: dict[str, tuple[Path, int, int]] = {}

    def cover(path: Path, start: int, end: int) -> None:
        count = end - start + 1
        for index, number in enumerate(range(start, end + 1)):
            if 1 <= number <= len(english):
                found[english[number - 1]] = (path, index, count)

    named = {
        "starter-planta.jpg": (1, 3),
        "starter-fuego.jpg": (4, 6),
        "starter-agua.jpg": (7, 9),
    }
    for filename, (start, end) in named.items():
        cover(CONCEPT / filename, start, end)
    for path in sorted(CONCEPT.glob("*.jpg")):
        if path.name in SKIP or path.name in named:
            continue
        span = re.match(r"(\d+)-(\d+)-", path.name)
        single = re.match(r"(\d+)-single", path.name)
        if span:
            cover(path, int(span.group(1)), int(span.group(2)))
        elif single:
            cover(path, int(single.group(1)), int(single.group(1)))
    return found


def save(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def main() -> None:
    creatures = json.loads((ROOT / "data" / "creatures.json").read_text(encoding="utf-8"))["creatures"]
    english = json.loads((ROOT / "reference" / "names.json").read_text(encoding="utf-8"))["EN"]
    by_name = {creature["name_en"]: creature for creature in creatures}
    sheets = sheet_map(english)
    cache: dict[Path, list[Image.Image]] = {}
    written = 0
    for name, creature in by_name.items():
        if name not in sheets:
            print("no sheet", creature["id"])
            continue
        path, index, count = sheets[name]
        if path not in cache:
            print("sheet", path.name, "x", count)
            opened = knock_out_background(Image.open(path))
            cache[path] = split_creatures(opened, count)
        piece = cache[path][index]
        front = fit(piece)
        creature_id = creature["id"]
        number = int(creature["number"])
        save(front, ROOT / "assets" / "sprites" / "battle" / "front" / f"{creature_id}.png")
        save(front.transpose(Image.FLIP_LEFT_RIGHT), ROOT / "assets" / "sprites" / "battle" / "back" / f"{creature_id}.png")
        save(front, ROOT / "assets" / "battle" / f"{number:03d}.png")
        written += 1
    print("battle sprites", written)


if __name__ == "__main__":
    main()
