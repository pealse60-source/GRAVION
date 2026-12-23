#!/usr/bin/env python3
"""Procedural audio generator for GRAVION (16-bit mono WAV, no external deps).

NIGHT 4: softer, cleaner and more varied adaptive music (menu, explore/puzzle/
danger for the five worlds, boss, secret, final) plus a full SFX set for the
robot, UI, interactive objects and bosses. Every WAV is peak-normalised to a
safe target (music quieter than SFX) and validated before the script exits.
"""
import math
import os
import random
import struct
import wave
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "assets", "audio")
SR = 22050

# Peak targets keep the music bed below transient SFX and leave headroom so no
# file ever clips (16-bit full scale is 1.0).
MUSIC_PEAK = 0.58
SFX_PEAK = 0.78
ROBOT_PEAK = 0.66


def soft_limit(x):
    """Gentle saturation to round off any residual peaks before normalising."""
    return math.tanh(x * 1.15) / math.tanh(1.15)


def write_wav(name, samples, peak_target=0.78, sr=SR):
    if not samples:
        raise ValueError(f"{name}: empty samples")
    mean = sum(samples) / len(samples)
    cleaned = [soft_limit(s - mean) for s in samples]
    peak = max(abs(s) for s in cleaned)
    if peak < 1e-6:
        raise ValueError(f"{name}: silent")
    scale = peak_target / peak
    path = os.path.join(OUT, name + ".wav")
    os.makedirs(OUT, exist_ok=True)
    frames = bytearray()
    for s in cleaned:
        v = int(max(-1.0, min(1.0, s * scale)) * 32767.0)
        frames += struct.pack("<h", v)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(bytes(frames))
    # Validate the written file (header, length, peak, no clipping).
    with wave.open(path, "rb") as w:
        if w.getnchannels() != 1 or w.getsampwidth() != 2 or w.getframerate() != sr:
            raise ValueError(f"{name}: bad WAV format")
        if w.getnframes() != len(samples):
            raise ValueError(f"{name}: frame count mismatch")
        raw = w.readframes(w.getnframes())
    vals = struct.unpack("<%dh" % (len(raw) // 2), raw)
    out_peak = max(abs(v) for v in vals) / 32767.0
    rms = math.sqrt(sum(v * v for v in vals) / len(vals)) / 32767.0
    if out_peak >= 0.999 or out_peak <= 0.01:
        raise ValueError(f"{name}: invalid peak {out_peak:.3f}")
    print(f"{name}: {len(samples) / sr:.2f}s peak={out_peak:.2f} rms={rms:.3f}")


# ---------------------------------------------------------------------------
# Synth primitives (click-free envelopes, additive/warm timbres)
# ---------------------------------------------------------------------------

def add_tone(out, start_s, dur_s, freq, amp, attack=0.02, release=0.12, decay=0.0,
             wave_kind="sine", harm2=0.0, harm3=0.0, vib=0.0, vib_rate=5.0):
    i0 = int(start_s * SR)
    n = int(dur_s * SR)
    phase = 0.0
    two_pi = 2.0 * math.pi
    for i in range(n):
        idx = i0 + i
        if idx < 0:
            continue
        if idx >= len(out):
            break
        t = i / SR
        f = freq
        if vib > 0.0:
            f *= 1.0 + vib * math.sin(two_pi * vib_rate * t)
        phase += two_pi * f / SR
        if wave_kind == "tri":
            v = (2.0 / math.pi) * math.asin(max(-1.0, min(1.0, math.sin(phase))))
        elif wave_kind == "soft":
            v = math.sin(phase) + harm2 * math.sin(2.0 * phase) + harm3 * math.sin(3.0 * phase)
        else:
            v = math.sin(phase)
        env = 1.0
        if attack > 0.0 and t < attack:
            env *= t / attack
        if release > 0.0:
            r = (dur_s - t) / release
            if r < 1.0:
                env *= max(0.0, r)
        if decay > 0.0:
            env *= math.exp(-t * decay)
        out[idx] += v * amp * env


def add_noise(out, start_s, dur_s, amp, rng, attack=0.004, decay=6.0, lp=0.18, sweep=0.0):
    i0 = int(start_s * SR)
    n = int(dur_s * SR)
    y = 0.0
    for i in range(n):
        idx = i0 + i
        if idx < 0:
            continue
        if idx >= len(out):
            break
        t = i / SR
        p = t / max(dur_s, 1e-4)
        a = max(0.02, min(0.95, lp + sweep * p))
        y += a * ((rng.random() * 2.0 - 1.0) - y)
        env = min(1.0, t / max(attack, 1e-4)) * math.exp(-t * decay)
        rel = (dur_s - t) / 0.03
        if rel < 1.0:
            env *= max(0.0, rel)
        out[idx] += y * amp * env


def add_kick(out, start_s, amp=0.28, f0=96.0, f1=42.0, dur=0.28):
    i0 = int(start_s * SR)
    n = int(dur * SR)
    phase = 0.0
    for i in range(n):
        idx = i0 + i
        if idx < 0 or idx >= len(out):
            continue
        t = i / SR
        p = t / dur
        f = f1 + (f0 - f1) * math.exp(-p * 9.0)
        phase += 2.0 * math.pi * f / SR
        env = math.exp(-p * 6.0) * min(1.0, t / 0.006)
        out[idx] += math.sin(phase) * amp * env


def add_chord(out, start_s, dur_s, freqs, amp_each, attack=0.6, release=0.8,
              harm2=0.10, harm3=0.03, vib=0.0018):
    for k, f in enumerate(freqs):
        add_tone(out, start_s, dur_s, f, amp_each, attack=attack, release=release,
                 wave_kind="soft", harm2=harm2, harm3=harm3,
                 vib=vib, vib_rate=0.17 + 0.06 * k)


def _seed(name):
    return zlib.crc32(name.encode("utf-8")) & 0xFFFF


def _master(out, fade_in=0.35, fade_out=0.55):
    n = len(out)
    ni = int(fade_in * SR)
    no = int(fade_out * SR)
    for i in range(min(ni, n)):
        w = i / max(1, ni)
        out[i] *= w * w * (3.0 - 2.0 * w)
    for i in range(min(no, n)):
        w = i / max(1, no)
        out[n - 1 - i] *= w * w * (3.0 - 2.0 * w)
    return out


# ---------------------------------------------------------------------------
# Adaptive music
# ---------------------------------------------------------------------------

def gen_music(name, seconds, style):
    n = int(seconds * SR)
    out = [0.0] * n
    rng = random.Random(_seed(name))

    if style == "menu":
        chords = [(146.83, 220.0, 293.66, 369.99), (123.47, 185.0, 246.94, 311.13),
                  (130.81, 196.0, 261.63, 329.63), (110.0, 164.81, 220.0, 277.18)]
        cd = seconds / len(chords)
        for k, c in enumerate(chords):
            add_chord(out, k * cd, cd + 0.7, c, 0.070, attack=0.9, release=1.0)
            add_tone(out, k * cd, cd + 0.5, c[0] * 0.5, 0.055, attack=0.6, release=0.9)
        bells = [587.33, 739.99, 880.0, 739.99, 659.25, 587.33, 493.88, 659.25]
        step = 0.8
        for i in range(int(seconds / step)):
            f = bells[i % len(bells)]
            add_tone(out, 0.4 + i * step, 1.4, f, 0.045, attack=0.012, release=0.5,
                     decay=3.4, wave_kind="soft", harm2=0.16)
        add_noise(out, 0.0, seconds, 0.010, rng, attack=1.0, decay=0.0, lp=0.02, sweep=0.0)

    elif style == "explore":
        chords = [(98.0, 146.83, 196.0), (87.31, 130.81, 174.61),
                  (110.0, 164.81, 220.0), (73.42, 110.0, 146.83),
                  (98.0, 146.83, 196.0), (123.47, 185.0, 246.94)]
        cd = seconds / len(chords)
        for k, c in enumerate(chords):
            add_chord(out, k * cd, cd + 0.8, c, 0.082, attack=1.0, release=1.1, harm2=0.08)
            add_tone(out, k * cd, cd + 0.6, c[0] * 0.5, 0.050, attack=0.8, release=1.0)
        motif = [440.0, 523.25, 587.33, 493.88, 392.0, 440.0]
        for i in range(6):
            add_tone(out, 1.1 + i * 2.2, 1.7, motif[i], 0.038, attack=0.06, release=0.8,
                     decay=1.9, wave_kind="soft", harm2=0.12)
        add_noise(out, 0.0, seconds, 0.012, rng, attack=1.4, decay=0.0, lp=0.03)

    elif style == "puzzle":
        chords = [(130.81, 196.0, 261.63), (110.0, 164.81, 220.0),
                  (146.83, 220.0, 293.66), (98.0, 146.83, 196.0)]
        cd = seconds / len(chords)
        for k, c in enumerate(chords):
            add_chord(out, k * cd, cd + 0.5, c, 0.070, attack=0.5, release=0.7, harm2=0.06)
            add_tone(out, k * cd, cd, c[0] * 0.5, 0.055, attack=0.25, release=0.5)
        arp_sets = [[523.25, 659.25, 783.99, 659.25], [440.0, 587.33, 659.25, 523.25],
                    [587.33, 739.99, 880.0, 739.99], [392.0, 523.25, 659.25, 523.25]]
        step = 0.4
        for i in range(int(seconds / step)):
            ci = int((i * step) / cd) % len(arp_sets)
            f = arp_sets[ci][i % 4]
            add_tone(out, i * step, 0.5, f, 0.040, attack=0.008, release=0.16,
                     decay=6.0, wave_kind="soft", harm2=0.10)
        for i in range(int(seconds / 0.8)):
            add_noise(out, i * 0.8, 0.08, 0.018, rng, attack=0.002, decay=34.0, lp=0.35)
        add_kick(out, 0.0, amp=0.05, f0=80.0, f1=50.0, dur=0.2)

    elif style == "danger":
        cd = seconds / 4.0
        chords = [(55.0, 82.41), (49.0, 73.42), (58.27, 87.31), (46.25, 69.30)]
        for k, c in enumerate(chords):
            add_chord(out, k * cd, cd + 0.5, c, 0.115, attack=0.4, release=0.6, harm2=0.16, harm3=0.06)
            add_tone(out, k * cd, cd, c[0] * 0.5, 0.075, attack=0.3, release=0.5)
        beat = 0.75
        for i in range(int(seconds / beat)):
            amp = 0.16 if i % 2 == 0 else 0.10
            add_kick(out, i * beat, amp=amp, f0=72.0, f1=40.0, dur=0.3)
        for i in range(int(seconds / 1.5)):
            f = 392.0 if i % 2 == 0 else 349.23
            add_tone(out, 0.5 + i * 1.5, 1.2, f, 0.020, attack=0.3, release=0.5,
                     wave_kind="soft", harm2=0.05, vib=0.004, vib_rate=4.0)
        add_noise(out, 0.0, seconds, 0.022, rng, attack=0.8, decay=0.0, lp=0.025)

    elif style == "boss":
        chords = [(65.41, 130.81, 196.0), (73.42, 146.83, 220.0),
                  (82.41, 164.81, 246.94), (61.74, 123.47, 185.0)]
        cd = seconds / len(chords)
        for k, c in enumerate(chords):
            add_chord(out, k * cd, cd + 0.4, c, 0.070, attack=0.25, release=0.4, harm2=0.18, harm3=0.07)
            add_tone(out, k * cd, cd, c[0], 0.070, attack=0.08, release=0.2, wave_kind="soft", harm2=0.22)
        beat = 0.48
        bass_seq = [65.41, 65.41, 98.0, 65.41, 73.42, 73.42, 110.0, 73.42]
        for i in range(int(seconds / beat)):
            add_kick(out, i * beat, amp=0.22 if i % 4 == 0 else 0.12, f0=92.0, f1=42.0, dur=0.24)
            if i % 2 == 1:
                add_noise(out, i * beat, 0.09, 0.040, rng, attack=0.002, decay=28.0, lp=0.45)
            bf = bass_seq[i % len(bass_seq)]
            add_tone(out, i * beat, 0.30, bf, 0.085, attack=0.01, release=0.12, decay=5.0,
                     wave_kind="soft", harm2=0.28, harm3=0.08)
        lead = [261.63, 311.13, 392.0, 311.13, 293.66, 349.23, 440.0, 349.23]
        for i in range(int(seconds / 0.48)):
            f = lead[i % len(lead)]
            add_tone(out, i * 0.48 + 0.12, 0.42, f, 0.034, attack=0.012, release=0.16,
                     decay=4.0, wave_kind="soft", harm2=0.16, vib=0.003, vib_rate=5.0)

    elif style == "secret":
        chords = [(130.81, 196.0, 261.63, 392.0), (110.0, 164.81, 220.0, 329.63),
                  (146.83, 220.0, 293.66, 440.0), (123.47, 185.0, 246.94, 369.99)]
        cd = seconds / len(chords)
        for k, c in enumerate(chords):
            add_chord(out, k * cd, cd + 0.9, c, 0.060, attack=1.0, release=1.2, harm2=0.05)
        notes = [523.25, 659.25, 783.99, 987.77, 880.0, 739.99, 587.33, 659.25]
        for i in range(int(seconds / 1.05)):
            f = notes[i % len(notes)]
            add_tone(out, 0.5 + i * 1.05, 1.6, f, 0.055, attack=0.015, release=0.7,
                     decay=2.8, wave_kind="soft", harm2=0.20)
            add_tone(out, 0.5 + i * 1.05, 1.2, f * 2.0, 0.014, attack=0.02, release=0.5, decay=4.0)
        add_noise(out, 0.0, seconds, 0.012, rng, attack=1.2, decay=0.0, lp=0.025)

    elif style == "final":
        chords = [(110.0, 164.81, 220.0, 277.18), (98.0, 146.83, 196.0, 246.94),
                  (130.81, 196.0, 261.63, 329.63), (87.31, 130.81, 174.61, 220.0),
                  (110.0, 164.81, 220.0, 277.18), (123.47, 185.0, 246.94, 311.13)]
        cd = seconds / len(chords)
        for k, c in enumerate(chords):
            add_chord(out, k * cd, cd + 0.9, c, 0.072, attack=0.9, release=1.1, harm2=0.09)
            add_tone(out, k * cd, cd + 0.6, c[0] * 0.5, 0.060, attack=0.6, release=0.8)
        melody = [440.0, 523.25, 659.25, 587.33, 523.25, 493.88, 440.0, 392.0]
        for i in range(int(seconds / 1.2)):
            f = melody[i % len(melody)]
            add_tone(out, 0.5 + i * 1.2, 2.2, f, 0.050, attack=0.06, release=0.8,
                     decay=1.2, wave_kind="soft", harm2=0.14, vib=0.0025, vib_rate=4.5)
        for i in range(int(seconds / 1.6)):
            add_tone(out, 0.2 + i * 1.6, 1.8, 220.0 * (1.5 if i % 2 else 1.0), 0.020,
                     attack=0.3, release=0.8, decay=1.5)
    return _master(out)


# ---------------------------------------------------------------------------
# SFX
# ---------------------------------------------------------------------------

def _empty(seconds):
    return [0.0] * int(seconds * SR)


def gen_sfx(name, seconds, kind):
    out = _empty(seconds)
    rng = random.Random(_seed(name))
    if kind == "move":
        add_tone(out, 0.0, 0.055, 520.0, 0.16, attack=0.004, release=0.04, decay=18.0, wave_kind="soft", harm2=0.2)
        add_noise(out, 0.0, 0.045, 0.08, rng, attack=0.002, decay=30.0, lp=0.4)
    elif kind == "land":
        add_tone(out, 0.0, 0.16, 150.0, 0.34, attack=0.003, release=0.12, decay=10.0, wave_kind="soft", harm2=0.15)
        add_noise(out, 0.0, 0.12, 0.16, rng, attack=0.002, decay=18.0, lp=0.16)
    elif kind == "gravity":
        add_tone(out, 0.0, 0.30, 520.0, 0.20, attack=0.01, release=0.12, decay=1.5, wave_kind="soft", harm2=0.12, vib=0.02, vib_rate=12.0)
        add_tone(out, 0.03, 0.28, 260.0, 0.16, attack=0.02, release=0.12, decay=2.0)
        add_noise(out, 0.0, 0.26, 0.10, rng, attack=0.03, decay=4.0, lp=0.10, sweep=0.10)
    elif kind == "hit":
        add_tone(out, 0.0, 0.24, 150.0, 0.34, attack=0.002, release=0.18, decay=8.0, wave_kind="soft", harm2=0.3)
        add_noise(out, 0.0, 0.18, 0.24, rng, attack=0.002, decay=12.0, lp=0.22)
        add_tone(out, 0.0, 0.10, 320.0, 0.10, attack=0.002, release=0.08, decay=20.0)
    elif kind == "win":
        notes = [523.25, 659.25, 783.99, 1046.5, 1318.51]
        for i, f in enumerate(notes):
            add_tone(out, i * 0.11, 0.55, f, 0.20, attack=0.01, release=0.3, decay=2.2, wave_kind="soft", harm2=0.16)
        add_tone(out, 0.0, 0.85, 261.63, 0.10, attack=0.1, release=0.4, decay=1.0)
    elif kind == "lose":
        notes = [440.0, 349.23, 293.66, 220.0]
        for i, f in enumerate(notes):
            add_tone(out, i * 0.16, 0.55, f, 0.22, attack=0.02, release=0.28, decay=1.4, wave_kind="soft", harm2=0.18)
    elif kind == "robot":
        add_tone(out, 0.0, 0.12, 640.0, 0.20, attack=0.006, release=0.08, decay=4.0, wave_kind="soft", harm2=0.15)
        add_tone(out, 0.04, 0.11, 880.0, 0.14, attack=0.006, release=0.08, decay=5.0)
    elif kind == "ui_hover":
        add_tone(out, 0.0, 0.05, 920.0, 0.12, attack=0.004, release=0.035, decay=14.0)
    elif kind == "ui_press":
        add_tone(out, 0.0, 0.09, 660.0, 0.18, attack=0.003, release=0.06, decay=10.0, wave_kind="soft", harm2=0.12)
        add_tone(out, 0.025, 0.08, 990.0, 0.12, attack=0.003, release=0.06, decay=12.0)
    elif kind == "ui_back":
        add_tone(out, 0.0, 0.10, 700.0, 0.16, attack=0.004, release=0.07, decay=8.0)
        add_tone(out, 0.05, 0.12, 470.0, 0.16, attack=0.004, release=0.09, decay=7.0)
    elif kind == "button":
        add_tone(out, 0.0, 0.13, 740.0, 0.20, attack=0.004, release=0.09, decay=9.0, wave_kind="soft", harm2=0.14)
        add_tone(out, 0.035, 0.11, 1110.0, 0.11, attack=0.004, release=0.08, decay=12.0)
    elif kind == "lever":
        add_tone(out, 0.0, 0.07, 380.0, 0.22, attack=0.002, release=0.05, decay=20.0, wave_kind="soft", harm2=0.25)
        add_tone(out, 0.07, 0.11, 520.0, 0.18, attack=0.003, release=0.08, decay=14.0)
    elif kind == "crate":
        add_tone(out, 0.0, 0.17, 130.0, 0.30, attack=0.003, release=0.12, decay=9.0, wave_kind="soft", harm2=0.22)
        add_noise(out, 0.0, 0.13, 0.16, rng, attack=0.002, decay=16.0, lp=0.14)
    elif kind == "push":
        add_noise(out, 0.0, 0.15, 0.14, rng, attack=0.01, decay=8.0, lp=0.08, sweep=0.04)
        add_tone(out, 0.0, 0.14, 110.0, 0.12, attack=0.02, release=0.09, decay=6.0, wave_kind="soft", harm2=0.2)
    elif kind == "door":
        add_tone(out, 0.0, 0.42, 120.0, 0.16, attack=0.02, release=0.16, decay=1.2, wave_kind="soft", harm2=0.25, vib=0.03, vib_rate=6.0)
        add_noise(out, 0.02, 0.36, 0.07, rng, attack=0.04, decay=4.0, lp=0.07)
        add_tone(out, 0.30, 0.14, 260.0, 0.10, attack=0.005, release=0.1, decay=12.0)
    elif kind == "barrier":
        add_tone(out, 0.0, 0.30, 360.0, 0.16, attack=0.01, release=0.14, decay=2.5, wave_kind="soft", harm2=0.22)
        add_noise(out, 0.0, 0.24, 0.10, rng, attack=0.01, decay=9.0, lp=0.2, sweep=-0.1)
        add_tone(out, 0.08, 0.22, 180.0, 0.12, attack=0.01, release=0.12, decay=5.0)
    elif kind == "bridge":
        notes = [392.0, 523.25, 659.25]
        for i, f in enumerate(notes):
            add_tone(out, i * 0.06, 0.36, f, 0.16, attack=0.015, release=0.18, decay=2.4, wave_kind="soft", harm2=0.14)
        add_noise(out, 0.0, 0.25, 0.06, rng, attack=0.04, decay=5.0, lp=0.12)
    elif kind == "portal":
        add_tone(out, 0.0, 0.46, 330.0, 0.16, attack=0.04, release=0.2, decay=1.4, wave_kind="soft", harm2=0.12, vib=0.04, vib_rate=7.0)
        add_tone(out, 0.08, 0.4, 660.0, 0.13, attack=0.05, release=0.2, decay=2.0, vib=0.03, vib_rate=9.0)
        add_noise(out, 0.0, 0.42, 0.07, rng, attack=0.08, decay=3.0, lp=0.09, sweep=0.08)
    elif kind == "laser":
        add_tone(out, 0.0, 0.28, 190.0, 0.14, attack=0.01, release=0.12, decay=3.0, wave_kind="soft", harm2=0.3, harm3=0.12, vib=0.02, vib_rate=22.0)
        add_tone(out, 0.0, 0.22, 380.0, 0.08, attack=0.01, release=0.1, decay=5.0)
    elif kind == "magnet":
        add_tone(out, 0.0, 0.42, 180.0, 0.16, attack=0.03, release=0.18, decay=1.2, wave_kind="soft", harm2=0.22, vib=0.05, vib_rate=4.0)
        add_tone(out, 0.06, 0.36, 270.0, 0.11, attack=0.04, release=0.16, decay=1.8, vib=0.04, vib_rate=5.0)
        add_noise(out, 0.0, 0.36, 0.05, rng, attack=0.06, decay=3.0, lp=0.08)
    elif kind == "energy":
        add_tone(out, 0.0, 0.26, 420.0, 0.14, attack=0.01, release=0.12, decay=2.2, wave_kind="soft", harm2=0.2, vib=0.02, vib_rate=14.0)
        add_tone(out, 0.04, 0.24, 630.0, 0.11, attack=0.015, release=0.12, decay=2.6)
        add_noise(out, 0.0, 0.22, 0.05, rng, attack=0.02, decay=6.0, lp=0.16)
    elif kind == "collect":
        notes = [659.25, 880.0, 1108.73]
        for i, f in enumerate(notes):
            add_tone(out, i * 0.07, 0.36, f, 0.18, attack=0.008, release=0.2, decay=3.0, wave_kind="soft", harm2=0.16)
        add_tone(out, 0.16, 0.26, 1318.51, 0.10, attack=0.01, release=0.18, decay=4.0)
    elif kind == "pickup":
        add_tone(out, 0.0, 0.16, 587.33, 0.18, attack=0.008, release=0.1, decay=4.0, wave_kind="soft", harm2=0.12)
        add_tone(out, 0.09, 0.20, 880.0, 0.18, attack=0.008, release=0.12, decay=3.5, wave_kind="soft", harm2=0.12)
    elif kind == "fragile":
        add_noise(out, 0.0, 0.20, 0.22, rng, attack=0.002, decay=14.0, lp=0.5, sweep=-0.2)
        add_noise(out, 0.07, 0.22, 0.18, rng, attack=0.002, decay=11.0, lp=0.35)
        add_tone(out, 0.0, 0.16, 170.0, 0.18, attack=0.002, release=0.12, decay=12.0, wave_kind="soft", harm2=0.25)
    elif kind == "flow":
        add_noise(out, 0.0, 0.19, 0.13, rng, attack=0.04, decay=4.0, lp=0.10, sweep=0.08)
        add_tone(out, 0.0, 0.18, 240.0, 0.07, attack=0.05, release=0.1, decay=4.0)
    elif kind == "alert":
        add_tone(out, 0.0, 0.16, 660.0, 0.17, attack=0.01, release=0.1, decay=4.0, wave_kind="soft", harm2=0.18)
        add_tone(out, 0.17, 0.18, 520.0, 0.15, attack=0.01, release=0.12, decay=4.0, wave_kind="soft", harm2=0.18)
    elif kind == "boss_attack":
        add_tone(out, 0.0, 0.42, 220.0, 0.20, attack=0.02, release=0.18, decay=1.6, wave_kind="soft", harm2=0.28, vib=0.04, vib_rate=8.0)
        add_tone(out, 0.04, 0.34, 110.0, 0.20, attack=0.02, release=0.16, decay=2.4)
        add_noise(out, 0.0, 0.36, 0.12, rng, attack=0.01, decay=7.0, lp=0.14, sweep=0.10)
    elif kind == "boss_phase":
        add_tone(out, 0.0, 0.78, 146.83, 0.16, attack=0.15, release=0.25, decay=0.8, wave_kind="soft", harm2=0.2, vib=0.01, vib_rate=3.0)
        for i, f in enumerate([293.66, 440.0, 587.33]):
            add_tone(out, 0.16 + i * 0.14, 0.52, f, 0.14, attack=0.04, release=0.22, decay=1.8, wave_kind="soft", harm2=0.15)
        add_noise(out, 0.0, 0.62, 0.07, rng, attack=0.25, decay=2.0, lp=0.08, sweep=0.06)
    elif kind == "boss_shield":
        add_tone(out, 0.0, 0.34, 740.0, 0.14, attack=0.003, release=0.2, decay=6.0, wave_kind="soft", harm2=0.2)
        add_tone(out, 0.0, 0.28, 1110.0, 0.08, attack=0.003, release=0.16, decay=8.0)
        add_noise(out, 0.0, 0.16, 0.08, rng, attack=0.002, decay=20.0, lp=0.4)
    elif kind == "boss_telegraph":
        for i in range(3):
            add_tone(out, i * 0.09, 0.10, 560.0 + i * 40.0, 0.13, attack=0.006, release=0.06, decay=8.0, wave_kind="soft", harm2=0.15)
    return _master(out, fade_in=0.003, fade_out=0.02)


def main():
    music = [
        ("music_menu", 12.8, "menu"),
        ("music_explore", 14.4, "explore"),
        ("music_puzzle", 12.8, "puzzle"),
        ("music_danger", 12.0, "danger"),
        ("music_boss", 12.8, "boss"),
        ("music_secret", 12.8, "secret"),
        ("music_final", 14.4, "final"),
    ]
    for name, sec, style in music:
        write_wav(name, gen_music(name, sec, style), MUSIC_PEAK)

    sfx = [
        # Robot
        ("sfx_move", 0.08, "move", ROBOT_PEAK),
        ("sfx_land", 0.18, "land", ROBOT_PEAK),
        ("sfx_gravity", 0.32, "gravity", ROBOT_PEAK),
        ("sfx_hit", 0.28, "hit", SFX_PEAK),
        ("sfx_win", 0.95, "win", SFX_PEAK),
        ("sfx_lose", 0.90, "lose", SFX_PEAK),
        ("sfx_robot", 0.16, "robot", ROBOT_PEAK),
        # UI
        ("sfx_ui_hover", 0.06, "ui_hover", 0.42),
        ("sfx_ui_press", 0.11, "ui_press", 0.58),
        ("sfx_ui_back", 0.16, "ui_back", 0.56),
        ("sfx_button", 0.16, "button", 0.62),
        # Objects
        ("sfx_crate", 0.20, "crate", 0.66),
        ("sfx_push", 0.17, "push", 0.56),
        ("sfx_lever", 0.20, "lever", 0.62),
        ("sfx_door", 0.48, "door", 0.64),
        ("sfx_barrier", 0.34, "barrier", 0.62),
        ("sfx_bridge", 0.44, "bridge", 0.62),
        ("sfx_portal", 0.52, "portal", 0.64),
        ("sfx_laser", 0.30, "laser", 0.46),
        ("sfx_magnet", 0.46, "magnet", 0.56),
        ("sfx_energy", 0.30, "energy", 0.58),
        ("sfx_collect", 0.50, "collect", 0.68),
        ("sfx_pickup", 0.32, "pickup", 0.62),
        ("sfx_fragile", 0.34, "fragile", 0.64),
        ("sfx_flow", 0.22, "flow", 0.48),
        ("sfx_alert", 0.38, "alert", 0.62),
        # Bosses
        ("sfx_boss_attack", 0.46, "boss_attack", 0.70),
        ("sfx_boss_phase", 0.82, "boss_phase", 0.72),
        ("sfx_boss_shield", 0.36, "boss_shield", 0.64),
        ("sfx_boss_telegraph", 0.32, "boss_telegraph", 0.58),
    ]
    for name, sec, kind, peak in sfx:
        write_wav(name, gen_sfx(name, sec, kind), peak)
    print(f"AUDIO OK: {len(music)} music, {len(sfx)} sfx")


if __name__ == "__main__":
    main()
