#!/usr/bin/env python3
"""Generates the rest timer sounds as mono 16-bit WAV files.

Run: python3 tool/generate_sounds.py
"""
import math
import struct
import wave
from itertools import accumulate
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGETS = [ROOT / "assets/sounds", ROOT / "android/app/src/main/res/raw"]
RATE = 22050

# Loudness in dB below full scale. A step of 9 dB sounds about half as loud.
LEVELS = {"low": -32, "normal": -23, "high": -14}

# Equal peaks would make the steady beep much louder than the fading chime. So
# the loudest stretch of this many seconds sets the gain.
WINDOW = 0.4


def tone(freq, start, length, partials, decay):
    """One struck note: (frequency ratio, gain) partials with exponential decay."""

    def sample(t):
        t -= start
        if t < 0 or t > length:
            return 0.0
        attack = min(1.0, t / 0.005)
        release = min(1.0, (length - t) / 0.02)
        body = sum(
            gain * math.exp(-decay * ratio * t) * math.sin(2 * math.pi * freq * ratio * t)
            for ratio, gain in partials
        )
        return attack * release * body

    return sample


SOFT = [(1, 1.0), (2, 0.25), (3, 0.08)]
METAL = [(1, 1.0), (2.01, 0.6), (2.76, 0.45), (5.4, 0.2)]
SQUARE = [(1, 1.0), (3, 0.33), (5, 0.2)]

SOUNDS = {
    # Three rising notes.
    "chime": (1.3, [
        tone(659.26, 0.0, 0.9, SOFT, 4),
        tone(830.61, 0.18, 0.9, SOFT, 4),
        tone(987.77, 0.36, 0.9, SOFT, 4),
    ]),
    # Two strikes of a metal bell.
    "bell": (1.5, [
        tone(740.0, 0.0, 1.0, METAL, 3),
        tone(740.0, 0.45, 1.05, METAL, 3),
    ]),
    # Three short electronic beeps.
    "beep": (0.75, [
        tone(1046.5, 0.0, 0.13, SQUARE, 0),
        tone(1046.5, 0.25, 0.13, SQUARE, 0),
        tone(1318.5, 0.5, 0.22, SQUARE, 0),
    ]),
}


def loudness(samples):
    """RMS of the loudest window."""
    size = int(WINDOW * RATE)
    energy = [0.0, *accumulate(s * s for s in samples)]
    return math.sqrt(max(b - a for a, b in zip(energy, energy[size:])) / size)


def main():
    for target in TARGETS:
        target.mkdir(parents=True, exist_ok=True)
    for name, (length, tones) in SOUNDS.items():
        samples = [
            sum(t(i / RATE) for t in tones) for i in range(int(length * RATE))
        ]
        loud = loudness(samples)
        for level, decibels in LEVELS.items():
            gain = 10 ** (decibels / 20) / loud
            data = b"".join(
                struct.pack("<h", round(s * gain * 32767)) for s in samples
            )
            for target in TARGETS:
                with wave.open(str(target / f"rest_{name}_{level}.wav"), "wb") as f:
                    f.setnchannels(1)
                    f.setsampwidth(2)
                    f.setframerate(RATE)
                    f.writeframes(data)


if __name__ == "__main__":
    main()
