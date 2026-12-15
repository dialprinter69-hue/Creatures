#!/usr/bin/env python3
"""Build Creatures JSON, placeholder pixel art, the bitmap font, and sound effects.

Source of truth:
  reference/canvas-src-v4.txt  roster, evolutions, type chart
  reference/names.json         English and Spanish names
  reference/jobs.json          English design briefs
  reference/overrides.json     art-direction corrections (already reflected in jobs)

Run from the repo root:
  python3 tools/generate_content.py

This overwrites data/, assets/ (except anything you add by hand outside the
paths below), and does not touch locale/ui.csv.
"""

from __future__ import annotations

import json
import math
import random
import re
import struct
import wave
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
REF = ROOT / "reference"
DATA = ROOT / "data"
ASSETS = ROOT / "assets"
FONT_H = ROOT / "tools" / "third_party" / "font8x8"

# Master palette. Every generated pixel is one of these colors.
PALETTE = {
    "ink": (0x1A, 0x12, 0x0E, 255),
    "bark": (0x3A, 0x2A, 0x22, 255),
    "wood": (0x6B, 0x4A, 0x32, 255),
    "tan": (0xA6, 0x7C, 0x52, 255),
    "cream": (0xE6, 0xC8, 0xA0, 255),
    "skin": (0xF4, 0xE6, 0xC8, 255),
    "paper": (0xFF, 0xF6, 0xE8, 255),
    "deep": (0x24, 0x30, 0x24, 255),
    "forest": (0x2D, 0x4A, 0x28, 255),
    "moss": (0x3F, 0x6B, 0x35, 255),
    "leaf": (0x6E, 0xA8, 0x4A, 255),
    "sprout": (0xB6, 0xD9, 0x6A, 255),
    "orchid": (0xD4, 0x6A, 0x9A, 255),
    "petal": (0xF2, 0xA3, 0xC4, 255),
    "berry": (0xC4, 0x48, 0x3A, 255),
    "ember": (0xE0, 0x7A, 0x3D, 255),
    "gold": (0xF2, 0xB3, 0x5A, 255),
    "spark": (0xF0, 0xD0, 0x60, 255),
    "lagoon": (0x7E, 0xC8, 0xD4, 255),
    "tide": (0x3D, 0x8E, 0xA8, 255),
    "deepwater": (0x1E, 0x4D, 0x5C, 255),
    "dusk": (0x8B, 0x7E, 0xC8, 255),
    "night": (0x4A, 0x3D, 0x66, 255),
    "mist": (0xD8, 0xD2, 0xEA, 255),
    "stone": (0x8A, 0x8F, 0x98, 255),
    "sand": (0xC5, 0xC0, 0xB4, 255),
    "shadow": (0x5C, 0x53, 0x48, 255),
    "path": (0xEF, 0xE7, 0xD6, 255),
    "dirt": (0x7A, 0x5A, 0x38, 255),
    "grass": (0x4E, 0x7A, 0x4A, 255),
    "grassdark": (0x1E, 0x3A, 0x28, 255),
    "white": (0xF7, 0xF3, 0xEA, 255),
    "slate": (0x5C, 0x64, 0x70, 255),
}

TYPE_EN = {
    "Normal": "Plain",
    "Fuego": "Blaze",
    "Agua": "Tide",
    "Planta": "Flora",
    "Eléctrico": "Volt",
    "Hielo": "Frost",
    "Lucha": "Brawl",
    "Veneno": "Venom",
    "Tierra": "Terra",
    "Volador": "Gale",
    "Psíquico": "Mind",
    "Bicho": "Swarm",
    "Roca": "Stone",
    "Fantasma": "Spirit",
    "Dragón": "Drake",
    "Siniestro": "Shade",
    "Acero": "Alloy",
}
TYPE_ES = {v: k for k, v in TYPE_EN.items()}

TYPE_FILL = {
    "Plain": ("sand", "cream"),
    "Blaze": ("ember", "gold"),
    "Tide": ("tide", "lagoon"),
    "Flora": ("moss", "leaf"),
    "Volt": ("spark", "gold"),
    "Frost": ("mist", "lagoon"),
    "Brawl": ("berry", "cream"),
    "Venom": ("dusk", "orchid"),
    "Terra": ("wood", "tan"),
    "Gale": ("lagoon", "mist"),
    "Mind": ("dusk", "mist"),
    "Swarm": ("leaf", "gold"),
    "Stone": ("stone", "sand"),
    "Spirit": ("mist", "dusk"),
    "Drake": ("moss", "gold"),
    "Shade": ("night", "berry"),
    "Alloy": ("slate", "white"),
}

STARTER_DESIGN_EN = {
    "Mosslet": "Round gray-green sloth cub covered in moss, with a brown mask and long cream claws.",
    "Slothbloom": "Broad, slow sloth with a small ceiba sapling and a pink orchid on its back.",
    "Canopoth": "Giant four-legged sloth with bark arms, hanging vines, and a canopy of pink flowers.",
    "Xolspark": "Slate-gray hairless pup with huge ears, an orange flame on its brow, and a coal on its tail.",
    "Xolblaze": "Tall slender hairless dog with an orange fire mane and glowing marks on its paws.",
    "Xolwraith": "Lanky hairless dog with turquoise and orange flames and white bone-like facial marks.",
    "Capybub": "Stocky blue-green capybara pup with a cream belly and a tuft of reeds on its head.",
    "Capyrill": "Capybara whose coat swirls like water, with two reed-like blue crests and a white back stripe.",
    "Capycascade": "Round capybara with river-stone plates on its back and a cascading blue mane.",
}


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "", name.lower())


def parse_font8x8(path: Path, base_code: int) -> dict[int, list[int]]:
    text = path.read_text(encoding="utf-8")
    rows = re.findall(r"\{([^}]+)\}", text)
    glyphs = {}
    for i, row in enumerate(rows):
        nums = [int(n, 16) for n in re.findall(r"0x([0-9A-Fa-f]{2})", row)]
        if len(nums) == 8:
            glyphs[base_code + i] = nums
    return glyphs


def load_roster() -> tuple[list[dict], dict]:
    text = (REF / "canvas-src-v4.txt").read_text(encoding="utf-8")
    en = re.findall(r'"([^"]*)"', re.search(r"const EN_NAMES: string\[\] = \[(.*?)\];", text, re.S).group(1))
    es = re.findall(r'"([^"]*)"', re.search(r"const ES_NAMES: string\[\] = \[(.*?)\];", text, re.S).group(1))
    if len(en) != 100 or len(es) != 100:
        raise SystemExit(f"expected 100 names, got en={len(en)} es={len(es)}")

    type_block = re.search(r"const TYPES: string\[\]\[\] = \[(.*?)\];", text, re.S).group(1)
    chart = {}
    for row in re.findall(r"\[(.*?)\]", type_block):
        cells = re.findall(r'"([^"]*)"', row)
        if len(cells) != 4:
            continue
        atk = TYPE_EN[cells[0]]

        def split_cell(cell: str) -> list[str]:
            if cell.strip() in {"", "—", "-"}:
                return []
            return [TYPE_EN[part.strip()] for part in cell.split(",") if part.strip() and part.strip() != "—"]

        chart[atk] = {
            "strong": split_cell(cells[1]),
            "resist": split_cell(cells[2]),
            "immune": split_cell(cells[3]),
        }

    blocks = re.findall(
        r'title: "([^"]+)", caption: "(.*?)", rows: \[(.*?)\]\.join',
        text,
        re.S,
    )
    creatures = []
    number = 0
    for family, _caption, body in blocks:
        for line in re.findall(r'"([^"]+)"', body):
            if "|" not in line:
                continue
            parts = line.split("|")
            if len(parts) != 6:
                raise SystemExit(f"bad roster row: {line}")
            number += 1
            name_es, types_es, evo, base, design_es, where = parts
            if name_es != es[number - 1]:
                raise SystemExit(f"ES name mismatch at {number}: {name_es} vs {es[number - 1]}")
            type_ids = [TYPE_EN[t.strip()] for t in types_es.split("/") if t.strip()]
            creatures.append(
                {
                    "number": number,
                    "id": slug(en[number - 1]),
                    "name_en": en[number - 1],
                    "name_es": name_es,
                    "types": type_ids,
                    "evo_text": evo.strip(),
                    "base": base.strip(),
                    "design_es": design_es.strip(),
                    "where": where.strip(),
                    "family": family,
                }
            )
    if len(creatures) != 100:
        raise SystemExit(f"expected 100 creatures, parsed {len(creatures)}")
    return creatures, chart


def attach_designs(creatures: list[dict]) -> None:
    jobs = json.loads((REF / "jobs.json").read_text(encoding="utf-8"))
    by_en = {}
    art_by_en = {}
    for job in jobs:
        for i, name in enumerate(job["en"]):
            by_en[name] = job["descs"][i]
            art_by_en[name] = job.get("efile", job["file"])
    starter_art = {
        range(1, 4): "starter-planta.jpg",
        range(4, 7): "starter-fuego.jpg",
        range(7, 10): "starter-agua.jpg",
    }
    for c in creatures:
        if c["name_en"] in STARTER_DESIGN_EN:
            c["design_en"] = STARTER_DESIGN_EN[c["name_en"]]
        elif c["name_en"] in by_en:
            c["design_en"] = by_en[c["name_en"]]
        else:
            raise SystemExit(f"missing English design for {c['name_en']}")
        art = art_by_en.get(c["name_en"])
        if art is None:
            for span, filename in starter_art.items():
                if c["number"] in span:
                    art = filename
                    break
        if not art:
            raise SystemExit(f"missing concept art file for {c['name_en']}")
        if not art.endswith(".jpg"):
            art += ".jpg"
        c["concept_art"] = art


def parse_evolution(text: str, es_to_id: dict[str, str]) -> dict:
    if "→" not in text:
        return {"method": "none", "level": 0, "into": "", "detail": text}
    left, right = [part.strip() for part in text.split("→", 1)]
    into = es_to_id.get(right, "")
    if not into:
        raise SystemExit(f"evolution target not found: {right} ({text})")
    if left.startswith("Nivel"):
        level = int(re.search(r"\d+", left).group())
        return {"method": "level", "level": level, "into": into, "detail": text}
    if left.startswith("Amistad"):
        method = "friendship"
    elif left.startswith("Piedra"):
        method = "stone"
    elif left.startswith("Intercambio"):
        method = "trade"
    else:
        method = "special"
    return {"method": method, "level": 0, "into": into, "detail": text}


def assign_stage_and_stats(creatures: list[dict]) -> None:
    by_id = {c["id"]: c for c in creatures}
    parents: dict[str, list[str]] = {}
    for c in creatures:
        into = c["evolution"]["into"]
        if into:
            parents.setdefault(into, []).append(c["id"])

    def stage(cid: str, guard: int = 0) -> int:
        if guard > 6 or cid not in parents:
            return 0
        return 1 + min(stage(p, guard + 1) for p in parents[cid])

    for c in creatures:
        c["stage"] = stage(c["id"])
        where = c["where"]
        if where.startswith("Legendario"):
            bst = 580
            c["catch_rate"] = 3
            c["xp_yield"] = 300
            c["rarity"] = "legendary"
        elif where.startswith("Mítico") or where.startswith("Mitico"):
            bst = 520
            c["catch_rate"] = 15
            c["xp_yield"] = 270
            c["rarity"] = "mythical"
        elif c["stage"] == 0 and c["evolution"]["method"] == "none":
            bst = 440
            c["catch_rate"] = 75
            c["xp_yield"] = 160
            c["rarity"] = "single"
        else:
            bst = (300, 405, 510)[min(c["stage"], 2)]
            c["catch_rate"] = (200, 110, 45)[min(c["stage"], 2)]
            c["xp_yield"] = (52, 128, 210)[min(c["stage"], 2)]
            c["rarity"] = "line"
        c["stats"] = spread_stats(c["number"], c["types"], bst)
        # keep the chain resolvable
        _ = by_id


def spread_stats(number: int, types: list[str], bst: int) -> dict:
    weights = {k: 1.0 for k in ("hp", "atk", "def", "spa", "spd", "spe")}
    bumps = {
        "Blaze": {"atk": 0.45, "spe": 0.25},
        "Tide": {"hp": 0.4, "def": 0.25},
        "Flora": {"hp": 0.25, "spd": 0.3},
        "Volt": {"spa": 0.5, "spe": 0.35},
        "Frost": {"spa": 0.25, "spd": 0.3},
        "Brawl": {"atk": 0.55, "spe": 0.15},
        "Venom": {"atk": 0.25, "spd": 0.2},
        "Terra": {"hp": 0.3, "def": 0.45, "spe": -0.15},
        "Gale": {"spe": 0.55, "spa": 0.15},
        "Mind": {"spa": 0.5, "spd": 0.25},
        "Swarm": {"atk": 0.2, "spe": 0.3},
        "Stone": {"def": 0.5, "atk": 0.2, "spe": -0.25},
        "Spirit": {"spa": 0.35, "spe": 0.25},
        "Drake": {"atk": 0.3, "spa": 0.3},
        "Shade": {"atk": 0.35, "spe": 0.3},
        "Alloy": {"def": 0.4, "spd": 0.35},
        "Plain": {"hp": 0.15},
    }
    for t in types:
        for stat, amount in bumps.get(t, {}).items():
            weights[stat] += amount
    rng = random.Random(number * 17 + 3)
    for key in weights:
        weights[key] = max(0.35, weights[key] + rng.uniform(-0.08, 0.08))
    total = sum(weights.values())
    keys = list(weights)
    stats = {}
    used = 0
    for i, key in enumerate(keys):
        if i == len(keys) - 1:
            value = bst - used
        else:
            value = max(28, int(round(bst * weights[key] / total)))
            used += value
        stats[key] = value
    if stats[keys[-1]] < 28:
        deficit = 28 - stats[keys[-1]]
        stats[keys[-1]] = 28
        stats["hp"] = max(28, stats["hp"] - deficit)
    return stats


MOVES = [
    # id, en, es, type, category, power, accuracy, pp, effect
    ("strike", "Strike", "Golpe", "Plain", "physical", 40, 100, 35, "none"),
    ("moss_slap", "Moss Slap", "Manotazo musgo", "Flora", "physical", 40, 100, 35, "none"),
    ("ember_nip", "Ember Nip", "Mordisco brasa", "Blaze", "special", 40, 100, 35, "none"),
    ("splash_tap", "Splash Tap", "Toque de marea", "Tide", "special", 40, 100, 35, "none"),
    ("spark_jolt", "Spark Jolt", "Chispazo", "Volt", "special", 40, 100, 35, "none"),
    ("frost_nip", "Frost Nip", "Toque de escarcha", "Frost", "special", 40, 100, 35, "none"),
    ("jab", "Jab", "Puya", "Brawl", "physical", 40, 100, 35, "none"),
    ("sting", "Sting", "Aguijonazo", "Venom", "physical", 40, 100, 30, "none"),
    ("mud_kick", "Mud Kick", "Patada de barro", "Terra", "physical", 45, 95, 25, "none"),
    ("gust", "Gust", "Ráfaga", "Gale", "special", 40, 100, 35, "none"),
    ("mind_tap", "Mind Tap", "Toque mental", "Mind", "special", 40, 100, 30, "none"),
    ("swarm_nip", "Swarm Nip", "Picadura", "Swarm", "physical", 40, 100, 35, "none"),
    ("pebble", "Pebble", "Guijarro", "Stone", "physical", 45, 95, 30, "none"),
    ("spook", "Spook", "Susto", "Spirit", "special", 40, 100, 30, "none"),
    ("tail_lash", "Tail Lash", "Coletazo", "Drake", "physical", 45, 100, 30, "none"),
    ("sneak", "Sneak", "Acecho", "Shade", "physical", 40, 100, 30, "none"),
    ("clank", "Clank", "Tintineo", "Alloy", "physical", 45, 95, 30, "none"),
    ("lashvine", "Lashvine", "Latigazo de liana", "Flora", "physical", 70, 100, 15, "none"),
    ("cinder_rush", "Cinder Rush", "Carrera de ceniza", "Blaze", "special", 70, 100, 15, "none"),
    ("tide_crash", "Tide Crash", "Choque de marea", "Tide", "special", 70, 100, 15, "none"),
    ("bolt_arc", "Bolt Arc", "Arco voltaico", "Volt", "special", 70, 100, 15, "none"),
    ("rime_coat", "Rime Coat", "Manto de escarcha", "Frost", "special", 70, 100, 15, "none"),
    ("horn_rush", "Horn Rush", "Embestida", "Brawl", "physical", 70, 100, 15, "none"),
    ("toxic_spit", "Toxic Spit", "Escupitajo", "Venom", "physical", 65, 100, 15, "none"),
    ("quake_hop", "Quake Hop", "Brinco sísmico", "Terra", "physical", 75, 95, 12, "none"),
    ("wing_beat", "Wing Beat", "Aletazo", "Gale", "special", 70, 100, 15, "none"),
    ("psi_beam", "Psi Beam", "Haz mental", "Mind", "special", 70, 100, 15, "none"),
    ("leech_nibble", "Leech Nibble", "Mordisqueo", "Swarm", "physical", 65, 100, 15, "none"),
    ("rock_tumble", "Rock Tumble", "Rodada", "Stone", "physical", 75, 90, 12, "none"),
    ("wail", "Wail", "Lamento", "Spirit", "special", 70, 100, 15, "none"),
    ("drake_breath", "Drake Breath", "Aliento antiguo", "Drake", "special", 70, 100, 15, "none"),
    ("night_snap", "Night Snap", "Chasquido nocturno", "Shade", "physical", 70, 100, 15, "none"),
    ("iron_bash", "Iron Bash", "Golpe de aleación", "Alloy", "physical", 75, 95, 12, "none"),
    ("canopy_crash", "Canopy Crash", "Caída del dosel", "Flora", "physical", 90, 95, 8, "none"),
    ("wildfire_pounce", "Wildfire Pounce", "Zarpazo de incendio", "Blaze", "physical", 90, 95, 8, "none"),
    ("cascade", "Cascade", "Cascada", "Tide", "special", 90, 95, 8, "none"),
    ("thunder_tail", "Thunder Tail", "Cola de trueno", "Volt", "special", 90, 95, 8, "none"),
    ("whiteout", "Whiteout", "Velo blanco", "Frost", "special", 90, 95, 8, "none"),
    ("summit_kick", "Summit Kick", "Patada de cumbre", "Brawl", "physical", 90, 95, 8, "none"),
    ("venom_burst", "Venom Burst", "Estallido venenoso", "Venom", "special", 90, 100, 8, "none"),
    ("fissure_slam", "Fissure Slam", "Golpe de grieta", "Terra", "physical", 95, 90, 8, "none"),
    ("gale_dive", "Gale Dive", "Picado", "Gale", "physical", 90, 95, 8, "none"),
    ("mind_storm", "Mind Storm", "Tormenta mental", "Mind", "special", 90, 100, 8, "none"),
    ("swarm_rush", "Swarm Rush", "Carga de enjambre", "Swarm", "physical", 90, 95, 8, "none"),
    ("boulder_drop", "Boulder Drop", "Caída de peñasco", "Stone", "physical", 95, 90, 8, "none"),
    ("spirit_wail", "Spirit Wail", "Quejido espectral", "Spirit", "special", 90, 100, 8, "none"),
    ("ancient_roar", "Ancient Roar", "Rugido antiguo", "Drake", "special", 90, 100, 8, "none"),
    ("shade_rend", "Shade Rend", "Desgarro umbrío", "Shade", "physical", 90, 95, 8, "none"),
    ("alloy_slam", "Alloy Slam", "Embestida de aleación", "Alloy", "physical", 95, 90, 8, "none"),
    ("brace", "Brace", "Fortaleza", "Plain", "status", 0, 100, 20, "def_up"),
    ("focus", "Focus", "Enfoque", "Plain", "status", 0, 100, 20, "atk_up"),
    ("haste", "Haste", "Prisa", "Plain", "status", 0, 100, 20, "spe_up"),
    ("flail", "Flail", "Forcejeo", "Plain", "physical", 35, 100, 99, "none"),
]

BASIC = {
    "Plain": "strike",
    "Flora": "moss_slap",
    "Blaze": "ember_nip",
    "Tide": "splash_tap",
    "Volt": "spark_jolt",
    "Frost": "frost_nip",
    "Brawl": "jab",
    "Venom": "sting",
    "Terra": "mud_kick",
    "Gale": "gust",
    "Mind": "mind_tap",
    "Swarm": "swarm_nip",
    "Stone": "pebble",
    "Spirit": "spook",
    "Drake": "tail_lash",
    "Shade": "sneak",
    "Alloy": "clank",
}
MID = {
    "Plain": "horn_rush",
    "Flora": "lashvine",
    "Blaze": "cinder_rush",
    "Tide": "tide_crash",
    "Volt": "bolt_arc",
    "Frost": "rime_coat",
    "Brawl": "horn_rush",
    "Venom": "toxic_spit",
    "Terra": "quake_hop",
    "Gale": "wing_beat",
    "Mind": "psi_beam",
    "Swarm": "leech_nibble",
    "Stone": "rock_tumble",
    "Spirit": "wail",
    "Drake": "drake_breath",
    "Shade": "night_snap",
    "Alloy": "iron_bash",
}
STRONG = {
    "Plain": "summit_kick",
    "Flora": "canopy_crash",
    "Blaze": "wildfire_pounce",
    "Tide": "cascade",
    "Volt": "thunder_tail",
    "Frost": "whiteout",
    "Brawl": "summit_kick",
    "Venom": "venom_burst",
    "Terra": "fissure_slam",
    "Gale": "gale_dive",
    "Mind": "mind_storm",
    "Swarm": "swarm_rush",
    "Stone": "boulder_drop",
    "Spirit": "spirit_wail",
    "Drake": "ancient_roar",
    "Shade": "shade_rend",
    "Alloy": "alloy_slam",
}
SPECIAL_TYPES = {"Blaze", "Tide", "Volt", "Frost", "Gale", "Mind", "Spirit", "Venom"}


def learnset_for(types: list[str]) -> list[dict]:
    primary = types[0]
    rows: list[tuple[int, str]] = [(1, "strike"), (1, BASIC[primary])]
    if len(types) > 1:
        rows.append((5, BASIC[types[1]]))
    else:
        rows.append((5, MID[primary]))
    rows.append((4, "brace" if primary in SPECIAL_TYPES else "focus"))
    rows.append((7, MID[primary]))
    rows.append((12, STRONG[primary]))
    if len(types) > 1:
        rows.append((16, MID[types[1]]))
    else:
        rows.append((16, "haste"))
    out = []
    seen = set()
    for level, move in rows:
        if move in seen:
            continue
        seen.add(move)
        out.append({"level": level, "move": move})
    return out


def shape_for(c: dict) -> str:
    text = f"{c['name_en']} {c['base']} {c['design_en']} {c['family']}".lower()
    checks = [
        ("bird", ("bird", "owl", "humming", "quetzal", "condor", "macaw", "rhea", "ñandú", "feather", "mocking", "songbird")),
        ("bat", ("bat", "murci")),
        ("serpent", ("serpent", "snake", "rattlesnake", "amaru")),
        ("fish", ("fish", "eel", "piranha", "catfish", "dorado", "minnow", "charal")),
        ("crab", ("crab", "cangrejo")),
        ("jelly", ("jellyfish", "aguamala", "medusa")),
        ("bug", ("beetle", "caterpillar", "grub", "grasshopper", "scorpion", "cocoon", "butterfly", "firefly", "oruga", "insect")),
        ("rock", ("boulder", "rock", "stone", "glypto", "trilobite", "megalith", "pebble", "canto")),
        ("orb", ("wisp", "flame", "skull", "lantern", "ghost light", "luz mala", "sugar skull")),
        ("croc", ("caiman", "caimán")),
    ]
    for shape, words in checks:
        if any(w in text for w in words):
            return shape
    if "Ave" in c["family"] or "Aves" in c["family"]:
        return "bird"
    if "Bicho" in c["family"]:
        return "bug"
    if "Pesca" in c["family"]:
        return "fish"
    return "quadruped"


def build_moves() -> list[dict]:
    moves = []
    for mid, en, es, typ, cat, power, acc, pp, effect in MOVES:
        moves.append(
            {
                "id": mid,
                "name_en": en,
                "name_es": es,
                "type": typ,
                "category": cat,
                "power": power,
                "accuracy": acc,
                "pp": pp,
                "effect": effect,
            }
        )
    return moves


def build_items() -> list[dict]:
    return [
        {
            "id": "lurepod",
            "name_en": "Lurepod",
            "name_es": "Vaina señuelo",
            "kind": "catch",
            "desc_en": "A pod that befriends a weakened creature.",
            "desc_es": "Una vaina que se hace amiga de una criatura debilitada.",
        },
        {
            "id": "tonic",
            "name_en": "Berry Tonic",
            "name_es": "Tónico de baya",
            "kind": "heal",
            "amount": 20,
            "desc_en": "Restores 20 HP to one partner.",
            "desc_es": "Restaura 20 PS a un compañero.",
        },
    ]


def write_json(path: Path, payload) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


# --- pixel helpers ---------------------------------------------------------

def pset(im: Image.Image, x: int, y: int, color) -> None:
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), color)


def rect(im, x, y, w, h, color) -> None:
    for yy in range(int(y), int(y + h)):
        for xx in range(int(x), int(x + w)):
            pset(im, xx, yy, color)


def fill_ellipse(im, cx, cy, rx, ry, color) -> None:
    rx = max(1, int(rx))
    ry = max(1, int(ry))
    for y in range(int(cy - ry), int(cy + ry + 1)):
        for x in range(int(cx - rx), int(cx + rx + 1)):
            if ((x - cx) ** 2) / (rx * rx) + ((y - cy) ** 2) / (ry * ry) <= 1.0:
                pset(im, x, y, color)


def blob(im, cx, cy, rx, ry, fill, outline=None) -> None:
    if outline is not None:
        fill_ellipse(im, cx, cy, rx + 1, ry + 1, outline)
    fill_ellipse(im, cx, cy, rx, ry, fill)


def eyes(im, cx, cy, gap, pupil, white=None) -> None:
    white = white or PALETTE["paper"]
    for side in (-1, 1):
        blob(im, cx + side * gap, cy, 3, 3, white, PALETTE["ink"])
        pset(im, cx + side * gap + 1, cy + 1, pupil)
        pset(im, cx + side * gap, cy + 1, pupil)


def outline_sprite(im: Image.Image) -> None:
    src = im.copy()
    w, h = im.size
    ink = PALETTE["ink"]
    for y in range(h):
        for x in range(w):
            if src.getpixel((x, y))[3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src.getpixel((nx, ny))[3] != 0:
                    im.putpixel((x, y), ink)
                    break


def C(name: str):
    return PALETTE[name]


# --- tiles -----------------------------------------------------------------

TILE_ORDER = [
    "meadow",
    "path",
    "tall",
    "water",
    "tree",
    "flower",
    "roof",
    "wall",
    "door",
    "fence",
    "cliff",
    "heal",
    "sign",
    "rim",
    "tall2",
    "path2",
]


def draw_tile(kind: str) -> Image.Image:
    im = Image.new("RGBA", (16, 16), C("grassdark"))
    if kind == "meadow":
        rect(im, 0, 0, 16, 16, C("grass"))
        for x, y in ((1, 2), (5, 4), (9, 1), (12, 6), (3, 9), (8, 11), (14, 12), (6, 14)):
            rect(im, x, y, 2, 3, C("leaf"))
        rect(im, 0, 15, 16, 1, C("forest"))
    elif kind in {"path", "path2"}:
        rect(im, 0, 0, 16, 16, C("path"))
        rect(im, 0, 0, 16, 1, C("cream"))
        for x, y in ((2, 3), (8, 6), (13, 4), (5, 11), (11, 12)):
            pset(im, x, y, C("dirt"))
            pset(im, x + 1, y, C("tan"))
        if kind == "path2":
            pset(im, 4, 8, C("sand"))
    elif kind in {"tall", "tall2"}:
        rect(im, 0, 0, 16, 16, C("forest"))
        shift = 1 if kind == "tall2" else 0
        for i, x in enumerate(range(0, 16, 2)):
            h = 8 + ((i + shift) % 3) * 2
            color = C("leaf") if i % 2 == 0 else C("sprout")
            rect(im, x, 16 - h, 1, h, color)
            pset(im, x, 16 - h, C("moss"))
    elif kind == "water":
        rect(im, 0, 0, 16, 16, C("deepwater"))
        rect(im, 0, 4, 16, 2, C("tide"))
        rect(im, 0, 10, 16, 2, C("lagoon"))
        rect(im, 2, 5, 4, 1, C("paper"))
    elif kind == "tree":
        rect(im, 0, 0, 16, 16, C("grass"))
        rect(im, 7, 8, 2, 7, C("wood"))
        blob(im, 8, 6, 6, 5, C("moss"), C("ink"))
        blob(im, 6, 5, 2, 2, C("leaf"))
        pset(im, 4, 4, C("sprout"))
    elif kind == "flower":
        rect(im, 0, 0, 16, 16, C("grass"))
        for cx, cy, col in ((4, 5, "orchid"), (11, 4, "petal"), (8, 11, "spark"), (13, 12, "lagoon")):
            blob(im, cx, cy, 2, 2, C(col), C("ink"))
            pset(im, cx, cy, C("gold"))
    elif kind == "roof":
        rect(im, 0, 0, 16, 16, C("berry"))
        for y in range(0, 16, 4):
            rect(im, 0, y, 16, 1, C("ink"))
            rect(im, 0, y + 1, 16, 1, C("ember"))
        rect(im, 0, 15, 16, 1, C("bark"))
    elif kind == "wall":
        rect(im, 0, 0, 16, 16, C("cream"))
        rect(im, 0, 0, 16, 2, C("wood"))
        rect(im, 0, 14, 16, 2, C("tan"))
        rect(im, 0, 7, 16, 1, C("sand"))
    elif kind == "door":
        rect(im, 0, 0, 16, 16, C("wood"))
        rect(im, 2, 2, 12, 13, C("bark"))
        rect(im, 11, 8, 2, 2, C("gold"))
        rect(im, 4, 3, 3, 4, C("deepwater"))
    elif kind == "fence":
        rect(im, 0, 0, 16, 16, C("grass"))
        rect(im, 1, 4, 2, 10, C("tan"))
        rect(im, 13, 4, 2, 10, C("tan"))
        rect(im, 0, 6, 16, 2, C("wood"))
        rect(im, 0, 10, 16, 2, C("wood"))
    elif kind == "cliff":
        rect(im, 0, 0, 16, 16, C("shadow"))
        rect(im, 1, 1, 6, 6, C("stone"))
        rect(im, 8, 2, 7, 5, C("sand"))
        rect(im, 2, 9, 12, 6, C("slate"))
        rect(im, 0, 0, 16, 1, C("ink"))
    elif kind == "heal":
        rect(im, 0, 0, 16, 16, C("tide"))
        blob(im, 8, 8, 4, 3, C("lagoon"), C("paper"))
        pset(im, 8, 6, C("spark"))
        pset(im, 7, 7, C("paper"))
        pset(im, 9, 8, C("white"))
    elif kind == "sign":
        rect(im, 0, 0, 16, 16, C("grass"))
        rect(im, 7, 7, 2, 8, C("wood"))
        rect(im, 3, 3, 10, 6, C("cream"))
        rect(im, 3, 3, 10, 1, C("ink"))
        rect(im, 3, 8, 10, 1, C("ink"))
        rect(im, 4, 5, 6, 1, C("bark"))
    elif kind == "rim":
        rect(im, 0, 0, 16, 16, C("stone"))
        rect(im, 0, 0, 16, 2, C("sand"))
        rect(im, 0, 14, 16, 2, C("slate"))
        rect(im, 2, 6, 3, 2, C("white"))
    else:
        rect(im, 0, 0, 16, 16, C("berry"))
    return im


def build_tileset() -> None:
    sheet = Image.new("RGBA", (16 * len(TILE_ORDER), 16), (0, 0, 0, 0))
    for i, kind in enumerate(TILE_ORDER):
        sheet.paste(draw_tile(kind), (i * 16, 0))
    path = ASSETS / "tiles" / "tileset.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


# --- creatures -------------------------------------------------------------

def draw_mosslet(im, stage: int) -> None:
    ink = C("ink")
    blob(im, 48, 58, 26 + stage * 2, 22 + stage, C("moss"), ink)
    blob(im, 48, 62, 16, 12, C("leaf"))
    blob(im, 48, 40, 16, 14, C("cream"), ink)
    rect(im, 36, 38, 8, 4, C("bark"))
    rect(im, 52, 38, 8, 4, C("bark"))
    eyes(im, 48, 42, 6, ink)
    rect(im, 44, 48, 8, 2, C("shadow"))
    # claws
    for x in (28, 38, 54, 64):
        rect(im, x, 74, 3, 8, C("cream"))
        pset(im, x + 1, 82, ink)
    # sprout / tree
    if stage == 0:
        rect(im, 47, 18, 3, 10, C("sprout"))
        blob(im, 44, 18, 4, 3, C("leaf"), ink)
        blob(im, 52, 16, 4, 3, C("leaf"), ink)
    elif stage == 1:
        rect(im, 46, 12, 4, 18, C("wood"))
        blob(im, 40, 16, 8, 6, C("leaf"), ink)
        blob(im, 56, 14, 8, 6, C("moss"), ink)
        blob(im, 62, 24, 4, 4, C("petal"), ink)
        pset(im, 62, 24, C("orchid"))
    else:
        rect(im, 44, 16, 8, 16, C("bark"))
        blob(im, 30, 18, 14, 8, C("moss"), ink)
        blob(im, 66, 16, 14, 8, C("leaf"), ink)
        blob(im, 48, 10, 16, 7, C("forest"), ink)
        for x in (28, 40, 56, 68):
            blob(im, x, 14, 3, 3, C("petal"))
        for x in (34, 48, 60):
            rect(im, x, 22, 1, 10, C("sprout"))


def draw_xol(im, stage: int) -> None:
    ink = C("ink")
    body = C("slate")
    belly = C("sand")
    blob(im, 50, 58, 24, 18, body, ink)
    blob(im, 50, 64, 12, 8, belly)
    blob(im, 34, 46, 14, 12, body, ink)
    # ears
    blob(im, 24, 28, 6, 12, body, ink)
    blob(im, 44, 26, 6, 12, body, ink)
    blob(im, 24, 30, 3, 8, C("petal"))
    blob(im, 44, 28, 3, 8, C("petal"))
    eyes(im, 32, 46, 5, ink)
    rect(im, 22, 52, 6, 2, ink)
    # brow flame
    flame = C("lagoon") if stage == 2 else C("ember")
    blob(im, 30, 30, 4, 6, flame, C("gold"))
    pset(im, 30, 26, C("spark"))
    # tail coal
    blob(im, 74, 62, 8, 5, body, ink)
    blob(im, 84, 60, 5, 5, C("ember") if stage < 2 else C("lagoon"), C("gold"))
    # legs
    for x in (38, 48, 58, 66):
        rect(im, x, 72, 4, 10, body)
        rect(im, x, 80, 4, 3, ink)
    if stage >= 1:
        blob(im, 56, 42, 10, 6, C("ember") if stage == 1 else C("gold"))
    if stage == 2:
        rect(im, 26, 44, 5, 2, C("paper"))
        rect(im, 36, 44, 4, 2, C("paper"))


def draw_capy(im, stage: int) -> None:
    ink = C("ink")
    body = C("tide") if stage == 0 else (C("lagoon") if stage == 1 else C("deepwater"))
    blob(im, 48, 58, 28, 22, body, ink)
    blob(im, 48, 64, 18, 12, C("cream"))
    blob(im, 30, 50, 14, 12, body, ink)
    eyes(im, 28, 50, 5, ink)
    rect(im, 16, 54, 8, 3, C("cream"))
    # ears
    blob(im, 24, 38, 4, 3, body, ink)
    blob(im, 38, 36, 4, 3, body, ink)
    # reed tuft
    for i, x in enumerate((40, 46, 52)):
        rect(im, x, 22 - stage * 2, 2, 16, C("leaf") if i != 1 else C("sprout"))
        pset(im, x, 20, C("gold"))
    if stage >= 1:
        rect(im, 40, 48, 20, 3, C("paper"))
    if stage == 2:
        for x in (58, 68, 76):
            blob(im, x, 48, 5, 4, C("stone"), ink)
        blob(im, 78, 36, 6, 10, C("lagoon"))
    for x in (30, 40, 56, 68):
        rect(im, x, 74, 6, 8, body)
        rect(im, x, 80, 6, 3, C("cream"))


def draw_eyegrub(im) -> None:
    ink = C("ink")
    blob(im, 48, 54, 30, 14, C("leaf"), ink)
    blob(im, 28, 54, 12, 12, C("moss"), ink)
    eyes(im, 26, 52, 4, ink, C("spark"))
    for x in (40, 52, 64):
        blob(im, x, 46, 4, 3, C("paper"), ink)
        pset(im, x, 46, C("tide"))
    for x in (36, 48, 60, 70):
        rect(im, x, 66, 2, 6, C("forest"))


def draw_owlcoon(im) -> None:
    ink = C("ink")
    blob(im, 48, 50, 18, 26, C("wood"), ink)
    blob(im, 48, 46, 10, 8, C("tan"))
    eyes(im, 48, 44, 5, C("tide"), C("lagoon"))
    rect(im, 46, 18, 4, 10, C("bark"))


def draw_cavylet(im) -> None:
    ink = C("ink")
    blob(im, 48, 56, 24, 20, C("ember"), ink)
    blob(im, 48, 62, 14, 10, C("cream"))
    blob(im, 48, 40, 14, 12, C("gold"), ink)
    eyes(im, 48, 40, 5, ink)
    blob(im, 36, 30, 4, 4, C("ember"), ink)
    blob(im, 60, 30, 4, 4, C("ember"), ink)


def draw_mockling(im) -> None:
    ink = C("ink")
    blob(im, 48, 54, 16, 12, C("sand"), ink)
    blob(im, 34, 50, 10, 8, C("stone"), ink)
    rect(im, 24, 50, 8, 3, C("gold"))
    eyes(im, 32, 48, 3, ink, C("paper"))
    blob(im, 70, 48, 10, 6, C("slate"))
    rect(im, 44, 66, 3, 8, C("tan"))
    rect(im, 52, 66, 3, 8, C("tan"))


def draw_embossum(im) -> None:
    ink = C("ink")
    blob(im, 46, 56, 22, 16, C("sand"), ink)
    blob(im, 28, 50, 12, 10, C("cream"), ink)
    eyes(im, 26, 48, 4, ink)
    rect(im, 16, 52, 8, 3, C("petal"))
    # ember tail
    blob(im, 74, 58, 10, 4, C("slate"), ink)
    blob(im, 86, 56, 5, 5, C("ember"), C("gold"))
    for x in (36, 46, 56, 64):
        rect(im, x, 68, 4, 8, C("shadow"))


def draw_generic(im, shape: str, fill: str, accent: str, number: int, stage: int) -> None:
    rng = random.Random(number * 91)
    body = C(fill)
    mark = C(accent)
    ink = C("ink")
    grow = stage * 2
    if shape == "bird":
        blob(im, 50, 54, 16 + grow, 12, body, ink)
        blob(im, 32, 50, 10, 8, body, ink)
        rect(im, 20, 50, 8, 3, mark)
        eyes(im, 30, 48, 3, ink)
        blob(im, 72, 46, 12, 5, mark)
        rect(im, 46, 66, 3, 8, C("tan"))
        rect(im, 54, 66, 3, 8, C("tan"))
        if stage:
            blob(im, 58, 40, 8, 4, mark)
    elif shape == "bug":
        blob(im, 48, 58, 16 + grow, 18, body, ink)
        blob(im, 48, 40, 12, 10, mark, ink)
        eyes(im, 48, 40, 5, ink)
        rect(im, 30, 22, 2, 12, ink)
        rect(im, 64, 22, 2, 12, ink)
        blob(im, 28, 20, 3, 3, mark)
        blob(im, 66, 20, 3, 3, mark)
        for x in (34, 44, 54, 62):
            rect(im, x, 74, 3, 6, ink)
    elif shape == "serpent":
        for i, x in enumerate(range(18, 80, 8)):
            y = 50 + int(math.sin(i + number) * 8)
            blob(im, x, y, 6, 5, body if i % 2 == 0 else mark, ink)
        eyes(im, 22, 46, 3, C("gold"))
    elif shape == "fish":
        blob(im, 48, 52, 24 + grow, 12, body, ink)
        blob(im, 78, 52, 8, 8, mark, ink)
        eyes(im, 34, 50, 0, ink)
        rect(im, 20, 50, 8, 3, mark)
    elif shape == "crab":
        blob(im, 48, 56, 20, 12, body, ink)
        eyes(im, 48, 50, 6, ink)
        blob(im, 22, 48, 8, 5, mark, ink)
        blob(im, 74, 48, 8, 5, mark, ink)
        for x in (30, 40, 52, 62):
            rect(im, x, 68, 3, 8, ink)
    elif shape == "jelly":
        blob(im, 48, 40, 22, 16, body, ink)
        eyes(im, 48, 40, 6, ink)
        for x in (30, 40, 48, 56, 66):
            rect(im, x, 54, 2, 16 + (x % 5), mark)
    elif shape == "bat":
        blob(im, 48, 50, 10, 12, body, ink)
        blob(im, 28, 48, 16, 6, mark, ink)
        blob(im, 68, 48, 16, 6, mark, ink)
        eyes(im, 48, 48, 4, C("gold"))
        rect(im, 44, 58, 2, 4, ink)
        rect(im, 50, 58, 2, 4, ink)
    elif shape == "rock":
        blob(im, 48, 58, 26, 18, body, ink)
        blob(im, 40, 42, 12, 10, mark, ink)
        blob(im, 60, 46, 10, 8, C("stone"), ink)
        eyes(im, 48, 56, 6, ink)
        if stage == 2:
            rect(im, 30, 70, 8, 6, C("ember"))
    elif shape == "orb":
        blob(im, 48, 48, 16 + grow, 18, body, ink)
        eyes(im, 48, 48, 5, ink)
        blob(im, 48, 30, 6, 8, mark)
        if stage:
            rect(im, 28, 60, 6, 4, C("mist"))
            rect(im, 62, 60, 6, 4, C("mist"))
    elif shape == "croc":
        blob(im, 54, 58, 26, 10, body, ink)
        blob(im, 28, 54, 16, 8, body, ink)
        rect(im, 12, 54, 14, 4, mark)
        eyes(im, 24, 48, 3, C("gold"))
        for x in (40, 52, 64, 74):
            rect(im, x, 66, 5, 6, body)
    else:
        # quadruped
        blob(im, 52, 58, 22 + grow, 14, body, ink)
        blob(im, 30, 50, 12, 10, body, ink)
        eyes(im, 28, 48, 4, ink)
        blob(im, 22, 36, 4, 6, mark, ink)
        blob(im, 36, 34, 4, 6, mark, ink)
        blob(im, 78, 60, 8, 4, mark)
        belly = C("cream") if number % 2 == 0 else C("sand")
        blob(im, 52, 64, 12, 6, belly)
        for x in (40, 50, 60, 70):
            rect(im, x, 70, 4, 8, body)
        if rng.randrange(2):
            rect(im, 24, 54, 6, 2, mark)


CUSTOM = {
    "mosslet": lambda im, stage: draw_mosslet(im, 0),
    "slothbloom": lambda im, stage: draw_mosslet(im, 1),
    "canopoth": lambda im, stage: draw_mosslet(im, 2),
    "xolspark": lambda im, stage: draw_xol(im, 0),
    "xolblaze": lambda im, stage: draw_xol(im, 1),
    "xolwraith": lambda im, stage: draw_xol(im, 2),
    "capybub": lambda im, stage: draw_capy(im, 0),
    "capyrill": lambda im, stage: draw_capy(im, 1),
    "capycascade": lambda im, stage: draw_capy(im, 2),
    "eyegrub": lambda im, stage: draw_eyegrub(im),
    "owlcoon": lambda im, stage: draw_owlcoon(im),
    "cavylet": lambda im, stage: draw_cavylet(im),
    "mockling": lambda im, stage: draw_mockling(im),
    "embossum": lambda im, stage: draw_embossum(im),
}


def build_battle_sprites(creatures: list[dict]) -> None:
    out = ASSETS / "battle"
    out.mkdir(parents=True, exist_ok=True)
    for c in creatures:
        im = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        if c["id"] in CUSTOM:
            CUSTOM[c["id"]](im, c["stage"])
        else:
            fill, accent = TYPE_FILL[c["types"][0]]
            draw_generic(im, c["shape"], fill, accent, c["number"], c["stage"])
        outline_sprite(im)
        im.save(out / f"{c['number']:03d}.png")


# --- humans ----------------------------------------------------------------

def draw_human(kind: str, facing: str, frame: int) -> Image.Image:
    im = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
    styles = {
        "player": ("gold", "tan", "bark", "path", "moss", "shadow", "bark"),
        "elder": ("sand", "cream", "slate", "berry", "cream", "night", "bark"),
        "kid": ("leaf", "moss", "bark", "lagoon", "tide", "slate", "bark"),
        "ranger": ("moss", "forest", "bark", "path", "leaf", "shadow", "wood"),
        "hiker": ("wood", "tan", "bark", "dirt", "tan", "slate", "bark"),
    }
    hat, brim, hair, cloth, stripe, pants, shoe = (C(n) for n in styles[kind])
    skin = C("skin")
    ink = C("ink")
    y0 = 3 if kind == "kid" else 0
    if facing == "down":
        rect(im, 4, 1 + y0, 8, 2, hat)
        rect(im, 2, 3 + y0, 12, 2, brim)
        rect(im, 5, 5 + y0, 6, 5, skin)
        if kind == "elder":
            rect(im, 4, 1, 8, 3, hair)
            pset(im, 8, 0, hair)
        pset(im, 6, 7 + y0, ink)
        pset(im, 9, 7 + y0, ink)
        rect(im, 7, 9 + y0, 2, 1, C("berry"))
        rect(im, 3, 10 + y0, 10, 7, cloth)
        rect(im, 3, 13 + y0, 10, 2, stripe)
        if kind == "hiker":
            rect(im, 11, 11 + y0, 3, 5, C("wood"))
    elif facing == "up":
        rect(im, 4, 1 + y0, 8, 2, hat)
        rect(im, 2, 3 + y0, 12, 2, brim)
        rect(im, 5, 5 + y0, 6, 5, hair)
        rect(im, 3, 10 + y0, 10, 7, cloth)
        rect(im, 3, 13 + y0, 10, 2, stripe)
        if kind == "hiker":
            rect(im, 2, 11 + y0, 4, 6, C("wood"))
    else:
        sign = 1 if facing == "right" else -1
        # draw facing left, mirror later if needed
        rect(im, 3, 1 + y0, 8, 2, hat)
        rect(im, 2, 3 + y0, 11, 2, brim)
        rect(im, 4, 5 + y0, 6, 5, skin)
        rect(im, 4, 5 + y0, 2, 4, hair)
        pset(im, 8, 7 + y0, ink)
        rect(im, 3, 10 + y0, 9, 7, cloth)
        rect(im, 3, 13 + y0, 9, 2, stripe)
        rect(im, 2, 12 + y0, 2, 3, skin)
    shift = 1 if frame else 0
    rect(im, 5, 17, 2, 4, pants)
    rect(im, 9, 17 + shift, 2, 4 - shift, pants)
    rect(im, 5, 21, 2, 2, shoe)
    rect(im, 9, 21 - shift, 2, 2, shoe)
    outline_sprite(im)
    if facing == "right":
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return im


def build_humans() -> None:
    kinds_player = [("down", 0), ("down", 1), ("up", 0), ("up", 1), ("left", 0), ("left", 1), ("right", 0), ("right", 1)]
    sheet = Image.new("RGBA", (16 * len(kinds_player), 24), (0, 0, 0, 0))
    for i, (facing, frame) in enumerate(kinds_player):
        sheet.paste(draw_human("player", facing, frame), (i * 16, 0))
    dest = ASSETS / "sprites"
    dest.mkdir(parents=True, exist_ok=True)
    sheet.save(dest / "player.png")

    npcs = ["elder", "kid", "ranger", "hiker"]
    facings = ["down", "up", "left", "right"]
    npc_sheet = Image.new("RGBA", (16 * len(npcs) * len(facings), 24), (0, 0, 0, 0))
    index = 0
    for kind in npcs:
        for facing in facings:
            npc_sheet.paste(draw_human(kind, facing, 0), (index * 16, 0))
            index += 1
    npc_sheet.save(dest / "npcs.png")


# --- font, sfx, icons ------------------------------------------------------

def build_font() -> None:
    glyphs = {}
    glyphs.update(parse_font8x8(FONT_H / "font8x8_basic.h", 0))
    glyphs.update(parse_font8x8(FONT_H / "font8x8_latin.h", 0xA0))
    # Keep a practical set: ASCII plus Latin-1 letters and punctuation we use.
    codes = [c for c in sorted(glyphs) if c >= 32]
    cols = 16
    rows = math.ceil(len(codes) / cols)
    img = Image.new("RGBA", (cols * 8, rows * 8), (0, 0, 0, 0))
    chars = []
    for i, code in enumerate(codes):
        x0 = (i % cols) * 8
        y0 = (i // cols) * 8
        bits = glyphs[code]
        for y, bits_row in enumerate(bits):
            for x in range(8):
                # font8x8 stores the leftmost pixel in the least significant bit.
                if bits_row & (1 << x):
                    img.putpixel((x0 + x, y0 + y), PALETTE["paper"])
        chars.append(
            f"char id={code} x={x0} y={y0} width=8 height=8 xoffset=0 yoffset=0 xadvance=8 page=0 chnl=15"
        )
    font_dir = ASSETS / "fonts"
    font_dir.mkdir(parents=True, exist_ok=True)
    img.save(font_dir / "creatures_font.png")
    fnt = "\n".join(
        [
            'info face="Creatures" size=8 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0 outline=0',
            f"common lineHeight=8 base=7 scaleW={img.width} scaleH={img.height} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4",
            'page id=0 file="creatures_font.png"',
            f"chars count={len(chars)}",
            *chars,
            "",
        ]
    )
    (font_dir / "creatures.fnt").write_text(fnt, encoding="utf-8")
    # Sanity: the letter A should have ink on the top rows.
    a = glyphs[ord("A")]
    if a[1] == 0:
        raise SystemExit("font glyph A looks empty; bit order or parser broke")


def tone(path: Path, notes: list[tuple[float, float]], volume: float = 0.18) -> None:
    sample_rate = 22050
    frames = bytearray()
    for freq, dur in notes:
        n = int(sample_rate * dur)
        for i in range(n):
            env = 1.0
            if i < 80:
                env = i / 80
            if i > n - 200:
                env = max(0.0, (n - i) / 200)
            t = i / sample_rate
            amp = volume * env * (1.0 if math.sin(2 * math.pi * freq * t) >= 0 else -1.0)
            frames += struct.pack("<h", int(amp * 32767))
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(sample_rate)
        handle.writeframes(frames)


def build_sfx() -> None:
    dest = ASSETS / "sfx"
    tone(dest / "confirm.wav", [(880, 0.05), (1180, 0.06)])
    tone(dest / "cancel.wav", [(440, 0.05), (220, 0.08)])
    tone(dest / "hit.wav", [(180, 0.04), (90, 0.06)])
    tone(dest / "super.wav", [(660, 0.05), (880, 0.05), (1320, 0.08)])
    tone(dest / "faint.wav", [(440, 0.08), (330, 0.08), (220, 0.12)])
    tone(dest / "catch.wav", [(523, 0.06), (659, 0.06), (784, 0.06), (1046, 0.12)])
    tone(dest / "level.wav", [(523, 0.07), (659, 0.07), (784, 0.1)])
    tone(dest / "heal.wav", [(494, 0.06), (587, 0.06), (740, 0.1)])
    tone(dest / "menu.wav", [(700, 0.04)])
    tone(dest / "evolve.wav", [(392, 0.08), (523, 0.08), (659, 0.08), (784, 0.14)])


def build_fx() -> None:
    leaf = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    blob(leaf, 4, 4, 3, 2, C("leaf"), C("ink"))
    pset(leaf, 4, 2, C("sprout"))
    fx = ASSETS / "fx"
    fx.mkdir(parents=True, exist_ok=True)
    leaf.save(fx / "leaf.png")
    glow = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    for y in range(64):
        for x in range(64):
            d = math.sqrt((x - 32) ** 2 + (y - 32) ** 2) / 32
            if d < 1:
                alpha = int((1 - d) * 90)
                glow.putpixel((x, y), (242, 179, 90, alpha))
    glow.save(fx / "glow.png")
    spark = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    rect(spark, 3, 0, 2, 8, C("spark"))
    rect(spark, 0, 3, 8, 2, C("paper"))
    spark.save(fx / "spark.png")


def build_icons() -> None:
    def icon(size: int) -> Image.Image:
        im = Image.new("RGBA", (size, size), C("deep"))
        m = size // 16
        # simple mosslet face
        blob(im, size // 2, int(size * 0.58), int(size * 0.32), int(size * 0.26), C("moss"), C("ink"))
        blob(im, size // 2, int(size * 0.48), int(size * 0.16), int(size * 0.14), C("cream"), C("ink"))
        gap = max(3, size // 14)
        eyes(im, size // 2, int(size * 0.48), gap, C("ink"))
        rect(im, size // 2 - m, int(size * 0.18), m * 2, int(size * 0.16), C("sprout"))
        blob(im, size // 2 - m * 3, int(size * 0.18), m * 2, m, C("leaf"), C("ink"))
        blob(im, size // 2 + m * 3, int(size * 0.16), m * 2, m, C("leaf"), C("ink"))
        return im

    icon(128).save(ROOT / "icon.png")
    (ASSETS / "ui").mkdir(parents=True, exist_ok=True)
    icon(192).save(ASSETS / "ui" / "icon_192.png")
    boot = Image.new("RGBA", (480, 270), C("deep"))
    draw = ImageDraw.Draw(boot)
    # decorative band
    for x in range(0, 480, 8):
        rect(boot, x, 200, 4, 8, C("moss"))
    face = icon(96)
    boot.paste(face, (192, 48), face)
    boot.save(ASSETS / "ui" / "boot.png")
    _ = draw


# --- maps ------------------------------------------------------------------

def blank(w: int, h: int, fill: str) -> list[list[str]]:
    return [[fill for _ in range(w)] for _ in range(h)]


def stamp(grid, x, y, w, h, ch, border=True) -> None:
    height = len(grid)
    width = len(grid[0])
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if border and (xx <= 0 or yy <= 0 or xx >= width - 1 or yy >= height - 1):
                continue
            if 0 <= yy < height and 0 <= xx < width:
                grid[yy][xx] = ch


def house(grid, x, y, w=8, h=5) -> tuple[int, int]:
    stamp(grid, x, y, w, 2, "R")
    stamp(grid, x, y + 2, w, h - 2, "W")
    door_x = x + w // 2
    door_y = y + h - 1
    grid[door_y][door_x] = "D"
    return door_x, door_y


def build_maps() -> dict:
    # Dawn Town
    W, H = 42, 28
    g = blank(W, H, "#")
    stamp(g, 1, 1, W - 2, H - 2, ",")
    door_l = house(g, 4, 3)
    door_r = house(g, 30, 3)
    stamp(g, 18, 11, 5, 5, "F")
    stamp(g, 19, 12, 3, 3, "H")
    # South gap so the spring can actually be walked into.
    g[15][20] = "."
    # paths
    stamp(g, 7, 9, 1, 17, ".")
    stamp(g, 7, 16, 14, 1, ".")
    stamp(g, 18, 16, 4, 11, ".")
    stamp(g, 8, 9, 14, 1, ".")
    stamp(g, 4, 17, 5, 2, "f")
    stamp(g, 32, 17, 5, 2, "f")
    # south gate
    for x in range(19, 23):
        g[H - 1][x] = "+"
        g[H - 2][x] = "."
    g[24][18] = "S"
    town_rows = ["".join(row) for row in g]

    # Alba Path
    RW, RH = 42, 52
    r = blank(RW, RH, "#")
    stamp(r, 1, 1, RW - 2, RH - 2, "~")
    roads = [
        (19, 1, 4, 12),
        (12, 10, 11, 4),
        (12, 10, 4, 16),
        (12, 22, 16, 4),
        (24, 22, 4, 14),
        (19, 32, 9, 4),
        (19, 32, 4, 14),
    ]
    for x, y, w, h in roads:
        stamp(r, x, y, w, h, ".")
    stamp(r, 3, 18, 7, 4, "w")
    stamp(r, 30, 6, 4, 3, "f")
    for x in range(19, 23):
        r[0][x] = "+"
    # fog wall
    stamp(r, 1, 46, RW - 2, 5, "c", border=False)
    for x in range(0, RW):
        r[0][x] = "#" if x < 19 or x > 22 else "+"
        r[RH - 1][x] = "#"
    r[45][23] = "S"
    r[3][23] = "S"
    route_rows = ["".join(row) for row in r]

    town = {
        "id": "dawn_town",
        "name_en": "Dawn Town",
        "name_es": "Pueblo Alba",
        "width": W,
        "height": H,
        "rows": town_rows,
        "spawn": {"x": door_l[0], "y": door_l[1] + 2, "facing": "up"},
        "heal_return": {"x": 20, "y": 16, "facing": "up"},
        "warps": [
            {"x": x, "y": H - 1, "map": "route_1", "tx": x, "ty": 2, "facing": "down"}
            for x in range(19, 23)
        ],
        "signs": [{"x": 18, "y": 24, "lines": ["dlg.sign.town"]}],
        "npcs": [
            {
                "id": "elder",
                "name_en": "Alma",
                "name_es": "Alma",
                "sprite": 0,
                "x": door_l[0],
                "y": door_l[1] + 1,
                "facing": "down",
                "lines": ["dlg.elder.1", "dlg.elder.2", "dlg.elder.3"],
            },
            {
                "id": "kid",
                "name_en": "Nico",
                "name_es": "Nico",
                "sprite": 1,
                "x": 26,
                "y": 14,
                "facing": "left",
                "lines": ["dlg.kid.1", "dlg.kid.2"],
            },
            {
                "id": "gardener",
                "name_en": "Lila",
                "name_es": "Lila",
                "sprite": 1,
                "x": 6,
                "y": 20,
                "facing": "up",
                "lines": ["dlg.gardener.1"],
            },
        ],
        "encounter": None,
    }
    route = {
        "id": "route_1",
        "name_en": "Alba Path",
        "name_es": "Camino del Alba",
        "width": RW,
        "height": RH,
        "rows": route_rows,
        "spawn": {"x": 20, "y": 2, "facing": "down"},
        "warps": [
            {"x": x, "y": 0, "map": "dawn_town", "tx": x, "ty": H - 3, "facing": "up"}
            for x in range(19, 23)
        ],
        "signs": [
            {"x": 23, "y": 3, "lines": ["dlg.sign.route"]},
            {"x": 23, "y": 45, "lines": ["dlg.sign.fog"]},
        ],
        "npcs": [
            {
                "id": "sol",
                "name_en": "Sol",
                "name_es": "Sol",
                "sprite": 2,
                "x": 20,
                "y": 6,
                "facing": "down",
                "script": "give_lurepods",
                "lines": ["dlg.sol.1"],
            },
            {
                "id": "hiker",
                "name_en": "Teo",
                "name_es": "Teo",
                "sprite": 3,
                "x": 13,
                "y": 16,
                "facing": "down",
                "lines": ["dlg.hiker.1"],
            },
        ],
        "encounter": {
            "rate": 0.22,
            "table": [
                {"species": "eyegrub", "min": 2, "max": 4, "weight": 40},
                {"species": "cavylet", "min": 2, "max": 4, "weight": 28},
                {"species": "mockling", "min": 3, "max": 5, "weight": 18},
                {"species": "embossum", "min": 3, "max": 4, "weight": 10},
                {"species": "owlcoon", "min": 5, "max": 6, "weight": 4},
            ],
        },
    }
    # The right-hand house door is scenery; keep the variable so a future
    # interior warp has an obvious anchor.
    _ = door_r
    return {"dawn_town": town, "route_1": route}


def validate_maps(maps: dict, ids: set[str]) -> None:
    solid = set("#wRWD=cSF")
    for map_id, mp in maps.items():
        if len(mp["rows"]) != mp["height"]:
            raise SystemExit(f"{map_id} height mismatch")
        for row in mp["rows"]:
            if len(row) != mp["width"]:
                raise SystemExit(f"{map_id} row width {len(row)} != {mp['width']}")
        for key in ("spawn",):
            s = mp[key]
            ch = mp["rows"][s["y"]][s["x"]]
            if ch in solid:
                raise SystemExit(f"{map_id} {key} on solid {ch} at {s}")
        if "heal_return" in mp:
            s = mp["heal_return"]
            ch = mp["rows"][s["y"]][s["x"]]
            if ch in solid:
                raise SystemExit(f"{map_id} heal_return on solid {ch}")
        for npc in mp["npcs"]:
            ch = mp["rows"][npc["y"]][npc["x"]]
            if ch in solid:
                raise SystemExit(f"npc {npc['id']} on solid {ch}")
        for warp in mp["warps"]:
            ch = mp["rows"][warp["y"]][warp["x"]]
            if ch != "+":
                raise SystemExit(f"warp tile is {ch} not +")
            dest = maps[warp["map"]]
            dch = dest["rows"][warp["ty"]][warp["tx"]]
            if dch in solid or dch == "+":
                raise SystemExit(f"warp from {map_id} lands on {dch}")
        enc = mp.get("encounter")
        if enc:
            for row in enc["table"]:
                if row["species"] not in ids:
                    raise SystemExit(f"unknown encounter {row['species']}")
    preview = ROOT / "tools" / "maps"
    preview.mkdir(parents=True, exist_ok=True)
    for map_id, mp in maps.items():
        (preview / f"{map_id}.txt").write_text("\n".join(mp["rows"]) + "\n", encoding="utf-8")


def main() -> None:
    creatures, chart = load_roster()
    attach_designs(creatures)
    es_to_id = {c["name_es"]: c["id"] for c in creatures}
    for c in creatures:
        c["evolution"] = parse_evolution(c["evo_text"], es_to_id)
    assign_stage_and_stats(creatures)
    for c in creatures:
        c["shape"] = shape_for(c)
        c["learnset"] = learnset_for(c["types"])
        c.pop("evo_text", None)

    ids = [c["id"] for c in creatures]
    if len(ids) != len(set(ids)):
        raise SystemExit("duplicate creature ids")
    for c in creatures:
        into = c["evolution"]["into"]
        if into and into not in ids:
            raise SystemExit(f"{c['id']} evolves into unknown {into}")

    moves = build_moves()
    move_ids = {m["id"] for m in moves}
    for c in creatures:
        for row in c["learnset"]:
            if row["move"] not in move_ids:
                raise SystemExit(f"missing move {row['move']}")

    public = []
    for c in creatures:
        public.append(
            {
                "number": c["number"],
                "id": c["id"],
                "name_en": c["name_en"],
                "name_es": c["name_es"],
                "types": c["types"],
                "stats": c["stats"],
                "stage": c["stage"],
                "catch_rate": c["catch_rate"],
                "xp_yield": c["xp_yield"],
                "rarity": c["rarity"],
                "evolution": c["evolution"],
                "learnset": c["learnset"],
                "shape": c["shape"],
                "family": c["family"],
                "base": c["base"],
                "where": c["where"],
                "design_en": c["design_en"],
                "design_es": c["design_es"],
                "concept_art": c["concept_art"],
            }
        )

    write_json(DATA / "creatures.json", {"version": 1, "creatures": public})
    write_json(DATA / "moves.json", {"version": 1, "moves": moves})
    write_json(
        DATA / "types.json",
        {
            "version": 1,
            "ids": list(TYPE_EN.values()),
            "names_en": {t: t for t in TYPE_EN.values()},
            "names_es": {t: TYPE_ES[t] for t in TYPE_EN.values()},
            "chart": chart,
        },
    )
    write_json(DATA / "items.json", {"version": 1, "items": build_items()})
    write_json(
        DATA / "slice.json",
        {
            "version": 1,
            "starter_level": 5,
            "starter_evo_level": 6,
            "starters": ["mosslet", "xolspark", "capybub"],
            "xp_multiplier": 3,
            "tonic_heal": 20,
            "start_bag": {"lurepod": 5, "tonic": 2},
            "sol_gift": 3,
        },
    )
    write_json(
        DATA / "palette.json",
        {"version": 1, "colors": {k: "#{:02x}{:02x}{:02x}".format(*v[:3]) for k, v in PALETTE.items()}},
    )
    maps = build_maps()
    validate_maps(maps, set(ids))
    for map_id, mp in maps.items():
        write_json(DATA / "maps" / f"{map_id}.json", mp)

    build_tileset()
    build_battle_sprites(creatures)
    build_humans()
    build_font()
    build_sfx()
    build_fx()
    build_icons()
    print(f"generated {len(public)} creatures, {len(moves)} moves, maps: {', '.join(maps)}")


if __name__ == "__main__":
    main()
