"""진짜 악기 녹음을 한 음씩 이어 붙여 연주하는 곳.

녹음은 이 저장소에 없다. 악보 프로그램(sheet-music)의 frontend/public/samples 를 읽기만 하고,
게임에는 다 구운 곡(assets/music/*.ogg)만 담는다. 녹음의 주인과 허락은 docs/data-sources.md '음악' 절에 있다.
"""
import functools
import glob
import os
import re

import numpy as np
import soundfile as sf
import soxr
from scipy.signal import butter, fftconvolve, sosfilt, sosfiltfilt

RATE = 44100
HOME = os.environ.get("SAMPLES", "C:/dev/sheet-music/frontend/public/samples")
NAMES = {"C": 0, "Ds": 3, "Fs": 6, "A": 9}

# kind   hold 활과 숨(길게 이어진다) · ring 뜯고 치는 것(놓아도 울린다) · hit 짧게 끊는 것
# files  여린 것부터 [이 세기까지, 폴더]
# pan    자리(-1 왼쪽 ~ 1 오른쪽) · low/high 걸러 내는 높이(Hz) · hall 울림으로 보내는 만큼 · gain 크기
# let    놓은 뒤 사라지는 시간(초) · range 편안한 음역
BANKS = {
    "piano":     {"kind": "ring", "files": [[0.50, "salamander_p"], [0.86, "salamander"], [1.1, "salamander_f"]], "pan": -0.06, "low": 45, "high": 9000, "hall": 0.30, "gain": 1.0, "let": 0.35, "range": [28, 100]},
    "guitar":    {"kind": "ring", "files": [[1.1, "cc0_guitar"]], "pan": 0.24, "low": 80, "high": 9500, "hall": 0.26, "gain": 0.9, "let": 0.30, "range": [38, 84]},
    "harp":      {"kind": "ring", "files": [[1.1, "vsco_harp"]], "pan": -0.34, "low": 50, "high": 12000, "hall": 0.40, "gain": 1.0, "let": 1.2, "range": [28, 103]},
    "glock":     {"kind": "ring", "files": [[1.1, "vsco_glock"]], "pan": 0.30, "low": 400, "high": 11000, "hall": 0.46, "gain": 0.40, "let": 1.6, "range": [76, 110]},
    "pizz":      {"kind": "ring", "files": [[1.1, "vsco_pizz"]], "pan": -0.20, "low": 120, "high": 11000, "hall": 0.34, "gain": 0.95, "let": 0.5, "range": [50, 90]},
    "gayageum":  {"kind": "ring", "files": [[1.1, "gugak_gayageum25"]], "pan": -0.22, "low": 70, "high": 10500, "hall": 0.32, "gain": 0.9, "let": 0.9, "range": [38, 84]},
    "geomungo":  {"kind": "ring", "files": [[1.1, "gugak_geomungo"]], "pan": 0.20, "low": 55, "high": 7000, "hall": 0.26, "gain": 0.9, "let": 0.5, "range": [40, 70]},
    "ebass":     {"kind": "ring", "files": [[1.1, "cc0_bass"]], "pan": 0.0, "low": 35, "high": 3200, "hall": 0.08, "gain": 0.95, "let": 0.12, "range": [26, 52]},
    "timpani":   {"kind": "ring", "files": [[1.1, "vsco_timpani"]], "pan": 0.18, "low": 35, "high": 5000, "hall": 0.42, "gain": 0.8, "let": 1.4, "range": [38, 57]},
    "violins":   {"kind": "hold", "files": [[0.72, "vsco_violins_p"], [1.1, "vsco_violins"]], "pan": -0.30, "low": 170, "high": 9000, "hall": 0.44, "gain": 0.80, "let": 0.34, "range": [55, 91]},
    "violas":    {"kind": "hold", "files": [[0.72, "vsco_violas_p"], [1.1, "vsco_violas"]], "pan": 0.14, "low": 130, "high": 8000, "hall": 0.44, "gain": 0.80, "let": 0.34, "range": [48, 84]},
    "cellos":    {"kind": "hold", "files": [[0.72, "vsco_cellos_p"], [1.1, "vsco_cellos"]], "pan": 0.30, "low": 60, "high": 7500, "hall": 0.42, "gain": 0.86, "let": 0.34, "range": [36, 77]},
    "basses":    {"kind": "hold", "files": [[0.72, "vsco_basses_p"], [1.1, "vsco_basses"]], "pan": 0.22, "low": 32, "high": 3500, "hall": 0.30, "gain": 0.90, "let": 0.30, "range": [28, 58]},
    "violin":    {"kind": "hold", "files": [[0.70, "vsco_solo_violin_p"], [1.1, "vsco_solo_violin"]], "pan": -0.14, "low": 180, "high": 9500, "hall": 0.40, "gain": 0.80, "let": 0.24, "range": [55, 96]},
    "flute":     {"kind": "hold", "files": [[1.1, "vsco_flute"]], "pan": -0.10, "low": 220, "high": 9500, "hall": 0.40, "gain": 0.80, "let": 0.18, "range": [60, 96]},
    "oboe":      {"kind": "hold", "files": [[0.72, "vsco_oboe_p"], [1.1, "vsco_oboe"]], "pan": 0.10, "low": 200, "high": 8500, "hall": 0.38, "gain": 0.72, "let": 0.16, "range": [58, 89]},
    "clarinet":  {"kind": "hold", "files": [[0.72, "vsco_clarinet_p"], [1.1, "vsco_clarinet"]], "pan": 0.18, "low": 130, "high": 8500, "hall": 0.38, "gain": 0.82, "let": 0.16, "range": [50, 90]},
    "bassoon":   {"kind": "hold", "files": [[0.72, "vsco_bassoon_p"], [1.1, "vsco_bassoon"]], "pan": 0.22, "low": 70, "high": 6500, "hall": 0.34, "gain": 0.82, "let": 0.16, "range": [36, 72]},
    "horn":      {"kind": "hold", "files": [[0.74, "vsco_horn_p"], [1.1, "vsco_horn"]], "pan": -0.24, "low": 80, "high": 6000, "hall": 0.52, "gain": 0.80, "let": 0.26, "range": [36, 77]},
    "trumpet":   {"kind": "hold", "files": [[0.74, "vsco_trumpet_p"], [1.1, "vsco_trumpet"]], "pan": 0.16, "low": 170, "high": 7500, "hall": 0.46, "gain": 0.62, "let": 0.16, "range": [53, 84]},
    "trombone":  {"kind": "hold", "files": [[0.74, "vsco_trombone_p"], [1.1, "vsco_trombone"]], "pan": 0.26, "low": 70, "high": 5500, "hall": 0.44, "gain": 0.66, "let": 0.18, "range": [34, 67]},
    "tuba":      {"kind": "hold", "files": [[0.74, "vsco_tuba_p"], [1.1, "vsco_tuba"]], "pan": 0.10, "low": 38, "high": 3000, "hall": 0.34, "gain": 0.80, "let": 0.16, "range": [28, 60]},
    "altosax":   {"kind": "hold", "files": [[1.1, "cc0_alto_sax"]], "pan": 0.08, "low": 140, "high": 7500, "hall": 0.34, "gain": 0.62, "let": 0.16, "range": [56, 88]},
    "tenorsax":  {"kind": "hold", "files": [[1.1, "cc0_tenor_sax"]], "pan": 0.06, "low": 100, "high": 7000, "hall": 0.32, "gain": 0.66, "let": 0.16, "range": [46, 86]},
    "daegeum":   {"kind": "hold", "files": [[1.1, "gugak_daegeum"]], "pan": -0.08, "low": 220, "high": 9500, "hall": 0.42, "gain": 0.72, "let": 0.22, "range": [57, 88]},
    "haegeum":   {"kind": "hold", "files": [[1.1, "gugak_haegeum"]], "pan": 0.10, "low": 190, "high": 7000, "hall": 0.42, "gain": 0.60, "let": 0.20, "range": [55, 79]},
    "ajaeng":    {"kind": "hold", "files": [[1.1, "gugak_ajaeng"]], "pan": 0.24, "low": 75, "high": 5500, "hall": 0.38, "gain": 0.66, "let": 0.26, "range": [41, 73]},
    "violins_s": {"kind": "hit", "files": [[1.1, "vsco_violins_spicc"]], "pan": -0.30, "low": 170, "high": 9500, "hall": 0.38, "gain": 0.70, "let": 0.3, "range": [54, 88]},
    "violas_s":  {"kind": "hit", "files": [[1.1, "vsco_violas_spicc"]], "pan": 0.12, "low": 130, "high": 8500, "hall": 0.38, "gain": 0.72, "let": 0.3, "range": [47, 86]},
    "cellos_s":  {"kind": "hit", "files": [[1.1, "vsco_cellos_spicc"]], "pan": 0.28, "low": 60, "high": 7500, "hall": 0.36, "gain": 0.80, "let": 0.3, "range": [35, 77]},
    "flute_s":   {"kind": "hit", "files": [[1.1, "vsco_flute_stacc"]], "pan": -0.10, "low": 220, "high": 9500, "hall": 0.38, "gain": 0.74, "let": 0.3, "range": [62, 96]},
    "clarinet_s": {"kind": "hit", "files": [[1.1, "vsco_clarinet_stacc"]], "pan": 0.18, "low": 130, "high": 8500, "hall": 0.36, "gain": 0.80, "let": 0.3, "range": [49, 90]},
    "bassoon_s": {"kind": "hit", "files": [[1.1, "vsco_bassoon_stacc"]], "pan": 0.22, "low": 55, "high": 6500, "hall": 0.32, "gain": 0.86, "let": 0.3, "range": [33, 73]},
    "horn_s":    {"kind": "hit", "files": [[1.1, "vsco_horn_stacc"]], "pan": -0.24, "low": 80, "high": 6000, "hall": 0.46, "gain": 0.66, "let": 0.3, "range": [36, 77]},
    "trumpet_s": {"kind": "hit", "files": [[1.1, "vsco_trumpet_stacc"]], "pan": 0.16, "low": 170, "high": 7500, "hall": 0.42, "gain": 0.56, "let": 0.3, "range": [51, 85]},
    "trombone_s": {"kind": "hit", "files": [[1.1, "vsco_trombone_stacc"]], "pan": 0.26, "low": 70, "high": 5500, "hall": 0.42, "gain": 0.60, "let": 0.3, "range": [34, 66]},
}
# 가락이 없는 것. [파일, 자리, 크기, 울림, 높이 거르기]
HITS = {
    "kick": ["drums/kick.mp3", 0.0, 0.62, 0.10, 2500], "snare": ["drums/snare.mp3", 0.05, 0.34, 0.26, 7000], "rim": ["drums/rim.mp3", 0.16, 0.42, 0.26, 8000],
    "hat": ["drums/hh_closed.mp3", 0.28, 0.30, 0.12, 11000], "hatpedal": ["drums/hh_pedal.mp3", 0.28, 0.32, 0.12, 9000], "hatopen": ["drums/hh_open.mp3", 0.28, 0.22, 0.16, 10000],
    "crash": ["drums/crash.mp3", -0.26, 0.24, 0.40, 9000], "ride": ["drums/ride.mp3", 0.32, 0.24, 0.20, 9500], "ridebell": ["drums/ride_bell.mp3", 0.32, 0.22, 0.30, 9000],
    "tomhi": ["drums/tom_hi.mp3", -0.18, 0.52, 0.26, 4500], "tomlo": ["drums/tom_lo.mp3", 0.14, 0.58, 0.26, 4000], "tomfloor": ["drums/tom_fl.mp3", 0.22, 0.64, 0.28, 3500],
    "deong": ["gugak_perc/p41.mp3", 0.12, 0.60, 0.28, 6500], "kung": ["gugak_perc/p37.mp3", 0.06, 0.60, 0.28, 6500], "deok": ["gugak_perc/p39.mp3", 0.18, 0.42, 0.28, 8000],
    "yonggo": ["gugak_perc/p45.mp3", -0.12, 0.60, 0.34, 4500], "jing": ["gugak_perc/p57.mp3", -0.24, 0.34, 0.50, 5000],
}
AS_IS = ("piano", "timpani")       # 피아노는 끝으로 갈수록 일부러 벌려 조율하고, 팀파니는 배음이 어긋나 재지 못한다


def bands(wave, low=None, high=None, order=2):
    if low:
        wave = sosfilt(butter(order, low, "high", fs=RATE, output="sos"), wave, axis=0)
    if high and high < RATE * 0.45:
        wave = sosfilt(butter(order, high, "low", fs=RATE, output="sos"), wave, axis=0)
    return wave


def _follow(mono, seconds=0.010):
    """소리의 크기가 시간에 따라 어떻게 바뀌는지"""
    size = int(seconds * RATE)
    return np.sqrt(np.convolve(mono ** 2, np.ones(size) / size, "same") + 1e-12)


def _cents(mono, midi):
    """녹음의 진짜 높이가 적힌 음에서 얼마나 벗어났는지(센트). 배음 넷에서 재고 가운데를 고른다."""
    part = mono[int(0.12 * RATE):int(1.6 * RATE)]
    if len(part) < RATE // 5:
        part = mono
    size = 1 << 18
    spec = np.abs(np.fft.rfft(part * np.hanning(len(part)), size))
    want = 440.0 * 2 ** ((midi - 69) / 12)
    found, weight = [], []
    for over in (1, 2, 3, 4):
        low, high = want * over * 2 ** (-70 / 1200), want * over * 2 ** (70 / 1200)
        a, b = int(low * size / RATE), int(high * size / RATE) + 2
        if b >= len(spec) - 1:
            break
        top = a + int(np.argmax(spec[a:b]))
        if top <= a or top >= b - 1:
            continue
        found.append(1200 * np.log2(top * RATE / size / (want * over)))
        weight.append(spec[top])
    if not found:
        return 0.0
    order = np.argsort(found)
    walk = np.cumsum(np.array(weight)[order])
    return float(np.array(found)[order][np.searchsorted(walk, walk[-1] / 2)])


def _read(path):
    wave, rate = sf.read(path, dtype="float64", always_2d=True)
    if rate != RATE:
        wave = soxr.resample(wave, rate, RATE)
    if wave.shape[1] == 1:
        wave = np.repeat(wave, 2, axis=1)
    return wave


@functools.lru_cache(maxsize=None)
def shelf(folder, kind):
    """폴더 하나의 녹음들. {음: (파형, 벗어난 센트, 소리가 서는 데 걸리는 시간)} 크기는 서로 고르게 맞춘다."""
    out, sizes = {}, []
    for path in sorted(glob.glob("%s/%s/*.mp3" % (HOME, folder))):
        name = os.path.basename(path)[:-4]
        found = re.fullmatch(r"([A-G]s?)(\d)", name)
        midi = NAMES[found.group(1)] + 12 * (int(found.group(2)) + 1) if found else int(name[1:])
        wave = _read(path)
        mono = wave.mean(axis=1)
        size = _follow(mono)
        top = size.max()
        start = max(int(np.argmax(size > top * 0.04)) - int(0.004 * RATE), 0)
        wave, size = wave[start:], size[start:]
        # 활과 숨은 천천히 선다. 그만큼 일찍 시작해야 박에 맞는다.
        body = np.median(size[int(0.3 * RATE):int(2.0 * RATE)]) if kind == "hold" else top
        rise = float(np.argmax(size > body * 0.55)) / RATE
        part = size[:int((2.5 if kind == "hold" else 0.8) * RATE)]
        sizes.append(np.sqrt(np.mean(part ** 2)) if kind == "hold" else np.sort(part)[-len(part) // 6:].mean())
        out[midi] = [wave, _cents(mono[start:], midi), min(rise, 0.16)]
    middle = float(np.median(sizes))
    for (midi, one), size in zip(out.items(), sizes):
        one[0] = one[0] * (0.1 / middle) * (middle / size) ** 0.75
    return out


@functools.lru_cache(maxsize=512)
def tone(folder, kind, midi, true=False):
    """그 음의 파형. 가장 가까운 녹음을 골라 높이를 옮긴다."""
    here = shelf(folder, kind)
    near = min(here, key=lambda one: (abs(one - midi), one > midi))
    wave, cents, rise = here[near]
    ratio = 2 ** ((midi - near - (0.0 if true else cents / 100.0)) / 12)
    if abs(ratio - 1) > 1e-4:
        wave = soxr.resample(wave, RATE * ratio, RATE, quality="HQ")
        rise /= ratio
    return wave, rise


def _stretch(wave, need):
    """활과 숨을 더 길게: 가운데 토막을 물결이 맞는 자리에서 겹쳐 되풀이한다."""
    while len(wave) < need:
        size = len(wave)
        cross = min(int(0.30 * RATE), size // 5)
        tail = int(size * 0.90) - cross
        mono = wave.mean(axis=1)
        mark = mono[tail:tail + 4096]
        at = int(size * 0.34)
        zone = mono[at:at + 4096 + 3000]
        match = fftconvolve(zone, mark[::-1], "valid")
        energy = np.sqrt(np.maximum(np.convolve(zone ** 2, np.ones(4096), "valid"), 1e-9))
        at += int(np.argmax(match / energy))
        up = np.linspace(0, 1, cross)[:, None]
        blend = wave[tail:tail + cross] * np.cos(up * np.pi / 2) ** 2 + wave[at:at + cross] * np.sin(up * np.pi / 2) ** 2
        wave = np.concatenate([wave[:tail], blend, wave[at + cross:]])
    return wave


def play(bank, midi, loud, seconds, swell=0.0, slur=False):
    """한 음. loud 0~1, seconds 누르고 있는 시간, swell 가운데를 부풀리는 만큼, slur 앞 음에 이어 붙이기.
    돌려주는 것: (파형, 앞당길 시간)"""
    info = BANKS[bank]
    kind = info["kind"]
    folder = next(one[1] for one in info["files"] if loud <= one[0])
    wave, rise = tone(folder, kind, int(midi), bank in AS_IS)
    let = info["let"]
    if kind == "hold":
        long = seconds + rise + let
        skip = int(rise * 0.55 * RATE) if slur else 0
        wave = _stretch(wave, int(long * RATE) + skip)[skip:int(long * RATE) + skip].copy()
        early = rise * (0.45 if slur else 0.9)
        shape = np.ones(len(wave))
        fade = int((0.045 if slur else 0.012) * RATE)
        shape[:fade] = np.linspace(0, 1, fade) ** (0.7 if slur else 1.0)
        off = min(int(let * RATE), len(wave))
        shape[-off:] *= np.cos(np.linspace(0, np.pi / 2, off)) ** 2
        if swell > 0:
            x = np.linspace(0, 1, len(wave))
            shape *= 1 - swell + swell * np.sin(np.pi * np.clip(x * 1.05, 0, 1) ** 0.8) ** 0.9
        wave = wave * shape[:, None]
    else:
        early = rise
        long = len(wave) if kind == "hit" else min(len(wave), int((seconds + let) * RATE))
        wave = wave[:long].copy()
        off = min(int((let if kind == "ring" else 0.05) * RATE), long)
        wave[-off:] *= (np.cos(np.linspace(0, np.pi / 2, off)) ** 2)[:, None]
    # 여리게 치면 작아질 뿐 아니라 둥글어진다.
    dull = 1500 + 11000 * loud ** 1.3
    if dull < info["high"]:
        wave = bands(wave, None, dull * (2.0 if midi > 84 else 1.0), 1)
    return wave * (0.16 + 0.84 * loud ** 1.6), early


def bend(wave, loud, seconds, deep, scoop):
    """해금과 아쟁처럼 줄을 흔드는 악기: 살짝 아래에서 밀어 올리고(scoop 반음), 긴 음은 흔든다(deep 반음)."""
    t = np.arange(len(wave)) / RATE
    shift = -scoop * np.exp(-t / 0.045)
    if seconds > 0.45:
        shift = shift + deep * np.sin(2 * np.pi * (4.9 + 0.5 * loud) * t) * np.clip((t - 0.22) / 0.35, 0, 1)
    way = np.concatenate([[0.0], np.cumsum(2 ** (shift / 12))[:-1]])
    way = way[way < len(wave) - 2]
    low = way.astype(int)
    part = (way - low)[:, None]
    out = wave[low] * (1 - part) + wave[low + 1] * part
    off = min(int(0.05 * RATE), len(out))
    out[-off:] *= np.linspace(1, 0, off)[:, None]
    return out


@functools.lru_cache(maxsize=None)
def hit(name):
    path, pan, gain, hall, high = HITS[name]
    wave = _read("%s/%s" % (HOME, path))
    size = _follow(wave.mean(axis=1), 0.004)
    start = max(int(np.argmax(size > size.max() * 0.05)) - 60, 0)
    wave = bands(wave[start:], 30, high)
    return wave / np.abs(wave).max(), pan, gain, hall


@functools.lru_cache(maxsize=1)
def hall():
    """연주회장의 울림. 낮은 웅웅거림과 날카로운 끝은 걷어 낸다."""
    wave = _read(HOME + "/ir/concert_hall.mp3")
    size = _follow(wave.mean(axis=1), 0.002)
    wave = wave[max(int(np.argmax(size > size.max() * 0.1)) - 40, 0):]
    wave = bands(wave, 180, 6500)
    wave = np.concatenate([np.zeros((int(0.018 * RATE), 2)), wave])
    fade = int(0.4 * RATE)
    wave[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
    return wave / np.sqrt((wave ** 2).sum(axis=0).mean())


def lean(wave, pan):
    """왼쪽·오른쪽으로 옮긴다. 두 귀의 녹음은 살리되 폭을 조금 좁힌다."""
    middle = wave.mean(axis=1, keepdims=True)
    wave = middle + (wave - middle) * 0.7
    turn = (pan + 1) * np.pi / 4
    return wave * np.array([[np.cos(turn), np.sin(turn)]]) * np.sqrt(2)


def loudness(wave):
    """귀에 들리는 크기(LUFS, ITU-R BS.1770)"""
    from scipy.signal import lfilter
    f0, gain, q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    k = np.tan(np.pi * f0 / RATE)
    vh, vb = 10 ** (gain / 20), (10 ** (gain / 20)) ** 0.4996667741545416
    a0 = 1 + k / q + k * k
    first = lfilter([(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0], wave, axis=0)
    f0, q = 38.13547087602444, 0.5003270373238773
    k = np.tan(np.pi * f0 / RATE)
    a0 = 1 + k / q + k * k
    second = lfilter([1, -2, 1], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0], first, axis=0)
    size, step = int(0.4 * RATE), int(0.1 * RATE)
    power = np.array([(second[at:at + size] ** 2).mean(axis=0).sum() for at in range(0, max(len(wave) - size, 1), step)])
    level = -0.691 + 10 * np.log10(np.maximum(power, 1e-12))
    loud = power[level > -70]
    if not len(loud):
        return -70.0
    gate = -0.691 + 10 * np.log10(loud.mean()) - 10
    return float(-0.691 + 10 * np.log10(power[(level > -70) & (level > gate)].mean()))
