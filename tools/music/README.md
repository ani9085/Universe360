# 음악

가락은 모두 이 게임을 위해 새로 지었고, 소리는 진짜 악기를 한 음씩 녹음한 것입니다. 게임에는 다 구운 곡(`assets/music/*.ogg`)과 곡 표(`data/music.json`)만 담깁니다.
녹음 원본은 저장소에 없고, 같은 컴퓨터의 악보 프로그램(sheet-music)에 있는 `frontend/public/samples`를 읽기만 합니다. 다른 곳에 있으면 `SAMPLES`로 알려 줍니다.

| 파일 | 하는 일 |
|---|---|
| `songs.py` | 악보. 세계 스물다섯, 우주, 첫 화면, 오프닝, 외계행성의 날씨 열아홉 |
| `arrange.py` | 숫자 악보와 화음을 읽어 악기마다 음을 놓고 한 곡으로 섞는다. 적는 법이 맨 위에 있다 |
| `players.py` | 녹음을 골라 높이와 길이를 맞추고, 이어 긋기·흔들기·울림을 입힌다 |
| `bake.py` | 곡을 굽는다. `--check`는 굽지 않고 음역과 부딪치는 화음만 본다 |
| `steps.py` | 발소리와 짧은 가락 소리를 굽는다(`assets/sfx/*.wav`) |
| `check.py` | 구운 곡을 잰다: 길이, 이음매, 딱 소리, 음정, 가락, 박, 좌우, 출렁임 |

```bash
python tools/music/bake.py --check            # 악보만 살피기
python tools/music/bake.py sol.earth space    # 고른 곡만 굽기(한 곡에 30초쯤)
python tools/music/bake.py                    # 모두 굽기(여덟 곡씩 함께 4분쯤, JOBS 로 바꾼다)
python tools/music/check.py                   # 모두 재기(30초쯤)
python tools/music/steps.py                   # 발소리와 짧은 가락 소리 굽기(몇 초)
```

numpy, scipy, soundfile, soxr 가 있는 파이썬과 ffmpeg 가 필요합니다. 같은 악보는 언제 구워도 같은 소리입니다(흔들림은 곡 이름에서 정해집니다).

곡의 으뜸음이나 빠르기를 고치면 그 세계의 설정(`world_looks.gd`, `exo_looks.gd`의 `tune`)도 함께 고칩니다. 발소리가 그 음계로 걷고, 춤추는 이웃이 그 박에 맞추기 때문입니다. `sound` 묶음이 둘을 견줍니다.
오프닝은 장면이 마디에 맞춰져 있으므로 마디 수(16)와 빠르기(96)를 바꾸지 않습니다.

녹음의 주인과 이용 조건은 [docs/data-sources.md](../../docs/data-sources.md)의 '음악' 절에 있습니다.
