#!/usr/bin/env python3
"""Generate all pixel art sprites for Pixel Survival Mini using the Endesga-32 palette.

Outputs 43 crisp RGBA PNG files (strictly nearest-neighbor pixel art, 0/255 alpha,
zero anti-aliasing blur, 100% Endesga-32 palette compliance) into assets/sprites/.
"""

from __future__ import annotations

import math
import os
import random
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

from PIL import Image

ROOT_DIR = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT_DIR / "assets" / "sprites"

# Official Endesga-32 palette (exact hex values)
ENDESGA_32: Dict[str, str] = {
    "rust": "#be4a2f",
    "terracotta": "#d77643",
    "cream": "#ead4aa",
    "tan": "#e4a672",
    "bronze": "#b86f50",
    "umber": "#733e39",
    "plum_dark": "#3e2731",
    "crimson": "#a22633",
    "red": "#e43b44",
    "orange": "#f77622",
    "gold": "#feae34",
    "yellow": "#fee761",
    "lime": "#63c74d",
    "green": "#3e8948",
    "forest": "#265c42",
    "pine": "#193c3e",
    "blue_dark": "#124e89",
    "blue": "#0099db",
    "cyan": "#2ce8f5",
    "white": "#ffffff",
    "silver": "#c0cbdc",
    "steel": "#8b9bb4",
    "slate": "#5a6988",
    "slate_dark": "#3a4466",
    "navy": "#262b44",
    "ink": "#181425",
    "neon_red": "#ff0044",
    "purple_dark": "#68386c",
    "magenta": "#b55088",
    "salmon": "#f6757a",
    "peach": "#e8b796",
    "clay": "#c28569",
}


def hex_to_rgba(hx: str, a: int = 255) -> Tuple[int, int, int, int]:
    h = hx.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


PAL: Dict[str, Tuple[int, int, int, int]] = {k: hex_to_rgba(v) for k, v in ENDESGA_32.items()}
PAL_RGB_SET = {(v[0], v[1], v[2]) for v in PAL.values()}
TRANSPARENT = (0, 0, 0, 0)


class PixelCanvas:
    """Strict integer pixel canvas with Endesga-32 color enforcement."""

    def __init__(self, width: int, height: int) -> None:
        self.w = width
        self.h = height
        self.data: List[List[Tuple[int, int, int, int]]] = [
            [TRANSPARENT for _ in range(width)] for _ in range(height)
        ]

    def set(self, x: int, y: int, color: Tuple[int, int, int, int] | str) -> None:
        ix, iy = int(x), int(y)
        if 0 <= ix < self.w and 0 <= iy < self.h:
            if isinstance(color, str):
                color = PAL[color]
            self.data[iy][ix] = color

    def get(self, x: int, y: int) -> Tuple[int, int, int, int]:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.data[y][x]
        return TRANSPARENT

    def is_opaque(self, x: int, y: int) -> bool:
        return self.get(x, y)[3] > 0

    def rect(
        self, x0: int, y0: int, x1: int, y1: int, color: Tuple[int, int, int, int] | str
    ) -> None:
        c = PAL[color] if isinstance(color, str) else color
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.set(x, y, c)

    def box(
        self,
        x: int,
        y: int,
        w: int,
        h: int,
        color: Tuple[int, int, int, int] | str,
    ) -> None:
        self.rect(x, y, x + w - 1, y + h - 1, color)

    def line(
        self,
        x0: int,
        y0: int,
        x1: int,
        y1: int,
        color: Tuple[int, int, int, int] | str,
    ) -> None:
        c = PAL[color] if isinstance(color, str) else color
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.set(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        color: Tuple[int, int, int, int] | str,
    ) -> None:
        c = PAL[color] if isinstance(color, str) else color
        if rx <= 0 or ry <= 0:
            return
        for y in range(max(0, int(math.floor(cy - ry))), min(self.h, int(math.ceil(cy + ry)) + 1)):
            for x in range(max(0, int(math.floor(cx - rx))), min(self.w, int(math.ceil(cx + rx)) + 1)):
                nx = (x + 0.5 - cx) / rx
                ny = (y + 0.5 - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.set(x, y, c)

    def blit_grid(
        self,
        grid: Sequence[str],
        cmap: Dict[str, str | Tuple[int, int, int, int]],
        ox: int = 0,
        oy: int = 0,
    ) -> None:
        for ry, row in enumerate(grid):
            for rx, ch in enumerate(row):
                if ch in (".", " "):
                    continue
                col = cmap[ch]
                self.set(ox + rx, oy + ry, col)

    def blit_canvas(self, other: "PixelCanvas", ox: int = 0, oy: int = 0) -> None:
        for y in range(other.h):
            for x in range(other.w):
                c = other.data[y][x]
                if c[3] > 0:
                    self.set(ox + x, oy + y, c)

    def add_outline(self, color: str | Tuple[int, int, int, int] = "ink") -> None:
        c = PAL[color] if isinstance(color, str) else color
        to_paint: List[Tuple[int, int]] = []
        for y in range(self.h):
            for x in range(self.w):
                if self.data[y][x][3] == 0:
                    if (
                        self.is_opaque(x - 1, y)
                        or self.is_opaque(x + 1, y)
                        or self.is_opaque(x, y - 1)
                        or self.is_opaque(x, y + 1)
                    ):
                        to_paint.append((x, y))
        for x, y in to_paint:
            self.data[y][x] = c

    def shade_top_bottom_rim(self) -> None:
        """Subtle inner rim highlight polish helper (optional per asset)."""
        pass

    def to_image(self) -> Image.Image:
        img = Image.new("RGBA", (self.w, self.h), TRANSPARENT)
        px = img.load()
        assert px is not None
        for y in range(self.h):
            for x in range(self.w):
                rgba = self.data[y][x]
                if rgba[3] > 0 and (rgba[0], rgba[1], rgba[2]) not in PAL_RGB_SET:
                    raise ValueError(f"Non-Endesga-32 color detected at ({x},{y}): {rgba}")
                px[x, y] = rgba
        return img

    def save(self, filename: str) -> None:
        out = SPRITES_DIR / filename
        self.to_image().save(out, "PNG")


def make_sheet(frames: Sequence[PixelCanvas], filename: str) -> None:
    assert len(frames) > 0
    fw, fh = frames[0].w, frames[0].h
    sheet = PixelCanvas(fw * len(frames), fh)
    for i, f in enumerate(frames):
        assert f.w == fw and f.h == fh
        sheet.blit_canvas(f, i * fw, 0)
    sheet.save(filename)


# =============================================================================
# 1. TILES (16x16)
# =============================================================================

def gen_tiles() -> None:
    # 1. tile_town_stone.png (cozy cobblestone paver block)
    c = PixelCanvas(16, 16)
    c.box(0, 0, 16, 16, "slate_dark")
    # Brick/cobble rows
    bricks = [
        (0, 0, 7, 4), (8, 0, 8, 4),
        (0, 5, 4, 5), (5, 5, 11, 5),
        (0, 11, 9, 5), (10, 11, 6, 5),
    ]
    for bx, by, bw, bh in bricks:
        c.box(bx, by, bw, bh, "slate")
        c.rect(bx + 1, by, bx + bw - 2, by + bh - 2, "steel")
        c.line(bx, by, bx + bw - 2, by, "silver")
        c.set(bx, by, "steel")
        c.line(bx, by + bh - 1, bx + bw - 1, by + bh - 1, "navy")
        c.line(bx + bw - 1, by, bx + bw - 1, by + bh - 1, "navy")
    # Subtle moss & stone speckles
    for mx, my in [(0, 4), (1, 4), (7, 10), (14, 15)]:
        c.set(mx, my, "green")
    c.set(0, 3, "lime")
    c.set(3, 2, "slate")
    c.set(11, 7, "slate")
    c.set(6, 13, "silver")
    c.set(12, 1, "slate")
    c.set(1, 7, "silver")
    c.set(8, 7, "silver")
    c.set(13, 12, "slate")
    c.save("tile_town_stone.png")

    # 2. tile_dirt.png (seamless earthy soil with pebbles)
    c = PixelCanvas(16, 16)
    c.box(0, 0, 16, 16, "umber")
    rng = random.Random(101)
    for y in range(16):
        for x in range(16):
            r = rng.random()
            if r < 0.14:
                c.set(x, y, "bronze")
            elif r < 0.25:
                c.set(x, y, "plum_dark")
    # Soil clods / pebbles
    pebbles = [(2, 3), (10, 6), (5, 11), (13, 13)]
    for px, py in pebbles:
        c.box(px, py, 2, 2, "bronze")
        c.set(px, py, "clay")
        c.set(px + 1, py + 1, "plum_dark")
    c.set(8, 2, "steel")
    c.set(9, 2, "slate")
    c.set(1, 13, "steel")
    c.set(2, 14, "plum_dark")
    c.set(14, 3, "clay")
    c.set(7, 9, "clay")
    c.save("tile_dirt.png")

    # 3. tile_grass_top.png (lush grass lip overhanging soil)
    c = PixelCanvas(16, 16)
    c.box(0, 0, 16, 16, "umber")
    # Dirt interior texture
    for x, y in [(2, 9), (6, 12), (11, 8), (14, 13), (3, 14), (9, 14)]:
        c.set(x, y, "bronze")
    for x, y in [(1, 10), (7, 9), (12, 12), (5, 15), (15, 10), (8, 13)]:
        c.set(x, y, "plum_dark")
    c.set(10, 11, "clay")
    c.set(4, 11, "clay")
    # Bottom shadow under grass lip
    lip = [5, 6, 6, 5, 4, 5, 7, 6, 5, 5, 6, 7, 5, 4, 5, 6]
    for x in range(16):
        end_y = lip[x]
        c.set(x, end_y + 1, "plum_dark")
        for y in range(0, end_y + 1):
            if y == 0:
                c.set(x, y, "lime" if x % 3 != 1 else "yellow" if x == 4 else "lime")
            elif y <= 1:
                c.set(x, y, "lime" if (x + y) % 2 == 0 else "green")
            elif y < end_y:
                c.set(x, y, "green")
            else:
                c.set(x, y, "forest")
    # Cute blade & tiny flower specks
    c.set(2, 0, "green")
    c.set(9, 0, "green")
    c.set(13, 0, "yellow")
    c.set(12, 1, "white")
    c.set(5, 2, "lime")
    c.set(11, 3, "lime")
    c.set(1, 3, "lime")
    c.save("tile_grass_top.png")

    # 4. tile_wood_platform.png (one-way wooden bridge planks)
    c = PixelCanvas(16, 16)
    # Main plank slab sits at top y=0..6
    c.box(0, 0, 16, 6, "bronze")
    c.line(0, 0, 15, 0, "tan")
    c.line(0, 1, 15, 1, "terracotta")
    c.line(0, 4, 15, 4, "umber")
    c.line(0, 5, 15, 5, "plum_dark")
    # Plank seams & nails
    for sx in [5, 11]:
        c.line(sx, 0, sx, 5, "plum_dark")
        c.set(sx - 1, 2, "silver")
        c.set(sx + 1, 2, "silver")
    # Wood grain specks
    c.set(2, 2, "umber")
    c.set(3, 2, "umber")
    c.set(8, 3, "umber")
    c.set(9, 3, "umber")
    c.set(14, 2, "umber")
    # Support brackets underneath
    for bx in [2, 12]:
        c.box(bx, 6, 2, 3, "umber")
        c.set(bx, 6, "bronze")
        c.set(bx + 1, 8, "plum_dark")
    c.set(0, 2, "tan")
    c.set(6, 2, "tan")
    c.set(12, 1, "cream")
    c.set(3, 0, "cream")
    c.save("tile_wood_platform.png")

    # 5. tile_dark_rock.png (Darklands volcanic basalt stone)
    c = PixelCanvas(16, 16)
    c.box(0, 0, 16, 16, "navy")
    # Jagged stone facets
    blocks = [
        (0, 0, 8, 6), (8, 0, 8, 7),
        (0, 6, 6, 5), (6, 7, 10, 4),
        (0, 11, 10, 5), (10, 11, 6, 5),
    ]
    for bx, by, bw, bh in blocks:
        c.box(bx, by, bw, bh, "slate_dark")
        c.line(bx, by, bx + bw - 2, by, "slate")
        c.line(bx, by + bh - 1, bx + bw - 1, by + bh - 1, "ink")
        c.line(bx + bw - 1, by, bx + bw - 1, by + bh - 1, "ink")
    # Purple & toxic green mineral speckles
    for px, py in [(2, 2), (11, 3), (4, 8), (13, 9), (6, 13)]:
        c.set(px, py, "purple_dark")
    c.set(3, 2, "magenta")
    c.set(12, 3, "purple_dark")
    c.set(9, 13, "forest")
    c.set(10, 13, "green")
    c.set(1, 12, "slate")
    c.set(7, 8, "navy")
    c.save("tile_dark_rock.png")

    # 6. tile_dark_top.png (Darklands poisoned crust + dark rock)
    c = PixelCanvas(16, 16)
    c.box(0, 0, 16, 16, "navy")
    for x, y in [(2, 10), (7, 13), (12, 9), (14, 14), (4, 14)]:
        c.set(x, y, "slate_dark")
    for x, y in [(1, 12), (9, 11), (13, 12), (6, 15)]:
        c.set(x, y, "ink")
    c.set(10, 13, "purple_dark")
    c.set(3, 11, "purple_dark")
    # Toxic crust lip
    lip = [5, 6, 5, 4, 6, 7, 5, 5, 6, 4, 5, 6, 7, 5, 4, 5]
    for x in range(16):
        end_y = lip[x]
        c.set(x, end_y + 1, "ink")
        for y in range(0, end_y + 1):
            if y == 0:
                c.set(x, y, "magenta" if x % 4 != 2 else "lime")
            elif y == 1:
                c.set(x, y, "purple_dark" if x % 3 != 0 else "green")
            elif y < end_y:
                c.set(x, y, "purple_dark")
            else:
                c.set(x, y, "plum_dark")
    # Glowing acid droplets on crust
    c.set(2, 2, "lime")
    c.set(2, 3, "green")
    c.set(11, 1, "lime")
    c.set(12, 2, "green")
    c.set(6, 0, "salmon")
    c.set(14, 0, "salmon")
    c.set(5, 6, "green")
    c.save("tile_dark_top.png")

    # 7. tile_dark_platform.png (iron & darkwood toxic ledge)
    c = PixelCanvas(16, 16)
    c.box(0, 0, 16, 6, "slate_dark")
    c.line(0, 0, 15, 0, "steel")
    c.line(0, 1, 15, 1, "slate")
    c.line(0, 4, 15, 4, "navy")
    c.line(0, 5, 15, 5, "ink")
    # Metal plates & glowing toxic moss
    for sx in [5, 11]:
        c.line(sx, 0, sx, 5, "ink")
        c.set(sx - 1, 2, "silver")
        c.set(sx + 1, 2, "magenta")
    # Dripping venom moss
    c.set(2, 0, "lime")
    c.set(3, 0, "green")
    c.set(3, 1, "forest")
    c.set(8, 0, "lime")
    c.set(8, 1, "lime")
    c.set(8, 2, "green")
    c.set(14, 0, "magenta")
    c.set(14, 1, "purple_dark")
    # Iron struts
    for bx in [2, 12]:
        c.box(bx, 6, 2, 3, "navy")
        c.set(bx, 6, "slate")
        c.set(bx + 1, 8, "ink")
    c.set(7, 6, "green")
    c.set(7, 7, "lime")
    c.save("tile_dark_platform.png")


# =============================================================================
# 2. TOWN HOUSE & PORTALS
# =============================================================================

def gen_town_and_portals() -> None:
    # prop_town_house.png (64x48)
    c = PixelCanvas(64, 48)
    # Chimney
    c.box(44, 4, 7, 13, "slate_dark")
    c.box(45, 4, 5, 12, "slate")
    c.rect(43, 3, 51, 5, "steel")
    c.line(43, 3, 51, 3, "silver")
    # Chimney puffs
    c.ellipse(48, 2.2, 2, 1.0, "white")
    c.set(52, 1, "silver")
    # Roof (pitched terracotta shingles)
    for ry in range(0, 17):
        y = 8 + ry
        x0 = 20 - ry
        x1 = 43 + ry
        c.line(x0, y, x1, y, "rust" if ry % 3 != 0 else "crimson")
        if ry % 3 == 1:
            for sx in range(x0 + 1, x1, 4):
                c.set(sx, y, "terracotta")
        if ry % 3 == 2:
            for sx in range(x0 + 2, x1, 4):
                c.set(sx, y, "plum_dark")
    # Roof ridge highlight & eaves overhang shadow
    c.line(20, 8, 43, 8, "orange")
    c.line(20, 7, 43, 7, "gold")
    c.line(3, 24, 60, 24, "plum_dark")
    # Walls (cream plaster + timber frame)
    c.box(8, 25, 48, 21, "cream")
    # Stone foundation
    c.box(7, 42, 50, 5, "slate")
    for fx in range(7, 56, 6):
        c.line(fx, 42, fx, 46, "navy")
        c.line(fx + 1, 42, fx + 4, 42, "silver")
    # Under-eave shadow
    c.line(8, 25, 55, 25, "clay")
    # Timber beams
    for bx in [8, 22, 41, 54]:
        c.box(bx, 25, 2, 17, "umber")
        c.line(bx, 25, bx, 41, "bronze")
    c.box(8, 33, 48, 2, "umber")
    # Arched front door
    c.box(27, 30, 10, 14, "plum_dark")
    c.box(28, 31, 8, 13, "bronze")
    c.line(29, 31, 29, 43, "terracotta")
    c.line(32, 31, 32, 43, "umber")
    c.set(34, 37, "gold")
    c.set(34, 38, "orange")
    c.box(26, 44, 12, 2, "steel")
    # Left & right glowing windows with mullions
    for wx in [12, 45]:
        c.box(wx - 1, 28, 8, 9, "umber")
        c.box(wx, 29, 6, 7, "gold")
        c.box(wx + 1, 30, 4, 5, "yellow")
        c.set(wx + 1, 30, "white")
        # Window cross mullion
        c.line(wx + 3, 29, wx + 3, 35, "umber")
        c.line(wx, 32, wx + 5, 32, "umber")
        # Flower box
        c.box(wx - 1, 37, 8, 2, "rust")
        c.set(wx, 36, "green")
        c.set(wx + 1, 36, "red")
        c.set(wx + 3, 36, "lime")
        c.set(wx + 4, 36, "yellow")
        c.set(wx + 5, 36, "green")
    # Hanging sign next to door
    c.box(38, 28, 5, 4, "gold")
    c.box(39, 29, 3, 2, "cream")
    c.add_outline("ink")
    c.save("prop_town_house.png")

    def make_portal(
        filename: str,
        arch_dark: str,
        arch_mid: str,
        arch_hi: str,
        moss: str,
        vortex_outer: str,
        vortex_mid: str,
        vortex_inner: str,
        spark: str,
        spiked: bool = False,
    ) -> None:
        p = PixelCanvas(32, 48)
        # Pedestal base
        p.box(3, 42, 26, 4, arch_dark)
        p.box(4, 41, 24, 3, arch_mid)
        p.line(4, 41, 27, 41, arch_hi)
        # Outer stone arch pillars
        p.box(4, 15, 6, 26, arch_dark)
        p.box(5, 15, 4, 26, arch_mid)
        p.line(5, 15, 5, 40, arch_hi)
        p.box(22, 15, 6, 26, arch_dark)
        p.box(23, 15, 4, 26, arch_mid)
        p.line(23, 15, 23, 40, arch_hi)
        # Arch top curve
        p.ellipse(15.5, 15.5, 11.5, 11.0, arch_dark)
        p.ellipse(15.5, 15.5, 10.5, 9.5, arch_mid)
        # Top keystone
        p.box(13, 3, 6, 5, arch_hi)
        p.set(14, 4, "white" if not spiked else spark)
        if spiked:
            # Jagged obsidian spikes
            p.line(6, 10, 3, 4, arch_mid)
            p.line(25, 10, 28, 4, arch_mid)
            p.set(3, 3, arch_hi)
            p.set(28, 3, arch_hi)
            p.line(15, 3, 15, 1, spark)
        # Carving cracks / runes
        for ry in [21, 29, 36]:
            p.set(6, ry, moss)
            p.set(25, ry, moss)
        # Inner glowing vortex
        p.ellipse(15.5, 26.0, 8.0, 15.0, "ink")
        p.ellipse(15.5, 26.0, 7.2, 14.0, vortex_outer)
        p.ellipse(15.5, 26.0, 5.2, 11.2, vortex_mid)
        p.ellipse(15.5, 25.5, 3.0, 7.2, vortex_inner)
        # Swirl ribs
        for i in range(18):
            t = i * 0.48
            r_x = 1.5 + (i % 5) * 1.1
            r_y = 2.5 + (i % 6) * 1.8
            sx = int(round(15.5 + math.cos(t) * r_x))
            sy = int(round(26.0 + math.sin(t) * r_y))
            p.set(sx, sy, spark if i % 4 == 0 else "white" if i % 6 == 0 else vortex_inner)
        # Moss/trim accents around arch
        for mx, my in [(6, 13), (7, 12), (24, 13), (25, 14), (8, 41), (22, 41)]:
            p.set(mx, my, moss)
        p.add_outline("ink")
        p.save(filename)

    make_portal(
        "portal_grass.png",
        arch_dark="slate_dark", arch_mid="slate", arch_hi="silver",
        moss="lime", vortex_outer="blue_dark", vortex_mid="green",
        vortex_inner="cyan", spark="yellow",
    )
    make_portal(
        "portal_dark.png",
        arch_dark="navy", arch_mid="slate_dark", arch_hi="magenta",
        moss="lime", vortex_outer="purple_dark", vortex_mid="magenta",
        vortex_inner="lime", spark="yellow", spiked=True,
    )
    make_portal(
        "portal_town.png",
        arch_dark="umber", arch_mid="bronze", arch_hi="cream",
        moss="gold", vortex_outer="blue_dark", vortex_mid="blue",
        vortex_inner="yellow", spark="white",
    )


# =============================================================================
# 3. RESOURCES & PLACEABLE PROPS
# =============================================================================

def gen_resources() -> None:
    # res_tree.png (32x48)
    c = PixelCanvas(32, 48)
    # Trunk & exposed roots
    c.box(12, 26, 8, 19, "umber")
    c.box(13, 26, 5, 19, "bronze")
    c.line(13, 26, 13, 44, "terracotta")
    c.line(18, 27, 18, 44, "plum_dark")
    # Root flares
    c.box(9, 43, 4, 3, "umber")
    c.box(19, 43, 4, 3, "plum_dark")
    c.set(10, 43, "bronze")
    c.set(20, 44, "umber")
    # Bark grooves
    c.line(15, 31, 15, 35, "umber")
    c.line(16, 38, 16, 41, "plum_dark")
    c.set(14, 29, "tan")
    # Leaf canopy clusters (3 tones)
    blobs = [
        (16, 18, 12, 11, "forest"),
        (10, 21, 7, 6, "forest"),
        (22, 21, 7, 6, "forest"),
        (16, 12, 9, 8, "forest"),
    ]
    for bx, by, rx, ry, col in blobs:
        c.ellipse(bx, by, rx, ry, col)
    # Mid green puff highlights
    for bx, by, rx, ry in [(15, 16, 9, 8), (10, 19, 5, 4.5), (21, 19, 5, 4), (16, 10, 7, 5.5)]:
        c.ellipse(bx, by, rx, ry, "green")
    # Sunlit lime tops
    for bx, by, rx, ry in [(14, 12, 5.5, 4), (10, 17, 3.2, 2.2), (19, 14, 3.5, 2.5)]:
        c.ellipse(bx, by, rx, ry, "lime")
    # Crisp leaf texture specks & tiny red apples
    for ax, ay in [(11, 20), (20, 17), (15, 14)]:
        c.box(ax, ay, 2, 2, "red")
        c.set(ax, ay, "salmon")
    c.set(13, 8, "yellow")
    c.set(14, 8, "yellow")
    c.set(18, 22, "pine")
    c.set(11, 23, "pine")
    c.add_outline("pine")
    c.save("res_tree.png")

    # res_poison_tree.png (32x48)
    c = PixelCanvas(32, 48)
    # Gnarled dark trunk
    c.box(13, 25, 6, 20, "navy")
    c.line(13, 25, 11, 44, "slate_dark")
    c.line(18, 25, 20, 44, "navy")
    c.box(14, 25, 3, 19, "slate_dark")
    c.line(14, 27, 14, 42, "slate")
    # Twisted branches
    c.line(12, 27, 6, 21, "slate_dark")
    c.line(19, 26, 25, 20, "slate_dark")
    # Roots
    c.box(8, 43, 4, 3, "slate_dark")
    c.box(20, 43, 4, 3, "navy")
    # Toxic glowing trunk cracks
    for gx, gy in [(15, 32), (15, 36), (14, 37), (16, 40)]:
        c.set(gx, gy, "lime")
    # Poisonous purple-green canopy
    for bx, by, rx, ry in [(16, 17, 11, 9), (9, 19, 6.5, 5.5), (23, 18, 6.5, 5.5), (16, 11, 8, 6.5)]:
        c.ellipse(bx, by, rx, ry, "purple_dark")
    for bx, by, rx, ry in [(15, 15, 8, 6.5), (9, 17, 4.5, 3.8), (22, 16, 4.5, 3.5), (16, 9, 5.5, 4)]:
        c.ellipse(bx, by, rx, ry, "magenta")
    # Toxic acid green spots & dripping spores
    for sx, sy in [(11, 13), (18, 11), (14, 17), (22, 19), (8, 21)]:
        c.box(sx, sy, 2, 2, "green")
        c.set(sx, sy, "lime")
    for dx, dy in [(7, 25), (7, 27), (24, 24), (11, 27), (21, 26)]:
        c.set(dx, dy, "lime")
    c.set(16, 6, "salmon")
    c.set(15, 6, "lime")
    c.add_outline("ink")
    c.save("res_poison_tree.png")

    # res_rock.png (24x24)
    c = PixelCanvas(24, 24)
    c.ellipse(11.5, 15.0, 9.0, 6.8, "slate_dark")
    c.ellipse(9.5, 13.5, 6.8, 5.6, "slate")
    c.ellipse(15.0, 16.5, 5.0, 4.2, "slate_dark")
    c.ellipse(8.5, 11.2, 4.2, 3.0, "steel")
    c.ellipse(14.5, 15.0, 3.0, 2.0, "slate")
    # Crisp highlights & cracks
    c.line(6, 9, 10, 9, "silver")
    c.set(7, 10, "white")
    c.line(12, 13, 14, 16, "navy")
    c.line(14, 16, 12, 19, "navy")
    c.line(5, 16, 8, 18, "navy")
    # Tiny moss patch at bottom-left
    c.set(4, 19, "green")
    c.set(5, 19, "lime")
    c.set(6, 20, "forest")
    c.set(18, 19, "forest")
    c.add_outline("ink")
    c.save("res_rock.png")

    # res_iron_rock.png (24x24)
    c = PixelCanvas(24, 24)
    c.ellipse(11.5, 15.0, 9.2, 7.0, "navy")
    c.ellipse(10.0, 13.8, 7.2, 5.8, "slate_dark")
    c.ellipse(15.2, 16.2, 4.8, 4.0, "navy")
    c.ellipse(8.8, 11.6, 4.0, 2.6, "slate")
    # Gleaming metallic iron ore veins & crystals
    veins = [
        [(6, 12), (7, 11), (8, 11), (7, 12), (7, 13), (8, 13)],
        [(11, 10), (12, 10), (13, 11), (12, 12), (11, 11)],
        [(14, 14), (15, 13), (16, 14), (15, 15), (16, 15)],
        [(9, 17), (10, 16), (11, 17), (10, 18)],
    ]
    for vein in veins:
        for idx, (vx, vy) in enumerate(vein):
            col = "white" if idx == 0 else "cyan" if idx == 1 else "silver" if idx == 2 else "steel"
            c.set(vx, vy, col)
    c.line(12, 14, 13, 18, "ink")
    c.add_outline("ink")
    c.save("res_iron_rock.png")

    # res_herb.png (16x16)
    c = PixelCanvas(16, 16)
    # Main leafy tuft & curved stems
    c.line(7, 13, 7, 6, "forest")
    c.line(8, 13, 8, 7, "green")
    # Left & right leaves
    c.ellipse(4.5, 10.5, 2.5, 1.5, "green")
    c.set(4, 9, "lime")
    c.ellipse(10.5, 10.5, 2.5, 1.5, "green")
    c.set(11, 9, "lime")
    c.ellipse(5.5, 7.5, 2.0, 1.2, "lime")
    c.ellipse(9.5, 7.5, 2.0, 1.2, "lime")
    # Healing blossoms
    c.box(6, 4, 3, 2, "yellow")
    c.set(7, 3, "white")
    c.set(4, 7, "white")
    c.set(11, 7, "cyan")
    c.set(7, 13, "forest")
    c.add_outline("pine")
    c.save("res_herb.png")

    # placed_wood_wall.png (16x32)
    c = PixelCanvas(16, 32)
    # 3 vertical sharpened timber logs
    logs = [(2, 4), (6, 2), (10, 5)]
    for lx, top_y in logs:
        c.box(lx, top_y + 2, 4, 28 - top_y, "bronze")
        c.line(lx, top_y + 2, lx, 29, "terracotta")
        c.line(lx + 3, top_y + 2, lx + 3, 29, "umber")
        # Sharpened tip
        c.set(lx + 1, top_y + 1, "tan")
        c.set(lx + 2, top_y + 1, "bronze")
        c.set(lx + 1, top_y, "cream")
    # Horizontal cross-braces & rope bindings
    for by in [12, 23]:
        c.box(1, by, 14, 3, "umber")
        c.line(2, by, 13, by, "bronze")
        for rx in [3, 7, 11]:
            c.set(rx, by, "cream")
            c.set(rx, by + 1, "tan")
            c.set(rx + 1, by + 2, "tan")
    # Stone barricade base
    c.box(1, 27, 14, 4, "slate")
    c.line(2, 27, 13, 27, "silver")
    c.set(5, 29, "slate_dark")
    c.set(10, 29, "slate_dark")
    c.add_outline("ink")
    c.save("placed_wood_wall.png")


# =============================================================================
# 4. CHARACTERS, NPCS & MONSTERS
# =============================================================================

def _draw_human_base(
    c: PixelCanvas,
    ox: int,
    oy: int,
    hair: str,
    hair_hi: str,
    skin: str,
    skin_sh: str,
    tunic: str,
    tunic_hi: str,
    pants: str,
    boot: str,
    leg_mode: str = "idle",
    swing_arm: bool = False,
    scarf: Optional[str] = None,
) -> None:
    """Draws a crisp blocky-chibi hero/NPC centered at ox+16, feet near oy+30."""
    # Head (12x10)
    hx, hy = ox + 10, oy + 7
    c.box(hx, hy, 12, 10, skin)
    c.line(hx, hy + 9, hx + 11, hy + 9, skin_sh)
    # Eyes
    c.box(hx + 2, hy + 4, 2, 3, "ink")
    c.box(hx + 8, hy + 4, 2, 3, "ink")
    c.set(hx + 2, hy + 4, "white")
    c.set(hx + 8, hy + 4, "white")
    # Cute rosy cheeks
    c.set(hx + 1, hy + 7, "salmon")
    c.set(hx + 10, hy + 7, "salmon")
    # Hair cap
    c.box(hx - 1, hy - 2, 14, 4, hair)
    c.box(hx, hy - 3, 11, 2, hair)
    c.line(hx + 1, hy - 2, hx + 6, hy - 2, hair_hi)
    c.box(hx - 1, hy + 2, 2, 4, hair)
    c.box(hx + 11, hy + 2, 2, 3, hair)
    # Spiky hair fringe
    c.set(hx + 2, hy + 2, hair)
    c.set(hx + 5, hy + 2, hair)
    c.set(hx + 9, hy + 2, hair)

    # Torso
    tx, ty = ox + 11, oy + 17
    c.box(tx, ty, 10, 7, tunic)
    c.line(tx + 1, ty, tx + 8, ty, tunic_hi)
    # Belt
    c.box(tx, ty + 5, 10, 2, "umber")
    c.box(tx + 4, ty + 5, 2, 2, "gold")

    # Optional scarf/collar
    if scarf:
        c.box(tx - 1, ty, 12, 2, scarf)
        if leg_mode == "walk_a":
            c.box(tx - 4, ty + 1, 3, 2, scarf)
        elif leg_mode == "walk_b":
            c.box(tx - 5, ty - 1, 4, 2, scarf)
        else:
            c.box(tx - 3, ty + 1, 2, 3, scarf)

    # Legs & boots
    if leg_mode == "idle":
        c.box(ox + 12, oy + 24, 3, 4, pants)
        c.box(ox + 17, oy + 24, 3, 4, pants)
        c.box(ox + 11, oy + 28, 4, 2, boot)
        c.box(ox + 17, oy + 28, 4, 2, boot)
    elif leg_mode == "walk_a":
        # Left foot forward, right back
        c.box(ox + 10, oy + 24, 3, 4, pants)
        c.box(ox + 18, oy + 24, 3, 3, pants)
        c.box(ox + 9, oy + 28, 4, 2, boot)
        c.box(ox + 18, oy + 27, 4, 2, boot)
    elif leg_mode == "walk_b":
        # Jump / stride opposite
        c.box(ox + 13, oy + 23, 3, 4, pants)
        c.box(ox + 18, oy + 22, 3, 4, pants)
        c.box(ox + 12, oy + 27, 4, 2, boot)
        c.box(ox + 18, oy + 26, 4, 2, boot)
    elif leg_mode == "swing":
        # Wide lunge stance
        c.box(ox + 10, oy + 24, 3, 4, pants)
        c.box(ox + 19, oy + 24, 3, 4, pants)
        c.box(ox + 9, oy + 28, 4, 2, boot)
        c.box(ox + 19, oy + 28, 4, 2, boot)

    # Arms
    if swing_arm:
        # Back arm tucked, front arm extended right with sword slash arc
        c.box(tx - 2, ty + 2, 2, 4, tunic)
        c.set(tx - 2, ty + 5, skin)
        c.box(tx + 10, ty + 1, 4, 2, tunic_hi)
        c.box(tx + 13, ty + 1, 2, 2, skin)
        # Bright slash blade + motion arc (kept inside 32x32 bounds)
        c.line(tx + 14, ty + 1, tx + 18, ty - 3, "silver")
        c.line(tx + 15, ty + 1, tx + 19, ty - 2, "white")
        # Crescent slash trail
        for sy, sx in [(-6, 15), (-5, 17), (-3, 18), (-1, 19), (1, 19), (3, 18), (4, 16), (5, 14)]:
            c.set(tx + sx, ty + sy, "white" if abs(sy) < 3 else "cyan")
            c.set(tx + sx - 1, ty + sy, "cyan" if abs(sy) < 4 else "blue")
    else:
        if leg_mode == "walk_a":
            c.box(tx - 2, ty + 2, 2, 4, tunic)
            c.set(tx - 2, ty + 6, skin)
            c.box(tx + 10, ty + 1, 2, 4, tunic_hi)
            c.set(tx + 10, ty + 5, skin)
        elif leg_mode == "walk_b":
            c.box(tx - 2, ty, 2, 4, tunic)
            c.set(tx - 2, ty + 4, skin)
            c.box(tx + 10, ty + 2, 2, 4, tunic_hi)
            c.set(tx + 10, ty + 6, skin)
        else:
            c.box(tx - 2, ty + 1, 2, 5, tunic)
            c.set(tx - 2, ty + 6, skin)
            c.box(tx + 10, ty + 1, 2, 5, tunic_hi)
            c.set(tx + 10, ty + 6, skin)


def gen_characters_and_npcs() -> None:
    # player_sheet.png (128x32, 4 frames: idle, walk_a, walk_b/jump, swing)
    frames: List[PixelCanvas] = []
    configs = [
        (0, 0, "idle", False),
        (0, 1, "walk_a", False),
        (0, -1, "walk_b", False),
        (-2, 0, "swing", True),
    ]
    for ox, oy, mode, swing in configs:
        f = PixelCanvas(32, 32)
        _draw_human_base(
            f, ox=ox, oy=oy,
            hair="umber", hair_hi="bronze",
            skin="peach", skin_sh="tan",
            tunic="blue_dark", tunic_hi="blue",
            pants="slate_dark", boot="umber",
            leg_mode=mode, swing_arm=swing, scarf="red",
        )
        # Cute headband knot
        f.set(ox + 9, oy + 6, "red")
        f.set(ox + 8, oy + 7, "orange")
        f.add_outline("ink")
        frames.append(f)
    make_sheet(frames, "player_sheet.png")

    # npc_guide.png (32x32) — wise survival mentor in forest cloak + beard + lantern staff
    g = PixelCanvas(32, 32)
    _draw_human_base(
        g, ox=0, oy=0,
        hair="silver", hair_hi="white",
        skin="tan", skin_sh="clay",
        tunic="forest", tunic_hi="green",
        pants="pine", boot="umber",
        leg_mode="idle",
    )
    # Hooded cloak drape
    g.box(8, 5, 16, 4, "forest")
    g.box(9, 4, 14, 2, "green")
    g.box(9, 17, 14, 10, "green")
    g.line(10, 17, 10, 26, "lime")
    g.line(15, 17, 15, 26, "forest")
    g.box(14, 17, 4, 3, "gold")  # Cloak clasp
    # White beard
    g.box(12, 15, 8, 4, "silver")
    g.box(13, 16, 6, 4, "white")
    g.box(14, 20, 4, 2, "silver")
    # Wooden walking staff + glowing amber lantern
    g.line(25, 11, 25, 30, "bronze")
    g.line(24, 11, 24, 30, "umber")
    g.box(23, 7, 4, 4, "gold")
    g.box(24, 8, 2, 2, "yellow")
    g.set(24, 8, "white")
    g.add_outline("ink")
    g.save("npc_guide.png")

    # npc_miffie.png (32x32) — Miffie: cheerful girl in pink dress, cream apron, bow, slime jar
    m = PixelCanvas(32, 32)
    _draw_human_base(
        m, ox=0, oy=0,
        hair="terracotta", hair_hi="gold",
        skin="peach", skin_sh="tan",
        tunic="magenta", tunic_hi="salmon",
        pants="cream", boot="rust",
        leg_mode="idle",
    )
    # Cute flared skirt + cream apron
    m.box(10, 22, 12, 5, "magenta")
    m.line(11, 22, 20, 22, "salmon")
    m.box(13, 19, 6, 7, "cream")
    m.line(13, 25, 18, 25, "white")
    # Big hair bow on top
    m.box(12, 2, 3, 3, "neon_red")
    m.box(17, 2, 3, 3, "neon_red")
    m.box(15, 3, 2, 2, "yellow")
    # Cute side hair puffs
    m.box(7, 10, 3, 6, "terracotta")
    m.box(22, 10, 3, 6, "terracotta")
    m.set(8, 11, "gold")
    m.set(23, 11, "gold")
    # Holding mini lime slime jar
    m.box(23, 19, 5, 5, "cyan")
    m.box(24, 21, 3, 2, "lime")
    m.box(24, 18, 3, 1, "umber")
    m.set(24, 20, "white")
    m.add_outline("ink")
    m.save("npc_miffie.png")

    # npc_merchant.png (32x32) — cheerful trader with gold turban, royal vest, mustache, backpack
    t = PixelCanvas(32, 32)
    # Large merchant pack behind shoulders
    t.box(4, 13, 7, 13, "umber")
    t.box(5, 14, 5, 10, "bronze")
    t.line(5, 14, 9, 14, "tan")
    t.box(6, 17, 3, 2, "gold")
    _draw_human_base(
        t, ox=1, oy=0,
        hair="umber", hair_hi="bronze",
        skin="tan", skin_sh="clay",
        tunic="blue_dark", tunic_hi="gold",
        pants="plum_dark", boot="umber",
        leg_mode="idle",
    )
    # Ornate turban hat with red jewel & feather
    t.ellipse(16.5, 5.5, 8.0, 4.0, "gold")
    t.ellipse(16.5, 4.5, 6.5, 2.8, "yellow")
    t.box(15, 5, 3, 3, "red")
    t.set(16, 5, "white")
    t.line(21, 3, 24, 1, "cyan")
    # Friendly thick mustache
    t.box(12, 14, 4, 2, "umber")
    t.box(18, 14, 4, 2, "umber")
    # Royal vest & gold coin pouch
    t.box(12, 17, 10, 6, "crimson")
    t.box(15, 17, 4, 6, "cream")
    t.line(12, 17, 12, 22, "gold")
    t.line(21, 17, 21, 22, "gold")
    t.box(23, 22, 4, 4, "gold")
    t.set(24, 23, "yellow")
    t.set(25, 24, "orange")
    t.add_outline("ink")
    t.save("npc_merchant.png")


def _draw_slime_frame(
    f: PixelCanvas,
    cx: float,
    bottom_y: float,
    rx: float,
    ry: float,
    outer: str,
    mid: str,
    hi: str,
    eye_col: str = "ink",
    spark: str = "white",
    cheek: Optional[str] = "salmon",
    venom_spots: bool = False,
    drips: int = 0,
) -> None:
    cy = bottom_y - ry * 0.65
    f.ellipse(cx, cy, rx, ry, outer)
    # Flatten bottom slightly so it sits firmly when grounded
    for y in range(int(bottom_y) + 1, f.h):
        for x in range(f.w):
            f.data[y][x] = TRANSPARENT
    # Inner plump dome
    f.ellipse(cx, cy - ry * 0.12, rx * 0.85, ry * 0.82, mid)
    # Top translucent sheen crescent
    f.ellipse(cx - rx * 0.30, cy - ry * 0.42, rx * 0.35, ry * 0.25, hi)
    f.set(int(cx - rx * 0.38), int(cy - ry * 0.50), spark)
    f.set(int(cx - rx * 0.20), int(cy - ry * 0.60), spark)
    # Expressive cute/menacing eyes
    ex = int(round(rx * 0.36))
    ey = int(round(cy + ry * 0.05))
    f.box(int(cx) - ex - 1, ey, 2, 3, eye_col)
    f.box(int(cx) + ex - 1, ey, 2, 3, eye_col)
    f.set(int(cx) - ex - 1, ey, spark)
    f.set(int(cx) + ex - 1, ey, spark)
    if cheek:
        f.set(int(cx) - ex - 3, ey + 2, cheek)
        f.set(int(cx) + ex + 2, ey + 2, cheek)
    # Optional bubbles & poison drips
    if venom_spots:
        f.box(int(cx - rx * 0.5), int(cy - ry * 0.2), 2, 2, "lime")
        f.set(int(cx + rx * 0.45), int(cy - ry * 0.3), "lime")
        f.set(int(cx + rx * 0.25), int(cy + ry * 0.35), "yellow")
    for d in range(drips):
        dx = int(cx - rx * 0.5 + d * rx * 0.5)
        f.line(dx, int(bottom_y), dx, min(f.h - 2, int(bottom_y) + 2 + (d % 2)), "lime")


def gen_monsters() -> None:
    # 1. mob_green_slime_sheet.png (128x32: 4 bouncy frames)
    slime_poses = [
        (16.0, 29.0, 9.5, 8.2, 0),   # 0: plump idle
        (16.0, 29.0, 12.0, 5.8, 0),  # 1: anticipation squash
        (16.0, 22.0, 7.2, 11.2, 0),  # 2: high stretched jump
        (16.0, 26.0, 10.2, 7.5, 0),  # 3: falling wobble
    ]
    frames = []
    for cx, by, rx, ry, dr in slime_poses:
        f = PixelCanvas(32, 32)
        _draw_slime_frame(f, cx, by, rx, ry, "forest", "green", "lime", eye_col="ink", spark="white", cheek="salmon")
        f.add_outline("pine")
        frames.append(f)
    make_sheet(frames, "mob_green_slime_sheet.png")

    # 2. mob_grass_beetle_sheet.png (128x32: 4 crawl/charge frames)
    b_frames = []
    for idx in range(4):
        f = PixelCanvas(32, 32)
        bob = [0, 1, 1, -1][idx]
        tilt = 1 if idx == 2 else 0
        # 6 stubby legs
        leg_shift = [0, 1, -1, 1][idx]
        for lx in [10, 15, 20]:
            off = leg_shift if lx == 15 else -leg_shift
            f.line(lx, 24 + bob, lx + off, 29, "plum_dark")
            f.set(lx + off + 1, 29, "umber")
        # Carapace shell (bronze/rust armor with olive-green sheen)
        f.ellipse(15.5, 21.0 + bob + tilt, 9.5, 6.2, "umber")
        f.ellipse(15.0, 19.8 + bob + tilt, 8.6, 5.0, "rust")
        f.ellipse(13.5, 18.2 + bob + tilt, 5.8, 2.8, "terracotta")
        # Armored wing seam + sheen
        f.line(13, 16 + bob, 13, 25 + bob, "plum_dark")
        f.line(10, 17 + bob, 15, 17 + bob, "tan")
        f.set(11, 17 + bob, "yellow")
        # Beetle head & fierce horn pointing RIGHT
        f.ellipse(23.0, 22.0 + bob + tilt, 4.0, 4.0, "forest")
        f.set(24, 21 + bob + tilt, "yellow")
        f.set(25, 21 + bob + tilt, "red")
        # Horn
        hy = 18 + bob + (2 if idx == 2 else 0)
        f.line(25, 21 + bob + tilt, 29, hy, "cream")
        f.line(25, 22 + bob + tilt, 29, hy, "tan")
        f.set(29, hy - 1, "white")
        # Speed dust puff on charge frame 2
        if idx == 2:
            f.ellipse(4.5, 27.5, 2.5, 1.8, "cream")
            f.set(3, 25, "white")
            f.set(6, 24, "silver")
        f.add_outline("ink")
        b_frames.append(f)
    make_sheet(b_frames, "mob_grass_beetle_sheet.png")

    # 3. mob_venom_slime_sheet.png (128x32: 4 toxic purple-green jump frames)
    v_poses = [
        (16.0, 29.0, 9.8, 8.4, 1),
        (16.0, 29.0, 12.2, 5.8, 2),
        (16.0, 21.0, 7.2, 11.4, 3),
        (16.0, 26.0, 10.5, 7.4, 2),
    ]
    v_frames = []
    for cx, by, rx, ry, dr in v_poses:
        f = PixelCanvas(32, 32)
        _draw_slime_frame(
            f, cx, by, rx, ry,
            outer="purple_dark", mid="magenta", hi="lime",
            eye_col="yellow", spark="white", cheek=None,
            venom_spots=True, drips=dr,
        )
        # Cute wicked fangs
        fy = int(by - ry * 0.30)
        f.set(int(cx) - 2, fy, "white")
        f.set(int(cx) + 2, fy, "white")
        f.add_outline("ink")
        v_frames.append(f)
    make_sheet(v_frames, "mob_venom_slime_sheet.png")

    # 4. boss_venom_king_sheet.png (256x64: 4 frames of 64x64 giant crowned slime king)
    k_poses = [
        # (cx, bottom_y, rx, ry, crown_lift, slam_fx, drips)
        (32.0, 60.0, 21.0, 18.0, 0, False, 3),   # 0: regal heavy idle
        (32.0, 60.0, 26.0, 12.5, 1, False, 4),   # 1: wide angry anticipation squash
        (32.0, 48.0, 16.0, 21.0, -1, False, 5),  # 2: towering high jump
        (32.0, 60.0, 27.5, 13.5, 2, True, 5),    # 3: devastating slam shockwave
    ]
    k_frames = []
    for cx, by, rx, ry, crown_lift, slam_fx, drips in k_poses:
        f = PixelCanvas(64, 64)
        cy = by - ry * 0.65
        # Massive toxic slime body
        f.ellipse(cx, cy, rx, ry, "purple_dark")
        for y in range(int(by) + 1, 64):
            for x in range(64):
                f.data[y][x] = TRANSPARENT
        f.ellipse(cx, cy - ry * 0.10, rx * 0.86, ry * 0.82, "magenta")
        # Glowing acid-green core veins & bubbling spots
        f.ellipse(cx - rx * 0.35, cy - ry * 0.38, rx * 0.32, ry * 0.24, "lime")
        f.ellipse(cx - rx * 0.38, cy - ry * 0.44, rx * 0.16, ry * 0.12, "white")
        for sx, sy, sr in [(-0.55, 0.1, 2.5), (0.58, -0.15, 2.8), (0.45, 0.35, 2.0), (-0.15, 0.48, 2.2)]:
            f.ellipse(cx + rx * sx, cy + ry * sy, sr, sr * 0.9, "green")
            f.set(int(cx + rx * sx - 1), int(cy + ry * sy - 1), "lime")
        # Ornate fierce boss eyes
        ex = int(rx * 0.36)
        ey = int(cy - ry * 0.05)
        f.box(int(cx) - ex - 3, ey, 6, 5, "ink")
        f.box(int(cx) + ex - 3, ey, 6, 5, "ink")
        f.box(int(cx) - ex - 2, ey + 1, 4, 3, "yellow")
        f.box(int(cx) + ex - 2, ey + 1, 4, 3, "yellow")
        f.set(int(cx) - ex, ey + 1, "neon_red" if slam_fx else "white")
        f.set(int(cx) + ex, ey + 1, "neon_red" if slam_fx else "white")
        # Slanted angry eyebrows
        f.line(int(cx) - ex - 3, ey - 2, int(cx) - ex + 3, ey, "ink")
        f.line(int(cx) + ex + 3, ey - 2, int(cx) + ex - 3, ey, "ink")
        # Jagged grinning mouth with poison fangs
        my = int(cy + ry * 0.28)
        f.box(int(cx) - 8, my, 16, 4, "ink")
        f.line(int(cx) - 7, my + 2, int(cx) + 7, my + 2, "lime")
        for fx in [-6, -2, 2, 6]:
            f.box(int(cx) + fx, my, 2, 2, "white")
        # Giant dripping venom tendrils
        for d in range(drips):
            dx = int(cx - rx * 0.65 + d * (rx * 1.3 / max(1, drips - 1)))
            f.line(dx, int(by) - 1, dx, min(62, int(by) + 2 + (d % 2)), "lime")
            f.set(dx, min(62, int(by) + 1), "green")
        # Ornate Royal Gold Crown with crimson & cyan gems
        crown_y = max(3, int(cy - ry * 0.88 - 10 + crown_lift))
        cw = 22
        cx0 = int(cx) - cw // 2
        f.box(cx0, crown_y + 5, cw, 6, "orange")
        f.box(cx0, crown_y + 4, cw, 5, "gold")
        f.line(cx0 + 1, crown_y + 4, cx0 + cw - 2, crown_y + 4, "yellow")
        # 3 crown spikes
        spikes = [(cx0 + 1, 5), (cx0 + 8, 6), (cx0 + 16, 5)]
        for spx, spw in spikes:
            f.box(spx, crown_y + 1, spw, 4, "gold")
            f.box(spx + 1, crown_y - 1, spw - 2, 3, "yellow")
            f.set(spx + spw // 2, crown_y - 2, "white")
        # Jewels on crown band
        f.box(int(cx) - 1, crown_y + 6, 3, 2, "neon_red")
        f.set(int(cx) - 1, crown_y + 6, "white")
        f.set(cx0 + 4, crown_y + 6, "cyan")
        f.set(cx0 + cw - 5, crown_y + 6, "cyan")
        # Slam impact shockwave droplets
        if slam_fx:
            for sx, sy in [(3, 56), (5, 51), (2, 59), (58, 55), (60, 50), (61, 59)]:
                f.box(sx, sy, 2, 2, "lime")
                f.set(sx, sy, "white")
            f.line(1, 61, 9, 61, "lime")
            f.line(54, 61, 62, 61, "lime")
        f.add_outline("ink")
        k_frames.append(f)
    make_sheet(k_frames, "boss_venom_king_sheet.png")


# =============================================================================
# 5. ALL 18 ITEM ICONS (16x16)
# =============================================================================

def gen_icons() -> None:
    def save_icon(name: str, grid: Sequence[str], cmap: Dict[str, str], outline: str = "ink") -> None:
        c = PixelCanvas(16, 16)
        c.blit_grid(grid, cmap)
        if outline:
            c.add_outline(outline)
        c.save(f"icon_{name}.png")

    # 1. wood_axe
    save_icon("wood_axe", [
        "................",
        "......TTT.......",
        ".....TTBBW......",
        "....TTBBWW......",
        "....TBBBMWW.....",
        "....TBBBBW......",
        ".....TMBBB......",
        "......HMBB......",
        ".....HM.........",
        "....HM..........",
        "...HM...........",
        "..HM............",
        "..H.............",
        "................",
        "................",
        "................",
    ], {"T": "tan", "B": "bronze", "W": "cream", "M": "umber", "H": "bronze"})

    # 2. wood_pickaxe
    save_icon("wood_pickaxe", [
        "................",
        "................",
        "....TTTTTT......",
        "...TTBBBBTTT....",
        ".....TBBBMTTW...",
        ".......HMBBTT...",
        "......HM...BT...",
        ".....HM.....T...",
        "....HM..........",
        "...HM...........",
        "..HM............",
        "..H.............",
        "................",
        "................",
        "................",
        "................",
    ], {"T": "tan", "B": "bronze", "M": "umber", "W": "cream", "H": "terracotta"})

    # 3. wood_sword
    save_icon("wood_sword", [
        "................",
        "............WW..",
        "...........WTT..",
        "..........WTTB..",
        ".........WTTB...",
        "........WTTB....",
        ".......WTTB.....",
        "...GG.WTTB......",
        "...GTTTTB.......",
        "....GGGB........",
        "...HH.G.........",
        "..HH............",
        ".GG.............",
        "................",
        "................",
        "................",
    ], {"W": "cream", "T": "tan", "B": "bronze", "G": "umber", "H": "terracotta"})

    # 4. stone_sword
    save_icon("stone_sword", [
        "................",
        "............WW..",
        "...........WSS..",
        "..........WSSL..",
        ".........WSSLD..",
        "........WSSLD...",
        ".......WSSLD....",
        "...GG.WSSLD.....",
        "...GYYSSLD......",
        "....GGYLD.......",
        "...HH.G.........",
        "..HH............",
        ".YY.............",
        "................",
        "................",
        "................",
    ], {"W": "white", "S": "silver", "L": "steel", "D": "slate_dark", "G": "umber", "Y": "gold", "H": "bronze"})

    # 5. venom_blade
    save_icon("venom_blade", [
        "................",
        "............WW..",
        "...........WLL..",
        "..........WLGC..",
        ".........WLGPP..",
        "........WLGPPC..",
        ".......WLGPP....",
        "...PP.WLGPP.....",
        "...PYYLGPP......",
        "....PPGPP.......",
        "...HH.P.........",
        "..HH............",
        ".GG.............",
        "................",
        "................",
        "................",
    ], {"W": "white", "L": "lime", "G": "green", "C": "cyan", "P": "purple_dark", "Y": "yellow", "H": "slate_dark"})

    # 6. wood_shield
    save_icon("wood_shield", [
        "................",
        "....TTTTTT......",
        "...TBBBBBBT.....",
        "..TBBLGGGLBT....",
        "..TBGYYYYGBT....",
        "..TBGYLLGYBT....",
        "..TBGYYYYGBT....",
        "..TBBLGGGLBT....",
        "..TBBBBBBBBT....",
        "...TBBBBBBT.....",
        "...TMTTTTMT.....",
        "....TMMMMT......",
        ".....TMMT.......",
        "......TT........",
        "................",
        "................",
    ], {"T": "tan", "B": "bronze", "M": "umber", "L": "lime", "G": "green", "Y": "gold"})

    # 7. wood
    save_icon("wood", [
        "................",
        "................",
        "................",
        "........TTB.....",
        "......TTBBBB....",
        "....TTBBBBWCC...",
        "...TTBBBBWCTC...",
        "..TTBBBBWCMTC...",
        "..BBBBBBWCMTC...",
        "..BMMMMMWCTBC...",
        "...MMMMMMBCC....",
        "....MMMMMM......",
        "................",
        "................",
        "................",
        "................",
    ], {"T": "tan", "B": "bronze", "M": "umber", "W": "cream", "C": "terracotta"})

    # 8. stone
    save_icon("stone", [
        "................",
        "................",
        "................",
        "......WWW.......",
        "....WWSSSSL.....",
        "...WSSSSLLLD....",
        "..WSSLLLLLLDD...",
        "..SSLLLDDDDDD...",
        "..SSLLDDNNDDD...",
        "...SLDDDDNND....",
        "....DDDDDDD.....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "S": "silver", "L": "steel", "D": "slate", "N": "slate_dark"})

    # 9. herb
    save_icon("herb", [
        "................",
        "................",
        "......WY........",
        ".....WYYW.......",
        "......GG..LL....",
        "...LL.GG.LGG....",
        "..LGG.GG.GG.....",
        "...GG.GGLG......",
        "....GGGGG.......",
        ".....GGG........",
        ".....GFG........",
        "......F.........",
        "......F.........",
        "................",
        "................",
        "................",
    ], {"W": "white", "Y": "yellow", "L": "lime", "G": "green", "F": "forest"}, outline="pine")

    # 10. jelly
    save_icon("jelly", [
        "................",
        "................",
        "................",
        "......LLLL......",
        "....LLWWWWLL....",
        "...LWWGGGGGGGL..",
        "..LLGGGGGGGGGG..",
        "..GGGGGGGGGGGG..",
        "..GGGGFGGFGGGG..",
        "..GGGFFFFFFGGG..",
        "..GGFFFFFFFFGG..",
        "...FFFFFFFFFF...",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "L": "lime", "G": "green", "F": "forest"}, outline="pine")

    # 11. beetle_shell
    save_icon("beetle_shell", [
        "................",
        "................",
        ".....TTTTTT.....",
        "...TTRRRRRRTT...",
        "..TRWWWRRRRRRT..",
        "..TRWRRRMMRRRT..",
        "..TRRRRMMMRRRT..",
        "..TBBBMMTMMBBT..",
        "...BBBBMMBBBB...",
        "...BMMMMMMMMB...",
        "....MMMMMMMM....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "cream", "T": "terracotta", "R": "rust", "B": "bronze", "M": "umber"})

    # 12. venom_fang
    save_icon("venom_fang", [
        "................",
        "................",
        "....WWWW........",
        "...WCCCCW.......",
        "...WCCSSW.......",
        "....WCLLL.......",
        ".....WLLGG......",
        "......LLGG......",
        ".......LGP......",
        "........GG......",
        "........GP......",
        ".........L......",
        ".........G......",
        "................",
        "................",
        "................",
    ], {"W": "white", "C": "cream", "S": "silver", "L": "lime", "G": "green", "P": "magenta"})

    # 13. iron_ore
    save_icon("iron_ore", [
        "................",
        "................",
        "......DDD.......",
        "....DDWWSDD.....",
        "...DDSCCSDDD....",
        "..DDDSSSSDDDD...",
        "..DDNNNWCSNDD...",
        "..DDNNNCCSNDD...",
        "...DDNNSNNDD....",
        "....DDDDDDD.....",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "C": "cyan", "S": "silver", "D": "slate_dark", "N": "navy"})

    # 14. boss_core
    save_icon("boss_core", [
        "................",
        "......YYYY......",
        ".....YGLLGY.....",
        "...PYGWWWWGYP...",
        "..PPGLWLLWLGPP..",
        "..MMLWLLLLWLMM..",
        "..MMLWWLLWWLMM..",
        "..PPGLWWWWLGPP..",
        "...PYGGLLGGYP...",
        ".....YPGGPY.....",
        "......YYYY......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "L": "lime", "G": "green", "Y": "yellow", "P": "magenta", "M": "purple_dark"})

    # 15. wood_wall
    save_icon("wood_wall", [
        "................",
        "......W.........",
        "...W..T...W.....",
        "..TB.TBB.TB.....",
        "..TB.TBB.TB.....",
        "..CCCCCCCCC.....",
        "..TB.TBB.TB.....",
        "..TB.TBB.TB.....",
        "..TB.TBB.TB.....",
        "..CCCCCCCCC.....",
        "..TB.TBB.TB.....",
        "..SSSSSSSSS.....",
        "..SLLSSSLLS.....",
        "................",
        "................",
        "................",
    ], {"W": "cream", "T": "tan", "B": "bronze", "C": "umber", "S": "steel", "L": "silver"})

    # 16. hp_potion
    save_icon("hp_potion", [
        "................",
        "......TT........",
        ".....TTTT.......",
        "......SS........",
        "......SS........",
        ".....SCCCS......",
        "....SWWRRRS.....",
        "...SWWRRRRRS....",
        "...SWRRRRRNS....",
        "...SRRRRRNNS....",
        "...SRRRRNNNS....",
        "....SNNNNNS.....",
        ".....SSSSS......",
        "................",
        "................",
        "................",
    ], {"T": "tan", "S": "silver", "C": "cyan", "W": "white", "R": "red", "N": "crimson"})

    # 17. combo_scroll
    save_icon("combo_scroll", [
        "................",
        "....GGGGGG......",
        "...GCCCCCCGG....",
        "....CWCCCCWCG...",
        "....CBBBBBWCG...",
        "....CCCCCCCCG...",
        "....CBBCCBCC....",
        "....CCYCCCYCC...",
        "....CCCYCYCCC...",
        "....CCCCYCCCC...",
        "...GGGGCCCCCC...",
        "..GYYYYCCCCCC...",
        "...GGGGGGGGGG...",
        "................",
        "................",
        "................",
    ], {"G": "gold", "Y": "yellow", "C": "cream", "W": "white", "B": "rust"})

    # 18. combo_book_1
    save_icon("combo_book_1", [
        "................",
        "...BBBBBBBBBB...",
        "..BPRRRRRRRYYB..",
        "..BPRRRRRRRYRB..",
        "..BPRRYYYYYRRB..",
        "..BPRRYGGGYRRB..",
        "..BPRRYGWGYRRB..",
        "..BPRRYGGGYRRB..",
        "..BPRRYYYYYRRB..",
        "..BPRRRRRRRRRB..",
        "..BBCCCCCCCCBB..",
        "...BWWWWWWWWB...",
        "...BBBBBBBBBB...",
        "................",
        "................",
        "................",
    ], {"B": "umber", "P": "purple_dark", "R": "crimson", "Y": "gold", "G": "lime", "W": "white", "C": "cream"})


# =============================================================================
# 6. WAVE 2 ASSETS (13 ICONS + 12 WORLD/ENTITY/PET/BOSS = 25 NEW PNGS -> 68 TOTAL)
# =============================================================================

def gen_wave2_icons() -> None:
    def save_icon(name: str, grid: Sequence[str], cmap: Dict[str, str], outline: str = "ink") -> None:
        c = PixelCanvas(16, 16)
        c.blit_grid(grid, cmap)
        if outline:
            c.add_outline(outline)
        c.save(f"icon_{name}.png")

    # 1. coal
    save_icon("coal", [
        "................",
        "................",
        "................",
        "......DDD.......",
        "....DDSSSDD.....",
        "...DSSNNNNND....",
        "..DSNNNNNNKND...",
        "..DNNNNKKKKKND..",
        "..DKKNNKKOOKKD..",
        "...KKKKKKOKKD...",
        "....KKKKKKKK....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], {"D": "slate", "S": "silver", "N": "slate_dark", "K": "navy", "O": "orange"})

    # 2. iron_bar
    save_icon("iron_bar", [
        "................",
        "................",
        "................",
        "................",
        "......WWWWWSS...",
        "....WWSSSSSSLD..",
        "..WWSSSSSSSSLL..",
        "..SSLLLLLLLLDD..",
        "..SLLDDDDDDDDD..",
        "..DDDDDDDDDDNN..",
        "...DDDDNNNNN....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "S": "silver", "L": "steel", "D": "slate", "N": "slate_dark"})

    # 3. dark_bar
    save_icon("dark_bar", [
        "................",
        "................",
        "................",
        "................",
        "......MMMMMWW...",
        "....MMLLLLMPPD..",
        "..MMPPLLLMPPNN..",
        "..PPNNNNLLNNDD..",
        "..PNNDDDLLDDDD..",
        "..DDDDDDLLDDNN..",
        "...DDDDDNNDD....",
        "................",
        "................",
        "................",
        "................",
        "................",
    ], {"M": "magenta", "W": "white", "L": "lime", "P": "purple_dark", "N": "navy", "D": "slate_dark"})

    # 4. fire_gem
    save_icon("fire_gem", [
        "................",
        ".......Y........",
        "......YWY.......",
        ".....YWGGY......",
        "....OGGWWGO.....",
        "...ROGGYYGOR....",
        "..ROOGYYYYGOR...",
        "..RROOOGGOORR...",
        "...RRROOORRR....",
        "....RRRCORR.....",
        ".....RCCCR......",
        "......CRC.......",
        ".......C........",
        "................",
        "................",
        "................",
    ], {"Y": "yellow", "W": "white", "G": "gold", "O": "orange", "R": "red", "C": "crimson"})

    # 5. honey_bug
    save_icon("honey_bug", [
        "................",
        "................",
        "...WW.....WW....",
        "..WCCW...WCCW...",
        "...WWCGYGCWW....",
        ".....GGYGG......",
        "....GOYYYOG.....",
        "...OOMGGGMOO....",
        "...OOGGGGOOO....",
        "....OOMMMOO.....",
        ".....OYYOO......",
        "......OO........",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "C": "cyan", "Y": "yellow", "G": "gold", "O": "orange", "M": "umber"})

    # 6. pretzel
    save_icon("pretzel", [
        "................",
        "................",
        "....TTTWWTTT....",
        "...TBBTTTTBBT...",
        "..TBM.TBW.MBT...",
        "..TB..TBBT.BT...",
        "..TBW.BBBB.WT...",
        "...TBTTTTTTBT...",
        "...TMBTTWTTMT...",
        "....TBMMMMBT....",
        ".....TBBBBT.....",
        "......TTTT......",
        "................",
        "................",
        "................",
        "................",
    ], {"T": "terracotta", "B": "bronze", "M": "umber", "W": "cream"})

    # 7. iron_pickaxe
    save_icon("iron_pickaxe", [
        "................",
        "................",
        "....WWWWSS......",
        "...WWSSSSLSSS...",
        ".....SSLLDLSSW..",
        ".......HMLDSSL..",
        "......HM...LD...",
        ".....HM.....L...",
        "....HM..........",
        "...HM...........",
        "..HM............",
        "..H.............",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "S": "silver", "L": "steel", "D": "slate", "M": "umber", "H": "bronze"})

    # 8. iron_shield
    save_icon("iron_shield", [
        "................",
        "....WWWWWW......",
        "...WSSSSSSW.....",
        "..WSBBBBBBDS....",
        "..WSBYYYYBDS....",
        "..WSBYWWYBDS....",
        "..WSBYYYYBDS....",
        "..WSBBBBBBDS....",
        "..WSSDDDDDDS....",
        "...WSDDDDDS.....",
        "...WSSDDDDS.....",
        "....WSDDDS......",
        ".....WSSD.......",
        "......SS........",
        "................",
        "................",
    ], {"W": "white", "S": "silver", "D": "slate", "B": "blue_dark", "Y": "gold"})

    # 9. flame_greatsword
    save_icon("flame_greatsword", [
        "................",
        "...........WW...",
        "..........WYWO..",
        ".........WYGRO..",
        "........WYGRRO..",
        ".......WYGRRO...",
        "..OO..WYGRRO....",
        "..OYOWYGRRO.....",
        "...OGYYRRO......",
        "....OGGGO.......",
        "...HH.OO........",
        "..HH............",
        ".GG.............",
        "................",
        "................",
        "................",
    ], {"W": "white", "Y": "yellow", "G": "gold", "O": "orange", "R": "red", "H": "slate_dark"})

    # 10. spike_trap
    save_icon("spike_trap", [
        "................",
        "................",
        "................",
        ".......W........",
        "...W..WS...W....",
        "..WS..WS..WS....",
        "..WL..WL..WL....",
        "..SL..SL..SL....",
        "..SL..SL..SL....",
        ".TTTTTTTTTTTT...",
        ".BBBBBBBBBBBB...",
        ".MMMMMMMMMMMM...",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "S": "silver", "L": "steel", "T": "tan", "B": "bronze", "M": "umber"})

    # 11. arrow_turret
    save_icon("arrow_turret", [
        "................",
        "................",
        "....SS..W.......",
        "...SLSSSWWW.....",
        "...LLLLLLLLSS...",
        "...SLSSSWWW.....",
        "....SS..W.......",
        ".....TBBT.......",
        "....TBBBBT......",
        "...TTMMMMTT.....",
        "..TTB.MM.BTT....",
        "..MM..MM..MM....",
        "................",
        "................",
        "................",
        "................",
    ], {"W": "white", "S": "silver", "L": "steel", "T": "tan", "B": "bronze", "M": "umber"})

    # 12. slime_egg
    save_icon("slime_egg", [
        "................",
        "................",
        "......LLLL......",
        ".....LWLLLG.....",
        "....LWLLLLGG....",
        "...LLLLGGLLGG...",
        "...LLLGGGLLGG...",
        "..LLLLLLLLLLGF..",
        "..LLLLGGLLLGGF..",
        "..GLLGGGGLLGGF..",
        "...GGGGGGGGFF...",
        "....GGGGFFFF....",
        ".....FFFFFF.....",
        "................",
        "................",
        "................",
    ], {"W": "white", "L": "lime", "G": "green", "F": "forest"}, outline="pine")

    # 13. venom_egg
    save_icon("venom_egg", [
        "................",
        "................",
        "......MMMM......",
        ".....MWMMPP.....",
        "....MMMLMMPP....",
        "...MMMLLMPPPP...",
        "...MMMLMMLPPP...",
        "..MMMMMMLMMMPN..",
        "..PPMMLLLLMPPN..",
        "..PPPMMLLMPPPN..",
        "...PPPPMMPPPN...",
        "....PPPPNNNN....",
        ".....NNNNNN.....",
        "................",
        "................",
        "................",
    ], {"W": "white", "M": "magenta", "P": "purple_dark", "N": "navy", "L": "lime"})


def gen_wave2_world_and_entities() -> None:
    # 14. npc_gatekeeper.png (32x32) — stout Furnace Gatekeeper blacksmith
    gk = PixelCanvas(32, 32)
    _draw_human_base(
        gk, ox=0, oy=0,
        hair="slate_dark", hair_hi="slate",
        skin="tan", skin_sh="clay",
        tunic="rust", tunic_hi="terracotta",
        pants="slate_dark", boot="umber",
        leg_mode="idle",
    )
    # Heavy leather smithing apron over tunic
    gk.box(10, 17, 12, 10, "umber")
    gk.line(11, 18, 11, 25, "bronze")
    gk.box(14, 19, 4, 3, "gold")
    # Iron shoulder pauldrons
    gk.box(8, 16, 4, 4, "steel")
    gk.line(8, 16, 11, 16, "silver")
    gk.box(20, 16, 4, 4, "steel")
    gk.line(20, 16, 23, 16, "silver")
    # Blacksmith headband/helm with glowing amber goggles
    gk.box(8, 5, 16, 4, "slate_dark")
    gk.line(9, 5, 22, 5, "steel")
    gk.box(10, 6, 4, 3, "gold")
    gk.box(18, 6, 4, 3, "gold")
    gk.set(11, 7, "yellow")
    gk.set(19, 7, "yellow")
    # Forging tongs with glowing ember tip on right hand
    gk.line(24, 21, 27, 11, "steel")
    gk.line(25, 21, 28, 11, "slate")
    gk.box(26, 9, 3, 3, "orange")
    gk.set(27, 10, "yellow")
    gk.add_outline("ink")
    gk.save("npc_gatekeeper.png")

    # 15-16. prop_furnace_idle.png & prop_furnace_lit.png (32x32)
    def build_furnace(lit: bool) -> PixelCanvas:
        f = PixelCanvas(32, 32)
        # Chimney top
        f.box(12, 2, 8, 8, "slate_dark")
        f.box(13, 2, 5, 8, "slate")
        f.box(10, 1, 12, 3, "steel")
        f.line(10, 1, 21, 1, "silver")
        if lit:
            # Smoke & rising embers
            f.set(15, 1, "silver")
            f.set(18, 1, "orange")
            f.set(8, 3, "yellow")
            f.set(24, 4, "orange")
        # Stone furnace dome body
        f.box(4, 10, 24, 19, "slate_dark")
        f.box(5, 9, 22, 20, "slate")
        f.line(6, 9, 25, 9, "silver")
        # Stone brick pattern & rivets
        for by in [12, 18, 24]:
            f.line(5, by, 26, by, "navy")
        for bx in [11, 21]:
            f.line(bx, 9, bx, 12, "navy")
            f.line(bx - 3, 12, bx - 3, 18, "navy")
        # Heavy stone base pedestal
        f.box(2, 27, 28, 4, "navy")
        f.box(3, 26, 26, 3, "slate_dark")
        f.line(3, 26, 28, 26, "steel")
        # Side coal hopper box
        f.box(23, 20, 6, 6, "umber")
        f.set(24, 19, "ink")
        f.set(25, 19, "slate_dark")
        f.set(26, 19, "navy")
        f.set(27, 19, "orange" if lit else "slate")
        # Arched firebox mouth
        f.box(9, 15, 12, 11, "navy")
        f.ellipse(14.5, 16.5, 5.5, 4.5, "navy")
        if lit:
            f.ellipse(14.5, 20.5, 4.8, 5.2, "crimson")
            f.ellipse(14.5, 21.0, 3.8, 4.2, "orange")
            f.ellipse(14.5, 22.0, 2.5, 2.8, "gold")
            f.box(13, 22, 3, 3, "yellow")
            f.set(14, 23, "white")
            # Warm bounce light on iron arch
            f.line(9, 25, 20, 25, "gold")
            f.line(8, 17, 8, 25, "orange")
            f.line(21, 17, 21, 25, "orange")
        else:
            f.box(10, 17, 10, 8, "ink")
            f.box(11, 22, 8, 3, "slate_dark")
            f.set(12, 23, "slate")
            f.set(16, 24, "slate")
            # Cold iron grate bars
            for gx in [12, 15, 18]:
                f.line(gx, 16, gx, 25, "slate_dark")
        f.add_outline("ink")
        return f

    build_furnace(False).save("prop_furnace_idle.png")
    build_furnace(True).save("prop_furnace_lit.png")

    # 17. prop_incubator.png (32x32) — cozy straw nest + bronze cradle + heat lamp arch
    inc = PixelCanvas(32, 32)
    # Stone pedestal
    inc.box(5, 25, 22, 5, "slate_dark")
    inc.box(6, 24, 20, 4, "slate")
    inc.line(6, 24, 25, 24, "silver")
    # Arched copper heat lamp frame
    inc.box(5, 11, 2, 14, "umber")
    inc.box(25, 11, 2, 14, "umber")
    inc.box(6, 7, 20, 3, "bronze")
    inc.line(7, 7, 24, 7, "tan")
    # Hanging glowing cyan-yellow incubator lamp
    inc.box(13, 10, 6, 3, "gold")
    inc.box(14, 12, 4, 2, "yellow")
    inc.set(15, 12, "white")
    inc.set(14, 14, "cyan")
    inc.set(17, 14, "cyan")
    # Cozy woven golden straw nest bowl
    inc.ellipse(15.5, 22.0, 10.5, 4.5, "umber")
    inc.ellipse(15.5, 21.0, 9.5, 3.8, "bronze")
    inc.ellipse(15.5, 19.8, 8.2, 2.5, "gold")
    for sx in range(8, 24, 3):
        inc.line(sx, 19, sx + 1, 22, "yellow")
    # Cute speckled monster egg nestled inside
    inc.ellipse(15.5, 18.2, 4.2, 5.2, "green")
    inc.ellipse(15.0, 17.5, 3.2, 4.0, "lime")
    inc.set(14, 15, "white")
    inc.set(17, 18, "forest")
    inc.set(14, 19, "forest")
    inc.add_outline("ink")
    inc.save("prop_incubator.png")

    # 18-19. portal_arena.png & portal_survival.png (32x48)
    def make_w2_portal(
        filename: str,
        arch_dark: str, arch_mid: str, arch_hi: str,
        trim: str, v_out: str, v_mid: str, v_in: str, spark: str,
        arena_style: bool = False,
    ) -> None:
        p = PixelCanvas(32, 48)
        p.box(3, 42, 26, 4, arch_dark)
        p.box(4, 41, 24, 3, arch_mid)
        p.line(4, 41, 27, 41, arch_hi)
        # Pillars
        p.box(4, 15, 6, 26, arch_dark)
        p.box(5, 15, 4, 26, arch_mid)
        p.line(5, 15, 5, 40, arch_hi)
        p.box(22, 15, 6, 26, arch_dark)
        p.box(23, 15, 4, 26, arch_mid)
        p.line(23, 15, 23, 40, arch_hi)
        p.ellipse(15.5, 15.5, 11.5, 11.0, arch_dark)
        p.ellipse(15.5, 15.5, 10.5, 9.5, arch_mid)
        p.box(13, 3, 6, 5, arch_hi)
        p.set(15, 4, spark)
        if arena_style:
            # Flame braziers & demon horns
            p.line(5, 12, 2, 5, "cream")
            p.line(26, 12, 29, 5, "cream")
            p.box(2, 22, 3, 3, "orange")
            p.set(3, 21, "yellow")
            p.box(27, 22, 3, 3, "orange")
            p.set(28, 21, "yellow")
        else:
            # Fortified steel lanterns & shield crest
            p.box(1, 20, 4, 5, "cyan")
            p.set(2, 21, "white")
            p.box(27, 20, 4, 5, "cyan")
            p.set(28, 21, "white")
            p.box(14, 1, 4, 4, "gold")
        # Inner swirl vortex
        p.ellipse(15.5, 26.0, 8.0, 15.0, "ink")
        p.ellipse(15.5, 26.0, 7.2, 14.0, v_out)
        p.ellipse(15.5, 26.0, 5.2, 11.2, v_mid)
        p.ellipse(15.5, 25.5, 3.0, 7.2, v_in)
        for i in range(18):
            t = i * 0.48
            sx = int(round(15.5 + math.cos(t) * (1.5 + (i % 5) * 1.1)))
            sy = int(round(26.0 + math.sin(t) * (2.5 + (i % 6) * 1.8)))
            p.set(sx, sy, spark if i % 4 == 0 else "white" if i % 6 == 0 else v_in)
        for ry in [21, 29, 36]:
            p.set(6, ry, trim)
            p.set(25, ry, trim)
        p.add_outline("ink")
        p.save(filename)

    make_w2_portal(
        "portal_arena.png",
        arch_dark="plum_dark", arch_mid="crimson", arch_hi="gold",
        trim="orange", v_out="crimson", v_mid="orange", v_in="yellow", spark="white",
        arena_style=True,
    )
    make_w2_portal(
        "portal_survival.png",
        arch_dark="navy", arch_mid="slate_dark", arch_hi="silver",
        trim="cyan", v_out="navy", v_mid="blue_dark", v_in="cyan", spark="white",
        arena_style=False,
    )

    # 20. res_coal_rock.png (24x24)
    cr = PixelCanvas(24, 24)
    cr.ellipse(11.5, 15.0, 9.2, 7.0, "navy")
    cr.ellipse(10.0, 13.8, 7.0, 5.6, "slate_dark")
    cr.ellipse(15.2, 16.5, 4.8, 3.8, "navy")
    cr.ellipse(8.8, 11.4, 4.0, 2.5, "slate")
    # Glossy black coal seams with crisp steel highlights
    for chunk in [
        [(6, 12), (7, 11), (8, 11), (8, 12), (7, 13)],
        [(12, 10), (13, 10), (14, 11), (13, 12), (12, 12)],
        [(14, 15), (15, 14), (16, 15), (16, 16), (15, 16)],
        [(8, 17), (9, 16), (10, 17), (10, 18), (9, 18)],
    ]:
        for idx, (vx, vy) in enumerate(chunk):
            cr.set(vx, vy, "silver" if idx == 0 else "steel" if idx == 1 else "ink")
    cr.set(14, 15, "orange")  # tiny warm coal fleck
    cr.add_outline("ink")
    cr.save("res_coal_rock.png")

    # 21. placed_spike_trap.png (24x16)
    st = PixelCanvas(24, 16)
    # 4 sharp upward spikes
    for sx in [3, 8, 13, 18]:
        st.line(sx + 1, 3, sx + 1, 11, "white")
        st.line(sx + 2, 4, sx + 2, 11, "silver")
        st.line(sx, 7, sx, 11, "steel")
        st.line(sx + 3, 7, sx + 3, 11, "slate")
        st.set(sx + 1, 2, "white")
    # Timber base plank resting solidly at bottom
    st.box(1, 11, 22, 4, "bronze")
    st.line(2, 11, 21, 11, "tan")
    st.line(2, 14, 21, 14, "umber")
    for rx in [4, 10, 16, 20]:
        st.set(rx, 12, "silver")
    st.add_outline("ink")
    st.save("placed_spike_trap.png")

    # 22. placed_arrow_turret.png (24x24)
    at = PixelCanvas(24, 24)
    # Sturdy timber tripod/tower base
    at.box(7, 13, 10, 9, "umber")
    at.box(8, 13, 8, 8, "bronze")
    at.line(8, 13, 8, 20, "terracotta")
    at.box(4, 20, 16, 3, "slate_dark")
    at.line(5, 20, 18, 20, "steel")
    # Iron corner bands & swivel mount
    at.box(6, 12, 12, 2, "steel")
    at.line(7, 12, 16, 12, "silver")
    at.box(10, 9, 4, 4, "slate_dark")
    # Crossbow horizontal rail & taut steel bow arms pointing RIGHT
    at.box(6, 7, 12, 3, "bronze")
    at.line(6, 7, 17, 7, "tan")
    # Bow prod curve
    at.box(13, 3, 2, 11, "steel")
    at.line(13, 3, 13, 13, "silver")
    # Bowstring pulled back
    at.line(14, 3, 7, 8, "cream")
    at.line(14, 13, 7, 8, "cream")
    # Loaded silver crossbow bolt aiming right
    at.line(8, 8, 21, 8, "white")
    at.set(20, 7, "silver")
    at.set(20, 9, "silver")
    at.set(22, 8, "white")
    at.add_outline("ink")
    at.save("placed_arrow_turret.png")

    # 23. pet_green_slime_sheet.png (64x16: 4 frames of 16x16)
    p_slime_poses = [
        (7.5, 14.0, 5.2, 4.4),
        (7.5, 14.0, 6.2, 3.2),
        (7.5, 11.0, 4.2, 5.8),
        (7.5, 13.0, 5.4, 4.0),
    ]
    ps_frames = []
    for cx, by, rx, ry in p_slime_poses:
        f = PixelCanvas(16, 16)
        _draw_slime_frame(f, cx, by, rx, ry, "forest", "green", "lime", eye_col="ink", spark="white", cheek="salmon")
        f.add_outline("pine")
        ps_frames.append(f)
    make_sheet(ps_frames, "pet_green_slime_sheet.png")

    # 24. pet_venom_imp_sheet.png (64x16: 4 frames of 16x16)
    vi_frames = []
    for idx in range(4):
        f = PixelCanvas(16, 16)
        bob = [0, 1, -1, 0][idx]
        # Flapping bat wings
        wy = 6 + bob + [-1, -2, 1, 0][idx]
        f.line(3, wy, 6, 8 + bob, "purple_dark")
        f.line(2, wy + 1, 5, 9 + bob, "magenta")
        f.line(12, wy, 9, 8 + bob, "purple_dark")
        f.line(13, wy + 1, 10, 9 + bob, "magenta")
        # Round imp body
        f.ellipse(7.5, 8.5 + bob, 3.6, 4.0, "purple_dark")
        f.ellipse(7.5, 8.0 + bob, 2.8, 3.0, "magenta")
        # Tiny cream horns
        f.set(5, 3 + bob, "cream")
        f.set(6, 4 + bob, "tan")
        f.set(10, 3 + bob, "cream")
        f.set(9, 4 + bob, "tan")
        # Glowing yellow eyes
        f.set(6, 8 + bob, "yellow")
        f.set(9, 8 + bob, "yellow")
        # Toxic barbed tail
        f.line(8, 12 + bob, 11, 13 + bob, "green")
        f.set(12, 12 + bob, "lime")
        if idx == 3:
            # Venom cast sparkle
            f.set(14, 7, "lime")
            f.set(13, 6, "yellow")
        f.add_outline("ink")
        vi_frames.append(f)
    make_sheet(vi_frames, "pet_venom_imp_sheet.png")

    # 25. boss_arena_demon_sheet.png (256x64: 4 frames of 64x64)
    demon_frames = []
    for idx in range(4):
        f = PixelCanvas(64, 64)
        bob = [0, 3, -4, 2][idx]
        wing_lift = [0, 3, -6, 1][idx]
        # Jagged sweeping bat wings (left & right mirrored)
        for side in (-1, 1):
            wx0 = 32 + side * 10
            # Upper wing bone arching out & up
            f.line(wx0, 27 + bob, 32 + side * 26, 14 + bob + wing_lift, "crimson")
            f.line(wx0, 28 + bob, 32 + side * 27, 15 + bob + wing_lift, "plum_dark")
            f.line(32 + side * 26, 14 + bob + wing_lift, 32 + side * 28, 22 + bob + wing_lift, "plum_dark")
            # Wing membrane fill
            for t_step in range(1, 17):
                u = t_step / 16.0
                tx = int(round(wx0 + side * (16 * u)))
                ty_top = int(round((27 + bob) + (-13 + wing_lift) * u))
                ty_bot = int(round((38 + bob) + (-14 + wing_lift) * u + math.sin(u * math.pi * 2.0) * 2.5))
                if ty_bot >= ty_top:
                    f.line(tx, ty_top + 1, tx, ty_bot, "crimson" if t_step % 4 != 0 else "rust")
                    f.set(tx, ty_top, "orange")
                    f.set(tx, ty_bot, "plum_dark")
            # Wing tip claw
            f.set(32 + side * 26, 13 + bob + wing_lift, "cream")

        # Strong demon legs / airborne rocket jets
        if idx != 2:
            leg_h = max(6, 12 - max(0, bob))
            f.box(22, 46 + bob, 8, leg_h, "plum_dark")
            f.box(34, 46 + bob, 8, leg_h, "plum_dark")
            f.box(23, 46 + bob, 6, leg_h - 2, "crimson")
            f.box(35, 46 + bob, 6, leg_h - 2, "crimson")
            # Hoofed boots
            f.box(21, 46 + bob + leg_h - 2, 9, 3, "slate_dark")
            f.box(34, 46 + bob + leg_h - 2, 9, 3, "slate_dark")
            f.set(22, 46 + bob + leg_h - 2, "orange")
            f.set(41, 46 + bob + leg_h - 2, "orange")
        else:
            f.box(22, 44 + bob, 7, 8, "crimson")
            f.box(35, 44 + bob, 7, 8, "crimson")
            # Fiery launch jets underneath
            for jx in (25, 38):
                f.ellipse(jx, 53, 3.8, 5.5, "orange")
                f.ellipse(jx, 52, 2.2, 3.5, "yellow")
                f.set(jx, 51, "white")

        # Broad muscular V-taper demon torso (shoulders wider than waist!)
        for row in range(22):
            ry = 25 + bob + row
            if row < 10:
                hw = 14 - int(row * 0.25)
            elif row < 17:
                hw = 11 - int((row - 10) * 0.45)
            else:
                hw = 9
            f.line(32 - hw, ry, 32 + hw, ry, "crimson")
            if row < 4:
                f.line(32 - hw + 2, ry, 32 + hw - 2, ry, "red")
            f.set(32 - hw, ry, "plum_dark")
            f.set(32 + hw, ry, "plum_dark")
        # Gold armored waist belt & loincloth tabard
        f.box(22, 41 + bob, 20, 3, "slate_dark")
        f.line(23, 41 + bob, 40, 41 + bob, "gold")
        f.box(30, 41 + bob, 4, 3, "gold")
        f.box(29, 44 + bob, 6, 5, "crimson")
        f.line(29, 48 + bob, 34, 48 + bob, "orange")

        # Glowing cracked molten lava chest core
        f.ellipse(32, 33 + bob, 5.2, 4.8, "plum_dark")
        f.ellipse(32, 33 + bob, 4.2, 3.8, "orange")
        f.ellipse(32, 33 + bob, 2.8, 2.5, "yellow")
        f.box(31, 32 + bob, 2, 2, "white")
        # Lava ribs
        f.line(27, 32 + bob, 23, 30 + bob, "orange")
        f.line(37, 32 + bob, 41, 30 + bob, "orange")

        # Spiked armored shoulder pauldrons & clawed gauntlets
        arm_dy = -4 if idx == 3 else (2 if idx == 1 else 0)
        for side in (-1, 1):
            sx = 32 + side * 14
            f.ellipse(sx, 27 + bob, 5.0, 4.2, "slate_dark")
            f.ellipse(sx, 26 + bob, 3.5, 2.8, "steel")
            f.line(sx + side * 2, 24 + bob, sx + side * 4, 20 + bob, "gold")
            # Muscular upper arm + clawed fist
            fx = 32 + side * (17 + (2 if idx == 3 else 0))
            fy = 34 + bob + arm_dy
            f.box(fx - 3, fy, 6, 7, "crimson")
            f.box(fx - 3, fy + 4, 6, 4, "plum_dark")
            f.set(fx - 2, fy + 7, "orange")
            f.set(fx, fy + 8, "cream")
            f.set(fx + 2, fy + 7, "orange")

        # Head with menacing crown/brow + thick CURVED ivory demon horns
        f.ellipse(32, 19 + bob, 9.0, 7.5, "plum_dark")
        f.ellipse(32, 18 + bob, 7.8, 6.2, "crimson")
        f.ellipse(32, 16 + bob, 5.5, 3.5, "red")
        # Thick curved ram/demon horns (sweeping out then curving UP sharply!)
        for side in (-1, 1):
            # Base wedge (3px thick)
            f.box(32 + side * 7 - (1 if side < 0 else 0), 13 + bob, 3, 4, "tan")
            f.box(32 + side * 10 - (1 if side < 0 else 0), 11 + bob, 3, 3, "cream")
            f.box(32 + side * 12 - (1 if side < 0 else 0), 9 + bob, 2, 3, "cream")
            f.set(32 + side * 13, 8 + bob, "white")
            f.set(32 + side * 12, 7 + bob, "white")
            f.set(32 + side * 8, 15 + bob, "bronze")
        # Fierce burning yellow eyes + angled brows
        f.box(26, 17 + bob, 4, 3, "ink")
        f.box(34, 17 + bob, 4, 3, "ink")
        f.box(27, 18 + bob, 2, 2, "yellow")
        f.box(35, 18 + bob, 2, 2, "yellow")
        f.set(27, 18 + bob, "white")
        f.set(35, 18 + bob, "white")
        f.line(25, 15 + bob, 30, 17 + bob, "ink")
        f.line(39, 15 + bob, 34, 17 + bob, "ink")
        # Roaring jagged flame maw
        f.box(27, 22 + bob, 10, 3, "ink")
        f.line(28, 23 + bob, 36, 23 + bob, "orange")
        f.set(28, 22 + bob, "white")
        f.set(35, 22 + bob, "white")

        # Frame 1 charge aura / Frame 3 ground flame shockwaves
        if idx == 1:
            for cx, cy in [(14, 29), (48, 29), (31, 7)]:
                f.box(cx, cy + bob, 3, 3, "orange")
                f.set(cx + 1, cy + bob + 1, "yellow")
        if idx == 3:
            for sx in [3, 7, 11, 50, 54, 58]:
                f.box(sx, 56, 3, 4, "orange")
                f.set(sx + 1, 54, "yellow")
                f.set(sx + 1, 58, "red")
            f.line(2, 60, 16, 60, "gold")
            f.line(48, 60, 62, 60, "gold")
        f.add_outline("ink")
        demon_frames.append(f)
    make_sheet(demon_frames, "boss_arena_demon_sheet.png")


def main() -> None:
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    gen_tiles()
    gen_town_and_portals()
    gen_resources()
    gen_characters_and_npcs()
    gen_monsters()
    gen_icons()
    gen_wave2_icons()
    gen_wave2_world_and_entities()
    pngs = sorted(SPRITES_DIR.glob("*.png"))
    print(f"[gen_assets] Generated {len(pngs)} Endesga-32 pixel sprites in {SPRITES_DIR}")


if __name__ == "__main__":
    main()
