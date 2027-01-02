#!/usr/bin/env python3
"""Generate 8 authentic Pixel Survival Game 2 hero sprite sheets (128x32, 4 frames each)
and new multi-layer map tiles / props / hazards in pure Endesga-32 pixel art."""

from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "sprites"
OUT.mkdir(parents=True, exist_ok=True)

OUTLINE = (24, 20, 37, 255)
TRANSPARENT = (0, 0, 0, 0)


def px(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def rect(img: Image.Image, x0: int, y0: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
    for yy in range(y0, y0 + h):
        for xx in range(x0, x0 + w):
            px(img, xx, yy, col)


def outline_box(img: Image.Image, x0: int, y0: int, w: int, h: int, fill: tuple[int, int, int, int], edge: tuple[int, int, int, int] = OUTLINE) -> None:
    rect(img, x0, y0, w, h, edge)
    if w > 2 and h > 2:
        rect(img, x0 + 1, y0 + 1, w - 2, h - 2, fill)


def draw_hero_sheet(
    filename: str,
    skin: tuple[int, int, int, int],
    skin_hi: tuple[int, int, int, int],
    hair: tuple[int, int, int, int],
    top: tuple[int, int, int, int],
    top_hi: tuple[int, int, int, int],
    pants: tuple[int, int, int, int],
    accent: tuple[int, int, int, int],
    eye_col: tuple[int, int, int, int] = OUTLINE,
    style: str = "suit",
) -> None:
    img = Image.new("RGBA", (128, 32), TRANSPARENT)
    # 4 frames: 0=idle, 1=walkA, 2=walkB, 3=jump/action
    for f in range(4):
        ox = f * 32
        bob = 0 if f in (0, 2) else (-1 if f == 1 else -2)
        left_leg_dx = 0 if f == 0 else (-2 if f == 1 else (2 if f == 2 else -1))
        right_leg_dx = 0 if f == 0 else (2 if f == 1 else (-2 if f == 2 else 2))

        # Legs & boots
        outline_box(img, ox + 11 + left_leg_dx, 24 + bob, 4, 7, pants)
        outline_box(img, ox + 17 + right_leg_dx, 24 + bob, 4, 7, pants)
        rect(img, ox + 11 + left_leg_dx, 29 + bob, 4, 2, OUTLINE)
        rect(img, ox + 17 + right_leg_dx, 29 + bob, 4, 2, OUTLINE)

        # Cape for dark_knight / ninja scarf
        if style == "dark_knight":
            outline_box(img, ox + 6, 15 + bob, 5, 11, (90, 38, 94, 255))
        elif style == "ninja":
            # Flowing red shinobi scarf behind head
            scarf_dy = 0 if f % 2 == 0 else 1
            outline_box(img, ox + 4, 11 + bob + scarf_dy, 6, 3, accent)
            outline_box(img, ox + 3, 13 + bob + scarf_dy, 4, 3, accent)

        # Torso
        outline_box(img, ox + 10, 15 + bob, 12, 10, top)
        rect(img, ox + 12, 16 + bob, 8, 2, top_hi)

        # Style-specific torso details
        if style == "suit":
            rect(img, ox + 14, 16 + bob, 4, 3, (240, 246, 255, 255))
            rect(img, ox + 15, 17 + bob, 2, 6, accent)  # red tie
        elif style == "nurse":
            rect(img, ox + 15, 17 + bob, 2, 6, accent)
            rect(img, ox + 13, 19 + bob, 6, 2, accent)  # red cross
        elif style == "cavemun":
            # Leopard spots on pelt tunic
            for sx, sy in [(12, 18), (16, 17), (18, 21), (13, 22)]:
                px(img, ox + sx, sy + bob, accent)
                px(img, ox + sx + 1, sy + bob, accent)
        elif style == "backstreet":
            # Hoodie stripe + pocket
            rect(img, ox + 11, 20 + bob, 10, 2, accent)
            rect(img, ox + 15, 16 + bob, 2, 4, (240, 246, 255, 255))
        elif style == "pirate":
            # Gold buttons & belt
            rect(img, ox + 11, 21 + bob, 10, 2, OUTLINE)
            rect(img, ox + 15, 21 + bob, 2, 2, accent)
            px(img, ox + 14, 18 + bob, accent)
            px(img, ox + 17, 18 + bob, accent)
        elif style == "soldier":
            # Tactical straps & chest ammo pouch
            rect(img, ox + 11, 18 + bob, 10, 2, accent)
            rect(img, ox + 12, 21 + bob, 3, 2, (115, 62, 57, 255))
            rect(img, ox + 17, 21 + bob, 3, 2, (115, 62, 57, 255))
        elif style == "dark_knight":
            # Silver rib plate & glowing core
            rect(img, ox + 13, 17 + bob, 6, 6, (90, 105, 136, 255))
            rect(img, ox + 15, 19 + bob, 2, 2, accent)
        elif style == "ninja":
            # Crossed sash
            for k in range(6):
                px(img, ox + 12 + k, 16 + k + bob, accent)
                px(img, ox + 18 - k, 16 + k + bob, (58, 68, 102, 255))

        # Arms
        arm_dy = -1 if f == 3 else (1 if f == 1 else 0)
        outline_box(img, ox + 8, 16 + bob + arm_dy, 3, 7, top)
        outline_box(img, ox + 21, 16 + bob - arm_dy, 3, 7, top)
        rect(img, ox + 9, 21 + bob + arm_dy, 1, 2, skin)
        rect(img, ox + 22, 21 + bob - arm_dy, 1, 2, skin)

        # Head (chunky cute Pixel Survival 2 proportions!)
        outline_box(img, ox + 9, 5 + bob, 14, 11, skin)
        rect(img, ox + 10, 6 + bob, 12, 2, skin_hi)

        # Hair / Helm / Hat per hero
        if style == "suit":
            outline_box(img, ox + 9, 3 + bob, 14, 5, hair)
            rect(img, ox + 10, 6 + bob, 3, 3, hair)
        elif style == "nurse":
            outline_box(img, ox + 9, 4 + bob, 14, 4, hair)
            outline_box(img, ox + 11, 1 + bob, 10, 4, (245, 250, 255, 255))
            rect(img, ox + 15, 2 + bob, 2, 2, accent)
        elif style == "cavemun":
            outline_box(img, ox + 8, 3 + bob, 16, 6, hair)
            rect(img, ox + 9, 8 + bob, 3, 4, hair)
            rect(img, ox + 12, 13 + bob, 8, 2, hair)  # beard!
        elif style == "backstreet":
            outline_box(img, ox + 9, 3 + bob, 14, 5, accent)  # red cap
            outline_box(img, ox + 6, 6 + bob, 5, 2, accent)   # backwards brim!
            rect(img, ox + 10, 7 + bob, 12, 2, hair)
        elif style == "pirate":
            outline_box(img, ox + 7, 2 + bob, 18, 5, (38, 43, 68, 255))
            rect(img, ox + 15, 3 + bob, 2, 2, (255, 255, 255, 255))  # skull badge
            rect(img, ox + 9, 7 + bob, 14, 1, accent)
        elif style == "soldier":
            outline_box(img, ox + 8, 3 + bob, 16, 6, hair)
            rect(img, ox + 11, 7 + bob, 10, 2, (44, 232, 245, 255))  # tactical visor
        elif style == "dark_knight":
            outline_box(img, ox + 8, 4 + bob, 16, 12, hair)  # full dark visor helm
            rect(img, ox + 10, 9 + bob, 12, 3, OUTLINE)      # face slit
            # Horned crest
            outline_box(img, ox + 7, 1 + bob, 4, 4, (192, 203, 220, 255))
            outline_box(img, ox + 21, 1 + bob, 4, 4, (192, 203, 220, 255))
        elif style == "ninja":
            outline_box(img, ox + 9, 4 + bob, 14, 12, hair)  # full shinobi mask
            rect(img, ox + 10, 9 + bob, 12, 3, skin)         # eye window
            rect(img, ox + 9, 6 + bob, 14, 2, accent)        # red headband

        # Eyes (facing right)
        if style == "pirate":
            # Left eyepatch, right normal eye
            rect(img, ox + 12, 9 + bob, 3, 3, OUTLINE)
            rect(img, ox + 18, 10 + bob, 2, 2, eye_col)
        elif style == "dark_knight":
            rect(img, ox + 13, 10 + bob, 2, 2, accent)
            rect(img, ox + 18, 10 + bob, 2, 2, accent)
        elif style == "ninja":
            rect(img, ox + 13, 10 + bob, 2, 2, eye_col)
            rect(img, ox + 18, 10 + bob, 2, 2, eye_col)
        else:
            rect(img, ox + 13, 10 + bob, 2, 2, eye_col)
            rect(img, ox + 18, 10 + bob, 2, 2, eye_col)
            if style == "nurse":
                px(img, ox + 12, 12 + bob, (255, 119, 168, 255))
                px(img, ox + 20, 12 + bob, (255, 119, 168, 255))

    img.save(OUT / filename)


def make_map_tiles_and_props() -> None:
    # 1) tile_cave_stone.png (16x16)
    img = Image.new("RGBA", (16, 16), (48, 52, 74, 255))
    rect(img, 0, 0, 16, 3, (90, 105, 136, 255))
    rect(img, 0, 3, 16, 1, OUTLINE)
    for bx, by, bw, bh in [(1, 5, 6, 4), (8, 5, 7, 4), (0, 10, 4, 5), (5, 10, 7, 5), (13, 10, 3, 5)]:
        outline_box(img, bx, by, bw, bh, (64, 72, 99, 255), (34, 36, 54, 255))
    img.save(OUT / "tile_cave_stone.png")

    # 2) tile_cave_bg.png (16x16)
    img = Image.new("RGBA", (16, 16), (26, 22, 40, 255))
    for bx, by in [(2, 2), (10, 3), (5, 9), (12, 11)]:
        rect(img, bx, by, 4, 3, (36, 31, 54, 255))
    img.save(OUT / "tile_cave_bg.png")

    # 3) tile_bridge_wood.png (16x16)
    img = Image.new("RGBA", (16, 16), TRANSPARENT)
    outline_box(img, 0, 0, 16, 7, (184, 111, 80, 255))
    rect(img, 1, 1, 14, 2, (228, 166, 114, 255))
    for x in (4, 11):
        rect(img, x, 0, 1, 7, OUTLINE)
    # Hanging rope fringe
    rect(img, 0, 7, 16, 2, (115, 62, 57, 255))
    img.save(OUT / "tile_bridge_wood.png")

    # 4) prop_pot.png (16x16) — authentic breakable terracotta pot!
    img = Image.new("RGBA", (16, 16), TRANSPARENT)
    outline_box(img, 4, 2, 8, 3, (228, 166, 114, 255))
    outline_box(img, 5, 4, 6, 2, (184, 111, 80, 255))
    outline_box(img, 2, 6, 12, 9, (184, 111, 80, 255))
    rect(img, 4, 7, 4, 5, (228, 166, 114, 255))
    rect(img, 3, 10, 10, 2, (115, 62, 57, 255))
    img.save(OUT / "prop_pot.png")

    # 5) prop_stone_trap.png (24x24) — authentic PS2 angry moving Stone Crusher!
    img = Image.new("RGBA", (24, 24), TRANSPARENT)
    outline_box(img, 1, 1, 22, 22, (90, 105, 136, 255))
    rect(img, 3, 3, 18, 4, (139, 155, 180, 255))
    rect(img, 3, 18, 18, 3, (58, 68, 102, 255))
    # Angry carved face + spikes
    rect(img, 6, 9, 4, 3, OUTLINE)
    rect(img, 14, 9, 4, 3, OUTLINE)
    rect(img, 7, 10, 2, 1, (228, 59, 68, 255))
    rect(img, 15, 10, 2, 1, (228, 59, 68, 255))
    rect(img, 7, 15, 10, 3, OUTLINE)
    for sx in (8, 11, 14):
        rect(img, sx, 15, 2, 2, (240, 246, 255, 255))
    img.save(OUT / "prop_stone_trap.png")

    # 6) prop_cracked_wall.png (24x48) — breakable Pixel Town east underground secret wall!
    img = Image.new("RGBA", (24, 48), TRANSPARENT)
    outline_box(img, 0, 0, 24, 48, (90, 105, 136, 255))
    for row in range(0, 48, 12):
        rect(img, 1, row, 22, 2, (58, 68, 102, 255))
        rect(img, 1, row + 2, 22, 2, (139, 155, 180, 255))
    # Glowing cyan/gold crack zigzag showing it's breakable!
    crack_pts = [(11, 6), (13, 12), (9, 19), (14, 26), (10, 34), (13, 41)]
    for cx, cy in crack_pts:
        rect(img, cx - 1, cy - 2, 4, 6, OUTLINE)
        rect(img, cx, cy - 1, 2, 4, (254, 174, 52, 255))
    img.save(OUT / "prop_cracked_wall.png")

    # 7) prop_hero_shrine.png (32x40) — Golden Hero Statue Pedestal!
    img = Image.new("RGBA", (32, 40), TRANSPARENT)
    outline_box(img, 4, 30, 24, 10, (139, 155, 180, 255))
    outline_box(img, 7, 25, 18, 6, (90, 105, 136, 255))
    # Golden pixel hero statue on pedestal
    outline_box(img, 11, 13, 10, 12, (254, 174, 52, 255))
    outline_box(img, 10, 4, 12, 10, (254, 231, 97, 255))
    rect(img, 13, 7, 2, 2, OUTLINE)
    rect(img, 17, 7, 2, 2, OUTLINE)
    # Raised golden sword
    outline_box(img, 22, 3, 4, 14, (44, 232, 245, 255))
    img.save(OUT / "prop_hero_shrine.png")

    # 8) prop_ninja_shrine.png (32x40) — Secret Underground Shinobi Altar!
    img = Image.new("RGBA", (32, 40), TRANSPARENT)
    outline_box(img, 3, 28, 26, 12, (38, 43, 68, 255))
    outline_box(img, 6, 10, 20, 19, (58, 68, 102, 255))
    # Glowing cyan torii / shinobi crest
    outline_box(img, 2, 5, 28, 5, (181, 80, 136, 255))
    rect(img, 12, 14, 8, 8, (44, 232, 245, 255))
    rect(img, 14, 16, 4, 4, (255, 255, 255, 255))
    img.save(OUT / "prop_ninja_shrine.png")


def main() -> None:
    # Generate all 8 distinct playable heroes!
    draw_hero_sheet(
        "hero_suit_man_sheet.png",
        skin=(234, 212, 170, 255), skin_hi=(255, 236, 200, 255),
        hair=(115, 62, 57, 255), top=(38, 43, 68, 255), top_hi=(58, 68, 102, 255),
        pants=(24, 20, 37, 255), accent=(228, 59, 68, 255), style="suit",
    )
    draw_hero_sheet(
        "hero_nurse_sheet.png",
        skin=(244, 218, 186, 255), skin_hi=(255, 240, 218, 255),
        hair=(184, 111, 80, 255), top=(236, 244, 255, 255), top_hi=(255, 255, 255, 255),
        pants=(192, 203, 220, 255), accent=(228, 59, 68, 255), style="nurse",
    )
    draw_hero_sheet(
        "hero_cavemun_sheet.png",
        skin=(228, 166, 114, 255), skin_hi=(234, 212, 170, 255),
        hair=(92, 50, 40, 255), top=(254, 174, 52, 255), top_hi=(254, 231, 97, 255),
        pants=(115, 62, 57, 255), accent=(62, 39, 49, 255), style="cavemun",
    )
    draw_hero_sheet(
        "hero_backstreet_sheet.png",
        skin=(234, 212, 170, 255), skin_hi=(255, 236, 200, 255),
        hair=(58, 40, 44, 255), top=(0, 149, 233, 255), top_hi=(44, 232, 245, 255),
        pants=(38, 43, 68, 255), accent=(228, 59, 68, 255), style="backstreet",
    )
    draw_hero_sheet(
        "hero_pirate_sheet.png",
        skin=(228, 166, 114, 255), skin_hi=(234, 212, 170, 255),
        hair=(38, 43, 68, 255), top=(162, 38, 51, 255), top_hi=(228, 59, 68, 255),
        pants=(38, 43, 68, 255), accent=(254, 231, 97, 255), style="pirate",
    )
    draw_hero_sheet(
        "hero_soldier_sheet.png",
        skin=(234, 212, 170, 255), skin_hi=(255, 236, 200, 255),
        hair=(38, 92, 66, 255), top=(56, 140, 82, 255), top_hi=(99, 199, 77, 255),
        pants=(25, 60, 62, 255), accent=(254, 174, 52, 255), style="soldier",
    )
    draw_hero_sheet(
        "hero_dark_knight_sheet.png",
        skin=(58, 68, 102, 255), skin_hi=(90, 105, 136, 255),
        hair=(38, 30, 56, 255), top=(46, 36, 70, 255), top_hi=(90, 105, 136, 255),
        pants=(24, 20, 37, 255), accent=(228, 59, 68, 255), eye_col=(228, 59, 68, 255), style="dark_knight",
    )
    draw_hero_sheet(
        "hero_ninja_sheet.png",
        skin=(234, 212, 170, 255), skin_hi=(255, 236, 200, 255),
        hair=(24, 24, 48, 255), top=(30, 34, 62, 255), top_hi=(58, 68, 102, 255),
        pants=(18, 18, 36, 255), accent=(228, 59, 68, 255), eye_col=(44, 232, 245, 255), style="ninja",
    )

    make_map_tiles_and_props()
    print("Generated 8 hero sprite sheets + 8 complex map tiles/props cleanly!")


if __name__ == "__main__":
    main()
