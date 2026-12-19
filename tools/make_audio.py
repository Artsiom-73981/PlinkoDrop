#!/usr/bin/env python3
"""Synthesises sound effects and background music into assets/audio/."""
import math
import os
import random
import struct
import wave

RATE = 22050
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")


def note(n: int) -> float:
    return 440.0 * 2 ** ((n - 69) / 12)


def tone(freq: float, length: float, volume: float = 0.5, attack: float = 0.004, decay: float | None = None, shape: str = "sine", bend: float = 0.0) -> list[float]:
    count = int(RATE * length)
    decay = decay if decay is not None else length
    out: list[float] = []
    phase = 0.0
    for i in range(count):
        t = i / RATE
        f = freq * (1 + bend * t / max(length, 1e-6))
        phase += 2 * math.pi * f / RATE
        if shape == "sine":
            v = math.sin(phase) + 0.28 * math.sin(2 * phase)
        elif shape == "square":
            v = 0.55 if math.sin(phase) >= 0 else -0.55
        else:
            v = 2 * (phase / (2 * math.pi) % 1) - 1
        env = min(1.0, t / attack) * math.exp(-t * 4.0 / decay)
        out.append(v * env * volume)
    return out


def mix(*tracks: list[float]) -> list[float]:
    size = max(len(t) for t in tracks)
    out = [0.0] * size
    for track in tracks:
        for i, v in enumerate(track):
            out[i] += v
    return out


def place(base: list[float], track: list[float], at: float) -> list[float]:
    start = int(at * RATE)
    need = start + len(track)
    if len(base) < need:
        base.extend([0.0] * (need - len(base)))
    for i, v in enumerate(track):
        base[start + i] += v
    return base


def noise(length: float, volume: float = 0.25, decay: float = 0.04) -> list[float]:
    rng = random.Random(13)
    count = int(RATE * length)
    return [(rng.random() * 2 - 1) * volume * math.exp(-i / RATE / decay) for i in range(count)]


def save(name: str, samples: list[float]) -> None:
    peak = max(1e-6, max(abs(s) for s in samples))
    scale = 0.88 / peak if peak > 0.88 else 1.0
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(
            b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in samples)
        )


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    save("pd_click", mix(tone(1520, 0.055, 0.5, decay=0.028), noise(0.018, 0.14, 0.005)))
    save("pd_drop", mix(tone(880, 0.11, 0.45, decay=0.07, bend=-0.35), tone(1320, 0.06, 0.25, decay=0.04)))
    save("pd_peg", mix(tone(1960, 0.038, 0.38, decay=0.018), tone(2940, 0.025, 0.2, decay=0.012)))
    win: list[float] = []
    for k, n in enumerate([72, 76, 79, 84]):
        place(win, tone(note(n), 0.28, 0.35, decay=0.22), k * 0.065)
    save("pd_win", win)
    big: list[float] = []
    for k, n in enumerate([60, 64, 67, 72, 76, 79, 84, 88]):
        place(big, tone(note(n), 0.48, 0.32, decay=0.38), k * 0.075)
    place(
        big,
        mix(
            tone(note(72), 1.1, 0.25, decay=0.95),
            tone(note(76), 1.1, 0.2, decay=0.95),
            tone(note(79), 1.1, 0.2, decay=0.95),
        ),
        0.60,
    )
    save("pd_big", big)
    coin = mix(tone(note(88), 0.16, 0.35, decay=0.11), tone(note(93), 0.22, 0.25, decay=0.16))
    save("pd_coin", place([0.0] * int(RATE * 0.03), coin, 0.0))
    bonus: list[float] = []
    for k, n in enumerate([67, 71, 74, 79, 74, 79, 83, 86]):
        place(bonus, tone(note(n), 0.20, 0.34, decay=0.18, shape="square"), k * 0.085)
    save("pd_bonus", bonus)

    beat = 0.34
    chords = [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 56, 59]]
    music: list[float] = []
    for bar in range(8):
        chord = chords[bar % 4]
        t0 = bar * beat * 4
        place(music, tone(note(chord[0] - 12), beat * 4, 0.20, attack=0.02, decay=beat * 4), t0)
        for step in range(8):
            n = chord[step % 3] + (12 if step >= 4 else 0)
            place(music, tone(note(n), beat * 0.88, 0.11, attack=0.01, decay=beat * 0.78), t0 + step * beat / 2)
        if bar % 2 == 1:
            place(music, tone(note(chord[2] + 12), beat * 2, 0.08, attack=0.05, decay=beat * 2), t0 + beat * 2)
    total = int(8 * beat * 4 * RATE)
    music = music[:total] + [0.0] * max(0, total - len(music))
    save("pd_music", music)
    print("Audio written to", OUT)


if __name__ == "__main__":
    main()
