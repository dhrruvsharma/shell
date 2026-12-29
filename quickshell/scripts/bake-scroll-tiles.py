#!/usr/bin/env python3
"""Draws the clipboard scroll's textures into files/scroll/ (needs numpy and
Pillow). They're in the repo: run this only after changing something here.

The scroll's shader (shaders/scroll.frag) only looks them up. Working the
patterns out in it made it so long that some drivers took half a second to
compile it, and it's compiled for every window it's shown in.

  cloth-<n>.png   the cloth's weaves (ScrollStyle's `weave`), tiling
  print-<n>.png   what's printed on the paper (ScrollStyle's `prints`), tiling
  paper.png       noise: clouds, the paper's dark fibres and its light ones
  knobs.png       the finials, a row each, from the tip in: how thick, and
                  where it's only the rod

Cloth and print tiles are drawn at two pixels to one on screen; red is the
figure, green the thread through it.
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "files", "scroll")
SS = 4  # samples a side for each pixel


def grid(w, h, density):
    n = density * SS
    y, x = np.mgrid[0:round(h * n), 0:round(w * n)].astype(np.float32)
    return (x + 0.5) / n, (y + 0.5) / n


def save(name, *channels):
    out = []
    for c in list(channels) + [None] * (3 - len(channels)):
        if c is None:
            c = np.zeros_like(channels[0])
        h, w = c.shape
        c = np.broadcast_to(c, (h, w)).reshape(h // SS, SS, w // SS, SS).mean((1, 3))
        out.append(np.clip(c * 255 + 0.5, 0, 255).astype(np.uint8))
    Image.fromarray(np.dstack(out)).save(os.path.join(OUT, name + ".png"), optimize=True)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def line(d, w):
    """A line `w` px wide where `d` is 0."""
    return smooth(w * 0.5 + 0.6, w * 0.5 - 0.4, np.abs(d))


def table(seed, *shape):
    return np.random.RandomState(seed).rand(*shape).astype(np.float32)


def noise(u, v, t):
    """Value noise from the table `t` (rows v, columns u), which repeats."""
    ny, nx = t.shape
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    f, g = u - i, v - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    at = lambda a, b: t[b % ny, a % nx]
    return (at(i, j) * (1 - f) + at(i + 1, j) * f) * (1 - g) + (at(i, j + 1) * (1 - f) + at(i + 1, j + 1) * f) * g


def clouds(u, v, seed, nx, ny, octaves=4):
    out, a = 0, 0.5
    for o in range(octaves):
        out = out + a * noise(u * 2 ** o, v * 2 ** o, table(seed + o, ny * 2 ** o, nx * 2 ** o))
        a *= 0.5
    return out / (1 - 0.5 ** octaves)


def tiles(x, y, r):
    """Scales laid over one another like roof tiles, `r` px across a half:
    how far (0..1) each point is from the foot of the one on top, and where
    it lies in it."""
    qx, qy = x / r, y / r
    row = np.floor(qy * 2)
    d, ax, ay = np.ones_like(x), np.zeros_like(x), np.zeros_like(x)
    for j in (1, 2, 3):
        k = row + j
        odd = k % 2
        cx = np.floor((qx - odd) / 2 + 0.5) * 2 + odd
        dx, dy = qx - cx, qy - k * 0.5
        far = np.hypot(dx, dy)
        on = (dy <= 0.001) & (far <= 1)
        # the last one written is the one on top
        d, ax, ay = np.where(on, far, d), np.where(on, dx * r, ax), np.where(on, dy * r, ay)
    return d, ax, ay


# ── Cloth ────────────────────────────────────────────────────────────────────

def cloth():
    # 0  laid paper: only its lines
    x, y = grid(2, 7, 2)
    save("cloth-0", line(y - 3.5, 0.7) * 0.25)

    # 1  seigaiha: the blue ocean's waves
    x, y = grid(22, 22, 2)
    d = tiles(x, y, 11)[0] * 11
    save("cloth-1", np.maximum(line(d - 10.6, 1.2), np.maximum(line(d - 7.2, 1), line(d - 3.8, 1))))

    # 2  shippo: circles through one another's middles, a bead in each
    f = t = 0
    for cx in range(-1, 4):
        for cy in range(-1, 4):
            r = np.hypot(x - cx * 11, y - cy * 11)
            if (cx + cy) % 2 == 0:
                f = np.maximum(f, line(r - 11, 1))
            else:
                t = np.maximum(t, smooth(1.9, 0.9, r))
    save("cloth-2", f, t)

    # 3  damask: a trellis with a flower in each pane
    gx, gy = ((x + y) / 22) % 1 - 0.5, ((x - y) / 22) % 1 - 0.5
    r = np.hypot(gx, gy)
    petal = 0.2 + 0.1 * np.cos(np.arctan2(gy, gx) * 4 + np.pi)
    f = line(np.minimum(0.5 - np.abs(gx), 0.5 - np.abs(gy)) * 22, 0.9) * 0.7
    save("cloth-3", np.maximum(f, smooth(petal + 0.03, petal - 0.03, r)), smooth(0.075, 0.035, r))

    # 4  a chart of the sky: its graticule, and the stars
    x, y = grid(290, 176, 2)
    f = np.maximum(line((y + 6 * np.sin(x / 290 * 2 * np.pi)) % 44 - 22, 0.7), line(x % 58 - 29, 0.7)) * 0.32
    save("cloth-4", f, stars(x, y, 20, 12, 14.5, 176 / 12, 11, 0.5, lambda h: 0.7 + 1.1 * h, lambda h: 1))

    # 5  fanfold paper: broad bands, ruled fine
    x, y = grid(2, 32, 2)
    save("cloth-5", np.maximum((y >= 16) * 0.55, line(y % (16 / 3) - 8 / 3, 0.6) * 0.22))

    # 6  newsprint: columns of type, seen from the back
    x, y = grid(232, 256, 2)
    col, row = np.floor(x / 58).astype(int), np.floor(y / 4).astype(int)
    h = table(21, 64, 4)[row, col]
    cx, cy = x % 58, y % 4
    word = noise(cx / 3.4 + col * 18, row.astype(np.float32), table(22, 64, 72)) > 0.36
    on = (cx >= 4) & (cx <= 56 - (h > 0.86) * 26) & (h > 0.05)
    save("cloth-6", on * word * smooth(0.7, 1.5, cy) * (cy <= 3) * 0.75)

    # 7  circuit: diagonal traces with a pad here and there
    x, y = grid(234, 234, 2)
    lane = np.floor((x + y) / 9).astype(int) % 26
    h = table(31, 26)[lane]
    along, across = (x - y) % 234, (x + y) % 9 - 4.5
    dash = noise(along / 39, lane.astype(np.float32), table(32, 26, 6)) > 0.38
    pad = np.hypot(across, ((along + h * 60) % 58.5 - 29.25) * 0.7)
    save("cloth-7", line(across, 0.9) * dash * (0.35 + 0.5 * h), smooth(2.1, 1.1, pad) * (h > 0.45))

    # 8  canvas: a coarse weave, and hazard paint worn off most of it
    f = 0.22 * (0.5 + 0.5 * np.sin(x * 2 * np.pi / 4.875) * np.sin(y * 2 * np.pi / 4.875))
    worn = smooth(0.44, 0.62, clouds(x / 19.5, y / 19.5, 41, 12, 12))
    save("cloth-8", f, ((x + y) % 26 < 13) * (y % 78 < 15) * worn * 0.85)

    # 9  deco fans: rays opening from the foot of each, rimmed in gold
    x, y = grid(30, 30, 2)
    d, ax, ay = tiles(x, y, 15)
    d = d * 15
    save("cloth-9", (np.sin(np.arctan2(ax, -ay) * 11) > 0) * (d >= 4) * 0.55, np.maximum(line(d - 14.4, 1.2), line(d - 4, 0.9)))

    # 10  soundings: one line of water over another
    x, y = grid(240, 108, 2)
    q = y + 3 * np.sin(x / 240 * 6 * np.pi) + 1.6 * np.sin(x / 240 * 14 * np.pi + 1.1)
    k = np.floor(q / 9)
    save("cloth-10", line(q % 9 - 4.5, 1) * (0.3 + 0.7 * noise(x / 24, k, table(51, 12, 10))))

    # 11  scales, each with a rib down it
    x, y = grid(20, 26, 2)
    d, ax, ay = tiles(x * 1.3, y, 13)
    save("cloth-11", smooth(0.2, 1, d) * 0.65,
         np.maximum(line((d - 0.94) * 13, 0.9) * 0.6, line(ax, 0.8) * (d < 0.86) * 0.35))


def stars(x, y, nx, ny, w, h, seed, most, size, bright):
    """One to a cell, in the cells whose lot is over `most`."""
    i, j = np.floor(x / w).astype(int) % nx, np.floor(y / h).astype(int) % ny
    lot = table(seed, ny, nx)[j, i]
    ox, oy = table(seed + 1, ny, nx)[j, i] * 0.7 + 0.15, table(seed + 2, ny, nx)[j, i] * 0.7 + 0.15
    r = np.hypot((x / w) % 1 * w - ox * w, (y / h) % 1 * h - oy * h)
    return (lot > most) * smooth(size(lot), 0.1, r) * bright(table(seed + 3, ny, nx)[j, i])


# ── Prints ───────────────────────────────────────────────────────────────────

def prints():
    save("print-0", np.zeros_like(grid(2, 2, 2)[0]))
    # 1  dots
    x, y = grid(22, 22, 2)
    save("print-1", smooth(1.6, 0.6, np.hypot(x - 11, y - 11)) * 0.2)
    # 2  scanlines
    x, y = grid(2, 4, 2)
    save("print-2", (y >= 2) * 0.05)
    # 3  stars
    x, y = grid(252, 252, 2)
    save("print-3", stars(x, y, 7, 7, 36, 36, 61, 0.7, lambda h: 1.6 + 0 * h, lambda h: 0.4 + 0.6 * h))
    # 4  rain, slanting
    x, y = grid(210, 600, 2)
    lane = np.floor((x + y * 0.35) / 7).astype(int) % 30
    h = table(71, 30)[lane]
    drop = (y / np.where(h > 0.5, 300, 200) + h * 9) % 1
    save("print-4", (h > 0.86) * smooth(0, 0.3, drop) * smooth(0.55, 0.3, drop) * 0.15)
    # 5  a sonar's rings, from the right-hand edge of the sheet
    x, y = grid(392, 620, 2)
    r = np.hypot(x - 392, y - 310)
    save("print-5", line(r % 52 - 26, 1) * 0.1 * smooth(420, 80, r) * smooth(310, 250, np.abs(y - 310)))
    # 6  fanfold bands
    x, y = grid(2, 60, 2)
    save("print-6", (y >= 30) * 0.05)


# ── Paper and finials ────────────────────────────────────────────────────────

def paper():
    x, y = grid(256, 256, 1)
    save("paper", clouds(x / 32, y / 32, 81, 8, 8),
         smooth(0.78, 0.95, noise(x / 25.6, y / 1.6, table(91, 160, 10))),
         smooth(0.86, 0.98, noise(x * 28 / 256, y * 284 / 256, table(92, 284, 28))))


def knobs():
    """Radii as a part of 1.2 times the finial's; the green is where it's no
    more than the rod it's on. Drawn for the usual size of each."""
    n = 128 * SS
    t = (np.arange(n) + 0.5) / n
    rows = []

    def add(radius, rod):
        rows.append((np.where(rod, 0, radius), rod))

    ball = lambda q: np.sqrt(np.clip(1 - q * q, 0, 1))
    # 0  button
    e = t * 20 / 11
    add(ball(1 - np.clip(e / 1.1, 0, 1)), t > 0.86)
    # 1  bell
    add((0.66 + 0.34 * (1 - t) ** 1.6) * np.sqrt(np.clip(t * 21 / 1.6, 0, 1)), t > 2)
    # 2  stepped
    add(np.select([t < 0.26, t < 0.56, t < 0.9], [0.52, 0.76, 1], 0), t >= 0.9)
    # 3  ball and point, on a collar
    add(np.select([t < 0.24, t < 0.7, t < 0.78, t < 0.93],
                  [0.08 + 0.3 * (t / 0.24) ** 1.7, np.maximum(0.36, 0.92 * ball((t - 0.47) / 0.25)), 0.44, 1], 0), t >= 0.93)
    # 4  a bolt's head
    e = t * 21 / 10
    add(np.select([t < 0.72, t < 0.88], [np.minimum(1, 0.72 + e * 0.9), 1.12], 0), t >= 0.88)
    # 5  a tube's cap
    e = t * 18 / 9
    add(ball(1 - np.clip(e / 0.8, 0, 1)), t > 2)
    # 6  ball
    q = t * 23 / 11 - 1
    add(np.select([q < 0.86, t < 0.94], [ball(q), 0.62], 0), t >= 0.94)
    # 7  wheel
    e = t * 17 / 13
    add(np.select([t < 0.09, t < 0.7, t < 0.84], [0.88 + e, 1, 0.55], 0), t >= 0.84)

    one = lambda c: np.repeat(np.array([r[c] for r in rows], dtype=np.float32), SS, 0)
    save("knobs", one(0) / 1.2, one(1))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    cloth()
    prints()
    paper()
    knobs()
    for f in sorted(os.listdir(OUT)):
        im = Image.open(os.path.join(OUT, f))
        print(f"{f:14} {im.size[0]:4}x{im.size[1]:<4} {os.path.getsize(os.path.join(OUT, f)) / 1024:6.1f} KB")
