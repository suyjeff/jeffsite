#!/usr/bin/env python3
"""Synthesizes Scale's interface sounds.

Every sound is built from two physical ingredients:

* a contact transient: a few hundred microseconds of band-limited noise, the
  sound of two hard surfaces meeting;
* resonant modes: exponentially decaying sines, the ring of the plastic or
  metal part that was struck. Low modes with long decays read as "heavy" and
  "woody"; high modes with short decays read as "crisp" and "small".

The dial ticks are a family: the same detent mechanism at three sizes, so they
share character and differ in weight. The keys are a Braun piano-key bank:
pre-travel scrape, a clack, the latch catching, and the neighbouring key
springing up. Commit is the deepest sound in the app, a lever locking.

Deterministic (fixed seed), numpy only. Run from anywhere:

    python3 scale-ios/Tools/synth_sounds.py            # writes the WAVs
    python3 scale-ios/Tools/synth_sounds.py --report   # also prints analysis
"""

from __future__ import annotations

import argparse
import math
import wave
from pathlib import Path

import numpy as np

RATE = 44_100
OUT = Path(__file__).resolve().parent.parent / "Scale" / "Resources" / "Sounds"
rng = np.random.default_rng(1957)  # Braun SK 4, for luck


# ---------------------------------------------------------------- primitives

def silence(seconds: float) -> np.ndarray:
    return np.zeros(int(round(seconds * RATE)))


def t_axis(n: int) -> np.ndarray:
    return np.arange(n) / RATE


def biquad(x: np.ndarray, kind: str, freq: float, q: float = 0.707) -> np.ndarray:
    """RBJ cookbook biquad (lowpass, highpass, bandpass constant-peak)."""
    w0 = 2 * math.pi * freq / RATE
    cos, alpha = math.cos(w0), math.sin(w0) / (2 * q)
    if kind == "lp":
        b = [(1 - cos) / 2, 1 - cos, (1 - cos) / 2]
    elif kind == "hp":
        b = [(1 + cos) / 2, -(1 + cos), (1 + cos) / 2]
    elif kind == "bp":
        b = [alpha, 0.0, -alpha]
    else:
        raise ValueError(kind)
    a = [1 + alpha, -2 * cos, 1 - alpha]
    b = [v / a[0] for v in b]
    a1, a2 = a[1] / a[0], a[2] / a[0]
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i, xn in enumerate(x):
        yn = b[0] * xn + b[1] * x1 + b[2] * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, xn, y1, yn
        y[i] = yn
    return y


def transient(duration: float, tau: float, band: tuple[str, float, float]) -> np.ndarray:
    """Filtered noise with an instant attack and exponential decay (contact)."""
    n = int(round(duration * RATE))
    t = t_axis(n)
    noise = rng.standard_normal(n) * np.exp(-t / tau)
    kind, freq, q = band
    out = biquad(noise, kind, freq, q)
    return out / (np.max(np.abs(out)) + 1e-12)


def mode(duration: float, freq: float, tau: float, amp: float = 1.0, phase: float = 0.0,
         glide: float = 0.0) -> np.ndarray:
    """A decaying resonance. `glide` drops the pitch slightly as it rings,
    which is what struck plastic does as the contact releases."""
    n = int(round(duration * RATE))
    t = t_axis(n)
    inst = freq * (1 - glide * (1 - np.exp(-t / max(tau, 1e-4))))
    ph = 2 * math.pi * np.cumsum(inst) / RATE + phase
    return amp * np.sin(ph) * np.exp(-t / tau)


def place(canvas: np.ndarray, sound: np.ndarray, at: float, gain: float = 1.0) -> None:
    start = int(round(at * RATE))
    end = min(len(canvas), start + len(sound))
    canvas[start:end] += gain * sound[: end - start]


def finish(x: np.ndarray, peak_dbfs: float, fade_in: float = 0.00025,
           fade_out: float = 0.002) -> np.ndarray:
    """Remove DC, fade the edges, normalize to a target peak.

    The fade-in is deliberately 0.25 ms rather than 2 ms: a click *is* its
    attack, and a 2 ms ramp would turn a 10 ms detent into a soft pop. 0.25 ms
    is still ~11 samples of raised cosine, enough that no file starts on a
    discontinuity.
    """
    x = x - np.mean(x)
    x = biquad(x, "hp", 25.0, 0.707)  # anything below this is DC drift, not sound
    n_in = max(2, int(round(fade_in * RATE)))
    n_out = max(2, int(round(fade_out * RATE)))
    x[:n_in] *= 0.5 - 0.5 * np.cos(np.linspace(0, math.pi, n_in))
    x[-n_out:] *= 0.5 + 0.5 * np.cos(np.linspace(0, math.pi, n_out))
    x[0] = 0.0
    x[-1] = 0.0
    peak = np.max(np.abs(x)) + 1e-12
    return x * (10 ** (peak_dbfs / 20) / peak)


def write(name: str, x: np.ndarray) -> Path:
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.wav"
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    return path


# -------------------------------------------------------------------- sounds
# Peak levels set the loudness hierarchy: Core Haptics `.audioVolume` only
# ever attenuates, so the files themselves carry the relative weights.

def tick_minor() -> np.ndarray:
    d = 0.010
    x = silence(d)
    place(x, transient(d, 0.00045, ("bp", 5600, 1.4)), 0, 0.9)
    place(x, mode(d, 3500, 0.0016, 0.55, glide=0.02), 0)
    place(x, mode(d, 6400, 0.0008, 0.35), 0)
    return finish(x, -17.0)


def tick_mid() -> np.ndarray:
    d = 0.014
    x = silence(d)
    place(x, transient(d, 0.0006, ("bp", 4200, 1.2)), 0, 0.85)
    place(x, mode(d, 2450, 0.0026, 0.7, glide=0.03), 0)
    place(x, mode(d, 4100, 0.0013, 0.4), 0)
    place(x, mode(d, 900, 0.0030, 0.18), 0)
    return finish(x, -13.5)


def tick_major() -> np.ndarray:
    d = 0.022
    x = silence(d)
    # The ratchet pawl striking, then the dial body answering.
    place(x, transient(d, 0.0009, ("bp", 3000, 1.0)), 0, 0.8)
    place(x, mode(d, 1380, 0.0042, 0.75, glide=0.04), 0)
    place(x, mode(d, 2750, 0.0020, 0.45), 0)
    place(x, mode(d, 430, 0.0055, 0.55, glide=0.05), 0.0004)   # woody body
    place(x, mode(d, 190, 0.0060, 0.30), 0.0006)
    # A tiny second contact: the pawl settling in the notch.
    place(x, transient(0.004, 0.0003, ("bp", 4800, 1.5)), 0.0065, 0.18)
    return finish(x, -9.0)


def engage() -> np.ndarray:
    d = 0.032
    x = silence(d)
    place(x, transient(d, 0.0018, ("lp", 1300, 0.8)), 0, 0.6)
    place(x, mode(d, 265, 0.0075, 0.9, glide=0.06), 0)
    place(x, mode(d, 540, 0.0045, 0.55), 0)   # audible on a phone speaker
    place(x, mode(d, 1150, 0.0018, 0.18), 0)
    return finish(x, -12.0, fade_in=0.0006)


def key_press() -> np.ndarray:
    d = 0.026
    x = silence(d)
    # Pre-travel: the key's sides brushing its guides. Soft, mostly noise.
    scrape = biquad(transient(d, 0.0045, ("bp", 1100, 0.6)), "lp", 2400, 0.7)
    scrape /= np.max(np.abs(scrape)) + 1e-12
    place(x, scrape * np.linspace(0.4, 1.0, len(scrape)) ** 0.5, 0, 0.55)
    place(x, mode(d, 620, 0.0040, 0.45), 0.002)
    return finish(x, -16.0, fade_in=0.0012)


def key_latch() -> np.ndarray:
    d = 0.080
    x = silence(d)
    # 0 ms: the key bottoms out. Bright clack plus the housing's body ring.
    place(x, transient(0.03, 0.0010, ("bp", 2000, 0.9)), 0, 0.7)
    place(x, mode(0.06, 980, 0.0095, 0.9, glide=0.03), 0)
    place(x, mode(0.04, 1920, 0.0050, 0.45), 0)
    place(x, mode(0.03, 3300, 0.0022, 0.22), 0)
    place(x, mode(0.06, 182, 0.0110, 0.55), 0.0005)
    # 18 ms: the latch catches. Small, sharp, metallic.
    place(x, transient(0.01, 0.0004, ("bp", 4600, 1.6)), 0.018, 0.28)
    place(x, mode(0.012, 4250, 0.0014, 0.22), 0.018)
    # 35 ms: the other key springs back up. A lighter, higher tick.
    place(x, transient(0.012, 0.0006, ("bp", 3200, 1.2)), 0.035, 0.22)
    place(x, mode(0.02, 2900, 0.0018, 0.26), 0.035)
    place(x, mode(0.03, 1250, 0.0040, 0.18), 0.035)
    return finish(x, -4.0)


def key_bottom() -> np.ndarray:
    d = 0.042
    x = silence(d)
    # Pressing a key that is already down: nowhere to go, a muffled thud.
    place(x, transient(d, 0.0022, ("lp", 850, 0.7)), 0, 0.7)
    place(x, mode(d, 150, 0.0095, 0.9, glide=0.05), 0)
    place(x, mode(d, 315, 0.0050, 0.45), 0)
    place(x, mode(d, 620, 0.0035, 0.28), 0)   # what a phone speaker actually plays
    return finish(x, -9.0, fade_in=0.0004)


def commit() -> np.ndarray:
    d = 0.095
    x = silence(d)
    # The lever locks: a firm strike, a deep chassis resonance, a settle.
    place(x, transient(0.04, 0.0014, ("bp", 1300, 0.8)), 0, 0.6)
    place(x, mode(d, 96, 0.026, 1.0, glide=0.04), 0)
    place(x, mode(d, 192, 0.016, 0.6), 0)
    place(x, mode(0.05, 640, 0.0090, 0.55, glide=0.03), 0)
    place(x, mode(0.03, 1580, 0.0026, 0.2), 0)
    place(x, transient(0.012, 0.0005, ("bp", 2200, 1.2)), 0.022, 0.2)
    place(x, mode(0.02, 2200, 0.0018, 0.14), 0.022)
    return finish(x, -2.0)


def select() -> np.ndarray:
    d = 0.008
    x = silence(d)
    place(x, transient(d, 0.0003, ("hp", 3500, 0.7)), 0, 0.7)
    place(x, mode(d, 4800, 0.0009, 0.5), 0)
    return finish(x, -19.0)


SOUNDS = {
    "tick_minor": tick_minor,
    "tick_mid": tick_mid,
    "tick_major": tick_major,
    "engage": engage,
    "key_press": key_press,
    "key_latch": key_latch,
    "key_bottom": key_bottom,
    "commit": commit,
    "select": select,
}


# ------------------------------------------------------------------ analysis

def analyze(x: np.ndarray) -> dict[str, float]:
    peak = np.max(np.abs(x))
    spectrum = np.abs(np.fft.rfft(x * np.hanning(len(x)), n=8192))
    freqs = np.fft.rfftfreq(8192, 1 / RATE)
    centroid = float(np.sum(freqs * spectrum) / (np.sum(spectrum) + 1e-12))
    # Power-weighted centroid tracks perceived brightness better than the
    # magnitude one, which a flat noise floor drags upward.
    power = spectrum ** 2
    p_centroid = float(np.sum(freqs * power) / (np.sum(power) + 1e-12))
    energy = np.cumsum(x ** 2)
    t90 = float(np.searchsorted(energy, 0.9 * energy[-1]) / RATE)
    return {
        "dur_ms": len(x) / RATE * 1000,
        "peak_dbfs": 20 * math.log10(peak + 1e-12),
        "rms_dbfs": 10 * math.log10(np.mean(x ** 2) + 1e-12),
        "centroid_hz": centroid,
        "p_centroid_hz": p_centroid,
        "t90_ms": t90 * 1000,
        "dc": float(np.mean(x)),
        "edge": float(max(abs(x[0]), abs(x[-1]))),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--report", action="store_true")
    args = parser.parse_args()
    rows = []
    for name, make in SOUNDS.items():
        x = make()
        write(name, x)
        rows.append((name, analyze(x)))
    if args.report:
        print(f"{'sound':<11} {'dur':>6} {'peak':>7} {'rms':>7} {'centroid':>9} {'p-cent':>8} {'t90':>6} {'dc':>9} {'edge':>6}")
        for name, a in rows:
            print(f"{name:<11} {a['dur_ms']:5.1f}ms {a['peak_dbfs']:6.1f} {a['rms_dbfs']:6.1f} "
                  f"{a['centroid_hz']:7.0f}Hz {a['p_centroid_hz']:6.0f}Hz {a['t90_ms']:5.1f} {a['dc']:+.1e} {a['edge']:.4f}")
    print(f"wrote {len(rows)} files to {OUT}")


if __name__ == "__main__":
    main()
