"""Cuts the game's sounds into assets/audio/ from real recordings.

    python3 tools/art/build_audio.py

Every recording is Creative Commons 0 from freesound.org (see assets/audio/CREDITS.md).
The downloads are kept in a temporary folder, not in the repo. Only the horn and the
heartbeat are synthesised.
"""
import os
import subprocess
import tempfile
import urllib.request
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
CACHE = os.path.join(tempfile.gettempdir(), "ltf-recordings")
# freesound number -> uploader number, which its preview address needs.
SOURCES = {
    149193: 2688492, 342604: 1181012, 455659: 612689, 486199: 2524442,
    529393: 11531251, 675102: 2524442, 834339: 9616576, 251661: 3719168,
    165910: 1445941, 471192: 9938764, 587443: 5487341, 584168: 11720717, 828156: 6108497,
    675725: 2524442, 130568: 2024417, 565665: 2019171,
}


def recording(number):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, "%d.mp3" % number)
    if not os.path.exists(path):
        url = "https://cdn.freesound.org/previews/%d/%d_%d-hq.mp3" % (number // 1000, number, SOURCES[number])
        request = urllib.request.Request(url, headers={"User-Agent": "game-asset-build"})
        with urllib.request.urlopen(request) as reply, open(path, "wb") as f:
            f.write(reply.read())
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def cut(number, start, length):
    return recording(number)[int(start * RATE):int((start + length) * RATE)].copy()


def loop(data, fade=0.25):
    """Folds the tail over the head so the end runs into the start."""
    n = int(fade * RATE)
    t = np.linspace(0, np.pi / 2, n)
    data[:n] = data[:n] * np.sin(t) + data[-n:] * np.cos(t)
    return data[:-n]


def shot(data, attack=0.004, release=0.3):
    a, r = int(attack * RATE), min(int(release * RATE), len(data))
    data[:a] *= np.linspace(0, 1, a)
    data[-r:] *= np.linspace(1, 0, r) ** 2
    return data


def hit(number, near, length):
    """The loudest knock within a second of the given time, from just before it starts."""
    data = recording(number)
    lo = int(max(near - 0.5, 0) * RATE)
    peak = lo + int(np.abs(data[lo:lo + RATE]).argmax())
    return shot(data[peak - int(0.01 * RATE):][:int(length * RATE)].copy(), release=length * 0.7)


def save(name, data, peak=0.9):
    data = data / np.abs(data).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((data * 32767).astype("<i2").tobytes())


def music():
    """Eight bars of the song, and a drum layer of exactly the same length to lay over it."""
    beat = 60.0 / 130.0
    song = recording(565665)
    start = int(np.argmax(np.abs(song) > 0.1 * np.abs(song).max()))
    n = int(round(32 * beat * RATE))
    part = song[start:start + n].copy()
    # A very short fade at the seam, so it cannot click.
    edge = int(0.004 * RATE)
    part[:edge] *= np.linspace(0, 1, edge)
    part[-edge:] *= np.linspace(1, 0, edge)
    save("music", part, 0.8)

    noise = np.random.default_rng(7)
    drive = np.zeros(n)

    def add(at, sound):
        i = int(round(at * RATE))
        drive[i:i + len(sound)] += sound[:n - i]

    u = np.arange(int(RATE * 0.16)) / RATE
    tom = np.sin(2 * np.pi * (130 * u - 190 * u * u)) * np.exp(-u * 20)
    hat = np.diff(noise.standard_normal(int(RATE * 0.05) + 1)) * np.exp(-np.arange(int(RATE * 0.05)) / RATE * 80)
    for step in range(128):
        at = step * beat / 4
        add(at, hat * (0.16 if step % 2 == 0 else 0.09))
        if step % 2 == 0:
            add(at, tom * (1.0 if step % 8 == 0 else 0.45))
    save("music_drive", drive, 0.75)


def main():
    os.makedirs(OUT, exist_ok=True)
    # The tractor: idling, and dragging at a real pull.
    save("engine_idle", loop(cut(149193, 1.0, 4.0)), 0.8)
    save("engine_load", loop(cut(342604, 35.2, 4.5), 0.4), 0.85)
    # Tyres and skid on gravel.
    save("spin", loop(cut(251661, 2.0, 3.5)), 0.75)
    save("sled", loop(cut(251661, 7.0, 3.5)), 0.75)
    for i, near in enumerate((3.2, 6.7, 9.2)):
        save("clank%d" % i, hit(529393, near, 0.35), 0.7)
    save("thud", hit(529393, 7.8, 0.6), 0.95)
    # The crowd.
    save("crowd", loop(cut(834339, 1.0, 8.0), 0.8), 0.6)
    save("cheer", shot(cut(455659, 0.2, 4.5), 0.08, 1.6), 0.9)
    save("shout", shot(cut(675102, 41.6, 2.6), 0.05, 1.0), 0.8)
    save("groan", shot(cut(486199, 27.3, 3.0), 0.15, 1.4), 0.75)
    save("stamp", loop(cut(455659, 11.0, 4.0)), 0.8)

    # Wrecks, rams and the engine about to let go.
    save("boom", shot(cut(165910, 0.0, 4.0), 0.002, 2.5), 0.98)
    save("crash", shot(cut(471192, 0.0, 1.4), 0.002, 0.8), 0.95)
    save("scrap", shot(cut(587443, 0.0, 3.5), 0.002, 1.5), 0.85)
    save("knock", loop(cut(675725, 1.0, 3.0), 0.2), 0.9)
    save("cash", shot(cut(584168, 0.0, 2.2), 0.002, 0.8), 0.85)
    save("coins", shot(cut(828156, 0.0, 1.2), 0.002, 0.4), 0.85)
    save("roar", shot(cut(130568, 1.0, 6.0), 0.2, 2.5), 0.95)

    music()

    t = np.arange(int(RATE * 0.42)) / RATE
    beat = np.zeros(len(t))
    for start, level in ((0.0, 1.0), (0.17, 0.7)):
        u = np.arange(int(RATE * 0.2)) / RATE
        thump = np.sin(2 * np.pi * (95 * u - 110 * u * u)) * np.exp(-u * 22) * level
        i = int(start * RATE)
        beat[i:i + len(u)] += thump[:len(beat) - i]
    save("heart", beat, 0.95)
    t = np.arange(int(RATE * 0.9)) / RATE
    horn = sum(np.sign(np.sin(2 * np.pi * f * t)) * a for f, a in ((349, 1.0), (440, 0.7), (523, 0.4)))
    horn = np.convolve(horn, np.ones(6) / 6, "same")
    save("horn", horn * np.minimum(t / 0.03, 1) * np.minimum((0.9 - t) / 0.12, 1), 0.55)


main()
