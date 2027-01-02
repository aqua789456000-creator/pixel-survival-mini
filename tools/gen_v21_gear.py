#!/usr/bin/env python3
"""Generate 25 crisp Endesga-32 16x16 true-pixel icons for v2.1 Gear & Evolution expansion:
- 11 New Weapons (transitional + 3 endgame evolution chains)
- 3 New Body Armors (beetle_mail, iron_armor, titan_armor)
- 2 New Shields (bone_buckler, aegis_shield)
- 3 New Helmets (slime_cap, iron_helmet, dragon_crown)
- 6 New Rings (copper_band, ruby_ring, phoenix_ring, venom_ring, shadow_ring, chaos_ring)
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "sprites"

# Endesga-32 palette
P: dict[str, tuple[int, int, int, int]] = {
    ".": (0, 0, 0, 0),
    "K": (24, 20, 37, 255),      # dark outline
    "N": (38, 43, 68, 255),      # deep navy
    "S": (58, 68, 102, 255),     # steel shadow
    "M": (90, 105, 136, 255),    # mid steel
    "L": (139, 155, 180, 255),   # light steel
    "W": (192, 203, 220, 255),   # silver white
    "H": (255, 255, 255, 255),   # pure highlight
    "B": (115, 62, 57, 255),     # dark wood/bronze
    "O": (184, 111, 80, 255),    # copper/wood mid
    "E": (234, 212, 170, 255),   # bone/cream
    "D": (162, 38, 51, 255),     # dark crimson
    "R": (228, 59, 68, 255),     # bright red
    "F": (247, 118, 34, 255),    # flame orange
    "G": (254, 174, 52, 255),    # gold
    "Y": (254, 231, 97, 255),    # bright yellow
    "g": (38, 92, 66, 255),      # dark green
    "V": (56, 183, 100, 255),    # mid green
    "v": (99, 199, 77, 255),     # lime venom
    "c": (18, 78, 137, 255),     # deep blue
    "C": (0, 153, 219, 255),     # sky blue
    "A": (44, 232, 245, 255),    # cyan glow
    "T": (115, 239, 247, 255),   # pale cyan
    "P": (104, 56, 108, 255),    # dark purple
    "p": (181, 80, 136, 255),    # magenta
    "Q": (246, 117, 122, 255),   # salmon/ruby glow
}


def save_icon(name: str, rows: list[str]) -> None:
    assert len(rows) == 16, f"{name}: expected 16 rows, got {len(rows)}"
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        assert len(row) == 16, f"{name} row {y}: expected 16 cols, got {len(row)}"
        for x, ch in enumerate(row):
            px[x, y] = P[ch]
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    img.save(OUT_DIR / name)


ICONS: dict[str, list[str]] = {
    # === TRANSITIONAL WEAPONS (4) ===
    "icon_bone_club.png": [
        "................",
        ".........KKK....",
        "........KEHEK...",
        ".......KEEEEK...",
        ".......KWEWKK...",
        "......KKEEEK....",
        ".....KWEWEK.....",
        ".....KEEEK......",
        "....KWEWK.......",
        "....KOBK........",
        "...KOBK.........",
        "..KOBK..........",
        "..KBBK..........",
        ".KEEK...........",
        ".KKK............",
        "................",
    ],
    "icon_beetle_axe.png": [
        "................",
        ".......KKKK.....",
        "......KGGGGK....",
        ".....KGOOOGGK...",
        "....KGOOBBOOGK..",
        "....KGOBKBOOGK..",
        "....KGGK.KKGGK..",
        ".....KKK..KKK...",
        "......KOBK......",
        ".....KOBK.......",
        "....KOBK........",
        "...KOBK.........",
        "..KOBK..........",
        "..KBBK..........",
        "..KKK...........",
        "................",
    ],
    "icon_iron_claymore.png": [
        ".............KK.",
        "............KHWK",
        "...........KHWLK",
        "..........KHWLMK",
        ".........KHWLMK.",
        "........KHWLMK..",
        ".......KHWLMK...",
        "......KHWLMK....",
        ".....KHWLMK.....",
        "..KKKHWLMK......",
        "..KLLWWLK.......",
        "...KKBOKK.......",
        "...KOBKLLK......",
        "..KOBK..KK......",
        ".KGGK...........",
        ".KKK............",
    ],
    "icon_shadow_dagger.png": [
        "................",
        ".............KK.",
        "............KPK.",
        "...........KPpK.",
        "..........KPNpK.",
        ".........KPNPK..",
        "........KPNPK...",
        ".......KPNPK....",
        "......KPNPK.....",
        "....KKpNPK......",
        "....KPPPK.......",
        "....KKNKK.......",
        "...KNSK.........",
        "..KApK..........",
        "..KKK...........",
        "................",
    ],

    # === WEAPON EVO LINE 1: Gradius -> Silver Blade -> Dragon Slayer -> Master Sword ===
    "icon_silver_blade.png": [
        ".............KK.",
        "............KHTK",
        "...........KHTWK",
        "..........KHTWAK",
        ".........KHTWAK.",
        "........KHTWAK..",
        ".......KHTWAK...",
        "......KHTWAK....",
        ".....KHTWAK.....",
        "...KKHTWAK......",
        "...KCCWCK.......",
        "....KBCK........",
        "...KOBK.........",
        "..KTAK..........",
        "..KKK...........",
        "................",
    ],
    "icon_dragon_slayer.png": [
        "............KKK.",
        "...........KHYFK",
        "..........KHYFRK",
        ".........KHYFRDK",
        "........KHYFRDK.",
        ".......KHYFRDK..",
        "......KHYFRDK...",
        ".....KHYFRDK....",
        "..KKKHYFRDK.....",
        "..KGGYFGKK......",
        "...KGGFRK.......",
        "...KDKGGK.......",
        "..KRDK..........",
        ".KGYK...........",
        ".KKK............",
        "................",
    ],
    "icon_master_sword.png": [
        "............KKK.",
        "...........KHTAK",
        "..........KHTACK",
        ".........KHYTACK",
        "........KHYTACK.",
        ".......KHYTACK..",
        "......KHYTACK...",
        ".....KHYTACK....",
        ".KKKKHYTACK.....",
        ".KGGYAAYGGK.....",
        "..KKGYAGKK......",
        "...KCCGK........",
        "..KCAC..........",
        ".KGYGK..........",
        ".KKKK...........",
        "................",
    ],

    # === WEAPON EVO LINE 2: Venom Blade -> Plague Fang -> Abyss Scythe ===
    "icon_plague_fang.png": [
        "............KKK.",
        "...........KvHVK",
        "..........KvvVgK",
        ".........KPvVgK.",
        "........KvvVgK..",
        ".......KPvVgK...",
        "......KvvVgK....",
        ".....KPvVgK.....",
        "...KKvvVgK......",
        "...KppvPK.......",
        "....KPgK........",
        "...KPNK.........",
        "..KvvK..........",
        "..KKK...........",
        "................",
        "................",
    ],
    "icon_abyss_scythe.png": [
        ".....KKKKKKKK...",
        "...KKvvHHvvPPK..",
        "..KvHHvvvvPPpPK.",
        ".KvHvvKKKKPppK..",
        ".KvvK.....KPK...",
        "..KK.....KPNK...",
        "........KPvK....",
        ".......KPNK.....",
        "......KPvK......",
        ".....KPNK.......",
        "....KPvK........",
        "...KPNK.........",
        "..KPPK..........",
        ".KvvK...........",
        ".KKK............",
        "................",
    ],

    # === WEAPON EVO LINE 3: Ember Blade -> Flame Greatsword -> Solar Calamity ===
    "icon_ember_blade.png": [
        "................",
        "............KKK.",
        "...........KHYFK",
        "..........KHYFRK",
        ".........KHFYRK.",
        "........KHFRK...",
        ".......KFFRK....",
        "......KFFRK.....",
        "....KKFFRK......",
        "....KGGFK.......",
        "....KBBK........",
        "...KOBK.........",
        "..KRFK..........",
        "..KKK...........",
        "................",
        "................",
    ],
    "icon_solar_calamity.png": [
        "...........KKKK.",
        "..........KHHYFK",
        ".........KHHYFRK",
        "........KHHYFRDK",
        ".......KHHYFRDK.",
        "......KHHYFRDK..",
        ".....KHHYFRDK...",
        ".KKKKHHYFRDK....",
        ".KYYYFFFYGGK....",
        "..KKGYYFGKK.....",
        "...KGRYGK.......",
        "..KFRDK.........",
        ".KYYYK..........",
        ".KGGK...........",
        "..KK............",
        "................",
    ],

    # === BODY ARMORS (3) ===
    "icon_beetle_mail.png": [
        "................",
        "...KKK....KKK...",
        "..KGGGK..KGGGK..",
        ".KGOGGGKKGGGOGK.",
        ".KGOOGGGGGGOOGK.",
        ".KBBOGGYYGGOBBK.",
        "..KKOGGGGGOGKK..",
        "...KGOOGGOGK....",
        "...KGOBBBOGK....",
        "...KGGOOOGGK....",
        "...KGOOGGOGK....",
        "...KBBGGGOBK....",
        "....KBBBBBK.....",
        ".....KKKKK......",
        "................",
        "................",
    ],
    "icon_iron_armor.png": [
        "................",
        "..KKKK....KKKK..",
        ".KWWLLK..KLLWWK.",
        ".KWLLLMKKMLLLWK.",
        ".KWLMMWWWWMMWLK.",
        ".KSMLMWWWWMMLSK.",
        "..KKMMWWWWMMKK..",
        "...KMLWWWWLMK...",
        "...KSMWWWWMSK...",
        "...KMLGGGGMLK...",
        "...KMLWWWWLMK...",
        "...KSMLLLLMSK...",
        "....KSSSSSSK....",
        ".....KKKKKK.....",
        "................",
        "................",
    ],
    "icon_titan_armor.png": [
        "..KKKK....KKKK..",
        ".KYYGGK..KGGYYK.",
        ".KGYNNKKKKNNGYK.",
        ".KGNNSAAASNNGGK.",
        ".KGNSSATTSSNGGK.",
        ".KGNNSAAASNNGGK.",
        "..KKNNSGGSNNKK..",
        "...KGNNGGNNGK...",
        "...KGYGGGGYGK...",
        "...KGNNPPNNGK...",
        "...KGNNAANNGK...",
        "...KGGNSSNNGK...",
        "....KGGGGGGK....",
        ".....KKKKKK.....",
        "................",
        "................",
    ],

    # === SHIELDS (2) ===
    "icon_bone_buckler.png": [
        "................",
        ".....KKKKKK.....",
        "...KKEEEEEEKK...",
        "..KEHHOOOOHHEK..",
        ".KEHOOBBBBOOHEK.",
        ".KEOBBEEEEBBOK..",
        ".KEOBEEHHEEBOK..",
        ".KEOBEEEEEEBOK..",
        ".KEOBBEEEEBBOK..",
        ".KEHOOBBBBOOHEK.",
        "..KEHHOOOOHHEK..",
        "...KKEEEEEEKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
    ],
    "icon_aegis_shield.png": [
        "....KKKKKKKK....",
        "..KKGGYYYYGGKK..",
        ".KGYNNPPPPNNGYK.",
        ".KGNPPAAAAPPNGK.",
        ".KGNPATTTTAPNGK.",
        ".KGNPAAHHAPNGK..",
        ".KGNPATTTTAPNGK.",
        ".KGNPPAAAAPPNGK.",
        "..KGYNPPPNNYGK..",
        "..KGYNNPPNNGYK..",
        "...KGYNNNNGYK...",
        "....KGGYYGGK....",
        ".....KKGGKK.....",
        ".......KK.......",
        "................",
        "................",
    ],

    # === HELMETS (3) ===
    "icon_slime_cap.png": [
        "................",
        "................",
        ".....KKKKKK.....",
        "...KKvvHHvvKK...",
        "..KvvHHvvvvvvK..",
        ".KvvHvvvvvvvVVK.",
        ".KvvvvvvvvvvVVK.",
        ".KvvKvvvKvvvVVK.",
        ".KVvvvvvvvvVVVK.",
        ".KVVggggggggVVK.",
        "..KKggggggggKK..",
        "....KKKKKKKK....",
        "................",
        "................",
        "................",
        "................",
    ],
    "icon_iron_helmet.png": [
        "................",
        "......KKKK......",
        "....KKWWHWKK....",
        "...KWWHWWLLWK...",
        "..KWWHWWLLMMWK..",
        "..KWWLLLLMMMWK..",
        "..KWLMMGGMMMWK..",
        "..KWLKKKKKKMWK..",
        "..KWLK....KMWK..",
        "..KSMK....KSMK..",
        "..KSSK....KSSK..",
        "...KK......KK...",
        "................",
        "................",
        "................",
        "................",
    ],
    "icon_dragon_crown.png": [
        "................",
        "..KK...KK...KK..",
        ".KYYK.KYYK.KYYK.",
        ".KGYKKGYYGK.GYK.",
        ".KGYYGGYYGGYYGK.",
        ".KGRRGGGGGGGRRK.",
        ".KGRFFGHHGFFRGK.",
        ".KGRRFGYYGFRRGK.",
        ".KGGKKKKKKKKGGK.",
        ".KGYK......KYGK.",
        "..KK........KK..",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],

    # === RINGS (6) ===
    "icon_copper_band.png": [
        "................",
        "................",
        "................",
        ".....KKKKKK.....",
        "...KKOOEEOOKK...",
        "..KOOEKKKKBOOK..",
        "..KOBK....KBOK..",
        "..KOBK....KBOK..",
        "..KOBK....KBOK..",
        "..KOBK....KBOK..",
        "..KBBK....KBBK..",
        "...KKBBBBBBKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
    ],
    "icon_ruby_ring.png": [
        "................",
        "......KKKK......",
        ".....KRQHRK.....",
        "....KRRRRRRK....",
        "....KDRRRRDK....",
        "...KKLLWWLLKK...",
        "..KLLWKKKKMLLK..",
        "..KLMK....KMLK..",
        "..KLMK....KMLK..",
        "..KLMK....KMLK..",
        "..KSMK....KMSK..",
        "...KKSSSSSSKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
    ],
    "icon_phoenix_ring.png": [
        ".....KK..KK.....",
        "....KFYKKYFK....",
        "....KFYHHYFK....",
        "...KFFYHHYFFK...",
        "...KDRFYYFRDK...",
        "...KKGGYYGGKK...",
        "..KGGYKKKKOGGK..",
        "..KGOK....KOGK..",
        "..KGOK....KOGK..",
        "..KGBK....KBGK..",
        "..KBBK....KBBK..",
        "...KKGGGGGGKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
    ],
    "icon_venom_ring.png": [
        "................",
        "......KKKK......",
        ".....KvHvvK.....",
        "....KvvVVvvK....",
        "....KgVVVVgK....",
        "...KKOOEEOOKK...",
        "..KOOBKKKKBOOK..",
        "..KOBK....KBOK..",
        "..KOBK....KBOK..",
        "..KOBK....KBOK..",
        "..KBBK....KBBK..",
        "...KKBBBBBBKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
    ],
    "icon_shadow_ring.png": [
        "................",
        "......KKKK......",
        ".....KpHppK.....",
        "....KppPPppK....",
        "....KPPNNPPK....",
        "...KKNNSSNNKK...",
        "..KNSNKKKKNSNK..",
        "..KNNK....KNNK..",
        "..KNNK....KNNK..",
        "..KNNK....KNNK..",
        "..KNNK....KNNK..",
        "...KKNNNNNNKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
    ],
    "icon_chaos_ring.png": [
        ".....KK..KK.....",
        "....KppKKppK....",
        "....KpAHHApK....",
        "...KppAHHAppK...",
        "...KPPpAApPPK...",
        "...KKGGYYGGKK...",
        "..KGPNKKKKNPGK..",
        "..KGNK....KNGK..",
        "..KGNK....KNGK..",
        "..KGNK....KNGK..",
        "..KPPK....KPPK..",
        "...KKGGPPGGKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
    ],
}


def main() -> None:
    assert len(ICONS) == 25, f"Expected 25 icons, got {len(ICONS)}"
    for fname, grid in ICONS.items():
        save_icon(fname, grid)
    print(f"Generated {len(ICONS)} crisp 16x16 Endesga-32 icons in {OUT_DIR}")


if __name__ == "__main__":
    main()
