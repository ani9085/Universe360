"""걷는 소리와 짧은 가락 소리를 진짜 악기 녹음으로 굽는다 → assets/sfx/*.wav

    python tools/music/steps.py [이름 …]        이름을 적으면 그 소리만(moa, letter 따위)

걸음 하나는 그 행성 음악의 음계에서 한 음씩 골라 나므로(sfx.gd 의 pace), 주인공마다 다섯 높이(NOTES)로 구워 두고 가까운 것을 옮겨 쓴다.
"뿅" 하는 느낌은 줄을 뜯거나 분 소리의 높이를 짧게 밀어 올려서(slide) 낸다. slide 는 [[초, 반음]…]이다.
"""
import os
import sys

import numpy as np
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import players

OUT = os.path.join(HERE, "..", "..", "assets", "sfx")
NOTES = [62, 68, 74, 80, 86]
UP = [[0.0, -7], [0.055, 0]]                  # 뿅
SOFT = [[0.0, -3], [0.04, 0]]
BOING = [[0.0, -1], [0.045, -8], [0.12, 0]]   # 뾰용


def L(what, note=0, at=0.0, loud=0.6, slide=None, long=0.3, trim=0.0):
    """층 하나. what 악기나 두드리는 것 · note 걸음의 음에서 몇 반음(가락 소리는 진짜 음) · trim 크기(dB)"""
    return dict(what=what, note=note, at=at, loud=loud, slide=slide, long=long, trim=trim)


# 주인공마다 다른 발소리. 크기는 예전 소리와 같게 맞춘다(LEVEL)
FEET = {
    "haru": [L("pizz", slide=UP, long=0.26), L("glock", 12, 0.045, 0.4, long=0.2, trim=-15)],                          # 가볍게 뿅
    "bori": [L("bassoon_s", -12, slide=UP, long=0.2), L("tomlo", at=0.0, loud=0.5, long=0.12, trim=-9)],                # 묵직하게 뽕
    "nabi": [L("harp", slide=SOFT, loud=0.45, long=0.3), L("glock", 12, 0.02, 0.3, long=0.22, trim=-13)],               # 사뿐
    "dalgrak": [L("rim", loud=0.6, long=0.08, trim=-4), L("gayageum", slide=None, loud=0.55, long=0.16), L("rim", at=0.055, loud=0.4, long=0.07, trim=-9), L("glock", 19, 0.0, 0.3, long=0.12, trim=-14)],  # 달그락
    "kkomul": [L("clarinet_s", slide=BOING, long=0.24), L("pizz", 0, 0.1, 0.4, long=0.14, trim=-8)],                    # 뾰용
    "moa": [L("pizz", 0, slide=UP, loud=0.5, long=0.13), L("flute_s", 0, 0.075, 0.5, SOFT, 0.13, trim=-5), L("glock", 12, 0.075, 0.35, long=0.16, trim=-14)],      # 뿅뾱, 두 발을 구르듯
}

# 짧은 가락 소리. 이름은 sfx.gd 와 같다. 음은 C5 = 72
CALLS = {
    "hop": [L("pizz", 79, slide=[[0.0, -14], [0.09, 0]], long=0.22, loud=0.7), L("flute_s", 79, slide=[[0.0, -12], [0.09, 0]], long=0.16, loud=0.5, trim=-7)],
    "land": [L("tomfloor", loud=0.7, long=0.2), L("pizz", 55, slide=[[0.0, 3], [0.05, 0]], long=0.2, loud=0.6, trim=-6)],
    "letter": [L("harp", 84, 0.0, long=0.7), L("harp", 88, 0.09, long=0.7), L("harp", 91, 0.18, long=0.9), L("glock", 91, 0.18, 0.5, long=0.8, trim=-10)],
    "build": [L("pizz", 67, 0.0, long=0.3), L("pizz", 74, 0.08, long=0.3), L("pizz", 79, 0.16, long=0.4), L("tomhi", at=0.0, loud=0.5, long=0.15, trim=-8), L("rim", at=0.16, loud=0.5, long=0.1, trim=-10)],
    "good": [L("pizz", 76, 0.0, 0.7, long=0.3), L("pizz", 81, 0.08, 0.75, long=0.4), L("glock", 93, 0.08, 0.4, long=0.4, trim=-10)],
    "mission": [L("glock", 84, 0.0, long=0.8), L("glock", 88, 0.09, long=0.8), L("glock", 91, 0.18, long=0.8), L("glock", 96, 0.27, 0.7, long=1.1), L("harp", 60, 0.0, 0.5, long=1.2, trim=-4), L("harp", 67, 0.09, 0.5, long=1.1, trim=-4), L("harp", 76, 0.18, 0.5, long=1.0, trim=-4)],
    "friend": [L("clarinet_s", 79, 0.0, 0.6, SOFT, 0.2), L("clarinet_s", 84, 0.11, 0.6, SOFT, 0.2), L("flute_s", 88, 0.22, 0.65, SOFT, 0.3), L("harp", 76, 0.22, 0.5, long=0.6, trim=-6)],
    "found": [L("glock", 83, 0.0, 0.5, long=0.4), L("glock", 88, 0.06, 0.5, long=0.4), L("glock", 93, 0.12, 0.6, long=0.6), L("harp", 100, 0.2, 0.4, long=0.7, trim=-7)],
    "star": [L("glock", 86, 0.0, 0.5, long=0.5), L("glock", 91, 0.07, 0.6, long=0.7)],
    "arrive": [L("harp", 79, 0.0, long=0.7), L("harp", 83, 0.1, long=0.7), L("harp", 86, 0.2, long=1.0), L("glock", 86, 0.2, 0.4, long=0.8, trim=-9)],
    "go": [L("glock", 88, 0.0, 0.8, long=0.7), L("glock", 95, 0.05, 0.4, long=0.6, trim=-8), L("pizz", 76, 0.0, 0.8, long=0.3, trim=-3)],
}


def layer(one, base):
    if one["what"] in players.HITS:
        wave = players.hit(one["what"])[0]
    else:
        wave, _early = players.play(one["what"], base + one["note"], one["loud"], one["long"] + 0.2)
    wave = wave.mean(axis=1) if wave.ndim > 1 else wave
    loud = np.abs(wave)
    begin = max(int(np.argmax(loud > loud.max() * 0.06)) - int(0.002 * players.RATE), 0)      # 녹음 앞의 빈틈을 없애 발이 닿는 때와 맞춘다
    wave = wave[begin:]
    long = int(one["long"] * players.RATE)
    if one["slide"]:
        when, step = zip(*one["slide"])
        speed = 2 ** (np.interp(np.arange(long) / players.RATE, when, step) / 12)
        spot = np.cumsum(speed) - speed[0]
        wave = np.interp(spot, np.arange(len(wave)), wave, right=0.0)
    wave = wave[:long].copy()
    x = np.arange(len(wave)) / max(len(wave), 1)
    wave *= np.exp(-2.2 * x) * np.minimum(1, (1 - x) * 5) ** 1.5                                # 짧게 잦아든다
    wave /= np.sqrt(np.mean(wave[:int(0.09 * players.RATE)] ** 2)) + 1e-9
    return wave * 10 ** (one["trim"] / 20)


def mix(layers, base):
    size = max(int((one["at"] + one["long"]) * players.RATE) for one in layers) + 8
    out = np.zeros(size)
    for one in layers:
        wave = layer(one, base)
        at = int(one["at"] * players.RATE)
        out[at:at + len(wave)] += wave[:size - at]
    out = players.bands(np.stack([out, out], 1), 90, None, 2)[:, 0]
    out[-64:] *= np.linspace(1, 0, 64)
    return out


def heard(wave, rate):
    """가장 크게 들리는 60ms 의 크기(dB). 낮은 소리는 귀에 작게 들리므로 덜 친다."""
    wide = np.concatenate([wave, np.zeros(rate)])
    wide = players.bands(np.stack([wide, wide], 1), 300, None, 1)[:, 0]
    size = int(0.06 * rate)
    power = np.convolve(wide ** 2, np.ones(size) / size, "same")
    return 10 * np.log10(power.max() + 1e-12)


# 예전에 셈으로 만든 소리의 크기(heard 로 잰 값). 새 소리도 같은 크기로 들리게 맞춘다
LEVEL = {"foot_haru": -16.4, "foot_bori": -15.9, "foot_nabi": -21.8, "foot_dalgrak": -21.0, "foot_kkomul": -14.5, "foot_moa": -16.0, "hop": -14.6, "land": -19.4, "letter": -14.7,
         "build": -13.0, "good": -13.9, "mission": -12.8, "friend": -15.7, "found": -16.5, "star": -14.2, "arrive": -14.4, "go": -13.7}


def save(name, wave, level):
    wave = wave * 10 ** ((level - heard(wave, players.RATE)) / 20)
    top = np.abs(wave).max()
    if top > 0.9:
        wave *= 0.9 / top
    sf.write(os.path.join(OUT, name + ".wav"), wave, players.RATE, "PCM_16")
    return "%-18s %.2f초 봉우리 %.2f 크기 %.1f" % (name, len(wave) / players.RATE, np.abs(wave).max(), heard(wave, players.RATE))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for who, layers in FEET.items():
        if only and who not in only:
            continue
        waves = [mix(layers, note) for note in NOTES]
        for note, wave in zip(NOTES, waves):
            print(save("foot_%s_%d" % (who, note), wave, LEVEL["foot_" + who]))
    for name, layers in CALLS.items():
        if only and name not in only:
            continue
        print(save(name, mix(layers, 0), LEVEL[name]))
