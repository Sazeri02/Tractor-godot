"""Makes every sound in the game into assets/audio/. All of it is synthesised here,
so there is nothing to license or credit.

    python3 tools/art/build_audio.py
"""
import os
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
rng = np.random.default_rng(17)


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(n, low, high):
    """Band-limited noise that loops without a click."""
    spectrum = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    spectrum *= 1.0 / (1.0 + (low / np.maximum(f, 1.0)) ** 4) / (1.0 + (f / high) ** 4)
    out = np.fft.irfft(spectrum, n)
    return out / np.abs(out).max()


def wrap_add(buffer, start, piece):
    index = (start + np.arange(len(piece))) % len(buffer)
    np.add.at(buffer, index, piece)


def save(name, data, peak=0.9):
    data = data / np.abs(data).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((data * 32767).astype("<i2").tobytes())


def engine(name, ring, hiss, drive):
    """A four cylinder diesel at 1500 rpm: fifty bangs a second, never quite even."""
    out = np.zeros(RATE * 2)
    t = time(0.07)
    lumps = (1.0, 0.72, 0.9, 0.62)
    for i in range(100):
        body = sum(a * np.sin(2 * np.pi * f * t + p) * np.exp(-t * d) for f, a, d, p in ring)
        crack = rng.standard_normal(len(t)) * np.exp(-t * 260) * hiss
        start = int(i * RATE / 50 + rng.integers(-18, 19))
        wrap_add(out, start, (body + crack) * lumps[i % 4] * rng.uniform(0.85, 1.1))
    out += noise(len(out), 60, 500) * 0.25
    out = np.tanh(out / np.abs(out).max() * drive)
    save(name, out, 0.8)


def clank(name, base):
    t = time(0.35)
    out = sum(np.sin(2 * np.pi * base * r * t + rng.uniform(0, 6)) * np.exp(-t * d)
              for r, d in ((1.0, 14), (2.76, 22), (4.1, 30), (6.3, 45)))
    out += rng.standard_normal(len(t)) * np.exp(-t * 180) * 1.5
    save(name, out, 0.7)


def crowd_bed(seconds, voices, excited):
    """Many voices: narrow bands of noise, each swelling on its own."""
    n = int(RATE * seconds)
    t = time(seconds)
    out = np.zeros(n)
    for _ in range(voices):
        pitch = rng.uniform(220, 900) * (1.35 if excited else 1.0)
        swell = np.clip(np.sin(2 * np.pi * rng.integers(1, int(seconds * 1.6)) / seconds * t + rng.uniform(0, 6)), 0, 1)
        out += noise(n, pitch * 0.85, pitch * 1.2) * (0.25 + swell ** 2)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    engine("engine_idle", ((52, 1.0, 45, 0.0), (104, 0.6, 60, 1.0), (170, 0.25, 90, 0.4)), 0.25, 1.6)
    engine("engine_load", ((55, 1.0, 35, 0.0), (148, 0.9, 55, 2.0), (330, 0.55, 80, 0.3), (610, 0.25, 120, 1.0)), 0.7, 3.5)

    n = RATE * 2
    t = time(2)
    whine = sum(a * np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * 3 * t)) for f, a in ((1310, 0.5), (1975, 0.3), (2620, 0.15)))
    save("boost", whine + noise(n, 900, 5000) * 0.9, 0.6)

    spin = noise(n, 250, 3200) * (0.7 + 0.3 * np.sin(2 * np.pi * 11 * t))
    for _ in range(260):
        tick = time(0.02)
        wrap_add(spin, rng.integers(n), rng.standard_normal(len(tick)) * np.exp(-tick * 300) * rng.uniform(0.3, 1.2))
    save("spin", spin, 0.7)

    grind = noise(n, 45, 380) + noise(n, 900, 2600) * 0.18 * (0.5 + noise(n, 3, 14))
    save("sled", grind, 0.8)

    for i, base in enumerate((310, 420, 560)):
        clank("clank%d" % i, base)

    t = time(0.6)
    thud = np.sin(2 * np.pi * (70 * t - 40 * t * t)) * np.exp(-t * 7)
    thud[: len(t)] += rng.standard_normal(len(t)) * np.exp(-t * 40) * 0.35
    save("thud", thud, 0.95)

    save("crowd", crowd_bed(6, 40, False), 0.6)

    cheer = crowd_bed(3.5, 45, True)
    t = time(3.5)
    for _ in range(7):
        start, length = rng.uniform(0.1, 2.2), rng.uniform(0.25, 0.6)
        u = time(length)
        whistle = np.sin(2 * np.pi * np.cumsum(rng.uniform(1900, 2900) + 500 * np.sin(np.pi * u / length)) / RATE)
        wrap_add(cheer, int(start * RATE), whistle * np.sin(np.pi * u / length) * np.abs(cheer).max() * 0.18)
    save("cheer", cheer * np.minimum(t / 0.25, 1) * np.minimum((3.5 - t) / 1.6, 1), 0.85)

    t = time(1.8)
    fall = 1.0 - 0.28 * t / 1.8
    groan = sum(np.sin(2 * np.pi * np.cumsum(f * fall * (1 + 0.012 * np.sin(2 * np.pi * 5 * t + f))) / RATE)
                for f in rng.uniform(150, 330, 24))
    groan = groan / 8 + noise(len(t), 200, 800) * 0.6
    save("groan", groan * np.minimum(t / 0.3, 1) * np.minimum((1.8 - t) / 1.0, 1), 0.6)

    # The last ten feet: a heartbeat, a rising swell and a stamping crowd.
    t = time(0.42)
    beat = np.zeros(len(t))
    for start, level in ((0.0, 1.0), (0.17, 0.7)):
        u = time(0.2)
        thump = np.sin(2 * np.pi * (95 * u - 110 * u * u)) * np.exp(-u * 22) * level
        wrap_add(beat, int(start * RATE), thump)
    save("heart", beat, 0.95)

    t = time(2.4)
    swell = np.sin(2 * np.pi * np.cumsum(90 + 260 * (t / 2.4) ** 2) / RATE) * 0.5 + noise(len(t), 400, 3000)
    save("riser", swell * (t / 2.4) ** 2 * np.minimum((2.4 - t) / 0.08, 1), 0.6)

    stamp = np.zeros(RATE * 2)
    for i in range(4):
        u = time(0.18)
        clap = np.sin(2 * np.pi * 80 * u) * np.exp(-u * 30) + rng.standard_normal(len(u)) * np.exp(-u * 45) * 0.5
        wrap_add(stamp, int(i * 0.5 * RATE), clap)
    save("stamp", stamp + crowd_bed(2, 30, True) / 90.0, 0.8)

    # Hits for things done well or badly.
    def bell(f, seconds, decay):
        u = time(seconds)
        return sum(a * np.sin(2 * np.pi * f * r * u) * np.exp(-u * decay * r)
                   for r, a in ((1, 1.0), (2, 0.4), (3.01, 0.2))) * np.minimum(u / 0.004, 1)

    save("ding", bell(523.25, 0.45, 9), 0.6)

    def notes(pitches, gap, seconds):
        out = np.zeros(int(RATE * seconds))
        for i, f in enumerate(pitches):
            piece = bell(f, seconds - i * gap, 4)
            out[int(i * gap * RATE):][: len(piece)] += piece
        return out

    save("perfect", notes((659.25, 830.6, 987.8, 1318.5), 0.055, 0.9), 0.85)
    fan = notes((392.0, 523.25, 659.25, 784.0, 1046.5), 0.13, 1.8)
    save("fanfare", np.tanh(fan / np.abs(fan).max() * 2.5), 0.7)

    u = time(0.32)
    buzz = np.sign(np.sin(2 * np.pi * np.cumsum(170 - 190 * u) / RATE)) + noise(len(u), 100, 900)
    save("miss", buzz * np.exp(-u * 7), 0.5)

    u = time(0.8)
    rush = noise(len(u), 300, 4500) * np.sin(np.pi * u / 0.8) ** 2
    save("whoosh", rush + np.sin(2 * np.pi * np.cumsum(120 + 700 * u) / RATE) * np.exp(-u * 4) * 0.4, 0.8)

    u = time(1.1)
    boom = np.tanh(3 * np.sin(2 * np.pi * np.cumsum(95 * np.exp(-u * 3) + 32) / RATE)) * np.exp(-u * 3.5)
    boom += noise(len(u), 80, 2500) * np.exp(-u * 12) * 0.8
    save("slam", boom, 0.97)

    t = time(0.9)
    horn = sum(np.sign(np.sin(2 * np.pi * f * t)) * a for f, a in ((349, 1.0), (440, 0.7), (523, 0.4)))
    horn = np.convolve(horn, np.ones(6) / 6, "same")
    save("horn", horn * np.minimum(t / 0.03, 1) * np.minimum((0.9 - t) / 0.12, 1), 0.55)


main()
