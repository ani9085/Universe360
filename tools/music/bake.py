"""곡을 구워 assets/music/*.ogg 와 data/music.json 을 만든다.

  python tools/music/bake.py                모두(여섯 곡씩 함께)
  python tools/music/bake.py sol.earth …    고른 곡만
  python tools/music/bake.py --check        굽지 않고 악보만 살핀다(음역, 마디 수, 화음과 부딪치는 음)

numpy, scipy, soundfile, soxr 가 있는 파이썬과 ffmpeg 가 필요하다. 녹음이 있는 곳은 SAMPLES 로 바꿀 수 있다.
"""
import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor

for name in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ.setdefault(name, "1")

import numpy as np
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import arrange
import players
from songs import SONGS

ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "music")
TABLE = os.path.join(ROOT, "data", "music.json")
LOUD = -19.0            # 모든 곡을 같은 크기로(LUFS)
TOP = 0.84              # 가장 큰 봉우리
QUALITY = "2"           # libvorbis -q:a


def file_of(name):
    return name.replace(".", "_") + ".ogg"


def clashes(name):
    """센 박이나 긴 음이 화음과 반음으로 부딪치는 곳. 지나가는 음은 괜찮다."""
    plan = SONGS[name]
    out = []
    root, mode, div = plan["root"], arrange.MODES[plan["mode"]], plan.get("div", 2)
    for letter, text in plan["tunes"].items():
        if letter not in plan["chords"]:
            continue
        chords = plan["chords"][letter].split()
        notes, _bars = arrange.read_tune(text, 0, mode, div)
        for at, long, note in notes:
            bar, slot = divmod(at, 4 * div)
            halves = chords[bar].split("-")
            chord = arrange.Chord(halves[min(slot // (2 * div), len(halves) - 1)], root % 12, mode)
            tone = (note + root) % 12
            strong = slot % (2 * div) == 0 and long >= div or long >= 2 * div
            if not strong or tone in chord.tones:
                continue
            # 반음 아래(장7도, 9도)는 재즈나 자장가의 색깔이고, 반음 위만 거칠게 부딪친다.
            if any((tone - one) % 12 == 1 for one in chord.tones):
                out.append("%s %s %d마디 %d칸: %s 위의 음 %+d, %d칸" % (name, letter, bar + 1, slot + 1, chord.text, note, long))
    return out


def soften(wave, top):
    """봉우리만 살짝 눌러 찢어지지 않게 한다."""
    peak = np.abs(wave).max(axis=1)
    if peak.max() <= top:
        return wave
    need = np.minimum(1.0, top / np.maximum(peak, 1e-9))
    size = int(0.004 * players.RATE)
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    gain = uniform_filter1d(minimum_filter1d(need, size * 2 + 1), size * 2 + 1)
    return wave * gain[:, None]


def press(wave, path):
    """ogg 로 눌러 담는다."""
    with tempfile.TemporaryDirectory() as folder:
        raw = os.path.join(folder, "mix.wav")
        sf.write(raw, wave, players.RATE, "PCM_24")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", raw, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", QUALITY, path], check=True)


def bake(name):
    plan = SONGS[name]
    song = arrange.Song(name, plan)
    mix, lead, report = song.render()
    once = plan.get("once", False)
    size = int(round(song.seconds * players.RATE))
    if once:
        wave = mix[lead:lead + size + int(2.5 * players.RATE)].copy()
        fade = int(1.2 * players.RATE)
        wave[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
        wave[:220] *= np.linspace(0, 1, 220)[:, None]
    else:
        # 끝의 울림을 첫머리에 녹여 이음매 없이 되풀이되게 한다.
        wave = mix[lead:lead + size].copy()
        tail = mix[lead + size:]
        wave[:len(tail)] += tail
        wave[-lead:] += mix[:lead]
    # 거르는 것도 끝에서 처음으로 이어지게 한다. 첫머리에서 새로 시작하면 이음매가 튄다.
    before = wave[:0] if once else wave[-2 * players.RATE:]
    wave = players.bands(np.concatenate([before, wave]), 32, None)[len(before):]
    # 가락을 맡은 악기의 자리 때문에 한쪽 귀가 무거워지면 자리를 그만큼 가운데로 당긴다.
    lean = players.loudness(np.repeat(wave[:, :1], 2, axis=1)) - players.loudness(np.repeat(wave[:, 1:], 2, axis=1))
    wave *= 10 ** (np.array([[-lean, lean]]) * 0.42 / 20)
    wave *= 10 ** ((LOUD - players.loudness(wave)) / 20)
    for _again in range(2):
        wave = soften(wave, TOP)
        wave *= min(10 ** ((LOUD - players.loudness(wave)) / 20), TOP / np.abs(wave).max() * 1.0)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, file_of(name))
    press(wave, path)
    if not once:
        # 압축은 맨 앞과 맨 끝의 표본을 조금 틀리게 남겨, 되풀이할 때 턱이 된다. 틀린 만큼 미리 빼 두고 가장 매끈한 것을 고른다.
        ramp = (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, 240)))[:, None]
        ready, best, least = wave.copy(), None, 1e9
        near = np.sqrt(np.mean(np.concatenate([wave[-4096:], wave[:4096]]) ** 2))
        for _again in range(8):
            got, _rate = sf.read(path, always_2d=True)
            first, last = got[0] - wave[0], got[-1] - wave[-1]
            if np.abs(first - last).max() < least:
                least = np.abs(first - last).max()
                with open(path, "rb") as file:
                    best = file.read()
            if least < near * 0.02:
                break
            ready[:240] -= first * ramp * 0.7
            ready[-240:] -= last * ramp[::-1] * 0.7
            press(ready, path)
        with open(path, "wb") as file:
            file.write(best)
    info = {"file": file_of(name), "root": plan["root"], "tempo": plan["tempo"], "scale": arrange.MODES[plan["mode"]], "beats": song.bars * 4, "seconds": round(song.seconds, 3), "loop": not once}
    return name, info, report, song.warnings, os.path.getsize(path), players.loudness(wave), float(np.abs(wave).max())


def main():
    picked = [one for one in sys.argv[1:] if not one.startswith("--")] or list(SONGS)
    for name in picked:
        arrange.Song(name, SONGS[name])
    bad = [line for name in picked for line in clashes(name)]
    print("\n".join(bad) or "화음과 부딪치는 센 박 없음")
    if "--check" in sys.argv:
        for name in picked:
            song = arrange.Song(name, SONGS[name])
            print("%-22s %2d마디 %5.1f초 %s" % (name, song.bars, song.seconds, " ".join(sorted(set(song.warnings)))))
        return
    table = json.load(open(TABLE, encoding="utf-8")) if os.path.exists(TABLE) else {}
    songs = table.get("songs", {})
    total = 0
    with ProcessPoolExecutor(int(os.environ.get("JOBS", "6"))) as pool:
        for name, info, report, warnings, size, loud, top in pool.map(bake, picked):
            songs[name] = info
            total += size
            print("%-22s %5.1f초 %4dKB %.1fLUFS 봉우리 %.2f | %s %s" % (name, info["seconds"], size // 1024, loud, top, ", ".join("%s %s" % one for one in report.items()), " ".join(sorted(set(warnings)))), flush=True)
    table = {"note": "tools/music/bake.py 가 만든다. 고치지 않는다. 곡마다 파일, 으뜸음(MIDI), 한 박(4분음표 또는 점4분음표)의 빠르기, 박의 수, 길이(초).", "songs": {one: songs[one] for one in SONGS if one in songs}}
    with open(TABLE, "w", encoding="utf-8", newline="\n") as file:
        json.dump(table, file, ensure_ascii=False, indent=1)
        file.write("\n")
    print("모두 %d곡 %.1fMB" % (len(picked), total / 1e6))


if __name__ == "__main__":
    main()
