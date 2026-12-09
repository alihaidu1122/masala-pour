"""Generates the night crickets loop (no downloads, no licences needed).

The monsoon loop is a recording (see assets/audio/LICENSES.md); rain() and
thunder() below are kept only as a fallback if it is ever removed.

    python3 tool/make_ambience.py

Writes seamless 16-bit mono WAV loops into assets/audio/ambience/.
Replace them with recorded sounds any time (keep the same file names).
"""
import math
import random
import struct
import wave
from pathlib import Path

SR = 22050
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'audio' / 'ambience'


def write(name, samples, peak=0.6):
    m = max(abs(x) for x in samples) or 1.0
    g = peak / m
    with wave.open(str(OUT / name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b''.join(
            struct.pack('<h', int(max(-1, min(1, x * g)) * 32767)) for x in samples))
    print(f'{name}: {len(samples) / SR:.1f}s')


def lowpass(xs, cutoff):
    a = 1 - math.exp(-2 * math.pi * cutoff / SR)
    y, out = 0.0, []
    for x in xs:
        y += a * (x - y)
        out.append(y)
    return out


def loop_crossfade(xs, seconds, fade):
    """Blend the tail into the head so the clip loops without a seam."""
    n, f = int(seconds * SR), int(fade * SR)
    out = xs[:n]
    for i in range(f):
        t = i / f
        out[i] = xs[n + i] * (1 - t) + xs[i] * t
    return out


def rain(seconds=20.0):
    rnd = random.Random(11)
    total = int((seconds + 1.5) * SR)
    white = [rnd.uniform(-1, 1) for _ in range(total)]
    soft = lowpass(lowpass(white, 2600), 3400)
    body = lowpass(soft, 260)
    hiss = [a - b for a, b in zip(soft, body)]  # gentle band-limited "shhh"
    out = []
    for i, h in enumerate(hiss):
        t = i / SR
        swell = 0.82 + 0.1 * math.sin(2 * math.pi * t / 10) + 0.08 * math.sin(2 * math.pi * t / 5 + 1)
        out.append(h * swell + body[i] * 0.35)
    # Single drops on leaves and the window ledge.
    for _ in range(int(seconds * 22)):
        start = rnd.randrange(total - 600)
        f = rnd.uniform(1400, 4200)
        amp = rnd.uniform(0.03, 0.12)
        decay = rnd.uniform(120, 260)
        for k in range(500):
            out[start + k] += amp * math.exp(-k / SR * decay * 10) * math.sin(2 * math.pi * f * k / SR)
    return loop_crossfade(out, seconds, 1.5)


def thunder(seconds=9.0):
    rnd = random.Random(5)
    n = int(seconds * SR)
    brown, b = [], 0.0
    for _ in range(n):
        b = b * 0.998 + rnd.uniform(-1, 1) * 0.05
        brown.append(b)
    low = lowpass(lowpass(brown, 140), 180)
    rumbles = [(0.4, 1.0), (1.6, 0.7), (2.9, 0.45)]  # (start s, strength)
    out = []
    for i, x in enumerate(low):
        t = i / SR
        env = 0.0
        for s, k in rumbles:
            if t >= s:
                d = t - s
                env += k * (1 - math.exp(-d / 0.35)) * math.exp(-d / 1.9)
        out.append(x * env)
    fade = int(0.8 * SR)
    for i in range(fade):
        out[-1 - i] *= i / fade
    return out


def crickets(seconds=12.0):
    n = int(seconds * SR)
    out = [0.0] * n
    # (pitch Hz, repeat s, pulses, loudness, offset s); repeats divide 12 s.
    voices = [(4300, 0.75, 3, 1.0, 0.0), (4650, 1.0, 4, 0.6, 0.31), (3950, 1.2, 3, 0.45, 0.62),
              (5100, 2.0, 5, 0.25, 1.1)]
    for pitch, period, pulses, loud, off in voices:
        reps = round(seconds / period)
        for r in range(reps):
            vary = 0.75 + 0.25 * math.sin(r * 1.7 + pitch)
            for p in range(pulses):
                start = (off + r * period + p * 0.045) % seconds
                s0, ln = int(start * SR), int(0.022 * SR)
                for k in range(ln):
                    env = math.sin(math.pi * k / ln) ** 2
                    out[(s0 + k) % n] += loud * vary * env * math.sin(2 * math.pi * pitch * k / SR)
    rnd = random.Random(3)
    night_air = lowpass(lowpass([rnd.uniform(-1, 1) for _ in range(n + SR)], 500), 700)
    night_air = loop_crossfade(night_air, seconds, 1.0)
    return [c * 0.5 + a * 1.4 for c, a in zip(out, night_air)]


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    write('night_loop.wav', crickets(), peak=0.45)
