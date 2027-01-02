#!/usr/bin/env python3
"""Automated asset & retro audio verifier for Pixel Survival Mini (Wave 1 + Wave 2).

Validates every PNG sprite (68 files), PCM WAV sound effect (15 files),
data JSON asset references (items/monsters/pets), and tools/sfx_preview.html
against docs/CONTRACTS.md Sections 4 & 7.2.
Exits 0 only if all hard checks pass; exits 1 on any violation.
"""

from __future__ import annotations

import json
import math
import struct
import sys
import wave
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    print("FATAL: Pillow (PIL) is required to run verify_assets.py", file=sys.stderr)
    sys.exit(2)


PROJECT_ROOT = Path(__file__).resolve().parent.parent
SPRITES_DIR = PROJECT_ROOT / "assets" / "sprites"
AUDIO_DIR = PROJECT_ROOT / "assets" / "audio"
TOOLS_DIR = PROJECT_ROOT / "tools"
DATA_DIR = PROJECT_ROOT / "data"

# (filename, expected_width, expected_height, frame_count_horizontal)
EXPECTED_SPRITES: list[tuple[str, int, int, int]] = [
    # --- Wave 1: 43 PNGs ---
    # 7 Tiles (16x16)
    ("tile_town_stone.png", 16, 16, 1),
    ("tile_grass_top.png", 16, 16, 1),
    ("tile_dirt.png", 16, 16, 1),
    ("tile_wood_platform.png", 16, 16, 1),
    ("tile_dark_top.png", 16, 16, 1),
    ("tile_dark_rock.png", 16, 16, 1),
    ("tile_dark_platform.png", 16, 16, 1),
    # 4 Town & Portals
    ("prop_town_house.png", 64, 48, 1),
    ("portal_grass.png", 32, 48, 1),
    ("portal_dark.png", 32, 48, 1),
    ("portal_town.png", 32, 48, 1),
    # 6 Resource & Placeable Props
    ("res_tree.png", 32, 48, 1),
    ("res_poison_tree.png", 32, 48, 1),
    ("res_rock.png", 24, 24, 1),
    ("res_iron_rock.png", 24, 24, 1),
    ("res_herb.png", 16, 16, 1),
    ("placed_wood_wall.png", 16, 32, 1),
    # 8 Characters, NPCs & Monsters
    ("player_sheet.png", 128, 32, 4),
    ("npc_guide.png", 32, 32, 1),
    ("npc_miffie.png", 32, 32, 1),
    ("npc_merchant.png", 32, 32, 1),
    ("mob_green_slime_sheet.png", 128, 32, 4),
    ("mob_grass_beetle_sheet.png", 128, 32, 4),
    ("mob_venom_slime_sheet.png", 128, 32, 4),
    ("boss_venom_king_sheet.png", 256, 64, 4),
    # 18 Wave 1 Item Icons (16x16)
    ("icon_wood_axe.png", 16, 16, 1),
    ("icon_wood_pickaxe.png", 16, 16, 1),
    ("icon_wood_sword.png", 16, 16, 1),
    ("icon_stone_sword.png", 16, 16, 1),
    ("icon_venom_blade.png", 16, 16, 1),
    ("icon_wood_shield.png", 16, 16, 1),
    ("icon_wood.png", 16, 16, 1),
    ("icon_stone.png", 16, 16, 1),
    ("icon_herb.png", 16, 16, 1),
    ("icon_jelly.png", 16, 16, 1),
    ("icon_beetle_shell.png", 16, 16, 1),
    ("icon_venom_fang.png", 16, 16, 1),
    ("icon_iron_ore.png", 16, 16, 1),
    ("icon_boss_core.png", 16, 16, 1),
    ("icon_wood_wall.png", 16, 16, 1),
    ("icon_hp_potion.png", 16, 16, 1),
    ("icon_combo_scroll.png", 16, 16, 1),
    ("icon_combo_book_1.png", 16, 16, 1),
    # --- Wave 2: 25 new PNGs (Total = 68) ---
    # 13 Wave 2 Item Icons (16x16)
    ("icon_coal.png", 16, 16, 1),
    ("icon_iron_bar.png", 16, 16, 1),
    ("icon_dark_bar.png", 16, 16, 1),
    ("icon_fire_gem.png", 16, 16, 1),
    ("icon_honey_bug.png", 16, 16, 1),
    ("icon_pretzel.png", 16, 16, 1),
    ("icon_iron_pickaxe.png", 16, 16, 1),
    ("icon_iron_shield.png", 16, 16, 1),
    ("icon_flame_greatsword.png", 16, 16, 1),
    ("icon_spike_trap.png", 16, 16, 1),
    ("icon_arrow_turret.png", 16, 16, 1),
    ("icon_slime_egg.png", 16, 16, 1),
    ("icon_venom_egg.png", 16, 16, 1),
    # 12 Wave 2 World / Entity Sprites
    ("npc_gatekeeper.png", 32, 32, 1),
    ("prop_furnace_idle.png", 32, 32, 1),
    ("prop_furnace_lit.png", 32, 32, 1),
    ("prop_incubator.png", 32, 32, 1),
    ("portal_arena.png", 32, 48, 1),
    ("portal_survival.png", 32, 48, 1),
    ("res_coal_rock.png", 24, 24, 1),
    ("placed_spike_trap.png", 24, 16, 1),
    ("placed_arrow_turret.png", 24, 24, 1),
    ("pet_green_slime_sheet.png", 64, 16, 4),
    ("pet_venom_imp_sheet.png", 64, 16, 4),
    ("boss_arena_demon_sheet.png", 256, 64, 4),
    # --- v1.0 Authentic PS2 Overhaul: 25 new PNGs (Total = 93) ---
    ("icon_plunger.png", 16, 16, 1),
    ("icon_gradius.png", 16, 16, 1),
    ("icon_bone.png", 16, 16, 1),
    ("icon_copper_ore.png", 16, 16, 1),
    ("icon_copper_bar.png", 16, 16, 1),
    ("icon_copper_pickaxe.png", 16, 16, 1),
    ("icon_copper_shield.png", 16, 16, 1),
    ("icon_wood_helmet.png", 16, 16, 1),
    ("icon_wood_armor.png", 16, 16, 1),
    ("icon_copper_armor.png", 16, 16, 1),
    ("icon_silver_ring.png", 16, 16, 1),
    ("icon_silver_key.png", 16, 16, 1),
    ("icon_gold_key.png", 16, 16, 1),
    ("icon_dust.png", 16, 16, 1),
    ("icon_survival_token.png", 16, 16, 1),
    ("icon_bomb.png", 16, 16, 1),
    ("res_copper_rock.png", 24, 24, 1),
    ("prop_chest_silver.png", 24, 20, 1),
    ("prop_chest_gold.png", 24, 20, 1),
    ("prop_chest_open.png", 24, 20, 1),
    ("npc_portal_keeper.png", 32, 32, 1),
    ("mob_pink_slime_sheet.png", 128, 32, 4),
    ("mob_fira_sheet.png", 128, 32, 4),
    ("mob_mummy_sheet.png", 128, 32, 4),
    ("boss_rexy_sheet.png", 256, 64, 4),
    # --- v2.0 PC-First Overhaul: 16 new PNGs (Total = 109) ---
    # 8 Distinct Playable Hero Sprite Sheets (128x32, 4 frames)
    ("hero_suit_man_sheet.png", 128, 32, 4),
    ("hero_nurse_sheet.png", 128, 32, 4),
    ("hero_cavemun_sheet.png", 128, 32, 4),
    ("hero_backstreet_sheet.png", 128, 32, 4),
    ("hero_pirate_sheet.png", 128, 32, 4),
    ("hero_soldier_sheet.png", 128, 32, 4),
    ("hero_dark_knight_sheet.png", 128, 32, 4),
    ("hero_ninja_sheet.png", 128, 32, 4),
    # 8 Multi-Layer Map Tiles & Interactive Props
    ("tile_cave_stone.png", 16, 16, 1),
    ("tile_cave_bg.png", 16, 16, 1),
    ("tile_bridge_wood.png", 16, 16, 1),
    ("prop_pot.png", 16, 16, 1),
    ("prop_stone_trap.png", 24, 24, 1),
    ("prop_cracked_wall.png", 24, 48, 1),
    ("prop_hero_shrine.png", 32, 40, 1),
    ("prop_ninja_shrine.png", 32, 40, 1),
    # --- v2.1 Gear & Endgame Evolution Expansion: 25 new PNGs (Total = 134) ---
    ("icon_bone_club.png", 16, 16, 1),
    ("icon_beetle_axe.png", 16, 16, 1),
    ("icon_iron_claymore.png", 16, 16, 1),
    ("icon_shadow_dagger.png", 16, 16, 1),
    ("icon_silver_blade.png", 16, 16, 1),
    ("icon_dragon_slayer.png", 16, 16, 1),
    ("icon_master_sword.png", 16, 16, 1),
    ("icon_plague_fang.png", 16, 16, 1),
    ("icon_abyss_scythe.png", 16, 16, 1),
    ("icon_ember_blade.png", 16, 16, 1),
    ("icon_solar_calamity.png", 16, 16, 1),
    ("icon_beetle_mail.png", 16, 16, 1),
    ("icon_iron_armor.png", 16, 16, 1),
    ("icon_titan_armor.png", 16, 16, 1),
    ("icon_bone_buckler.png", 16, 16, 1),
    ("icon_aegis_shield.png", 16, 16, 1),
    ("icon_slime_cap.png", 16, 16, 1),
    ("icon_iron_helmet.png", 16, 16, 1),
    ("icon_dragon_crown.png", 16, 16, 1),
    ("icon_copper_band.png", 16, 16, 1),
    ("icon_ruby_ring.png", 16, 16, 1),
    ("icon_phoenix_ring.png", 16, 16, 1),
    ("icon_venom_ring.png", 16, 16, 1),
    ("icon_shadow_ring.png", 16, 16, 1),
    ("icon_chaos_ring.png", 16, 16, 1),
]

EXPECTED_AUDIO: list[str] = [
    # Wave 1 (11 WAVs)
    "sfx_swing.wav",
    "sfx_chop.wav",
    "sfx_mine.wav",
    "sfx_hit_mob.wav",
    "sfx_player_hurt.wav",
    "sfx_slime_jump.wav",
    "sfx_pickup.wav",
    "sfx_craft_ok.wav",
    "sfx_craft_fail.wav",
    "sfx_quest_done.wav",
    "sfx_ui_click.wav",
    # Wave 2 (4 new WAVs)
    "sfx_smelt_done.wav",
    "sfx_egg_hatch.wav",
    "sfx_turret_shoot.wav",
    "sfx_boss_warning.wav",
    # v1.0 Authentic PS2 Overhaul (4 new WAVs -> 19 total)
    "sfx_jump.wav",
    "sfx_crit.wav",
    "sfx_chest.wav",
    "sfx_bomb.wav",
]

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
ALLOWED_SAMPLE_RATES = {22050, 44100}


def verify_sprites() -> tuple[list[str], list[str], int]:
    errors: list[str] = []
    warnings: list[str] = []
    passed = 0

    assert len(EXPECTED_SPRITES) == 134, f"Expected 134 sprites in contract, got {len(EXPECTED_SPRITES)}"

    for filename, exp_w, exp_h, frames in EXPECTED_SPRITES:
        path = SPRITES_DIR / filename
        if not path.is_file():
            errors.append(f"[SPRITE MISSING] assets/sprites/{filename}")
            continue

        raw = path.read_bytes()
        if not raw.startswith(PNG_MAGIC):
            errors.append(f"[SPRITE INVALID PNG] assets/sprites/{filename}: bad PNG header")
            continue

        try:
            with Image.open(path) as img:
                img.load()
                w, h = img.size
                mode = img.mode
                if (w, h) != (exp_w, exp_h):
                    errors.append(
                        f"[SPRITE SIZE MISMATCH] assets/sprites/{filename}: "
                        f"got {w}x{h}, expected {exp_w}x{exp_h}"
                    )
                    continue

                if mode != "RGBA":
                    warnings.append(
                        f"[SPRITE MODE] assets/sprites/{filename}: mode is {mode} (contract prefers RGBA)"
                    )

                rgba = img.convert("RGBA")
                get_px = getattr(rgba, "get_flattened_data", rgba.getdata)
                pixels = list(get_px())
                visible_pixels = [px for px in pixels if px[3] > 0]
                if not visible_pixels:
                    errors.append(
                        f"[SPRITE BLANK] assets/sprites/{filename}: 100% transparent (0 visible pixels)"
                    )
                    continue

                unique_colors = {(r, g, b) for r, g, b, _a in visible_pixels}
                if len(unique_colors) < 2:
                    warnings.append(
                        f"[SPRITE FLAT] assets/sprites/{filename}: only {len(unique_colors)} visible RGB color(s)"
                    )

                if frames > 1:
                    frame_w = w // frames
                    frame_ok = True
                    frame_hashes = set()
                    for idx in range(frames):
                        crop = rgba.crop((idx * frame_w, 0, (idx + 1) * frame_w, h))
                        c_get_px = getattr(crop, "get_flattened_data", crop.getdata)
                        f_pixels = list(c_get_px())
                        f_vis = sum(1 for px in f_pixels if px[3] > 0)
                        if f_vis == 0:
                            errors.append(
                                f"[SPRITE SHEET EMPTY FRAME] assets/sprites/{filename}: "
                                f"frame {idx} ({frame_w}x{h}) is completely transparent"
                            )
                            frame_ok = False
                        frame_hashes.add(crop.tobytes())
                    if not frame_ok:
                        continue
                    if len(frame_hashes) < 2:
                        warnings.append(
                            f"[SPRITE SHEET STATIC] assets/sprites/{filename}: all {frames} frames are identical"
                        )

                passed += 1
        except Exception as exc:
            errors.append(f"[SPRITE READ ERROR] assets/sprites/{filename}: {exc}")

    # Verify furnace idle vs lit sprites are visually distinct
    idle_p = SPRITES_DIR / "prop_furnace_idle.png"
    lit_p = SPRITES_DIR / "prop_furnace_lit.png"
    if idle_p.is_file() and lit_p.is_file():
        if idle_p.read_bytes() == lit_p.read_bytes():
            warnings.append("[SPRITE DUPLICATE] prop_furnace_idle.png and prop_furnace_lit.png are identical")

    return errors, warnings, passed


def verify_audio() -> tuple[list[str], list[str], int]:
    errors: list[str] = []
    warnings: list[str] = []
    passed = 0

    assert len(EXPECTED_AUDIO) == 19, f"Expected 19 audio files in contract, got {len(EXPECTED_AUDIO)}"

    for filename in EXPECTED_AUDIO:
        path = AUDIO_DIR / filename
        if not path.is_file():
            errors.append(f"[AUDIO MISSING] assets/audio/{filename}")
            continue

        raw = path.read_bytes()
        if len(raw) < 44:
            errors.append(f"[AUDIO TOO SMALL] assets/audio/{filename}: {len(raw)} bytes (< 44)")
            continue

        if raw[0:4] != b"RIFF" or raw[8:12] != b"WAVE":
            errors.append(f"[AUDIO INVALID HEADER] assets/audio/{filename}: missing RIFF/WAVE magic")
            continue

        # Verify AudioManager.gd fallback compatibility: standard PCM fmt chunk at byte 12
        if raw[12:16] != b"fmt ":
            warnings.append(
                f"[AUDIO CHUNK ORDER] assets/audio/{filename}: chunk at offset 12 is {raw[12:16]!r} (expected b'fmt ')"
            )
        else:
            audio_fmt = struct.unpack_from("<H", raw, 20)[0]
            if audio_fmt != 1:
                errors.append(
                    f"[AUDIO NON-PCM] assets/audio/{filename}: format tag {audio_fmt} (expected 1 = PCM)"
                )
                continue

        try:
            with wave.open(str(path), "rb") as wf:
                channels = wf.getnchannels()
                sampwidth = wf.getsampwidth()
                framerate = wf.getframerate()
                nframes = wf.getnframes()
                comp_type = wf.getcomptype()
                frames_bytes = wf.readframes(nframes)
        except Exception as exc:
            errors.append(f"[AUDIO WAV PARSE ERROR] assets/audio/{filename}: {exc}")
            continue

        file_errors = []
        if comp_type != "NONE":
            file_errors.append(f"compression={comp_type} (expected NONE)")
        if channels != 1:
            file_errors.append(f"channels={channels} (expected 1 mono)")
        if sampwidth != 2:
            file_errors.append(f"sampwidth={sampwidth} bytes (expected 2 = 16-bit PCM)")
        if framerate not in ALLOWED_SAMPLE_RATES:
            file_errors.append(f"sample_rate={framerate}Hz (expected 22050 or 44100)")
        if nframes <= 0:
            file_errors.append("0 audio frames")

        if file_errors:
            errors.append(f"[AUDIO FORMAT ERROR] assets/audio/{filename}: " + "; ".join(file_errors))
            continue

        duration = nframes / float(framerate)
        sample_count = len(frames_bytes) // 2
        if sample_count == 0:
            errors.append(f"[AUDIO EMPTY DATA] assets/audio/{filename}: 0 PCM samples")
            continue

        samples = struct.unpack(f"<{sample_count}h", frames_bytes[: sample_count * 2])
        peak = max(abs(s) for s in samples)
        rms = math.sqrt(sum(s * s for s in samples) / float(sample_count)) / 32768.0
        if peak == 0 or rms < 1e-4:
            errors.append(
                f"[AUDIO SILENT] assets/audio/{filename}: peak={peak}, rms={rms:.6f} (silent WAV)"
            )
            continue

        if duration < 0.015:
            warnings.append(f"[AUDIO SHORT] assets/audio/{filename}: duration={duration:.3f}s")
        elif duration > 5.0:
            warnings.append(f"[AUDIO LONG] assets/audio/{filename}: duration={duration:.3f}s")

        passed += 1

    return errors, warnings, passed


def verify_tools_and_data_refs() -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []

    preview_html = TOOLS_DIR / "sfx_preview.html"
    if not preview_html.is_file():
        errors.append("[TOOL MISSING] tools/sfx_preview.html does not exist")
    else:
        content = preview_html.read_text(encoding="utf-8", errors="replace")
        if len(content.strip()) < 50 or "<html" not in content.lower():
            errors.append("[TOOL INVALID] tools/sfx_preview.html does not look like valid HTML")
        else:
            missing_refs = [f for f in EXPECTED_AUDIO if f not in content and f.replace(".wav", "") not in content]
            if missing_refs:
                warnings.append(
                    f"[TOOL PREVIEW] tools/sfx_preview.html does not mention: {', '.join(missing_refs)}"
                )

    for script_name in ("gen_assets.py", "gen_sfx.py"):
        if not (TOOLS_DIR / script_name).is_file():
            warnings.append(f"[TOOL NOTICE] tools/{script_name} not found")

    # Cross-check data JSON references against actual asset files
    items_path = DATA_DIR / "items.json"
    if items_path.is_file():
        items = json.loads(items_path.read_text(encoding="utf-8"))
        for item_id, item_def in items.items():
            icon_res = item_def.get("icon", "")
            if icon_res.startswith("res://"):
                disk_path = PROJECT_ROOT / icon_res[len("res://") :]
                if not disk_path.is_file():
                    errors.append(f"[DATA REF MISSING] items.json[{item_id}].icon -> {icon_res}")

    monsters_path = DATA_DIR / "monsters.json"
    if monsters_path.is_file():
        monsters = json.loads(monsters_path.read_text(encoding="utf-8"))
        for mob_id, mob_def in monsters.items():
            sheet_res = mob_def.get("sprite_sheet", "")
            if sheet_res.startswith("res://"):
                disk_path = PROJECT_ROOT / sheet_res[len("res://") :]
                if not disk_path.is_file():
                    errors.append(f"[DATA REF MISSING] monsters.json[{mob_id}].sprite_sheet -> {sheet_res}")

    pets_path = DATA_DIR / "pets.json"
    if pets_path.is_file():
        pets = json.loads(pets_path.read_text(encoding="utf-8"))
        for pet_id, pet_def in pets.items():
            sheet_res = pet_def.get("sprite_sheet", "")
            if sheet_res.startswith("res://"):
                disk_path = PROJECT_ROOT / sheet_res[len("res://") :]
                if not disk_path.is_file():
                    errors.append(f"[DATA REF MISSING] pets.json[{pet_id}].sprite_sheet -> {sheet_res}")

    heroes_path = DATA_DIR / "heroes.json"
    if not heroes_path.is_file():
        errors.append("[DATA MISSING] data/heroes.json does not exist")
    else:
        heroes = json.loads(heroes_path.read_text(encoding="utf-8"))
        if len(heroes) < 8:
            errors.append(f"[DATA INVALID] data/heroes.json has {len(heroes)} heroes (expected >= 8)")
        for hero_id, hero_def in heroes.items():
            sheet_res = hero_def.get("sprite_sheet", "")
            if sheet_res.startswith("res://"):
                disk_path = PROJECT_ROOT / sheet_res[len("res://") :]
                if not disk_path.is_file():
                    errors.append(f"[DATA REF MISSING] heroes.json[{hero_id}].sprite_sheet -> {sheet_res}")

    evo_path = DATA_DIR / "evolutions.json"
    if not evo_path.is_file():
        errors.append("[DATA MISSING] data/evolutions.json does not exist")
    else:
        evos = json.loads(evo_path.read_text(encoding="utf-8"))
        if len(evos.get("chains", [])) < 8:
            errors.append(f"[DATA INVALID] data/evolutions.json has {len(evos.get('chains', []))} chains (expected >= 8)")

    return errors, warnings


def main() -> int:
    print("=== Pixel Survival Mini: Asset & Audio Verification (Wave 1 + Wave 2 + v2.1 PC) ===")
    s_err, s_warn, s_pass = verify_sprites()
    a_err, a_warn, a_pass = verify_audio()
    t_err, t_warn = verify_tools_and_data_refs()

    all_errors = s_err + a_err + t_err
    all_warnings = s_warn + a_warn + t_warn

    print(f"Sprites verified : {s_pass}/{len(EXPECTED_SPRITES)}")
    print(f"Audio verified   : {a_pass}/{len(EXPECTED_AUDIO)}")
    print(f"Warnings         : {len(all_warnings)}")
    print(f"Errors           : {len(all_errors)}")

    if all_warnings:
        print("\n--- Warnings ---")
        for w in all_warnings:
            print(f"  WARN: {w}")

    if all_errors:
        print("\n--- Failures ---")
        for e in all_errors:
            print(f"  FAIL: {e}")
        print("\nRESULT: FAILED")
        return 1

    print(f"\nRESULT: ALL ASSET & AUDIO CHECKS PASSED ({len(EXPECTED_SPRITES)} PNGs + {len(EXPECTED_AUDIO)} WAVs + sfx_preview.html)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
