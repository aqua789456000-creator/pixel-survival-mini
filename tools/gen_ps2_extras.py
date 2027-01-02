#!/usr/bin/env python3
"""Generate authentic Pixel Survival Game 2 expansion sprites & punchy 8-bit SFX.

Reuses Endesga-32 PixelCanvas from tools/gen_assets.py and NES APU primitives
from tools/gen_sfx.py so every sprite is 100% crisp nearest-neighbor RGBA
pixel art and every WAV is 22050Hz 16-bit mono PCM.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT_DIR / "tools"))

import struct
import wave
from gen_assets import PAL, PixelCanvas, SPRITES_DIR  # noqa: E402
from gen_sfx import (  # noqa: E402
    AUDIO_DIR,
    LFSRNoise,
    SAMPLE_RATE,
    env_punch,
    exp_sweep,
    osc_nes_triangle,
    osc_pulse,
    quantize_8bit,
    render,
)


def write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = struct.pack(f"<{len(samples)}h", *[max(-32767, min(32767, int(round(s * 32767.0)))) for s in samples])
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(pcm)


def _outline(c: PixelCanvas, col: str = "ink") -> None:
    """Add crisp 1px dark outline around all opaque pixels."""
    coords = []
    for y in range(c.h):
        for x in range(c.w):
            if c.is_opaque(x, y):
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                if c.is_opaque(x + dx, y + dy):
                    coords.append((x, y))
                    break
    for x, y in coords:
        c.set(x, y, col)


def _save(c: PixelCanvas, filename: str) -> None:
    from PIL import Image

    img = Image.new("RGBA", (c.w, c.h))
    flat = [px for row in c.data for px in row]
    img.putdata(flat)
    img.save(SPRITES_DIR / filename)


def gen_sprites() -> None:
    # 1. Plunger (iconic PS2 starter weapon!)
    c = PixelCanvas(16, 16)
    for i in range(8):
        c.set(3 + i, 12 - i, "bronze")
        c.set(3 + i, 11 - i, "tan")
    c.rect(9, 2, 13, 6, "red")
    c.rect(10, 3, 12, 5, "crimson")
    c.set(10, 3, "salmon")
    c.set(11, 2, "salmon")
    c.rect(8, 5, 13, 7, "red")
    _outline(c)
    _save(c, "icon_plunger.png")

    # 2. Gradius (iconic classic short sword dropped by Slimes)
    c = PixelCanvas(16, 16)
    for i in range(9):
        c.set(5 + i, 10 - i, "silver")
        c.set(6 + i, 10 - i, "white")
        c.set(5 + i, 11 - i, "steel")
    c.set(14, 1, "white")
    # Gold crossguard
    c.set(3, 8, "gold")
    c.set(4, 9, "gold")
    c.set(5, 10, "yellow")
    c.set(6, 11, "gold")
    c.set(7, 12, "orange")
    # Hilt & pommel
    c.set(3, 11, "umber")
    c.set(4, 12, "umber")
    c.set(2, 13, "gold")
    _outline(c)
    _save(c, "icon_gradius.png")

    # 3. Bone
    c = PixelCanvas(16, 16)
    c.rect(3, 3, 5, 5, "white")
    c.rect(2, 5, 4, 6, "silver")
    c.rect(10, 10, 12, 12, "white")
    c.rect(11, 9, 13, 11, "silver")
    for i in range(6):
        c.set(5 + i, 5 + i, "white")
        c.set(5 + i, 6 + i, "silver")
        c.set(6 + i, 5 + i, "cream")
    _outline(c)
    _save(c, "icon_bone.png")

    # 4. Copper Ore
    c = PixelCanvas(16, 16)
    c.rect(4, 4, 11, 12, "slate")
    c.rect(3, 6, 12, 11, "slate_dark")
    c.rect(5, 5, 10, 10, "steel")
    for x, y in ((5, 6), (6, 6), (9, 8), (10, 8), (10, 9), (6, 10), (7, 10)):
        c.set(x, y, "orange")
    for x, y in ((5, 5), (9, 7), (6, 9)):
        c.set(x, y, "gold")
    _outline(c)
    _save(c, "icon_copper_ore.png")

    # 5. Copper Bar
    c = PixelCanvas(16, 16)
    c.rect(3, 6, 12, 11, "rust")
    c.rect(4, 5, 11, 9, "terracotta")
    c.rect(5, 5, 10, 7, "orange")
    c.rect(6, 5, 9, 6, "gold")
    c.set(7, 5, "yellow")
    _outline(c)
    _save(c, "icon_copper_bar.png")

    # 6. Copper Pickaxe
    c = PixelCanvas(16, 16)
    for i in range(8):
        c.set(3 + i, 12 - i, "bronze")
        c.set(3 + i, 11 - i, "tan")
    for x, y in ((6, 2), (7, 2), (8, 2), (9, 3), (10, 3), (11, 4), (12, 5), (12, 6), (13, 7), (13, 8)):
        c.set(x, y, "terracotta")
    for x, y in ((7, 2), (8, 3), (10, 4), (11, 5), (12, 6)):
        c.set(x, y, "gold")
    _outline(c)
    _save(c, "icon_copper_pickaxe.png")

    # 7. Copper Shield
    c = PixelCanvas(16, 16)
    c.rect(3, 2, 12, 10, "rust")
    c.rect(4, 3, 11, 11, "terracotta")
    c.rect(5, 11, 10, 12, "rust")
    c.rect(6, 12, 9, 13, "rust")
    c.rect(5, 4, 10, 9, "orange")
    c.rect(7, 5, 8, 8, "gold")
    c.set(7, 5, "yellow")
    _outline(c)
    _save(c, "icon_copper_shield.png")

    # 8. Wood Helmet
    c = PixelCanvas(16, 16)
    c.rect(4, 3, 11, 11, "bronze")
    c.rect(3, 5, 12, 11, "umber")
    c.rect(4, 4, 11, 9, "bronze")
    c.rect(5, 4, 10, 6, "tan")
    c.rect(5, 8, 10, 10, "ink")
    c.rect(7, 8, 8, 11, "bronze")
    _outline(c)
    _save(c, "icon_wood_helmet.png")

    # 9. Wood Armor
    c = PixelCanvas(16, 16)
    c.rect(4, 3, 11, 12, "bronze")
    c.rect(2, 4, 4, 8, "umber")
    c.rect(11, 4, 13, 8, "umber")
    c.rect(5, 4, 10, 11, "tan")
    c.rect(6, 3, 9, 4, "ink")
    c.rect(4, 9, 11, 10, "umber")
    c.set(7, 9, "gold")
    c.set(8, 9, "gold")
    _outline(c)
    _save(c, "icon_wood_armor.png")

    # 10. Copper Armor
    c = PixelCanvas(16, 16)
    c.rect(4, 3, 11, 12, "rust")
    c.rect(2, 4, 4, 8, "rust")
    c.rect(11, 4, 13, 8, "rust")
    c.rect(5, 4, 10, 11, "terracotta")
    c.rect(6, 5, 9, 8, "orange")
    c.rect(6, 3, 9, 4, "ink")
    c.rect(4, 9, 11, 10, "gold")
    c.set(7, 6, "yellow")
    _outline(c)
    _save(c, "icon_copper_armor.png")

    # 11. Silver Ring (HP Regen)
    c = PixelCanvas(16, 16)
    for ang in range(0, 360, 15):
        rad = math.radians(ang)
        x = int(round(7.5 + math.cos(rad) * 4.2))
        y = int(round(8.5 + math.sin(rad) * 4.2))
        c.set(x, y, "silver")
        c.set(x, y - 1 if y > 8 else y, "white")
    c.rect(6, 2, 9, 5, "cyan")
    c.set(7, 3, "white")
    _outline(c)
    _save(c, "icon_silver_ring.png")

    # 12. Silver Key & Gold Key
    for fname, body, hi, sh in (
        ("icon_silver_key.png", "silver", "white", "steel"),
        ("icon_gold_key.png", "gold", "yellow", "orange"),
    ):
        c = PixelCanvas(16, 16)
        c.rect(3, 3, 7, 7, body)
        c.rect(4, 4, 6, 6, "ink")
        c.set(4, 3, hi)
        c.set(5, 3, hi)
        for i in range(6):
            c.set(7 + i, 7 + i, body)
            c.set(8 + i, 7 + i, hi)
        c.set(11, 13, sh)
        c.set(12, 13, body)
        c.set(9, 11, sh)
        c.set(10, 12, body)
        _outline(c)
        _save(c, fname)

    # 13. Dust (craft fail byproduct)
    c = PixelCanvas(16, 16)
    c.rect(4, 9, 11, 12, "slate")
    c.rect(5, 7, 10, 11, "steel")
    c.rect(6, 6, 9, 9, "silver")
    c.set(4, 6, "steel")
    c.set(11, 7, "silver")
    c.set(8, 4, "silver")
    _outline(c)
    _save(c, "icon_dust.png")

    # 14. Survival Token
    c = PixelCanvas(16, 16)
    c.rect(4, 3, 11, 12, "green")
    c.rect(3, 4, 12, 11, "green")
    c.rect(5, 4, 10, 11, "lime")
    c.rect(6, 5, 9, 10, "yellow")
    c.rect(7, 6, 8, 9, "gold")
    _outline(c)
    _save(c, "icon_survival_token.png")

    # 15. Bomb Return Icon
    c = PixelCanvas(16, 16)
    c.rect(4, 6, 11, 13, "navy")
    c.rect(3, 7, 12, 12, "navy")
    c.rect(5, 7, 10, 11, "slate_dark")
    c.set(5, 8, "steel")
    c.set(6, 7, "white")
    c.rect(6, 4, 9, 6, "slate")
    c.set(8, 3, "tan")
    c.set(9, 2, "orange")
    c.set(10, 2, "yellow")
    c.set(11, 1, "red")
    _outline(c)
    _save(c, "icon_bomb.png")

    # 16. Copper Rock (24x24)
    c = PixelCanvas(24, 24)
    c.rect(4, 9, 19, 21, "slate_dark")
    c.rect(3, 12, 20, 21, "slate_dark")
    c.rect(5, 7, 18, 19, "slate")
    c.rect(7, 6, 16, 15, "steel")
    for ox, oy in ((7, 10), (14, 9), (11, 15), (16, 16), (6, 16)):
        c.rect(ox, oy, ox + 2, oy + 2, "terracotta")
        c.set(ox, oy, "gold")
        c.set(ox + 1, oy, "orange")
    _outline(c)
    _save(c, "res_copper_rock.png")

    # 17. Silver / Gold / Open Treasure Chests (24x20)
    for fname, body, trim, lock, opened in (
        ("prop_chest_silver.png", "slate", "silver", "cyan", False),
        ("prop_chest_gold.png", "rust", "gold", "yellow", False),
        ("prop_chest_open.png", "umber", "gold", "cream", True),
    ):
        c = PixelCanvas(24, 20)
        if not opened:
            c.rect(3, 6, 20, 18, body)
            c.rect(4, 4, 19, 9, trim)
            c.rect(5, 5, 18, 8, body)
            c.rect(3, 10, 20, 11, trim)
            c.rect(4, 6, 5, 18, trim)
            c.rect(18, 6, 19, 18, trim)
            c.rect(10, 9, 13, 13, lock)
            c.set(11, 10, "white")
        else:
            c.rect(3, 10, 20, 18, body)
            c.rect(4, 3, 19, 8, trim)
            c.rect(5, 4, 18, 7, "ink")
            c.rect(5, 10, 18, 12, "ink")
            c.rect(3, 10, 20, 11, trim)
            c.rect(4, 10, 5, 18, trim)
            c.rect(18, 10, 19, 18, trim)
        _outline(c)
        _save(c, fname)

    # 18. Portal Gatekeeper NPC (32x32)
    c = PixelCanvas(32, 32)
    # Robe
    c.rect(10, 15, 21, 29, "blue_dark")
    c.rect(12, 16, 19, 28, "blue")
    c.rect(15, 16, 16, 28, "gold")
    # Hood & Head
    c.rect(9, 4, 22, 15, "blue_dark")
    c.rect(11, 5, 20, 14, "blue")
    c.rect(12, 8, 19, 14, "peach")
    c.set(13, 10, "ink")
    c.set(18, 10, "ink")
    c.rect(13, 13, 18, 15, "white")  # beard
    # Glowing Staff
    c.rect(24, 8, 25, 29, "bronze")
    c.rect(23, 5, 26, 8, "cyan")
    c.set(24, 6, "white")
    _outline(c)
    _save(c, "npc_portal_keeper.png")

    # 19. Pink Slime 4-frame sheet (128x32) — Authentic PS2 Grasslands Slime!
    c = PixelCanvas(128, 32)
    poses = [
        (8, 15, 23, 29),   # idle
        (6, 18, 25, 29),   # squash
        (10, 9, 21, 26),   # jump stretch
        (8, 16, 23, 29),   # settle
    ]
    for f, (x0, y0, x1, y1) in enumerate(poses):
        ox = f * 32
        c.rect(ox + x0, y0 + 2, ox + x1, y1, "magenta")
        c.rect(ox + x0 + 1, y0, ox + x1 - 1, y1 - 1, "salmon")
        c.rect(ox + x0 + 3, y0 + 2, ox + x0 + 6, y0 + 4, "white")
        ey = y0 + (y1 - y0) // 2
        c.rect(ox + x0 + 3, ey, ox + x0 + 4, ey + 2, "ink")
        c.rect(ox + x1 - 4, ey, ox + x1 - 3, ey + 2, "ink")
        c.set(ox + x0 + 3, ey, "white")
        c.set(ox + x1 - 4, ey, "white")
    _outline(c)
    _save(c, "mob_pink_slime_sheet.png")

    # 20. Fira (flying flame mob, 128x32, 4 frames)
    c = PixelCanvas(128, 32)
    for f in range(4):
        ox = f * 32
        bob = (0, -2, -3, -1)[f]
        c.rect(ox + 9, 10 + bob, ox + 22, 23 + bob, "red")
        c.rect(ox + 11, 7 + bob, ox + 20, 21 + bob, "orange")
        c.rect(ox + 13, 5 + bob, ox + 18, 19 + bob, "gold")
        c.rect(ox + 14, 11 + bob, ox + 17, 17 + bob, "yellow")
        # Flame tail tips
        c.rect(ox + 13 + (f % 2), 3 + bob, ox + 16 + (f % 2), 6 + bob, "orange")
        # Eyes
        c.rect(ox + 12, 13 + bob, ox + 13, 15 + bob, "ink")
        c.rect(ox + 18, 13 + bob, ox + 19, 15 + bob, "ink")
    _outline(c)
    _save(c, "mob_fira_sheet.png")

    # 21. Mummy (charging bandage mob, 128x32, 4 frames)
    c = PixelCanvas(128, 32)
    for f in range(4):
        ox = f * 32
        step = (0, 2, 0, -2)[f]
        # Head
        c.rect(ox + 10, 5, ox + 21, 14, "cream")
        c.rect(ox + 10, 8, ox + 21, 9, "silver")
        c.rect(ox + 10, 12, ox + 21, 12, "steel")
        # Glowing angry eyes
        c.rect(ox + 12, 9, ox + 14, 10, "neon_red")
        c.rect(ox + 17, 9, ox + 19, 10, "neon_red")
        # Body
        c.rect(ox + 11, 15, ox + 20, 24, "cream")
        c.rect(ox + 11, 17, ox + 20, 18, "silver")
        c.rect(ox + 11, 21, ox + 20, 22, "steel")
        # Outstretched arms
        c.rect(ox + 6, 16, ox + 11, 18, "cream")
        # Legs
        c.rect(ox + 11 + step, 25, ox + 14 + step, 29, "silver")
        c.rect(ox + 17 - step, 25, ox + 20 - step, 29, "silver")
    _outline(c)
    _save(c, "mob_mummy_sheet.png")

    # 22. Rexy Boss (64x64 x 4 = 256x64) — Iconic Grasslands Green T-Rex!
    c = PixelCanvas(256, 64)
    for f in range(4):
        ox = f * 64
        bob = (0, -2, -5, 1)[f]
        leg_a = (0, 4, 2, -4)[f]
        # Tail
        c.rect(ox + 44, 34 + bob, ox + 59, 43 + bob, "forest")
        c.rect(ox + 48, 36 + bob, ox + 61, 41 + bob, "green")
        # Torso
        c.rect(ox + 22, 24 + bob, ox + 46, 48 + bob, "green")
        c.rect(ox + 24, 30 + bob, ox + 36, 46 + bob, "lime")  # belly
        # Spikes on back
        for sy in (22, 28, 34):
            c.rect(ox + 45, sy + bob, ox + 49, sy + 3 + bob, "gold")
        # Giant T-Rex Head (facing left)
        c.rect(ox + 6, 8 + bob, ox + 32, 26 + bob, "green")
        c.rect(ox + 8, 10 + bob, ox + 30, 20 + bob, "lime")
        # Snout & Teeth
        c.rect(ox + 6, 21 + bob, ox + 20, 25 + bob, "crimson")
        for tx in (8, 12, 16):
            c.rect(ox + tx, 20 + bob, ox + tx + 1, 22 + bob, "white")
        # Angry eye
        c.rect(ox + 15, 12 + bob, ox + 19, 16 + bob, "yellow")
        c.rect(ox + 16, 13 + bob, ox + 18, 15 + bob, "ink")
        # Tiny T-Rex arms
        c.rect(ox + 16, 32 + bob, ox + 23, 36 + bob, "forest")
        # Heavy Stomp Legs
        c.rect(ox + 24 + leg_a, 48, ox + 32 + leg_a, 60, "forest")
        c.rect(ox + 36 - leg_a, 48, ox + 44 - leg_a, 60, "green")
        c.rect(ox + 22 + leg_a, 58, ox + 32 + leg_a, 61, "cream")
        c.rect(ox + 34 - leg_a, 58, ox + 44 - leg_a, 61, "cream")
    _outline(c)
    _save(c, "boss_rexy_sheet.png")
    print("Generated 22 authentic Pixel Survival Game 2 expansion sprites OK!")


def gen_extra_sfx() -> None:
    # 1. Jump (crisp NES rising sweep)
    ph = 0.0
    def _jump(t: float, u: float) -> float:
        nonlocal ph
        freq = exp_sweep(210.0, 620.0, u ** 0.72)
        ph += freq / 22050.0
        env = env_punch(t, 0.004, 0.025, 0.095, punch=0.25)
        return quantize_8bit(osc_pulse(ph, 0.25) * 0.65 * env, 40)
    write_wav(AUDIO_DIR / "sfx_jump.wav", render(0.125, _jump))

    # 2. Crit hit (explosive dual-pulse metallic crunch + sub thump)
    ph1 = 0.0
    ph2 = 0.0
    lfsr = LFSRNoise(short_mode=True, seed=0x5F12)
    def _crit(t: float, u: float) -> float:
        nonlocal ph1, ph2
        f1 = exp_sweep(980.0, 140.0, u ** 0.65)
        f2 = exp_sweep(1480.0, 740.0, u)
        ph1 += f1 / 22050.0
        ph2 += f2 / 22050.0
        e_hit = env_punch(t, 0.002, 0.03, 0.14, punch=0.55)
        e_noise = env_punch(t, 0.001, 0.02, 0.09, punch=0.4)
        sig = (
            osc_pulse(ph1, 0.5) * 0.45 * e_hit
            + osc_pulse(ph2, 0.125) * 0.30 * e_hit
            + osc_nes_triangle(ph1 * 0.5) * 0.35 * e_hit
            + lfsr.sample(exp_sweep(9000.0, 1400.0, u)) * 0.40 * e_noise
        )
        return quantize_8bit(sig, 36)
    write_wav(AUDIO_DIR / "sfx_crit.wav", render(0.18, _crit))

    # 3. Chest open (classic bright 8-bit 5-note major-9th treasure fanfare)
    notes = (523.25, 659.25, 783.99, 1046.50, 1174.66)
    ph_c = 0.0
    def _chest(t: float, u: float) -> float:
        nonlocal ph_c
        idx = min(len(notes) - 1, int(t / 0.068))
        freq = notes[idx]
        ph_c += freq / 22050.0
        local_t = t - idx * 0.068
        dur = 0.22 if idx == len(notes) - 1 else 0.07
        env = env_punch(local_t, 0.004, dur * 0.35, dur * 0.65, punch=0.2)
        sig = (osc_pulse(ph_c, 0.25) * 0.55 + osc_nes_triangle(ph_c * 0.5) * 0.35) * env
        return quantize_8bit(sig, 48)
    write_wav(AUDIO_DIR / "sfx_chest.wav", render(0.50, _chest))

    # 4. Bomb return (authentic chunky 8-bit low explosion)
    lfsr_b = LFSRNoise(short_mode=False, seed=0x71A9)
    ph_b = 0.0
    def _bomb(t: float, u: float) -> float:
        nonlocal ph_b
        ph_b += exp_sweep(130.0, 34.0, u) / 22050.0
        env = env_punch(t, 0.005, 0.07, 0.32, punch=0.5)
        n = lfsr_b.sample(exp_sweep(4200.0, 320.0, u ** 0.8))
        sig = (n * 0.62 + osc_nes_triangle(ph_b) * 0.45) * env
        return quantize_8bit(sig, 24)
    write_wav(AUDIO_DIR / "sfx_bomb.wav", render(0.40, _bomb))

    # 5. Beef up sfx_hit_mob for maximum crisp impact punch!
    ph_m = 0.0
    ph_sub = 0.0
    lfsr_m = LFSRNoise(short_mode=False, seed=0x3B91)
    def _hit_mob(t: float, u: float) -> float:
        nonlocal ph_m, ph_sub
        ph_m += exp_sweep(560.0, 92.0, u ** 0.55) / 22050.0
        ph_sub += exp_sweep(185.0, 52.0, u ** 0.7) / 22050.0
        e1 = env_punch(t, 0.001, 0.024, 0.095, punch=0.55)
        en = env_punch(t, 0.001, 0.015, 0.065, punch=0.45)
        sig = (
            osc_pulse(ph_m, 0.5) * 0.48 * e1
            + osc_nes_triangle(ph_sub) * 0.45 * e1
            + lfsr_m.sample(exp_sweep(7200.0, 1100.0, u)) * 0.36 * en
        )
        return quantize_8bit(sig, 32)
    write_wav(AUDIO_DIR / "sfx_hit_mob.wav", render(0.125, _hit_mob))
    print("Generated 4 new SFX + upgraded punchy sfx_hit_mob.wav OK!")


if __name__ == "__main__":
    gen_sprites()
    gen_extra_sfx()
