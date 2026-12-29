#!/usr/bin/env python3
"""SFXR / NES APU-inspired 8-bit chiptune SFX synthesizer for Pixel Survival Mini.

Synthesizes all 11 canonical 16-bit PCM mono WAV files (22050 Hz) into assets/audio/
using pure Python stdlib (wave, struct, math, random):
  - 12.5% / 25% / 50% duty-cycle pulse waves
  - NES 16-step quantized triangle wave
  - 15-bit stepped LFSR pseudo-random noise
  - Exponential pitch slides, dual-tone jumps, fast major-triad arpeggios
  - Attack/Punch/Sustain/Decay envelopes + 8-bit DAC amplitude quantization grit
"""

from __future__ import annotations

import math
import struct
import wave
from pathlib import Path
from typing import Callable, List, Sequence, Tuple

ROOT_DIR = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT_DIR / "assets" / "audio"
SAMPLE_RATE = 22050


class LFSRNoise:
    """Classic 15-bit NES-style linear-feedback shift register noise generator."""

    def __init__(self, short_mode: bool = False, seed: int = 0x4ACE) -> None:
        self.reg = seed & 0x7FFF
        self.short_mode = short_mode
        self.accum = 0.0
        self.out = 1.0

    def sample(self, clock_hz: float, sr: int = SAMPLE_RATE) -> float:
        self.accum += clock_hz / sr
        while self.accum >= 1.0:
            self.accum -= 1.0
            tap = 6 if self.short_mode else 1
            feedback = ((self.reg & 1) ^ ((self.reg >> tap) & 1)) & 1
            self.reg = (self.reg >> 1) | (feedback << 14)
            self.out = 1.0 if (self.reg & 1) else -1.0
        return self.out


def osc_pulse(phase: float, duty: float = 0.25) -> float:
    return 1.0 if (phase % 1.0) < duty else -1.0


def osc_nes_triangle(phase: float) -> float:
    """True 16-level quantized NES APU triangle wave."""
    p = phase % 1.0
    if p < 0.5:
        step = int(p * 32.0)  # 0..15
    else:
        step = int((1.0 - p) * 32.0)  # 15..0
    step = max(0, min(15, step))
    return (step / 7.5) - 1.0


def exp_sweep(f0: float, f1: float, u: float) -> float:
    u = max(0.0, min(1.0, u))
    if f0 <= 0.0 or f1 <= 0.0:
        return f0 + (f1 - f0) * u
    return f0 * ((f1 / f0) ** u)


def env_punch(t: float, attack: float, sustain: float, decay: float, punch: float = 0.0) -> float:
    total = attack + sustain + decay
    if t < 0.0 or t >= total:
        return 0.0
    if attack > 0.0 and t < attack:
        return t / attack
    t -= attack
    if t < sustain:
        su = t / max(1e-6, sustain)
        return 1.0 + punch * (1.0 - su)
    t -= sustain
    du = t / max(1e-6, decay)
    return max(0.0, (1.0 - du) ** 1.35)


def quantize_8bit(x: float, levels: int = 32) -> float:
    """Subtle retro DAC quantization grit (e.g. 32 or 48 levels = authentic 8-bit crunch)."""
    x = max(-1.0, min(1.0, x))
    return round(x * levels) / levels


def render(duration: float, fn: Callable[[float, float], float]) -> List[float]:
    n = int(round(duration * SAMPLE_RATE))
    buf: List[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        u = i / max(1, n - 1)
        val = fn(t, u)
        # Anti-click safety micro-fade on final 2ms
        tail = n - 1 - i
        if tail < 44:
            val *= tail / 44.0
        buf.append(max(-0.98, min(0.98, val)))
    return buf


def save_wav(filename: str, samples: Sequence[float], gain: float = 0.78) -> None:
    path = AUDIO_DIR / filename
    peak = max((abs(s) for s in samples), default=1.0)
    norm = (gain / peak) if peak > 1e-4 else 1.0
    pcm = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * norm))
        pcm.extend(struct.pack("<h", int(round(v * 32767.0))))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))


# =============================================================================
# 11 CANONICAL PIXEL SURVIVAL RETRO 8-BIT SFX
# =============================================================================

def sfx_swing() -> List[float]:
    """Crisp weapon/tool whoosh: sweeping stepped LFSR noise + faint downward pulse whip."""
    lfsr = LFSRNoise(short_mode=False, seed=0x1337)
    ph = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph
        freq = exp_sweep(560.0, 150.0, u ** 0.8)
        ph += freq / SAMPLE_RATE
        nclk = exp_sweep(13500.0, 2600.0, u)
        e = env_punch(t, 0.006, 0.025, 0.082, punch=0.4)
        mix = lfsr.sample(nclk) * 0.68 + osc_pulse(ph, 0.25) * 0.25
        return quantize_8bit(mix * e * 0.85, levels=28)

    return render(0.115, fn)


def sfx_chop() -> List[float]:
    """Woody chopping thwack: snappy NES triangle knock + short crunchy bark LFSR snap."""
    lfsr = LFSRNoise(short_mode=True, seed=0x2B4D)
    ph = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph
        freq = exp_sweep(230.0, 62.0, u ** 0.55)
        ph += freq / SAMPLE_RATE
        body = osc_nes_triangle(ph) * env_punch(t, 0.002, 0.015, 0.098, punch=0.7)
        snap = lfsr.sample(exp_sweep(5800.0, 1800.0, u)) * env_punch(t, 0.001, 0.008, 0.036, punch=0.9)
        return quantize_8bit(body * 0.78 + snap * 0.52, levels=32)

    return render(0.12, fn)


def sfx_mine() -> List[float]:
    """Crisp metallic pickaxe clink: dual-tone high pulse ping + tiny stone chip noise."""
    lfsr = LFSRNoise(short_mode=True, seed=0x5A1C)
    ph1 = 0.0
    ph2 = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph1, ph2
        # Dual-tone metal ring jump after 28ms
        f1 = 1140.0 if t < 0.028 else 1568.0
        f2 = f1 * 1.505  # Slight inharmonic clang
        ph1 += f1 / SAMPLE_RATE
        ph2 += f2 / SAMPLE_RATE
        e_ring = env_punch(t, 0.001, 0.02, 0.14, punch=0.5)
        e_chip = env_punch(t, 0.001, 0.005, 0.028, punch=0.8)
        clang = (osc_pulse(ph1, 0.125) * 0.55 + osc_pulse(ph2, 0.25) * 0.28) * e_ring
        chip = lfsr.sample(exp_sweep(16000.0, 6000.0, min(1.0, u * 3.0))) * e_chip * 0.45
        return quantize_8bit(clang + chip, levels=36)

    return render(0.165, fn)


def sfx_hit_mob() -> List[float]:
    """Punchy retro monster hit: tight downward 50% square thud + crunchy burst."""
    lfsr = LFSRNoise(short_mode=False, seed=0x7771)
    ph = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph
        freq = exp_sweep(390.0, 82.0, u ** 0.65)
        ph += freq / SAMPLE_RATE
        e_sq = env_punch(t, 0.001, 0.018, 0.088, punch=0.85)
        e_ns = env_punch(t, 0.001, 0.012, 0.050, punch=0.6)
        sq = osc_pulse(ph, 0.50) * e_sq * 0.65
        ns = lfsr.sample(exp_sweep(8200.0, 1400.0, u)) * e_ns * 0.55
        return quantize_8bit(sq + ns, levels=24)

    return render(0.11, fn)


def sfx_player_hurt() -> List[float]:
    """Urgent classic player hurt buzz: harsh vibrato 25% pulse drop + noise crackle."""
    lfsr = LFSRNoise(short_mode=True, seed=0x33F9)
    ph = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph
        base_f = exp_sweep(330.0, 74.0, u ** 0.72)
        vib = 1.0 + 0.14 * math.sin(2.0 * math.pi * 38.0 * t)
        ph += (base_f * vib) / SAMPLE_RATE
        e = env_punch(t, 0.002, 0.04, 0.195, punch=0.7)
        tone = osc_pulse(ph, 0.25) * 0.68
        grit = lfsr.sample(exp_sweep(4200.0, 900.0, u)) * 0.34
        return quantize_8bit((tone + grit) * e, levels=22)

    return render(0.24, fn)


def sfx_slime_jump() -> List[float]:
    """Q-elastic bouncy slime *boing!*: upward curved NES triangle + playful pulse blip."""
    ph1 = 0.0
    ph2 = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph1, ph2
        # Elastic upward arc with tiny cute overshoot wobble
        if u < 0.72:
            k = u / 0.72
            freq = exp_sweep(155.0, 560.0, k ** 0.7)
        else:
            k = (u - 0.72) / 0.28
            freq = exp_sweep(560.0, 410.0, k)
        ph1 += freq / SAMPLE_RATE
        ph2 += (freq * 1.01) / SAMPLE_RATE
        e = env_punch(t, 0.005, 0.045, 0.11, punch=0.35)
        wave_out = osc_nes_triangle(ph1) * 0.65 + osc_pulse(ph2, 0.25) * 0.32
        return quantize_8bit(wave_out * e, levels=32)

    return render(0.165, fn)


def sfx_pickup() -> List[float]:
    """Iconic crisp item/coin pickup *bling-bling!*: B5 -> E6 dual-tone jump."""
    ph = 0.0
    ph_harm = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph, ph_harm
        f = 987.77 if t < 0.048 else 1318.51  # B5 -> E6
        ph += f / SAMPLE_RATE
        ph_harm += (f * 2.0) / SAMPLE_RATE
        e = env_punch(t, 0.002, 0.045, 0.105, punch=0.45)
        out = osc_pulse(ph, 0.25) * 0.75 + osc_pulse(ph_harm, 0.125) * 0.16
        return quantize_8bit(out * e, levels=40)

    return render(0.155, fn)


def sfx_craft_ok() -> List[float]:
    """Joyful rapid C-major triad arpeggio (C5 -> E5 -> G5 -> C6) + triangle bass sparkle."""
    # (start, dur, lead_hz, bass_hz)
    notes: List[Tuple[float, float, float, float]] = [
        (0.00, 0.075, 523.25, 261.63),   # C5 / C4
        (0.065, 0.075, 659.25, 329.63),  # E5 / E4
        (0.130, 0.075, 783.99, 392.00),  # G5 / G4
        (0.195, 0.240, 1046.50, 523.25), # C6 / C5 hold
    ]
    phases = [[0.0, 0.0, 0.0] for _ in notes]

    def fn(t: float, _u: float) -> float:
        acc = 0.0
        for idx, (st, dur, lf, bf) in enumerate(notes):
            lt = t - st
            if 0.0 <= lt < dur:
                p = phases[idx]
                p[0] += lf / SAMPLE_RATE
                p[1] += bf / SAMPLE_RATE
                p[2] += (lf * 1.5) / SAMPLE_RATE
                en = env_punch(lt, 0.003, dur * 0.25, dur * 0.75, punch=0.35)
                if idx == 3:
                    # Slight celebratory shimmer vibrato on final C6
                    shimmer = 1.0 + 0.012 * math.sin(2.0 * math.pi * 16.0 * lt)
                    p[0] += (lf * (shimmer - 1.0)) / SAMPLE_RATE
                ch = osc_pulse(p[0], 0.25) * 0.62 + osc_nes_triangle(p[1]) * 0.38
                if idx == 3:
                    ch += osc_pulse(p[2], 0.125) * 0.15
                acc += ch * en
        return quantize_8bit(acc * 0.78, levels=44)

    return render(0.45, fn)


def sfx_craft_fail() -> List[float]:
    """Goofy retro crafting fail *wah-wah-womp*: descending dissonant 50% square slide + fizzle."""
    lfsr = LFSRNoise(short_mode=False, seed=0xDEAD)
    ph1 = 0.0
    ph2 = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph1, ph2
        if t < 0.11:
            f = 311.13  # D#4
            lt = t
            en = env_punch(lt, 0.004, 0.04, 0.068)
        elif t < 0.22:
            f = 293.66  # D4
            lt = t - 0.11
            en = env_punch(lt, 0.004, 0.04, 0.068)
        else:
            lt = t - 0.22
            du = min(1.0, lt / 0.19)
            f = exp_sweep(277.18, 128.0, du ** 0.9)  # C#4 slide down
            en = env_punch(lt, 0.003, 0.06, 0.13)
        ph1 += f / SAMPLE_RATE
        ph2 += (f * 0.985) / SAMPLE_RATE
        tone = osc_pulse(ph1, 0.50) * 0.55 + osc_pulse(ph2, 0.25) * 0.28
        fizz = lfsr.sample(1600.0) * 0.18 * (1.0 if t > 0.22 else 0.35)
        return quantize_8bit((tone + fizz) * en, levels=28)

    return render(0.42, fn)


def sfx_quest_done() -> List[float]:
    """Heroic RPG Quest Clear fanfare: G4-C5-E5-G5 fast climb -> E5 -> C6 chord shimmer."""
    events: List[Tuple[float, float, float, float]] = [
        (0.00, 0.085, 392.00, 196.00),   # G4
        (0.075, 0.085, 523.25, 261.63),  # C5
        (0.150, 0.085, 659.25, 329.63),  # E5
        (0.225, 0.125, 783.99, 392.00),  # G5
        (0.355, 0.095, 659.25, 329.63),  # E5
        (0.440, 0.300, 1046.50, 261.63), # C6 + C4 bass
    ]
    phases = [[0.0, 0.0, 0.0, 0.0] for _ in events]

    def fn(t: float, _u: float) -> float:
        acc = 0.0
        for idx, (st, dur, lf, bf) in enumerate(events):
            lt = t - st
            if 0.0 <= lt < dur:
                p = phases[idx]
                vib = 1.0 + (0.014 * math.sin(2.0 * math.pi * 14.0 * lt) if idx == 5 else 0.0)
                p[0] += (lf * vib) / SAMPLE_RATE
                p[1] += bf / SAMPLE_RATE
                p[2] += (lf * 0.75) / SAMPLE_RATE  # G5 harmony underneath final C6
                p[3] += (lf * 0.6299) / SAMPLE_RATE # E5 harmony approx
                en = env_punch(lt, 0.003, dur * 0.35, dur * 0.65, punch=0.3)
                sig = osc_pulse(p[0], 0.25) * 0.58 + osc_nes_triangle(p[1]) * 0.36
                if idx == 5:
                    sig += osc_pulse(p[2], 0.50) * 0.22 + osc_pulse(p[3], 0.125) * 0.16
                acc += sig * en
        return quantize_8bit(acc * 0.72, levels=48)

    return render(0.75, fn)


def sfx_ui_click() -> List[float]:
    """Crisp tactile UI button pop: ultra-short 25% pulse chirp."""
    ph = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph
        freq = exp_sweep(780.0, 1180.0, u)
        ph += freq / SAMPLE_RATE
        e = env_punch(t, 0.001, 0.010, 0.032, punch=0.6)
        return quantize_8bit(osc_pulse(ph, 0.25) * e * 0.9, levels=32)

    return render(0.045, fn)


def sfx_smelt_done() -> List[float]:
    """Metallic anvil chime + warm rising major triad when a furnace finishes smelting."""
    lfsr = LFSRNoise(short_mode=True, seed=0x8F2A)
    notes: List[Tuple[float, float, float, float]] = [
        (0.00, 0.22, 1318.51, 329.63),   # E6 metallic ring strike
        (0.11, 0.14, 1046.50, 523.25),   # C6 / C5
        (0.20, 0.14, 1318.51, 659.25),   # E6 / E5
        (0.29, 0.28, 1567.98, 783.99),   # G6 / G5 warm shimmer
    ]
    phases = [[0.0, 0.0, 0.0] for _ in notes]

    def fn(t: float, _u: float) -> float:
        acc = 0.0
        # Crisp initial anvil spark transient
        if t < 0.025:
            acc += lfsr.sample(15000.0) * env_punch(t, 0.001, 0.004, 0.020, punch=0.8) * 0.42
        for idx, (st, dur, lf, bf) in enumerate(notes):
            lt = t - st
            if 0.0 <= lt < dur:
                p = phases[idx]
                p[0] += lf / SAMPLE_RATE
                p[1] += bf / SAMPLE_RATE
                p[2] += (lf * 1.503) / SAMPLE_RATE  # Anvil overtone
                en = env_punch(lt, 0.002, dur * 0.22, dur * 0.78, punch=0.45)
                sig = osc_pulse(p[0], 0.125) * 0.50 + osc_nes_triangle(p[1]) * 0.34
                if idx == 0:
                    sig += osc_pulse(p[2], 0.25) * 0.30
                acc += sig * en
        return quantize_8bit(acc * 0.76, levels=44)

    return render(0.58, fn)


def sfx_egg_hatch() -> List[float]:
    """Cute eggshell crack pops + joyful high 8-bit hatchling chirp arpeggio."""
    lfsr = LFSRNoise(short_mode=False, seed=0xC0DE)
    chirps: List[Tuple[float, float, float, float]] = [
        (0.18, 0.075, 1046.50, 1318.51),  # C6 -> E6
        (0.26, 0.075, 1318.51, 1567.98),  # E6 -> G6
        (0.34, 0.080, 1567.98, 2093.00),  # G6 -> C7
        (0.43, 0.160, 2093.00, 1975.53),  # Happy tiny trill
    ]
    ph_c = [0.0 for _ in chirps]
    ph_sub = [0.0 for _ in chirps]

    def fn(t: float, _u: float) -> float:
        acc = 0.0
        # Shell crack #1 and #2
        for st, clk in [(0.00, 9200.0), (0.095, 12800.0)]:
            lt = t - st
            if 0.0 <= lt < 0.055:
                e = env_punch(lt, 0.001, 0.008, 0.044, punch=0.9)
                acc += lfsr.sample(clk) * e * 0.65
        for idx, (st, dur, f0, f1) in enumerate(chirps):
            lt = t - st
            if 0.0 <= lt < dur:
                u_l = lt / max(1e-6, dur)
                freq = exp_sweep(f0, f1, u_l ** 0.7)
                if idx == 3:
                    freq *= 1.0 + 0.045 * math.sin(2.0 * math.pi * 26.0 * lt)
                ph_c[idx] += freq / SAMPLE_RATE
                ph_sub[idx] += (freq * 0.5) / SAMPLE_RATE
                en = env_punch(lt, 0.002, dur * 0.30, dur * 0.70, punch=0.4)
                acc += (osc_pulse(ph_c[idx], 0.25) * 0.65 + osc_nes_triangle(ph_sub[idx]) * 0.32) * en
        return quantize_8bit(acc * 0.80, levels=44)

    return render(0.60, fn)


def sfx_turret_shoot() -> List[float]:
    """Snappy crossbow bolt release: taut pulse twang + quick air zip."""
    lfsr = LFSRNoise(short_mode=True, seed=0x51A7)
    ph = 0.0

    def fn(t: float, u: float) -> float:
        nonlocal ph
        freq = exp_sweep(980.0, 210.0, u ** 0.55)
        ph += freq / SAMPLE_RATE
        e_twang = env_punch(t, 0.001, 0.012, 0.072, punch=0.75)
        e_air = env_punch(t, 0.002, 0.015, 0.055, punch=0.5)
        twang = osc_pulse(ph, 0.25) * e_twang * 0.72
        air = lfsr.sample(exp_sweep(14500.0, 3800.0, u)) * e_air * 0.42
        return quantize_8bit(twang + air, levels=32)

    return render(0.095, fn)


def sfx_boss_warning() -> List[float]:
    """Dramatic retro NES boss alarm siren: 3 menacing dual-tone tritone pulses."""
    ph_lead = 0.0
    ph_harm = 0.0
    ph_bass = 0.0

    def fn(t: float, _u: float) -> float:
        nonlocal ph_lead, ph_harm, ph_bass
        cycle = t % 0.29
        in_high = cycle < 0.145
        sub_t = cycle if in_high else (cycle - 0.145)
        u_sub = sub_t / 0.145
        # Menacing tritone alarm sweep (A4->G#4 vs D#4->D4)
        if in_high:
            f = exp_sweep(466.16, 415.30, u_sub)
            f_h = f * 1.414  # sharp alarm dissonance
            bf = 110.0
        else:
            f = exp_sweep(311.13, 246.94, u_sub)
            f_h = f * 1.25
            bf = 82.41
        ph_lead += f / SAMPLE_RATE
        ph_harm += f_h / SAMPLE_RATE
        ph_bass += bf / SAMPLE_RATE
        en = env_punch(sub_t, 0.005, 0.095, 0.045, punch=0.35)
        sig = osc_pulse(ph_lead, 0.25) * 0.56 + osc_pulse(ph_harm, 0.50) * 0.24 + osc_nes_triangle(ph_bass) * 0.42
        return quantize_8bit(sig * en * 0.85, levels=36)

    return render(0.87, fn)


SFX_TABLE = [
    ("sfx_swing.wav", sfx_swing),
    ("sfx_chop.wav", sfx_chop),
    ("sfx_mine.wav", sfx_mine),
    ("sfx_hit_mob.wav", sfx_hit_mob),
    ("sfx_player_hurt.wav", sfx_player_hurt),
    ("sfx_slime_jump.wav", sfx_slime_jump),
    ("sfx_pickup.wav", sfx_pickup),
    ("sfx_craft_ok.wav", sfx_craft_ok),
    ("sfx_craft_fail.wav", sfx_craft_fail),
    ("sfx_quest_done.wav", sfx_quest_done),
    ("sfx_ui_click.wav", sfx_ui_click),
    ("sfx_smelt_done.wav", sfx_smelt_done),
    ("sfx_egg_hatch.wav", sfx_egg_hatch),
    ("sfx_turret_shoot.wav", sfx_turret_shoot),
    ("sfx_boss_warning.wav", sfx_boss_warning),
]


def main() -> None:
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    for filename, gen_fn in SFX_TABLE:
        samples = gen_fn()
        save_wav(filename, samples)
        ms = int(round(len(samples) / SAMPLE_RATE * 1000))
        sz = (AUDIO_DIR / filename).stat().st_size
        print(f"[gen_sfx] {filename:20s} {ms:4d}ms  {sz:6d} bytes  ({SAMPLE_RATE} Hz 16-bit mono)")


if __name__ == "__main__":
    main()
