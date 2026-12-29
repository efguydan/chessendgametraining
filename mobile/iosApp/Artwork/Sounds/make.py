#!/usr/bin/env python3
"""Makes the sounds of Felt, Wood and Marimba from recordings that others gave away under CC0 1.0.

    python3 make.py <folder for the recordings> <folder for the sounds>

It downloads the recordings that are not in the first folder yet. They stay out of the repository. It needs numpy, and
afconvert from macOS. With afconvert of macOS 27.3, the files are the same as those in the app to the last bit.

The licences were read on 28 December 2026:
- "chess pieces.wav" by simone_ds, https://freesound.org/people/simone_ds/sounds/366065/. This takes the preview,
  because the original needs an account.
- Versilian Community Sample Library by Versilian Studios, https://github.com/sgossner/VCSL.

Plain is not made here. It is "Interface Sounds" by Kenney. Every sound here is as loud as the one of Plain for the same
moment, halfway between what headphones and the speaker of a phone let through.
"""
import hashlib
import os
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request

import numpy as np

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
PLAIN = os.path.join(HERE, "../../iosApp/DesignSystem/Feedback/Sounds/plain-{}.caf")
FREESOUND = "https://cdn.freesound.org/previews/366/"
VCSL = ("https://raw.githubusercontent.com/sgossner/VCSL/7f9e4b50cf48d03092cbcb8091c77bc67cd81409/"
        "Idiophones/Struck Idiophones/")
RECORDINGS = {
    FREESOUND + "366065_6040409-hq.mp3": "4ea4585c3a13884cca243660f1fc2796809a2b5f2f02a8921bf21d9bc0f0d187",
    VCSL + "Woodblock/wood_click_f_rr1.wav": "86b690a393ad62d65dc6832948adb0cc164fe22f544a8065809f000c65d615fc",
    VCSL + "Vibraphone/Soft Mallets/Vibes_soft_D4_v2_rr1_Main.wav":
        "aa5626038a653de08057e1dae8a7160b12f2ce26c85a525bc545b8d14843ce80",
    VCSL + "Vibraphone/Soft Mallets/Vibes_soft_F4_v2_rr1_Main.wav":
        "76c2813ea1e87870dfbf3035360af46aee54214eda5e95b03bffb83f64a89b1c",
    VCSL + "Vibraphone/Soft Mallets/Vibes_soft_A4_v2_rr1_Main.wav":
        "fb507c5cb2f2023289fdf1384092f3c5e13f03a2b5b1c39f6792cc57aa77d58d",
    VCSL + "Vibraphone/Soft Mallets/Vibes_soft_C5_v2_rr1_Main.wav":
        "129c5661e386f3c08a4f777c108815f174d96e02f5fb4b4026a9437905327847",
    VCSL + "Marimba/Marimba_hit_Outrigger_F3_loud_01.wav":
        "379e749add43b12959fae06cc272f1871899cc05460faf41ead77b93e5d01843",
    VCSL + "Marimba/Marimba_hit_Outrigger_C4_med_01.wav":
        "3e88c006eef05e8f7891f8f6027042006199a4ec3b53a0ad7308f9782a52d4df",
    VCSL + "Marimba/Marimba_hit_Outrigger_G4_med_01.wav":
        "278e738d8214cdc192e63c3350b1e464a72c86dc135ddf0c5ce035569be66c71",
    VCSL + "Marimba/Marimba_hit_Outrigger_B4_med_01.wav":
        "d676b76e3850d85333c85b1fc77d20f4524ff2e9e6f03551f52c5b22fbe8ab30",
}


# Files

def fetch(folder):
    for url, checksum in RECORDINGS.items():
        path = os.path.join(folder, url.split("/")[-1])
        is_new = not os.path.exists(path)
        with urllib.request.urlopen(urllib.parse.quote(url, safe=":/")) if is_new else open(path, "rb") as source:
            recording = source.read()
        if hashlib.sha256(recording).hexdigest() != checksum:
            sys.exit(f"{url if is_new else path} is not the recording that the sounds were made from")
        if is_new:
            with open(path, "wb") as file:
                file.write(recording)


def read(path):
    """One column of samples for each channel."""
    with tempfile.TemporaryDirectory() as folder:
        plain = os.path.join(folder, "sound.wav")
        subprocess.run(["afconvert", "-f", "WAVE", "-d", f"LEF32@{RATE}", path, plain], check=True)
        with open(plain, "rb") as file:
            data = file.read()
    channels = int.from_bytes(data[22:24], "little")
    start = data.index(b"data", 36) + 8
    size = int.from_bytes(data[start - 4:start], "little")
    return np.frombuffer(data[start:start + size], "<f4").astype(float).reshape(-1, channels)


def write(path, sound):
    samples = np.clip(np.round(sound * 32767), -32768, 32767).astype("<i2").tobytes()
    header = (b"RIFF" + (36 + len(samples)).to_bytes(4, "little") + b"WAVEfmt " + (16).to_bytes(4, "little")
              + np.array([1, 1], "<u2").tobytes() + np.array([RATE, 2 * RATE], "<u4").tobytes()
              + np.array([2, 16], "<u2").tobytes() + b"data" + len(samples).to_bytes(4, "little"))
    with tempfile.TemporaryDirectory() as folder:
        plain = os.path.join(folder, "sound.wav")
        with open(plain, "wb") as file:
            file.write(header + samples)
        subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16", plain, path], check=True)


# Filters and loudness

def biquad(x, b0, b1, b2, a0, a1, a2):
    b0, b1, b2, a1, a2 = b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0
    y, z1, z2 = np.empty_like(x), 0.0, 0.0
    for n, v in enumerate(x.tolist()):
        o = b0 * v + z1
        z1, z2, y[n] = b1 * v - a1 * o + z2, b2 * v - a2 * o, o
    return y


def cut(x, frequency, keep):
    """Takes away what is above or below a frequency. `keep` is "low" or "high"."""
    w = 2 * np.pi * frequency / RATE
    c, a, sign = np.cos(w), np.sin(w) / (2 * 0.7071), 1 if keep == "low" else -1
    return biquad(x, (1 - sign * c) / 2, sign * (1 - sign * c), (1 - sign * c) / 2, 1 + a, -2 * c, 1 - a)


def loudness(x):
    """The loudest eighth of a second, weighted as ITU-R BS.1770 does."""
    k, q = np.tan(np.pi * 1681.974450955533 / RATE), 0.7071752369554196
    high = 10 ** (3.999843853973347 / 20)
    band = high ** 0.4996667741545416
    y = biquad(np.pad(x, (0, 2000)), high + band * k / q + k * k, 2 * (k * k - high), high - band * k / q + k * k,
               1 + k / q + k * k, 2 * (k * k - 1), 1 - k / q + k * k)
    k, q = np.tan(np.pi * 38.13547087602444 / RATE), 0.5003270373238773
    a0 = 1 + k / q + k * k
    y = biquad(y, 1, -2, 1, 1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0)
    n = int(0.125 * RATE)
    y = np.pad(y, (n, n))
    total = np.cumsum(np.r_[0, y * y])
    return -0.691 + 10 * np.log10(max((total[n:] - total[:-n]).max() / n, 1e-12))


def heard(x):
    """Halfway between headphones and the speaker of a phone, which plays little below 450 Hz."""
    return (loudness(x) + loudness(cut(cut(np.pad(x, (0, 500)), 450, "high"), 450, "high"))) / 2


def peak(x):
    """Between the samples too."""
    spectrum, n = np.fft.rfft(np.pad(x, 256)), len(x) + 512
    between = np.fft.irfft(np.r_[spectrum, np.zeros(n * 2 - len(spectrum) + 1)], 4 * n) * 4
    return 20 * np.log10(max(np.abs(between).max(), 1e-9))


def level(x, target, ceiling=-1.5):
    """As loud as `target`, with the peaks held under the ceiling."""
    for _ in range(4):
        x = x * 10 ** ((target - heard(x)) / 20)
        if peak(x) <= ceiling:
            break
        a, k = np.abs(x), 44
        gain = np.minimum(1, 10 ** ((ceiling - 1) / 20) / np.maximum(a, 1e-9))
        gain = np.array([gain[max(0, i - k):i + k + 1].min() for i in range(len(gain))])
        window = np.hanning(2 * k + 1)
        x = x * np.convolve(np.pad(gain, k, "edge"), window / window.sum(), "valid")
    return x


# Building blocks. Times are in milliseconds, unless they say otherwise.

def unit(x):
    return x / np.abs(x).max()


def trim(x):
    """Starts at the first loud moment."""
    y = x[max(0, np.argmax(np.abs(x) > np.abs(x).max() * .03) - 18):].copy()
    y[:18] *= .5 - .5 * np.cos(np.pi * np.arange(18) / 18)
    return y


def end(x, length, fade):
    n, f = int(length * RATE / 1000), int(fade * RATE / 1000)
    y = np.pad(x, (0, max(0, n - len(x))))[:n].copy()
    y[-f:] *= (.5 + .5 * np.cos(np.pi * np.arange(f) / f)) ** 1.5
    return y


def mix(*parts):
    """Each part is a sound, its start and how loud it is."""
    y = np.zeros(max(int(start * RATE / 1000) + len(x) for x, start, _ in parts))
    for x, start, gain in parts:
        i = int(start * RATE / 1000)
        y[i:i + len(x)] += x * gain
    return y


def faster(x, ratio):
    """Plays faster, and so higher."""
    n, limit = int(len(x) / ratio), min(1.0, 1 / ratio)
    width = int(32 / limit)
    t = np.arange(n) * ratio
    i, y, padded = np.floor(t).astype(int), np.zeros(n), np.pad(x, (width, width + 1))
    for k in range(-width + 1, width + 1):
        d = t - (i + k)
        window = 0.5 + 0.5 * np.cos(np.pi * np.clip(d / width, -1, 1))
        y += padded[i + k + width] * limit * np.sinc(limit * d) * window
    return y


def make(folder):
    """The three sets, before they get their loudness."""
    pieces = read(os.path.join(folder, "366065_6040409-hq.mp3"))[:, 0]

    def tap(second, length=140, fade=70):
        """A piece on the board, from this second of the recording."""
        start = int((second - .012) * RATE)
        x = cut(pieces[start:start + int((length / 1000 + .06) * RATE)], 90, "high")
        return unit(end(trim(x), length, fade))

    def soft(x, frequency=850):
        """Cloth under the piece: no sharp edge, and little above the frequency."""
        y, n = cut(cut(np.pad(x, (0, 400)), frequency, "low"), frequency * 1.3, "low"), int(.003 * RATE)
        y[:n] *= np.arange(n) / n
        return y

    def note(name, ratio, length, fade, low):
        x = read(os.path.join(folder, name + ".wav")).mean(axis=1)[:int(2.2 * RATE * max(1, ratio))]
        if ratio != 1:
            x = faster(x, ratio)
        return unit(end(trim(cut(x, low, "high")), length, fade))

    def block(ratio, length=260):
        return note("wood_click_f_rr1", ratio, length, length * .6, 200)

    def vibraphone(name, length):
        return note(f"Vibes_soft_{name}_v2_rr1_Main", 1, length, length * .8, 150)

    def marimba(name, semitones, length, force="med"):
        return note(f"Marimba_hit_Outrigger_{name}_{force}_01", 2 ** (semitones / 12), length, length * .7, 120)

    return {
        "wood-move": end(tap(12.206), 150, 80),
        "wood-capture": end(mix((tap(18.719, 60, 30), 0, .62), (tap(8.123, 170, 90), 48, 1)), 230, 90),
        "wood-check": end(mix((tap(18.719, 90, 50), 0, 1), (tap(18.719, 130, 70), 105, .85)), 240, 80),
        "wood-solved": end(mix((block(.66), 0, .8), (block(.83), 130, .85), (block(1, 420), 260, 1)), 680, 250),
        "wood-missed": end(mix((block(.66), 0, .8), (block(.5, 420), 190, 1)), 610, 250),

        "felt-move": end(trim(soft(tap(16.311, 170, 100))), 170, 100),
        "felt-capture": end(trim(mix((soft(tap(14.478, 90, 50)), 0, .95), (soft(tap(8.123, 190, 110), 750), 55, 1))),
                            260, 120),
        "felt-check": end(trim(mix((soft(tap(2.575, 110, 60), 1150), 0, 1),
                                   (soft(tap(2.575, 150, 90), 1150), 120, .85))), 280, 100),
        "felt-solved": end(mix((vibraphone("F4", 1150), 0, 1), (vibraphone("A4", 1050), 120, .8),
                               (vibraphone("C5", 980), 240, .8)), 1250, 700),
        "felt-missed": end(mix((vibraphone("F4", 700), 0, .8), (vibraphone("D4", 800), 210, .9)), 1050, 600),

        "marimba-move": end(marimba("C4", 0, 200), 200, 130),
        "marimba-capture": end(mix((marimba("C4", -5, 220), 0, .9), (marimba("C4", 0, 220), 34, 1)), 270, 150),
        "marimba-check": end(mix((marimba("B4", 1, 150), 0, 1), (marimba("B4", 1, 230), 105, .9)), 340, 150),
        "marimba-solved": end(mix((marimba("C4", 0, 700), 0, .8), (marimba("C4", 4, 700), 95, .8),
                                  (marimba("G4", 0, 700), 190, .85), (marimba("B4", 1, 900), 285, 1)), 1100, 600),
        "marimba-missed": end(mix((marimba("C4", 2, 500), 0, .85), (marimba("F3", 4, 800, "loud"), 200, 1)), 900, 500),
    }


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    recordings, result = sys.argv[1:]
    fetch(recordings)
    for name, sound in make(recordings).items():
        plain = read(PLAIN.format(name.split("-")[1]))[:, 0]
        write(os.path.join(result, name + ".caf"), level(sound, heard(plain)))
        print(name)
