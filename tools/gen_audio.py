#!/usr/bin/env python3
"""Procedural audio generator for GRAVION (16-bit mono WAV, no external deps)."""
import math
import os
import random
import struct
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "assets", "audio")
SR = 22050


def write_wav(name, samples, sr=SR):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    peak = max(1e-6, max(abs(s) for s in samples))
    scale = min(1.0, 0.88 / peak)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        frames = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s * scale)) * 32767)
            frames += struct.pack("<h", v)
        w.writeframes(bytes(frames))
    print(f"{name}: {len(samples) / sr:.2f}s")


def env_ad(i, n, attack=0.02, release=0.2):
    t = i / SR
    dur = n / SR
    a = min(1.0, t / max(attack, 1e-4))
    r = min(1.0, (dur - t) / max(release, 1e-4))
    return max(0.0, a * r)


def sine(f, t):
    return math.sin(2 * math.pi * f * t)


def tri(f, t):
    x = (f * t) % 1.0
    return 4.0 * abs(x - 0.5) - 1.0


def saw(f, t):
    return 2.0 * ((f * t) % 1.0) - 1.0


def gen_music(name, seconds, style):
    n = int(seconds * SR)
    out = [0.0] * n
    rng = random.Random(hash(name) & 0xFFFF)
    if style == "menu":
        chords = [(110, 164.81, 220, 329.63), (98, 146.83, 196, 293.66), (123.47, 185, 246.94, 369.99), (82.41, 123.47, 164.81, 246.94)]
        arp = [440, 523.25, 659.25, 783.99, 659.25, 523.25, 493.88, 587.33]
        for i in range(n):
            t = i / SR
            ci = int(t / 2.2) % len(chords)
            c = chords[ci]
            pad = sum(sine(f, t) * (0.11 if k == 0 else 0.075) for k, f in enumerate(c))
            pad *= 0.65 + 0.35 * math.sin(2 * math.pi * 0.12 * t)
            step = int(t * 3.0) % len(arp)
            note_t = (t * 3.0) % 1.0
            bell = sine(arp[step], t) * math.exp(-note_t * 5.0) * 0.09
            out[i] = (pad + bell) * env_ad(i, n, 0.6, 0.8)
    elif style == "explore":
        chords = [(82.41, 123.47, 164.81), (73.42, 110, 146.83), (65.41, 98, 130.81), (55, 82.41, 110)]
        for i in range(n):
            t = i / SR
            ci = int(t / 3.0) % len(chords)
            c = chords[ci]
            pad = sum(sine(f * (1.0 + 0.002 * math.sin(t * 0.7 + k)), t) * 0.11 for k, f in enumerate(c))
            swell = 0.6 + 0.4 * math.sin(2 * math.pi * 0.09 * t)
            blip = 0.0
            if rng.random() < 0.00025:
                blip = 0.15
            out[i] = pad * swell * env_ad(i, n, 0.8, 1.0) + blip * math.exp(-((i % 400) / 90.0))
    elif style == "puzzle":
        chords = [(130.81, 196, 261.63), (110, 164.81, 220), (146.83, 220, 293.66), (98, 146.83, 196)]
        for i in range(n):
            t = i / SR
            beat = (t * 2.0) % 1.0
            ci = int(t / 2.0) % len(chords)
            c = chords[ci]
            pad = sum(tri(f, t) * 0.075 for f in c)
            arp_f = c[int(t * 4.0) % 3] * 2.0
            arp = sine(arp_f, t) * math.exp(-beat * 4.0) * 0.11
            bass = sine(c[0] * 0.5, t) * 0.1 * math.exp(-beat * 2.5)
            tick = (rng.random() * 2 - 1) * 0.035 * math.exp(-beat * 22.0)
            out[i] = (pad + arp + bass + tick) * env_ad(i, n, 0.25, 0.4)
    elif style == "danger":
        for i in range(n):
            t = i / SR
            rise = 0.35 + 0.65 * ((t / seconds) % 1.0)
            base = 55.0 + 12.0 * math.sin(2 * math.pi * 0.08 * t)
            pulse = 0.5 + 0.5 * math.sin(2 * math.pi * (2.5 + 1.5 * rise) * t)
            drone = (saw(base, t) * 0.09 + sine(base * 2, t) * 0.07) * pulse
            high = sine(440 + 60 * math.sin(t), t) * 0.03 * rise
            noise = (rng.random() * 2 - 1) * 0.018
            out[i] = (drone + high + noise) * env_ad(i, n, 0.3, 0.5)
    elif style == "boss":
        chords = [(65.41, 130.81, 196), (73.42, 146.83, 220), (82.41, 164.81, 246.94), (61.74, 123.47, 185)]
        for i in range(n):
            t = i / SR
            beat = (t * 3.2) % 1.0
            ci = int(t / 2.0) % len(chords)
            c = chords[ci]
            bass = saw(c[0], t) * 0.12 * (0.6 + 0.4 * math.sin(2 * math.pi * 6.4 * t))
            kick = sine(58 - 26 * min(1.0, beat * 4.0), t) * 0.26 * math.exp(-beat * 10.0)
            hat = (rng.random() * 2 - 1) * 0.05 * math.exp(-((t * 6.4) % 1.0) * 26.0)
            lead_f = c[int(t * 6.4) % 3] * 2.0
            lead = saw(lead_f, t) * 0.05 * (0.5 + 0.5 * math.sin(2 * math.pi * 12.8 * t))
            out[i] = (bass + kick + hat + lead) * env_ad(i, n, 0.2, 0.35)
    elif style == "secret":
        notes = [523.25, 659.25, 783.99, 987.77, 880.0, 739.99, 587.33]
        for i in range(n):
            t = i / SR
            step = int(t * 1.4)
            f = notes[step % len(notes)]
            nt = (t * 1.4) % 1.0
            bell = sine(f, t) * math.exp(-nt * 3.5) * 0.11 + sine(f * 2.01, t) * math.exp(-nt * 6.0) * 0.04
            pad = sine(110, t) * 0.05 + sine(164.81, t) * 0.04
            out[i] = (bell + pad) * env_ad(i, n, 0.4, 0.7)
    elif style == "final":
        chords = [(110, 164.81, 220, 277.18), (98, 146.83, 196, 246.94), (130.81, 196, 261.63, 329.63), (87.31, 130.81, 174.61, 220)]
        for i in range(n):
            t = i / SR
            ci = int(t / 3.2) % len(chords)
            c = chords[ci]
            pad = sum(sine(f, t) * 0.085 for f in c)
            melody_note = c[int(t * 1.25) % len(c)] * 2.0
            nt = (t * 1.25) % 1.0
            melody = sine(melody_note, t) * math.exp(-nt * 2.0) * 0.08
            out[i] = (pad + melody) * env_ad(i, n, 0.8, 1.2)
    return out


def gen_sfx(name, seconds, kind):
    n = int(seconds * SR)
    out = [0.0] * n
    rng = random.Random(hash(name) & 0xFFFF)
    for i in range(n):
        t = i / SR
        dur = seconds
        p = t / dur
        if kind == "move":
            f = 620 + 260 * p
            s = sine(f, t) * 0.4 * math.exp(-p * 9.0)
        elif kind == "gravity":
            f = 900 - 760 * p
            noise = (rng.random() * 2 - 1) * 0.18 * (1.0 - p)
            s = sine(f, t) * 0.35 * math.sin(math.pi * p) + noise
        elif kind == "hit":
            f = 180 - 120 * p
            noise = (rng.random() * 2 - 1) * 0.4 * math.exp(-p * 8.0)
            s = saw(f, t) * 0.25 * math.exp(-p * 5.0) + noise
        elif kind == "win":
            step = int(p * 4)
            freqs = [523.25, 659.25, 783.99, 1046.5]
            s = sine(freqs[min(3, step)], t) * 0.4 * math.exp(-((p * 4) % 1.0) * 2.5)
        elif kind == "lose":
            f = 420 * (1.0 - 0.65 * p)
            s = tri(f, t) * 0.35 * (1.0 - p * 0.4)
        elif kind == "button":
            s = sine(880 if p < 0.4 else 1320, t) * 0.35 * math.exp(-p * 5.0)
        elif kind == "collect":
            f = 660 + 660 * p
            s = (sine(f, t) * 0.3 + sine(f * 1.5, t) * 0.2) * math.exp(-p * 3.0)
        elif kind == "door":
            f = 90 + 60 * p
            s = saw(f, t) * 0.18 * math.sin(math.pi * p) + (rng.random() * 2 - 1) * 0.06 * math.sin(math.pi * p)
        elif kind == "robot":
            f = 720 + 180 * math.sin(p * math.pi)
            s = sine(f, t) * 0.27 * math.sin(math.pi * p)
        elif kind == "pickup":
            f = 780 + 380 * p
            s = (sine(f, t) * 0.28 + sine(f * 2, t) * 0.1) * math.sin(math.pi * p)
        elif kind == "alert":
            f = 880 if int(p * 4) % 2 == 0 else 660
            s = tri(f, t) * 0.28 * math.sin(math.pi * p)
        else:
            s = 0.0
        out[i] = s
    return out


def main():
    specs = [
        ("music_menu", 9.6, "menu"), ("music_explore", 10.0, "explore"),
        ("music_puzzle", 9.6, "puzzle"), ("music_danger", 9.0, "danger"),
        ("music_boss", 9.6, "boss"), ("music_secret", 9.8, "secret"),
        ("music_final", 12.8, "final"),
    ]
    for name, sec, style in specs:
        write_wav(name, gen_music(name, sec, style))
    sfx = [
        ("sfx_move", 0.07, "move"), ("sfx_gravity", 0.3, "gravity"),
        ("sfx_hit", 0.24, "hit"), ("sfx_win", 0.7, "win"),
        ("sfx_lose", 0.75, "lose"), ("sfx_button", 0.16, "button"),
        ("sfx_collect", 0.38, "collect"), ("sfx_door", 0.45, "door"),
        ("sfx_robot", 0.14, "robot"), ("sfx_pickup", 0.28, "pickup"),
        ("sfx_alert", 0.36, "alert"),
    ]
    for name, sec, kind in sfx:
        write_wav(name, gen_sfx(name, sec, kind))


if __name__ == "__main__":
    main()
