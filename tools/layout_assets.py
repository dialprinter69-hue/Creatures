#!/usr/bin/env python3
"""Lay out drop-in art and audio slots and fill them with the current placeholders.

Artists replace the PNGs in place. The game reads the paths in docs/ART_SPEC.md.
Audio slots are short generated tones until real tracks arrive. See docs/AUDIO_SPEC.md.
"""

from __future__ import annotations

import json
import math
import struct
import wave
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
CREATURES = json.loads((ROOT / "data" / "creatures.json").read_text(encoding="utf-8"))["creatures"]

INK = (0x1A, 0x12, 0x0E, 255)
PAPER = (0xFF, 0xF6, 0xE8, 255)
GOLD = (0xF2, 0xB3, 0x5A, 255)
DEEP = (0x24, 0x30, 0x24, 255)
MOSS = (0x3F, 0x6B, 0x35, 255)
LEAF = (0x6E, 0xA8, 0x4A, 255)
TIDE = (0x3D, 0x8E, 0xA8, 255)
EMBER = (0xE0, 0x7A, 0x3D, 255)
NIGHT = (0x14, 0x18, 0x28, 255)
BARK = (0x3A, 0x2A, 0x22, 255)


def save(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def tone(path: Path, notes: list[tuple[float, float]], volume: float = 0.15) -> None:
    rate = 22050
    frames = bytearray()
    for freq, dur in notes:
        count = max(1, int(rate * dur))
        for i in range(count):
            env = 1.0
            if i < 80:
                env = i / 80
            if i > count - 300:
                env = max(0.0, (count - i) / 300)
            sample = math.sin(2 * math.pi * freq * (i / rate))
            amp = volume * env * (1.0 if sample >= 0 else -1.0)
            frames += struct.pack("<h", int(amp * 32767))
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(rate)
        handle.writeframes(frames)


def battle_sprites() -> None:
    front = ASSETS / "sprites" / "battle" / "front"
    back = ASSETS / "sprites" / "battle" / "back"
    front.mkdir(parents=True, exist_ok=True)
    back.mkdir(parents=True, exist_ok=True)
    for creature in CREATURES:
        src = ASSETS / "battle" / f"{int(creature['number']):03d}.png"
        if not src.exists():
            continue
        image = Image.open(src).convert("RGBA")
        image.save(front / f"{creature['id']}.png")
        image.transpose(Image.FLIP_LEFT_RIGHT).save(back / f"{creature['id']}.png")


def actor_sheets() -> None:
    player_src = ASSETS / "sprites" / "player.png"
    if player_src.exists():
        dest = ASSETS / "sprites" / "player" / "walk.png"
        dest.parent.mkdir(parents=True, exist_ok=True)
        Image.open(player_src).save(dest)
    npc_src = ASSETS / "sprites" / "npcs.png"
    if not npc_src.exists():
        return
    sheet = Image.open(npc_src).convert("RGBA")
    # Combined sheet order: elder, kid, ranger, hiker. Each is down, up, left, right.
    ids = ["elder", "kid", "sol", "hiker"]
    frame = 16
    for index, npc_id in enumerate(ids):
        piece = sheet.crop((index * 4 * frame, 0, (index + 1) * 4 * frame, 24))
        save(piece, ASSETS / "sprites" / "npcs" / f"{npc_id}.png")
    # The gardener reuses the kid sheet until a unique drawing arrives.
    kid = ASSETS / "sprites" / "npcs" / "kid.png"
    if kid.exists():
        Image.open(kid).save(ASSETS / "sprites" / "npcs" / "gardener.png")
        Image.open(ASSETS / "sprites" / "npcs" / "elder.png").save(ASSETS / "sprites" / "npcs" / "professor.png")


def double_font() -> None:
    src_png = ASSETS / "fonts" / "creatures_font.png"
    src_fnt = ASSETS / "fonts" / "creatures.fnt"
    if not src_png.exists() or not src_fnt.exists():
        return
    small = Image.open(src_png).convert("RGBA")
    big = small.resize((small.width * 2, small.height * 2), Image.NEAREST)
    out_png = ASSETS / "ui" / "font.png"
    save(big, out_png)
    lines = []
    for line in src_fnt.read_text(encoding="utf-8").splitlines():
        if line.startswith("info "):
            line = line.replace("size=8", "size=16")
        elif line.startswith("common "):
            line = (
                f"common lineHeight=16 base=14 scaleW={big.width} scaleH={big.height} "
                "pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4"
            )
        elif line.startswith("page "):
            line = 'page id=0 file="font.png"'
        elif line.startswith("char "):
            parts = {}
            for bit in line.split()[1:]:
                key, value = bit.split("=")
                parts[key] = value
            for key in ("x", "y", "width", "height", "xadvance"):
                if key in parts:
                    parts[key] = str(int(parts[key]) * 2)
            line = "char " + " ".join(f"{key}={parts[key]}" for key in parts)
        lines.append(line)
    (ASSETS / "ui" / "font.fnt").write_text("\n".join(lines) + "\n", encoding="utf-8")


def frame(path: Path, fill: tuple[int, int, int, int]) -> None:
    im = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    px = im.load()
    for y in range(48):
        for x in range(48):
            edge = min(x, y, 47 - x, 47 - y)
            if edge == 0:
                px[x, y] = INK
            elif edge == 1:
                px[x, y] = PAPER
            elif edge == 2:
                px[x, y] = GOLD
            elif edge == 3:
                px[x, y] = INK
            else:
                px[x, y] = fill
    save(im, path)


def band(path: Path, size: tuple[int, int], colors: list[tuple[int, int, int, int]], horizon: float) -> None:
    w, h = size
    im = Image.new("RGBA", size, colors[0])
    px = im.load()
    split = int(h * horizon)
    for y in range(h):
        color = colors[0] if y < split else colors[1]
        for x in range(w):
            px[x, y] = color
            if y < split and (x + y) % 17 == 0:
                px[x, y] = colors[2]
    save(im, path)


def silhouette(path: Path) -> None:
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    px = im.load()
    for y in range(128):
        for x in range(128):
            dx = (x - 64) / 40
            dy = (y - 70) / 48
            if dx * dx + dy * dy <= 1 or (abs(x - 64) < 8 and y < 40):
                px[x, y] = (0x12, 0x14, 0x22, 255)
            if 40 < y < 52 and abs(x - 50) < 3:
                px[x, y] = GOLD
            if 40 < y < 52 and abs(x - 78) < 3:
                px[x, y] = GOLD
    save(im, path)


def logo(path: Path) -> None:
    im = Image.new("RGBA", (220, 48), (0, 0, 0, 0))
    # Block letters drawn as bars so the title reads even before final art.
    px = im.load()
    for y in range(8, 40):
        for x in range(8, 212):
            if y in (8, 9, 38, 39) or x % 28 < 3:
                px[x, y] = GOLD
            elif 12 < y < 36 and (x // 28) % 2 == 0:
                px[x, y] = PAPER
    save(im, path)


def move_fx() -> None:
    colors = {
        "plain": PAPER, "blaze": EMBER, "tide": TIDE, "flora": LEAF, "volt": GOLD,
        "frost": PAPER, "brawl": EMBER, "venom": (0x8B, 0x7E, 0xC8, 255), "terra": BARK,
        "gale": TIDE, "mind": (0xD8, 0xD2, 0xEA, 255), "swarm": LEAF, "stone": (0x8A, 0x8F, 0x98, 255),
        "spirit": PAPER, "drake": GOLD, "shade": INK, "alloy": PAPER,
    }
    for name, color in colors.items():
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        px = im.load()
        for y in range(16):
            for x in range(16):
                if abs(x - 8) + abs(y - 8) < 7:
                    px[x, y] = color
        save(im, ASSETS / "fx" / "moves" / f"{name}.png")


def audio() -> None:
    music = {
        "splash": [(523, 0.4), (659, 0.4), (784, 0.8)],
        "cinematic": [(196, 0.6), (247, 0.6), (294, 0.8), (247, 0.6)],
        "title": [(523, 0.25), (659, 0.25), (784, 0.25), (659, 0.25)],
        "intro": [(440, 0.3), (494, 0.3), (523, 0.5)],
        "town": [(392, 0.3), (494, 0.3), (440, 0.3), (349, 0.4)],
        "route": [(349, 0.25), (440, 0.25), (523, 0.25), (440, 0.25)],
        "battle": [(220, 0.2), (277, 0.2), (330, 0.2), (277, 0.2)],
        "victory": [(523, 0.15), (659, 0.15), (784, 0.3)],
        "evolution": [(392, 0.2), (523, 0.2), (659, 0.4)],
    }
    for name, notes in music.items():
        tone(ASSETS / "audio" / "music" / f"{name}.wav", notes, 0.08)
    sfx_dir = ASSETS / "audio" / "sfx"
    old = ASSETS / "sfx"
    if old.exists():
        for wav in old.glob("*.wav"):
            dest = sfx_dir / wav.name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(wav.read_bytes())
    tone(sfx_dir / "cry.wav", [(680, 0.06), (520, 0.08), (760, 0.1)])
    tone(sfx_dir / "battle_start.wav", [(180, 0.08), (140, 0.12)])
    tone(sfx_dir / "cursor.wav", [(900, 0.03)])
    tone(sfx_dir / "press_start.wav", [(660, 0.05), (880, 0.08)])


def tileset_json() -> None:
    payload = {
        "file": "tileset.png",
        "tile_size": 16,
        "columns": 16,
        "index": {
            "meadow": 0, "path": 1, "tall_grass": 2, "water": 3, "tree": 4,
            "flower": 5, "roof": 6, "wall": 7, "door": 8, "fence": 9,
            "cliff": 10, "spring": 11, "sign": 12, "fountain_rim": 13,
            "tall_grass_alt": 14, "path_alt": 15,
        },
    }
    path = ASSETS / "tiles" / "tileset.json"
    path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")


def backgrounds() -> None:
    band(ASSETS / "backgrounds" / "title" / "sky.png", (480, 270), [NIGHT, DEEP, GOLD], 0.62)
    band(ASSETS / "backgrounds" / "title" / "hills.png", (480, 270), [(0, 0, 0, 0), MOSS, LEAF], 0.55)
    band(ASSETS / "backgrounds" / "title" / "ground.png", (480, 270), [(0, 0, 0, 0), (0x2D, 0x4A, 0x28, 255), LEAF], 0.72)
    band(ASSETS / "backgrounds" / "cinematic" / "sky.png", (480, 270), [NIGHT, (0x1E, 0x2A, 0x4A, 255), GOLD], 0.7)
    band(ASSETS / "backgrounds" / "cinematic" / "mountains.png", (480, 270), [(0, 0, 0, 0), (0x3A, 0x2A, 0x22, 255), (0x6B, 0x4A, 0x32, 255)], 0.48)
    band(ASSETS / "backgrounds" / "cinematic" / "trees.png", (480, 270), [(0, 0, 0, 0), (0x14, 0x28, 0x18, 255), MOSS], 0.62)
    silhouette(ASSETS / "sprites" / "title" / "legendary.png")
    silhouette(ASSETS / "sprites" / "cinematic" / "legendary.png")
    logo(ASSETS / "ui" / "logo.png")
    logo(ASSETS / "ui" / "studio_logo.png")
    grass = Image.new("RGBA", (480, 180), (0x1E, 0x3A, 0x28, 255))
    px = grass.load()
    for y in range(180):
        for x in range(0, 480, 4):
            if (x + y) % 8 == 0:
                px[x, y] = LEAF
    save(grass, ASSETS / "backgrounds" / "battle" / "grass.png")


def main() -> None:
    battle_sprites()
    actor_sheets()
    double_font()
    frame(ASSETS / "ui" / "frame_text.png", (0x1C, 0x24, 0x38, 255))
    frame(ASSETS / "ui" / "frame_menu.png", (0x1C, 0x24, 0x38, 255))
    backgrounds()
    move_fx()
    audio()
    tileset_json()
    print("asset slots ready")


if __name__ == "__main__":
    main()
