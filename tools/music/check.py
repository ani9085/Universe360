"""구운 곡을 재 본다. 귀를 대신하지는 못하지만, 귀에 거슬릴 만한 흠은 수로 찾는다.

  python tools/music/check.py [곡 이름…]

길이     박의 수와 빠르기로 셈한 길이와 표본 하나까지 같은가(다르면 되풀이할 때 박이 밀린다)
이음매   끝에서 처음으로 넘어가는 턱이 그 자리 음악의 4% 아래인가
딱 소리  음이 시작하는 자리가 아닌데 파형이 갑자기 끊기는 곳이 있는가
음정     악보의 음이 실제 소리에서 들리는가, 악보에 없는 음이 크게 들리는가
가락     가락이 반주에 묻히지 않는가(가락 음의 힘 ÷ 그 둘레의 힘)
박       소리가 서는 자리가 박에서 얼마나 벗어났는가
좌우     왼쪽과 오른쪽의 크기 차이 · 출렁임  가장 큰 3초와 여린 3초의 차이(95%와 10% 자리)
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

for name in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ.setdefault(name, "1")

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, stft

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arrange
import players
from bake import LOUD, OUT, ROOT, TABLE, file_of
from songs import SONGS

RATE = players.RATE


def look(name):
    plan = SONGS[name]
    song = arrange.Song(name, plan)
    wave, rate = sf.read(os.path.join(OUT, file_of(name)), always_2d=True)
    bad = []
    once = plan.get("once", False)
    size = int(round(song.seconds * RATE))
    if rate != RATE or (len(wave) != size and not once):
        bad.append("길이 %d, 셈 %d" % (len(wave), size))
    loud, top = players.loudness(wave), float(np.abs(wave).max())
    if abs(loud - LOUD) > 0.6:
        bad.append("크기 %.1f" % loud)
    if top > 0.96:
        bad.append("봉우리 %.2f" % top)
    mono = wave.mean(axis=1)
    # 이음매: 끝 표본에서 첫 표본으로 가는 걸음이 둘레의 걸음보다 얼마나 큰가(그 자리 음악의 크기에 견주어)
    joint = np.concatenate([mono[-4096:], mono[:4096]])
    steps = np.abs(np.diff(joint))
    seam = 100 * max(steps[4094:4097].max() - np.percentile(steps[4080:4112], 80), 0) / (np.sqrt(np.mean(joint ** 2)) + 1e-9)
    if seam > 4.0 and not once:
        bad.append("이음매 %.1f%%" % seam)
    sides = players.loudness(np.repeat(wave[:, :1], 2, axis=1)) - players.loudness(np.repeat(wave[:, 1:], 2, axis=1))
    if abs(sides) > 2.5:
        bad.append("좌우 %+.1fdB" % sides)
    power3 = np.array([np.mean(mono[at:at + 3 * RATE] ** 2) for at in range(0, len(mono) - 3 * RATE, RATE // 2)])
    swing = 10 * np.log10(np.percentile(power3, 95) / np.percentile(power3, 10))
    if swing > 13:
        bad.append("출렁임 %.0fdB" % swing)
    # 딱 소리: 음이 서는 자리(악보)에서 60ms 넘게 떨어진 곳에서 솟는 바늘
    starts = np.unique(np.concatenate([[one[0] for one in notes] for notes in song.parts.values()]))
    hiss = np.abs(sosfilt(butter(4, 11000, "high", fs=RATE, output="sos"), mono))
    frame = 128
    peaks = hiss[:len(hiss) // frame * frame].reshape(-1, frame).max(axis=1)
    floor = np.maximum(np.convolve(peaks, np.ones(41) / 41, "same"), 2e-5)
    clicks = []
    for at in np.nonzero(peaks > floor * 9)[0]:
        when = at * frame / RATE
        near = np.abs(starts - when).min()
        if near > 0.08 and peaks[at] > 0.0012 and 0.1 < when < len(wave) / RATE - 0.1:
            clicks.append(round(when, 2))
    if clicks:
        bad.append("딱 소리 %d곳 %s" % (len(clicks), clicks[:4]))
    # 음정: 반음마다의 힘을 재어 그 순간 울려야 할 음과 견준다.
    f, t, spec = stft(mono, RATE, nperseg=16384, noverlap=16384 - 4096)
    power = np.abs(spec) ** 2
    notes = np.arange(36, 97)
    bank = np.zeros((len(notes), len(t)))
    for index, note in enumerate(notes):
        middle = 440 * 2 ** ((note - 69) / 12)
        inside = (f > middle * 2 ** (-0.35 / 12)) & (f < middle * 2 ** (0.35 / 12))
        if not inside.any():
            inside = np.abs(f - middle) == np.abs(f - middle).min()
        bank[index] = power[inside].max(axis=0)
    want = np.zeros_like(bank, bool)
    tune = []
    for (role, _bank), here in song.parts.items():
        if role == "beat":
            continue
        for when, note, _loud, seconds, _swell, _slur in here:
            a, b = np.searchsorted(t, when), np.searchsorted(t, when + max(seconds, 0.3) + 0.9)
            for over in (0, 12, 19, 24, 28, 31, 34, 36):            # 배음도 그 음의 것이다
                if 0 <= note + over - 36 < len(notes):
                    want[note + over - 36, a:b] = True
            if role == "tune" and seconds > 0.3:
                tune.append((when, note, seconds))
    band = bank[12:49]                                              # C3~C6 만 본다
    ask = want[12:49]
    stray = band[~ask].sum() / band.sum()
    if stray > 0.07:
        bad.append("악보에 없는 음 %.0f%%" % (stray * 100))
    heard, power_of = 0, []
    for when, note, seconds in tune:
        a, b = np.searchsorted(t, when + 0.05), max(np.searchsorted(t, when + seconds), np.searchsorted(t, when + 0.05) + 1)
        if not 36 <= note <= 96 or b > len(t):
            continue
        here = bank[:, a:b].mean(axis=1)
        # 해금이나 바이올린은 배음이 기본음보다 크게 들린다. 넷째 배음까지 그 음의 힘으로 본다.
        own = max(here[note - 36 + over] for over in (0, 12, 19, 24) if note - 36 + over < len(notes))
        near = here[max(note - 36 - 9, 0):note - 36 + 10]
        heard += own > np.sort(near)[-3] * 0.5
        power_of.append(10 * np.log10(here[note - 36] / (near.sum() + 1e-12) + 1e-6))
    share = heard / max(len(power_of), 1)
    if share < 0.85:
        bad.append("가락이 묻힘 %.0f%%만 또렷" % (share * 100))
    # 박: 소리가 갑자기 커지는 자리와 가장 가까운 악보의 자리
    f2, t2, fine = stft(mono, RATE, nperseg=1024, noverlap=1024 - 256)
    flux = np.maximum(np.diff(np.log1p(300 * np.abs(fine)), axis=1), 0).sum(axis=0)
    calm = np.convolve(flux, np.ones(61) / 61, "same")
    marks = [i for i in range(2, len(flux) - 2) if flux[i] > calm[i] * 2.2 and flux[i] == flux[i - 2:i + 3].max()]
    gaps = np.array([(t2[i] - starts[np.abs(starts - t2[i]).argmin()]) for i in marks]) if marks else np.zeros(1)
    late = float(np.median(gaps)) * 1000
    if abs(late) > 30:
        bad.append("박에서 %+.0fms" % late)
    return name, "%-20s %5.1f초 %5.1fLUFS 봉우리 %.2f 이음매 %.1f%% 없는 음 %4.1f%% 가락 %3.0f%% (%.0fdB) 박 %+3.0fms 좌우 %+.1f 출렁임 %.0fdB" % (
        name, len(wave) / RATE, loud, top, seam, stray * 100, share * 100, np.median(power_of) if power_of else 0, late, sides, swing), bad


def main():
    picked = sys.argv[1:] or [one for one in SONGS if os.path.exists(os.path.join(OUT, file_of(one)))]
    wrong = 0
    with ProcessPoolExecutor(int(os.environ.get("JOBS", "6"))) as pool:
        for name, line, bad in pool.map(look, picked):
            wrong += bool(bad)
            print(line, "| " + ", ".join(bad) if bad else "", flush=True)
    table = json.load(open(TABLE, encoding="utf-8"))["songs"] if os.path.exists(TABLE) else {}
    lost = [one for one in SONGS if one not in table]
    print("%d곡, 살필 것 있는 곡 %d%s" % (len(picked), wrong, ", 굽지 않은 곡 %s" % lost if lost else ""))


if __name__ == "__main__":
    main()
