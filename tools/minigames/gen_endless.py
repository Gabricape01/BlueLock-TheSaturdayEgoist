#!/usr/bin/env python3
"""Seamless music loop for the endless Rhythm mode (V9.17).
Renders the "xinf_infinito" preset at full intensity and cuts LOOP_BEATS beats
out of the middle; the tail after the cut (reverb, delay, ringing notes) is
mixed back onto the start, so the file loops with no jump. Beat 0 of the loop
is the first sample of the file (lead_in 0, offset 0 in the game).
Output: story/minigames/music/xinf_infinito.ogg"""
import os, subprocess, tempfile, wave
import numpy as np
import gen_music as gm

ID = "xinf_infinito"
BPM = 140
LOOP_BEATS = 128          # 32 bars: whole chord cycles and melody phrases
START = 32                # cut point: start of a chord cycle at full intensity
TAIL = 3.0                # seconds of tail folded back onto the start

def main():
    spb = 60.0 / BPM
    phases = [{"b": 0.0}, {"b": 4.0}]  # one build-up, then the finale level
    end = START + LOOP_BEATS + 16
    sg = gm.Song({"bpm": BPM, "music": gm.PRESETS[ID]}, phases, end)
    gm.STYLES[gm.PRESETS[ID]["style"]](sg)
    mix = sg.mix.render(sg.spb)
    a = int(round(sg.at(START) * gm.SR))
    n = int(round(LOOP_BEATS * spb * gm.SR))
    loop = mix[a:a + n].copy()
    tail = mix[a + n:a + n + int(TAIL * gm.SR)]
    loop[:len(tail)] += tail
    # the sound that rang INTO the cut point is already in loop[0:]; the
    # same material before the cut would double it, so nothing else is added
    out = np.tanh(loop * 0.9)
    out /= max(1e-6, np.abs(out).max()) / 0.95
    pcm = (out * 32767).astype("<i2")
    path = os.path.join(os.path.dirname(__file__), "..", "..", "story", "minigames", "music", ID + ".ogg")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, "t.wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(gm.SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    print("  loop", ID, BPM, "BPM", LOOP_BEATS, "beats", round(n / gm.SR, 3), "s")

if __name__ == "__main__":
    main()
