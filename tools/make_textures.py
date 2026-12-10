#!/usr/bin/env python3
"""Paints the two textures of the game (our own work, no outside art):
  assets/art/noise.png  tileable noise: R wide, G medium, B fine, A rounded cells
  assets/art/leaves.png 2x2 atlas of leaf clumps: broadleaf, needles, small leaves, hanging leaves
Run from the repository root:  python3 tools/make_textures.py
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 256


def value_noise(freq, seed):
    rng = np.random.default_rng(seed)
    g = rng.random((freq, freq))
    x = np.arange(N) * freq / N
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    j = (i + 1) % freq
    top = g[np.ix_(i, i)] * (1 - f)[None, :] + g[np.ix_(i, j)] * f[None, :]
    bot = g[np.ix_(j, i)] * (1 - f)[None, :] + g[np.ix_(j, j)] * f[None, :]
    return top * (1 - f)[:, None] + bot * f[:, None]


def fbm(base, octaves, seed):
    a, total, out = 1.0, 0.0, np.zeros((N, N))
    for o in range(octaves):
        out += value_noise(base * 2 ** o, seed + o) * a
        total += a
        a *= 0.55
    out /= total
    lo, hi = np.percentile(out, 1), np.percentile(out, 99)
    return np.clip((out - lo) / (hi - lo), 0, 1)


def cells(freq, seed):
    rng = np.random.default_rng(seed)
    off = rng.random((freq, freq, 2))
    y, x = np.mgrid[0:N, 0:N] * freq / N
    best = np.full((N, N), 9.0)
    ix, iy = x.astype(int), y.astype(int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx, cy = ix + dx, iy + dy
            o = off[cy % freq, cx % freq]
            d = np.hypot(cx + o[..., 0] - x, cy + o[..., 1] - y)
            best = np.minimum(best, d)
    return np.clip(best / 0.9, 0, 1)


def noise_texture():
    chans = [fbm(4, 5, 10), fbm(16, 4, 40), fbm(64, 2, 70), cells(20, 90)]
    a = np.stack([(c * 255).astype(np.uint8) for c in chans], axis=-1)
    Image.fromarray(a, "RGBA").save("assets/art/noise.png")


S = 4  # supersampling
CELL = 256


def leaf(draw, cx, cy, ang, length, width, shade):
    pts = []
    for k in range(13):
        t = k / 12
        w = math.sin(math.pi * t) ** 0.8 * width * (1 - 0.25 * t)
        pts.append((t * length - length / 2, w))
    pts += [(x, -w) for x, w in reversed(pts)]
    c, s = math.cos(ang), math.sin(ang)
    poly = [((cx + x * c - y * s) * S, (cy + x * s + y * c) * S) for x, y in pts]
    v = int(shade * 255)
    draw.polygon(poly, fill=(v, v, v, 255))


def clump(kind, seed):
    rng = random.Random(seed)
    im = Image.new("RGBA", (CELL * S, CELL * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = CELL / 2
    if kind == "broad":
        # a rounded mass with a scalloped rim of pointed leaves
        d.ellipse([(c - 62) * S, (c - 62) * S, (c + 62) * S, (c + 62) * S], fill=(200, 200, 200, 255))
        for ring, n, ln in [(82, 24, 46), (64, 22, 46), (44, 16, 44), (22, 10, 40)]:
            for k in range(n):
                a = k / n * math.tau + rng.uniform(-0.12, 0.12)
                r = ring * rng.uniform(0.9, 1.08)
                x, y = c + math.cos(a) * r, c + math.sin(a) * r
                # lighter toward the top left, so each clump has its own small volume
                sh = 0.82 - (math.sin(a) * 0.13 + math.cos(a) * 0.04) * (r / 80) + rng.uniform(-0.05, 0.08)
                leaf(d, x, y, a + rng.uniform(-0.5, 0.5), ln * rng.uniform(0.85, 1.15), 13 * rng.uniform(0.85, 1.15), min(1, sh))
    elif kind == "needle":
        for k in range(190):
            a = rng.uniform(0, math.tau)
            r = math.sqrt(rng.random()) * 80
            x, y = c + math.cos(a) * r, c + math.sin(a) * r * 0.8
            sh = 0.78 - math.sin(a) * 0.14 * r / 80 + rng.uniform(-0.08, 0.14)
            leaf(d, x, y, math.pi / 2 + (x - c) / 90 * -0.9 + rng.uniform(-0.3, 0.3), rng.uniform(34, 52), 5.5, max(0.4, min(1, sh)))
    elif kind == "small":
        for k in range(150):
            a = rng.uniform(0, math.tau)
            r = math.sqrt(rng.random()) * 94
            x, y = c + math.cos(a) * r, c + math.sin(a) * r
            sh = 0.83 - math.sin(a) * 0.12 * r / 94 + rng.uniform(-0.1, 0.13)
            leaf(d, x, y, rng.uniform(0, math.tau), rng.uniform(22, 32), 7.5, max(0.45, min(1, sh)))
    else:  # hanging
        for k in range(26):
            x0 = c + rng.uniform(-80, 80)
            y0 = 24 + (abs(x0 - c) / 80) ** 2 * 50 + rng.uniform(0, 30)
            n = rng.randint(5, 9)
            for q in range(n):
                y = y0 + q * 20
                if y > 232:
                    break
                sh = 0.95 - q * 0.04 + rng.uniform(-0.06, 0.05)
                leaf(d, x0 + math.sin(q * 0.8 + k) * 4, y, math.pi / 2 + rng.uniform(-0.4, 0.4), 34, 6.5, max(0.5, min(1, sh)))
    im = im.resize((CELL, CELL), Image.LANCZOS)
    # bleed the colour outward so mip levels do not darken at the edges
    a = np.array(im)
    alpha = a[..., 3]
    rgb = Image.fromarray(a[..., :3])
    mask = Image.fromarray(alpha)
    acc = rgb.copy()
    for radius in (16, 8, 4, 2):
        pre = np.array(rgb).astype(float) * (alpha[..., None] / 255.0)
        bp = np.array(Image.fromarray(pre.astype(np.uint8)).filter(ImageFilter.BoxBlur(radius))).astype(float)
        bm = np.array(mask.filter(ImageFilter.BoxBlur(radius))).astype(float)
        fill = np.where(bm[..., None] > 2, bp / np.maximum(bm[..., None], 1) * 255, np.array(acc))
        acc = Image.fromarray(np.where(alpha[..., None] > 200, a[..., :3], fill).clip(0, 255).astype(np.uint8))
    out = np.dstack([np.array(acc), alpha])
    return Image.fromarray(out, "RGBA")


def leaves_texture():
    atlas = Image.new("RGBA", (CELL * 2, CELL * 2), (0, 0, 0, 0))
    for k, kind in enumerate(["broad", "needle", "small", "hanging"]):
        atlas.paste(clump(kind, 100 + k), ((k % 2) * CELL, (k // 2) * CELL))
    atlas.save("assets/art/leaves.png")


if __name__ == "__main__":
    noise_texture()
    leaves_texture()
    print("ok")
