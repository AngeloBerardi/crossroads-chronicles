#!/usr/bin/env python3
"""Builds the pictures of the name «Pikes & Banners» in assets/art/brand/ from the originals kept
in docs/brand/ (folder ignored by Godot). Run it from the root of the project:
    python3 tools/make_brand.py
Needs Pillow, OpenCV and numpy.

  title.png          the two-line title of the main menu (spears and banner taken off the vertical logo)
  emblem.png         helmet, shield and banners
  logo_wide.png      the wide logo with its banner (credits)
  loading_bg.jpg     the painted field of the waiting page, without its title and its bar
  loading_title.png  the title and its banner, cut out of the reference of the waiting page
  icon.png           the icon of the game (rounded corners)
  android/           main_192.png, adaptive_fg_432.png, adaptive_bg_432.png
  web/               icon_144.png, icon_180.png, icon_512.png (browser tab, home screen)
"""
import os
import cv2
import numpy as np
from PIL import Image

SRC = "docs/brand"
OUT = "assets/art/brand"
os.makedirs(OUT + "/android", exist_ok=True)
os.makedirs(OUT + "/web", exist_ok=True)


def rgba(name):
    return np.array(Image.open(f"{SRC}/{name}").convert("RGBA"))


def trim(a, pad=2):
    ys, xs = np.where(a[..., 3] > 8)
    y0, y1, x0, x1 = max(0, ys.min() - pad), ys.max() + 1 + pad, max(0, xs.min() - pad), xs.max() + 1 + pad
    return a[y0:y1, x0:x1]


def save(a, name, width=None, height=None):
    im = Image.fromarray(a)
    if width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    if height:
        im = im.resize((round(im.width * height / im.height), height), Image.LANCZOS)
    im.save(f"{OUT}/{name}", optimize=True)
    print(name, im.size)


# ---- the title: the vertical logo without its spears, its top flourish and its banner
a = rgba("logo_verticale.png")
al = a[..., 3]
opaque = (al >= 232).astype(np.uint8)
n, lab, st, _ = cv2.connectedComponentsWithStats(opaque, 8)
big = np.zeros(n, bool)
for i in range(1, n):
    big[i] = st[i, cv2.CC_STAT_AREA] >= 900
solid = big[lab].astype(np.uint8)
grow = cv2.dilate(solid, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)))
band = np.zeros(al.shape, bool)
band[90:790, :] = True
a[(al > 0) & (grow == 0) & band, 3] = 0          # the spears are see-through: letters are solid
# flourish above the letters and everything under them (banner)
n, lab, st, _ = cv2.connectedComponentsWithStats((a[..., 3] > 8).astype(np.uint8), 8)
for i in range(1, n):
    top, h = st[i, cv2.CC_STAT_TOP], st[i, cv2.CC_STAT_HEIGHT]
    if top + h < 215 or top > 740:
        a[lab == i, 3] = 0
save(trim(a), "title.png", width=560)

# ---- emblem and wide logo
save(trim(rgba("emblema.png")), "emblem.png", width=420)
save(trim(rgba("logo_largo.png")), "logo_wide.png", width=1000)

# ---- the waiting page: the sky is mended where the title stood, the bar is taken off
im = cv2.imread(f"{SRC}/attesa_riferimento.png")
h, w = im.shape[:2]
b, g, r = [im[:, :, i].astype(np.int32) for i in range(3)]
rect = np.zeros((h, w), bool)
rect[30:248, 262:1092] = True
mask = (((r - b > 52) | (r + g + b < 3 * 165)) & rect).astype(np.uint8) * 255
mask = cv2.dilate(mask, np.ones((3, 3), np.uint8), iterations=6)
mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
mask[~rect] = 0
title_alpha = cv2.GaussianBlur(mask, (0, 0), 2.0)
small = cv2.resize(im, (w // 4, h // 4), interpolation=cv2.INTER_AREA)
ms = cv2.dilate(cv2.resize(mask, (w // 4, h // 4), interpolation=cv2.INTER_NEAREST), np.ones((3, 3), np.uint8))
coarse = cv2.GaussianBlur(cv2.inpaint(small, ms, 6, cv2.INPAINT_TELEA), (0, 0), 1.5)
up = cv2.resize(coarse, (w, h), interpolation=cv2.INTER_CUBIC)
mf = cv2.GaussianBlur(mask.astype(np.float32) / 255, (0, 0), 2.5)[:, :, None]
out = im.astype(np.float32) * (1 - mf) + up.astype(np.float32) * mf
rng = np.random.default_rng(9)
out += (cv2.GaussianBlur(rng.normal(0, 1, (h, w)).astype(np.float32), (0, 0), 1.2) * 2.2)[:, :, None] * mf
out = np.clip(out, 0, 255).astype(np.uint8)
# the bar and its words at the foot
mm = np.zeros((h, w), np.uint8)
mm[640:756, 322:1028] = 255
inp = cv2.GaussianBlur(cv2.inpaint(out, mm, 11, cv2.INPAINT_TELEA).astype(np.float32), (0, 0), 5)
mf2 = cv2.GaussianBlur((mm > 0).astype(np.float32), (0, 0), 6)[:, :, None]
out = np.clip(out.astype(np.float32) * (1 - mf2) + inp * mf2, 0, 255).astype(np.uint8)
cv2.imwrite(f"{OUT}/loading_bg.jpg", out, [cv2.IMWRITE_JPEG_QUALITY, 90])
print("loading_bg.jpg", out.shape[1::-1])
# the title as it was: colours of the original, shape from the mask
x0, y0, x1, y1 = 262, 30, 1092, 248
tl = np.dstack([cv2.cvtColor(im[y0:y1, x0:x1], cv2.COLOR_BGR2RGB), title_alpha[y0:y1, x0:x1]])
save(trim(tl, 0), "loading_title.png")

# ---- the icon: the rounded square without the white around it
ic = np.array(Image.open(f"{SRC}/icona.png").convert("RGB"))
white = ((ic > 236).all(axis=2)).astype(np.uint8) * 255
ff = white.copy()
fm = np.zeros((ic.shape[0] + 2, ic.shape[1] + 2), np.uint8)
for pt in [(0, 0), (ic.shape[1] - 1, 0), (0, ic.shape[0] - 1), (ic.shape[1] - 1, ic.shape[0] - 1)]:
    cv2.floodFill(ff, fm, pt, 128)
outside = (ff == 128).astype(np.uint8) * 255
outside = cv2.dilate(outside, np.ones((3, 3), np.uint8))
alpha = 255 - cv2.GaussianBlur(outside, (0, 0), 1.2)
icon = np.dstack([ic, alpha])
save(trim(icon, 0), "icon.png", width=512)
save(trim(icon, 0), "android/main_192.png", width=192)
for n in (144, 180, 512):
    save(trim(icon, 0), f"web/icon_{n}.png", width=n)
# adaptive icon (Android hides everything outside the central two thirds, in the shape the phone chooses):
# the emblem alone in the safe zone, over a dark red field with a faint gold ring
em = trim(rgba("emblema.png"))
eh, ew = em.shape[:2]
target_w = 262
em_im = Image.fromarray(em).resize((target_w, round(eh * target_w / ew)), Image.LANCZOS)
fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
fg.alpha_composite(em_im, ((432 - em_im.width) // 2, (432 - em_im.height) // 2 + 4))
fg.save(f"{OUT}/android/adaptive_fg_432.png")
print("android/adaptive_fg_432.png", fg.size)
yy, xx = np.mgrid[0:432, 0:432]
d = np.hypot(xx - 216, yy - 216) / 300
rng2 = np.random.default_rng(3)
grain = cv2.GaussianBlur(rng2.normal(0, 1, (432, 432)).astype(np.float32), (0, 0), 1.4) * 5
r = np.clip(138 - 70 * d + grain, 30, 255)
g = np.clip(22 - 14 * d + grain * 0.2, 4, 255)
b = np.clip(36 - 18 * d + grain * 0.3, 8, 255)
ring = np.exp(-((np.hypot(xx - 216, yy - 216) - 150) / 2.2) ** 2)[:, :, None]
bg = np.dstack([r, g, b]) * (1 - 0.5 * ring) + np.array([201, 160, 70], np.float32) * 0.5 * ring
bg = np.dstack([np.clip(bg, 0, 255), np.full((432, 432), 255)]).astype(np.uint8)
save(bg, "android/adaptive_bg_432.png")
