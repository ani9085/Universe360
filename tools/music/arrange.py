"""악보(songs.py)를 읽어 파트마다 음을 놓고, 파트의 크기를 귀에 들리는 대로 맞추고, 한 곡으로 섞는다.

숫자 악보 한 마디는 네 박이고, 한 박을 div 칸으로 나눈다. 한 글자가 한 칸이다.
  1~7 그 곡 음계의 음 · ' 한 옥타브 위 · , 한 옥타브 아래 · # b 반음 · . 앞 음을 이어 간다 · - 쉰다
화음은 마디마다 하나, "4-5" 는 반 마디씩. 1 에서 7 은 음계 위의 화음이고
  ^ 일곱째 음 · * 아홉째 음 · s 셋째 대신 넷째 · M m 장·단으로 못 박기 · D 딸림7 · /5 밑음 바꾸기
"""
import re
import zlib

import numpy as np

import players
from players import BANKS, RATE

MODES = {
    "major": [0, 2, 4, 5, 7, 9, 11], "lydian": [0, 2, 4, 6, 7, 9, 11], "mixolydian": [0, 2, 4, 5, 7, 9, 10], "dorian": [0, 2, 3, 5, 7, 9, 10],
    "minor": [0, 2, 3, 5, 7, 8, 10], "gypsy": [0, 1, 4, 5, 7, 8, 10], "double": [0, 1, 4, 5, 7, 8, 11],
}
# 파트의 몫마다 가락보다 얼마나 작게 들려야 하는지(dB)
ROLES = {"tune": 0.0, "third": -6.0, "guide": -8.5, "pad": -11.0, "arp": -9.0, "bass": -8.5, "beat": -13.0, "spark": -13.0}
TOKEN = re.compile(r"([#b]?)([1-7])('*)(,*)|([.\-])")
CHORD = re.compile(r"([b#]?)([1-7])([Mm]?)([D^*s]*)(?:/([b#]?[1-7]))?$")


class Chord:
    def __init__(self, text, root, mode):
        found = CHORD.match(text)
        assert found, "모르는 화음 " + text
        sign, step, force, more, under = found.groups()
        step = int(step) - 1
        shift = {"b": -1, "#": 1, "": 0}[sign]
        at = lambda n: mode[n % 7] + 12 * (n // 7)
        base = at(step) + shift
        third, fifth, seventh, ninth = [at(step + n) - at(step) for n in (2, 4, 6, 8)]
        if sign and not force:
            force = "M"
        if force:
            third, fifth = {"M": 4, "m": 3}[force], 7
        if "D" in more:
            third, fifth, seventh = 4, 7, 10
        tones = [0, 5 if "s" in more else third, fifth]
        if "^" in more or "D" in more:
            tones.append(seventh)
        if "*" in more and ninth % 12 == 2:
            tones.append(2)
        self.text = text
        self.root = (root + base) % 12
        self.tones = [(self.root + one) % 12 for one in tones]
        self.bass = self.root
        if under:
            low = {"b": -1, "#": 1}.get(under[0], 0)
            self.bass = (root + at(int(under[-1]) - 1) + low) % 12

    def ladder(self, low, count=24):
        """low 부터 위로 놓인 화음의 음들"""
        out = [note for note in range(low, low + 72) if note % 12 in self.tones]
        return out[:count]


def read_tune(text, tonic, mode, div):
    """숫자 악보 → [[시작 칸, 길이(칸), 음]…]"""
    notes = []
    bars = [one.strip() for one in text.split("|")]
    for index, bar in enumerate(bars):
        tokens = TOKEN.findall(bar)
        assert "".join("".join(one) for one in tokens) == bar, "못 읽은 마디 " + bar
        assert len(tokens) == 4 * div, "%d칸이어야 하는데 %d칸: %s" % (4 * div, len(tokens), bar)
        for slot, (sign, step, up, down, other) in enumerate(tokens):
            at = index * 4 * div + slot
            if other == ".":
                if notes and notes[-1][3]:
                    notes[-1][1] += 1
            elif other == "-":
                if notes:
                    notes[-1][3] = False
            else:
                note = tonic + mode[int(step) - 1] + {"b": -1, "#": 1, "": 0}[sign] + 12 * (len(up) - len(down))
                notes.append([at, 1, note, True])
    return [one[:3] for one in notes], len(bars)


class Song:
    def __init__(self, name, plan):
        self.name = name
        self.plan = plan
        self.root = plan["root"]
        self.mode = MODES[plan["mode"]]
        self.div = plan.get("div", 2)
        self.beat = 60.0 / plan["tempo"]
        self.bar = 4 * self.beat
        self.random = np.random.default_rng(zlib.crc32(name.encode()))
        self.parts = {}          # (몫, 악기, 옮김) → [[초, 음, 세기, 길이, 부풀림, 잇기]…]
        self.trims = {}
        self.warnings = []
        self.bars = 0
        for section in plan["form"]:
            self._section(*section)
        self.seconds = self.bars * self.bar

    # ───────── 한 도막 ─────────

    def _section(self, letter, parts):
        texts = self.plan["chords"][letter].split()
        chords = []                                   # 반 마디마다
        for text in texts:
            halves = text.split("-")
            for half in range(2):
                chords.append(Chord(halves[half % len(halves)] if len(halves) > 1 else text, self.root % 12, self.mode))
        count = len(texts)
        start = self.bars
        tune = None
        if letter in self.plan["tunes"]:
            tune, bars = read_tune(self.plan["tunes"][letter], 0, self.mode, self.div)
            assert bars == count, "%s %s: 가락 %d마디, 화음 %d마디" % (self.name, letter, bars, count)
        for part in parts:
            role = part[0]
            options = part[-1] if isinstance(part[-1], dict) else {}
            words = part[1:-1] if options else part[1:]
            low, high = options.get("bars", (0, count))
            getattr(self, "_" + role)(start, count, chords, tune, words, options, (low, high))
        self.bars += count

    def _add(self, role, bank, bar, at, note, loud, seconds, swell=0.0, slur=False, trim=0.0):
        low, high = BANKS[bank]["range"]
        if not low <= note <= high:
            self.warnings.append("%s %s 음역 밖 %d" % (role, bank, note))
        key = (role, bank)
        self.trims[key] = max(self.trims.get(key, -99.0), trim)
        when = bar * self.bar + at
        self.parts.setdefault(key, []).append([when, note, float(np.clip(loud, 0.05, 1.0)), seconds, swell, slur])

    def _wander(self, size=0.007):
        return float(np.clip(self.random.normal(0, size), -2 * size, 2 * size))

    # ───────── 몫마다 음 놓기 ─────────

    def _tune(self, start, count, chords, tune, words, options, span, role="tune", harmony=None):
        bank, tonic = words[:2]
        level = options.get("loud", 0.62)
        slot = self.beat / self.div
        ring = BANKS[bank]["kind"] == "ring"
        shift = options.get("late", 0)                # 몇 마디 늦게 따라 부르기(돌림노래)
        limit = count * 4 * self.div
        last = None
        for index, (at, long, note) in enumerate(harmony or tune):
            at += shift * 4 * self.div
            if at >= limit or not span[0] * 4 * self.div <= at < span[1] * 4 * self.div:
                continue
            long = min(long, limit - at)
            # 네 마디가 한 숨이다. 가운데로 갈수록 커지고 끝에서 여려진다.
            breath = (at / (4 * self.div) % 4) / 4
            loud = level * (0.84 + 0.26 * np.sin(np.pi * min(breath * 1.15, 1.0)))
            step = at % (4 * self.div)
            loud *= 1.06 if step == 0 else (1.0 if step % self.div == 0 else 0.90)
            loud *= 1 + self._wander(0.035)
            seconds = long * slot
            near = last is not None and last[0] == at and abs(last[1] - note) <= 9
            follow = any(other[0] + shift * 4 * self.div == at + long for other in (harmony or tune))
            swell = 0.0
            if BANKS[bank]["kind"] == "hold":
                swell = 0.34 if seconds > 1.1 else (0.16 if seconds > 0.6 else 0.0)
                seconds = seconds * 0.985 if follow else max(seconds - 0.10, seconds * 0.8)
            elif ring:
                seconds = max(seconds, self.beat * 0.9) + 0.12
            when = at * slot + self._wander(0.009)
            if "grace" in options and long >= self.div and index % 3 == 1:      # 꾸밈음
                below = note + tonic + (-2 if note % 12 in (2, 4, 7, 9) else -3)
                if below >= BANKS[bank]["range"][0]:
                    self._add(role, bank, start, max(when - 0.09, 0.0), below, loud * 0.7, 0.08, 0, near, options.get("trim", 0.0))
                    near = True
            self._add(role, bank, start, max(when, 0.0), note + tonic, loud, seconds, swell, near and not ring, options.get("trim", 0.0))
            if options.get("octave"):
                self._add(role, bank, start, max(when + 0.006, 0.0), note + tonic + 12, loud * 0.62, seconds, swell, near and not ring, options.get("trim", 0.0))
            last = (at + long, note)

    def _third(self, start, count, chords, tune, words, options, span):
        """가락 아래에서 함께 부르는 둘째 목소리. 센 박에서는 화음의 음을, 나머지는 음계의 3도 아래를 고른다."""
        tonic = words[1]
        scale = [(self.root + one) % 12 for one in self.mode]
        lines = []
        for at, long, note in tune:
            chord = chords[min(at // (2 * self.div), len(chords) - 1)]
            here = note + self.root % 12
            if at % self.div == 0 or long >= self.div:
                choice = [one for one in range(3, 10) if (here - one) % 12 in chord.tones]
            else:
                choice = [one for one in (3, 4, 5) if (here - one) % 12 in scale]
            lines.append([at, long, note - (choice[0] if choice else 12)])
        self._tune(start, count, chords, None, [words[0], tonic], options, span, "third", lines)

    def _guide(self, start, count, chords, tune, words, options, span):
        """길게 이어지는 속가락. 앞 음에서 가장 가까운 화음 음으로 걷고, 가락과 부딪치면 피한다."""
        bank, middle = words[:2]
        level = options.get("loud", 0.50)
        now = middle
        line = []
        for half in range(span[0] * 2, span[1] * 2):
            chord = chords[half]
            if half % 2 == 1 and chord is chords[half - 1] or (half % 2 == 1 and chord.text == chords[half - 1].text and not options.get("busy")):
                line[-1][1] += 1
                continue
            above = [one[2] + self.root % 12 for one in tune or [] if one[0] < (half + 2) * 2 * self.div and one[0] + one[1] > half * 2 * self.div]
            best, least = now, 1e9
            for note in range(middle - 8, middle + 9):
                if note % 12 not in chord.tones:
                    continue
                cost = abs(note - now) + 0.25 * abs(note - middle) + (2.0 if note % 12 == chord.root else 0.0) + (1.5 if note == now else 0.0)
                cost += 6.0 * sum((other - note) % 12 in (1, 11) for other in above)
                if cost < least:
                    best, least = note, cost
            now = best
            line.append([half, 1, now])
        for half, long, note in line:
            seconds = long * self.bar / 2
            self._add("guide", bank, start, max(half * self.bar / 2 + self._wander(0.012), 0), note, level * (0.9 + 0.2 * np.sin(np.pi * (half % 8) / 8)), seconds * 0.98, 0.42, half > span[0] * 2, options.get("trim", 0.0))

    def _pad(self, start, count, chords, tune, words, options, span):
        """길게 깔리는 화음. 목소리마다 가장 적게 움직인다."""
        banks, middle = words[0].split("+"), words[1]
        level = options.get("loud", 0.42)
        last = None
        runs = []
        for half in range(span[0] * 2, span[1] * 2):
            if runs and chords[half].text == chords[half - 1].text and (runs[-1][1] < 2 * options.get("hold", 1)):
                runs[-1][1] += 1
            else:
                runs.append([half, 1])
        from itertools import combinations
        for half, long in runs:
            chord = chords[half]
            notes = [one for one in range(middle - 11, middle + 12) if one % 12 in chord.tones]
            best, least = None, 1e9
            for voice in combinations(notes, len(banks)):
                kinds = {one % 12 for one in voice}
                cost = sum(abs(a - b) for a, b in zip(voice, last)) if last else 0
                cost += 0.35 * abs(sum(voice) / len(voice) - middle) + 9 * (min(len(chord.tones), len(banks)) - len(kinds))
                cost += 7 * (chord.tones[1] not in kinds) + sum(max(3 - (b - a), 0) * 4 + max(b - a - 9, 0) for a, b in zip(voice, voice[1:]))
                if cost < least:
                    best, least = voice, cost
            last = best
            seconds = long * self.bar / 2
            wave = 0.55 if options.get("breath") else 0.30
            loud = level * (1 + self._wander(0.03))
            if options.get("breath"):
                loud *= 1.18 if (half // 4) % 2 == 0 else 0.72
            for bank, note in zip(banks, best):
                self._add("pad", bank, start, max(half * self.bar / 2 + self._wander(0.014), 0), note, loud, seconds * 1.0, wave, half > span[0] * 2, options.get("trim", 0.0))

    def _arp(self, start, count, chords, tune, words, options, span, role="arp"):
        """화음을 펼쳐 치기. 무늬의 글자: 0~9 아래에서 몇째 화음 음 · x 가운데 셋을 함께 · X 넷을 굴려서 · . 그대로 울린다 · - 멈춘다"""
        bank, pattern, low = words[:3]
        level = options.get("loud", 0.50)
        patterns = pattern.split("/")
        info = BANKS[bank]
        for bar in range(*span):
            here = patterns[(bar - span[0]) % len(patterns)].replace(" ", "")
            size = self.bar / len(here)
            for index, mark in enumerate(here):
                if mark in ".-":
                    continue
                half = bar * 2 + (1 if index * 2 >= len(here) else 0)
                ladder = chords[half].ladder(low)
                picks = [ladder[int(mark)]] if mark.isdigit() else (ladder[1:4] if mark == "x" else ladder[0:5])
                long = 1
                while index + long < len(here) and here[index + long] == ".":
                    long += 1
                if info["kind"] == "ring" and not options.get("dry"):       # 페달을 밟은 듯 화음이 바뀔 때까지 울린다
                    ends = (len(here) // 2 if chords[bar * 2].text != chords[bar * 2 + 1].text and index * 2 < len(here) else len(here))
                    long = max(ends - index, long)
                beat = index * 4 / len(here)
                loud = level * (1.12 if index == 0 else (1.0 if beat == int(beat) else 0.84)) * (1 + self._wander(0.05))
                roll = 0.045 if mark == "X" else (0.012 if info["kind"] == "ring" else 0.004)
                push = self.plan.get("lean", 0.0) if beat != int(beat) else 0.0
                for order, note in enumerate(picks):
                    self._add(role, bank, start, max(bar * self.bar + index * size + order * roll + self._wander(0.007) + push, 0), note,
                              loud * (0.94 ** (len(picks) - 1 - order)), long * size * (0.6 if options.get("dry") else 1.0), 0.0, False, options.get("trim", 0.0))

    def _spark(self, start, count, chords, tune, words, options, span):
        self._arp(start, count, chords, tune, words, options, span, "spark")

    def _bass(self, start, count, chords, tune, words, options, span):
        """밑음. r 밑음 · f 다섯째 음 · o 한 옥타브 위 · t 셋째 음 · l 다음 화음으로 걸어가는 음"""
        bank, pattern, low = words[:3]
        level = options.get("loud", 0.55)
        patterns = pattern.split("/")
        for bar in range(*span):
            here = patterns[(bar - span[0]) % len(patterns)].replace(" ", "")
            size = self.bar / len(here)
            for index, mark in enumerate(here):
                if mark in ".-":
                    continue
                half = bar * 2 + (1 if index * 2 >= len(here) else 0)
                chord = chords[half]
                root = low + (chord.bass - low) % 12
                note = root
                if mark == "f":
                    note = root + (chord.tones[2] - chord.bass) % 12
                    note -= 12 if note - 12 >= low else 0
                elif mark == "o":
                    note = root + 12
                elif mark == "t":
                    note = root + (chord.tones[1] - chord.bass) % 12
                elif mark == "l":
                    after = chords[min(half + 1, len(chords) - 1)]
                    goal = low + (after.bass - low) % 12
                    scale = [(self.root + one) % 12 for one in self.mode]
                    steps = [goal + one for one in ((-1, -2) if goal >= root else (1, 2)) if (goal + one) % 12 in scale]
                    note = steps[0] if steps else goal - 1
                long = 1
                while index + long < len(here) and here[index + long] == ".":
                    long += 1
                self._add("bass", bank, start, max(bar * self.bar + index * size + self._wander(0.006), 0), note, level * (1.08 if index == 0 else 0.92) * (1 + self._wander(0.03)),
                          long * size * (0.55 if options.get("dry") else 0.96), 0.2 if long * size > 1.2 else 0.0, False, options.get("trim", 0.0))

    def _beat(self, start, count, chords, tune, words, options, span):
        """두드리는 것. {소리: 무늬} x 세게 · o 여리게 · , 아주 여리게"""
        for name, pattern in words[0].items():
            patterns = pattern.split("/")
            for bar in range(*span):
                here = patterns[(bar - span[0]) % len(patterns)].replace(" ", "")
                size = self.bar / len(here)
                for index, mark in enumerate(here):
                    if mark not in "xo,":
                        continue
                    loud = {"x": 0.9, "o": 0.52, ",": 0.26}[mark] * (1 + self._wander(0.07)) * options.get("loud", 1.0)
                    key = ("beat", "*")
                    self.trims[key] = max(self.trims.get(key, -99.0), options.get("trim", 0.0))
                    self.parts.setdefault(key, []).append([(start + bar) * self.bar + max(index * size + self._wander(0.005), 0), name, loud, 0, 0, False])

    # ───────── 소리로 ─────────

    def render(self, tail=5.0):
        """(소리, 파트마다의 크기) 를 돌려준다. 끝의 울림은 뒤에 남겨 둔다."""
        total = int((self.seconds + tail) * RATE)
        lead_in = int(0.25 * RATE)
        dry = np.zeros((total + lead_in, 2))
        wet = np.zeros((total + lead_in, 2))
        report = {}
        for (role, bank), notes in self.parts.items():
            here = np.zeros((total + lead_in, 2))
            far = np.zeros((total + lead_in, 2)) if role == "beat" else None
            for when, note, loud, seconds, swell, slur in notes:
                if role == "beat":
                    wave, pan, gain, hall = players.hit(note)
                    wave = players.lean(wave * gain * loud ** 1.4, pan)
                    early = 0.0
                else:
                    wave, early = players.play(bank, note, loud, seconds, swell, slur)
                    if bank in ("haegeum", "ajaeng", "daegeum"):
                        wave = players.bend(wave, loud, seconds, {"haegeum": 0.34, "ajaeng": 0.38, "daegeum": 0.20}[bank], 0.0 if slur else 0.45)
                at = max(int((when - early) * RATE) + lead_in, 0)
                size = min(len(wave), len(here) - at)
                here[at:at + size] += wave[:size]
                if far is not None:
                    far[at:at + size] += wave[:size] * hall
            if role != "beat":
                info = BANKS[bank]
                here = players.lean(players.bands(here, info["low"] if role != "pad" else max(info["low"], 140), info["high"]), info["pan"])
                far = here * info["hall"] * self.plan.get("hall", 1.0)
            level = players.loudness(here)
            goal = -20.0 + ROLES[role] + self.trims[(role, bank)]
            if role == "pad":           # 여럿이 나눠 맡으므로 한 악기는 그만큼 작게
                goal -= 10 * np.log10(max(sum(1 for one in self.parts if one[0] == "pad"), 1))
            gain = 10 ** ((goal - level) / 20)
            report["%s %s" % (role, bank)] = "%d음 %+.0fdB" % (len(notes), goal - level)
            dry += here * gain
            wet += far * gain
        from scipy.signal import fftconvolve
        room = players.hall()
        echo = np.stack([fftconvolve(wet[:, side], room[:, side])[:len(wet)] for side in range(2)], axis=1)
        mix = dry + echo * 1.0
        return mix, lead_in, report
