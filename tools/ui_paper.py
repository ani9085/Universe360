"""화면에 까는 종이 결을 만든다 → assets/things/paper.png, stamp_paper.png (아홉 조각으로 늘려 쓴다)
    python tools/ui_paper.py
결은 가운데 칸(176×176)의 폭마다 되풀이되어서, 늘리지 않고 깔아 붙여도 이음매가 없다."""
import os
import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'things')
PAD, SIDE, EDGE = 28, 200, 12          # 그림자 자리, 종이 크기, 늘리지 않는 가장자리
LOOP = SIDE - EDGE * 2


def soft(noise, radius):
    """가장자리가 이어지는 흐림"""
    freq = np.fft.fftfreq(noise.shape[0])
    fx, fy = np.meshgrid(freq, freq)
    return np.real(np.fft.ifft2(np.fft.fft2(noise) * np.exp(-(fx ** 2 + fy ** 2) * (np.pi * radius) ** 2 * 2)))


def norm(a):
    return (a - a.mean()) / a.std()


def grain(seed):
    """종이 결. LOOP 마다 되풀이된다."""
    rng = np.random.default_rng(seed)
    base = 0.50 * norm(soft(rng.normal(size=(LOOP, LOOP)), 1.0)) + 0.55 * norm(soft(rng.normal(size=(LOOP, LOOP)), 9.0))
    fibre = np.zeros((LOOP, LOOP))
    for _ in range(230):                                  # 종이에 섞인 짧은 실오라기
        x, y, a = rng.uniform(0, LOOP), rng.uniform(0, LOOP), rng.uniform(0, np.pi)
        bend, long, ink = rng.uniform(-0.09, 0.09), rng.integers(5, 15), rng.choice([-1.0, 1.0], p=[0.62, 0.38])
        for _ in range(long):
            fibre[int(y) % LOOP, int(x) % LOOP] += ink
            x, y, a = x + np.cos(a), y + np.sin(a), a + bend
    return np.pad(base * 0.75 + soft(fibre, 0.5) * 2.6, EDGE, mode='wrap')


def paper(name, color, seed, lift):
    rgb = np.array([int(color[i:i + 2], 16) for i in (1, 3, 5)], float)
    face = np.clip(rgb[None, None] + grain(seed)[..., None] * lift, 0, 255)
    full = SIDE + PAD * 2
    yy, xx = np.mgrid[0:SIDE, 0:SIDE]
    # 살짝 둥근 모서리(4px)와 종이 두께: 윗변은 밝게, 아랫변은 어둡게
    r = 4.0
    dx = np.maximum(r - np.minimum(xx, SIDE - 1 - xx) - 0.5, 0)
    dy = np.maximum(r - np.minimum(yy, SIDE - 1 - yy) - 0.5, 0)
    alpha = np.clip(r + 0.5 - np.hypot(dx, dy), 0, 1)
    face[0:2] = face[0:2] * 0.25 + 255 * 0.75
    face[-3:] = face[-3:] * np.array([0.80, 0.86, 0.90])
    shade = np.zeros((full, full))
    shade[PAD + 5:PAD + SIDE + 5, PAD + 1:PAD + SIDE - 1] = 1.0
    shade = np.asarray(Image.fromarray((shade * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)), float) / 255 * 0.36
    out = np.zeros((full, full, 4))
    out[..., :3] = (14, 22, 38)
    out[..., 3] = shade
    a = alpha[..., None]
    part = out[PAD:PAD + SIDE, PAD:PAD + SIDE]
    cover = a[..., 0] + part[..., 3] * (1 - a[..., 0])
    part[..., :3] = (face * a + part[..., :3] * part[..., 3:4] * (1 - a)) / np.maximum(cover[..., None], 1e-6)
    part[..., 3] = cover
    out[..., 3] *= 255
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + '.png'))


paper('paper', '#e6f2f9', 3, 2.3)
paper('stamp_paper', '#f7fbfd', 8, 1.9)
