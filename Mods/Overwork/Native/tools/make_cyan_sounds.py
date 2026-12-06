"""Synthesise the cyan SOUL sounds: "air and glass".

    soul_cyan_on.wav     the SOUL turns cyan: a small cold bell over a breath of air
    soul_dash.wav        the dash: a short rising rush of air with a thin glass edge
    soul_dash_clear.wav  passing through something cyan: two quick crystal chimes

Run from the mod folder:  python Native/tools/make_cyan_sounds.py
Every value below is meant to be tweaked; the output is mono 16-bit 44.1 kHz.
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "Sounds")
rng = np.random.default_rng(7)


def seconds(length):
    return np.arange(int(RATE * length)) / RATE


def bandpass(signal, centre, width):
    """Time-varying two-pole resonator; centre and width may be arrays (Hz)."""
    centre = np.broadcast_to(centre, signal.shape)
    width = np.broadcast_to(width, signal.shape)
    out = np.zeros_like(signal)
    y1 = y2 = 0.0
    for i, x in enumerate(signal):
        r = np.exp(-np.pi * width[i] / RATE)
        c = 2 * r * np.cos(2 * np.pi * centre[i] / RATE)
        y = (1 - r) * x + c * y1 - r * r * y2
        out[i] = y
        y2, y1 = y1, y
    return out


def envelope(t, attack, decay):
    rise = np.clip(t / attack, 0, 1)
    return rise * np.exp(-np.maximum(t - attack, 0) / decay)


def glass(t, base, decay, partials=((1, 1.0), (2.76, 0.42), (5.40, 0.20), (8.93, 0.08))):
    """Inharmonic partials of a struck glass; higher partials die faster."""
    tone = np.zeros_like(t)
    for ratio, gain in partials:
        if base * ratio > 15000:
            continue  # Keep well below Nyquist; aliased partials sound like grit.
        tone += gain * np.sin(2 * np.pi * base * ratio * t) * np.exp(-t * ratio / decay)
    return tone


def normalise(signal, peak):
    signal = signal - np.mean(signal)
    fade = min(len(signal), int(0.004 * RATE))
    signal[-fade:] *= np.linspace(1, 0, fade)
    return signal * (peak / np.max(np.abs(signal)))


def save(name, signal):
    data = (np.clip(signal, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print(f"{name}: {len(signal) / RATE:.2f} s")


def cyan_on():
    t = seconds(0.75)
    soft = ((1, 1.0), (2.76, 0.30), (5.40, 0.08))
    bell = glass(t, 1318.5, 0.42, soft) + 0.55 * glass(t, 1975.5, 0.30, soft) * (t > 0.045)
    shimmer = 1 + 0.06 * np.sin(2 * np.pi * 7 * t)
    air = bandpass(rng.standard_normal(len(t)), 3800, 2200) * envelope(t, 0.06, 0.12)
    return normalise(bell * shimmer * envelope(t, 0.002, 0.9) + 2.2 * air, 0.62)


def dash():
    length = 0.28
    t = seconds(length)
    # The air rises over the first 0.18 s, while the dash itself moves.
    rise = np.clip(t / 0.18, 0, 1)
    noise = rng.standard_normal(len(t))
    rush = bandpass(noise, 800 + 4200 * rise ** 0.9, 700 + 2200 * rise)
    # Swell in, hold while it rises, then fall away: a whoosh, not a thump.
    swell = np.sin(np.pi * np.clip(t / 0.20, 0, 1) / 2) ** 2
    fall = np.exp(-np.maximum(t - 0.16, 0) / 0.05)
    rush *= swell * fall
    # A thin rising sine gives the rush a cyan, glassy edge without a pitch to hum.
    phase = 2 * np.pi * np.cumsum(1100 + 2600 * rise ** 1.2) / RATE
    edge = np.sin(phase) * swell * fall * 0.12
    return normalise(rush + edge, 0.70)


def dash_clear():
    t = seconds(0.42)
    # A softer top partial keeps the chime bright without piercing.
    clear = ((1, 1.0), (2.76, 0.35), (5.40, 0.08))
    onset = np.clip(t / 0.002, 0, 1)  # two milliseconds of attack: no click
    first = glass(t, 2637.0, 0.16, clear) * onset
    second = np.zeros_like(t)
    offset = int(0.055 * RATE)
    second[offset:] = glass(t[:-offset], 3520.0, 0.14, clear) * onset[:-offset]
    tick = bandpass(rng.standard_normal(len(t)), 9000, 3000) * envelope(t, 0.0005, 0.006)
    return normalise(first + 0.8 * second + 0.6 * tick, 0.55)


if __name__ == "__main__":
    save("soul_cyan_on.wav", cyan_on())
    save("soul_dash.wav", dash())
    save("soul_dash_clear.wav", dash_clear())
