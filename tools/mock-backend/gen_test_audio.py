#!/usr/bin/env python3
"""Genera pistas de prueba para verificar la sincronía del reproductor.

Cada pista tiene un tono base distinto y un "tic" agudo al inicio de cada
segundo; en los múltiplos de 10 s el tic es doble. Así se puede comprobar de
oído que el contador de posición, la pausa, el seek y el cambio de pista
coinciden con lo que suena. Salida: media/test_<seg>s_<hz>hz.wav (y .m4a si
`afconvert` existe, macOS).
"""
import math
import os
import struct
import subprocess
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "media")
RATE = 22050

TRACKS = [  # (duración s, tono base Hz)
    (20, 220),
    (45, 330),
    (90, 440),
]


def render(seconds: int, base_hz: int) -> bytes:
    frames = bytearray()
    for n in range(seconds * RATE):
        t = n / RATE
        sec = int(t)
        frac = t - sec
        # tono base suave
        v = 0.18 * math.sin(2 * math.pi * base_hz * t)
        # tic de 60 ms al inicio de cada segundo (doble en múltiplos de 10)
        if frac < 0.06:
            v += 0.6 * math.sin(2 * math.pi * 1800 * t) * (1 - frac / 0.06)
        elif sec % 10 == 0 and 0.12 < frac < 0.18:
            v += 0.6 * math.sin(2 * math.pi * 1800 * t) * (1 - (frac - 0.12) / 0.06)
        frames += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767))
    return bytes(frames)


def main():
    os.makedirs(OUT, exist_ok=True)
    for seconds, hz in TRACKS:
        name = f"test_{seconds}s_{hz}hz"
        wav = os.path.join(OUT, name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(render(seconds, hz))
        print("ok", wav)
        m4a = os.path.join(OUT, name + ".m4a")
        try:
            subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", wav, m4a],
                           check=True, capture_output=True)
            print("ok", m4a)
        except (OSError, subprocess.CalledProcessError):
            print("sin afconvert: solo .wav")


if __name__ == "__main__":
    main()
