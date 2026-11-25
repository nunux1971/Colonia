"""Génère les tuiles pixel art (32x32) de Nouveau Monde, style VGA années 90.
Lancer :  python3 outils/generer_tuiles.py   (nécessite numpy et pillow)
Sortie : dossier assets/tuiles/ (PNG). Aucun dessin lissé : pixels francs, palettes courtes, tramage ordonné."""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

TS = 32
# les PNG sont écrits dans le dossier assets/tuiles du projet Godot
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "tuiles")
os.makedirs(OUT, exist_ok=True)
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16


def bayer(w, h):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def tile_noise(rng, size=TS, cells=4, octaves=3):
    """Bruit de valeur raccordable (le motif se répète sans couture tous les `size` pixels)."""
    acc = np.zeros((size, size))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = cells * 2 ** o
        g = rng.random((c, c))
        ys = np.arange(size) * c / size
        x0 = np.floor(ys).astype(int)
        f = ys - x0
        f = f * f * (3 - 2 * f)
        x1 = (x0 + 1) % c
        a = g[x0][:, x0] * (1 - f)[None, :] + g[x0][:, x1] * f[None, :]
        b = g[x1][:, x0] * (1 - f)[None, :] + g[x1][:, x1] * f[None, :]
        acc += amp * (a * (1 - f)[:, None] + b * f[:, None])
        tot += amp
        amp *= 0.5
    acc /= tot
    return (acc - acc.min()) / (acc.max() - acc.min() + 1e-9)


def dither_shades(v, shades, spread=1.0):
    """v in [0,1] -> index de teinte, avec tramage ordonné entre deux teintes voisines."""
    n = len(shades)
    x = v * (n - 1) * spread + (1 - spread) * (n - 1) / 2
    i = np.floor(x).astype(int)
    frac = x - i
    i = np.where(frac > bayer(*v.shape[::-1]), i + 1, i)
    i = np.clip(i, 0, n - 1)
    pal = np.array(shades, dtype=np.uint8)
    return pal[i]


# ------------------------------------------------------------------ palettes (esprit VGA)
P = {
    "ocean":    [(14, 34, 120), (20, 46, 146), (28, 60, 168), (38, 76, 188)],
    "highseas": [(10, 24, 96), (14, 32, 114), (20, 42, 134), (26, 52, 150)],
    "shallow":  [(34, 84, 190), (44, 100, 206), (58, 120, 220), (76, 142, 230)],
    "plains":   [(124, 136, 40), (156, 160, 52), (184, 180, 68), (208, 200, 92)],
    "grass":    [(24, 92, 24), (40, 120, 32), (60, 148, 40), (92, 176, 56)],
    "prairie":  [(76, 132, 36), (104, 156, 44), (132, 176, 56), (164, 196, 76)],
    "savannah": [(136, 116, 40), (168, 144, 52), (196, 172, 72), (220, 196, 100)],
    "desert":   [(180, 144, 88), (208, 172, 112), (228, 196, 136), (244, 220, 164)],
    "tundra":   [(100, 112, 92), (124, 136, 112), (148, 158, 132), (176, 184, 160)],
    "marsh":    [(52, 96, 56), (72, 120, 64), (96, 140, 76), (60, 104, 120)],
    "swamp":    [(32, 68, 44), (44, 86, 52), (60, 104, 60), (40, 72, 96)],
    "arctic":   [(176, 192, 216), (208, 220, 236), (232, 240, 248), (252, 252, 255)],
    "sand":     [(196, 164, 96), (224, 196, 128), (244, 220, 156)],
}
LAND = ["plains", "grass", "prairie", "savannah", "desert", "tundra", "marsh", "swamp", "arctic"]
OUTLINE = (16, 12, 8, 255)


def texture(name, seed, variant):
    rng = np.random.default_rng(seed * 101 + variant)
    v = tile_noise(rng, cells=4, octaves=3)
    v2 = tile_noise(rng, cells=8, octaves=2)
    v = np.clip(0.65 * v + 0.35 * v2, 0, 1)
    img = dither_shades(v, P[name])
    a = np.dstack([img, np.full((TS, TS), 255, np.uint8)])
    im = Image.fromarray(a, "RGBA")
    details(im, name, random.Random(seed * 7 + variant))
    return im


def px(d, x, y, c):
    d.point((x % TS, y % TS), fill=c)


def details(im, name, r):
    """Petits détails pixel par pixel : touffes, épis, cailloux, flaques, cactus…"""
    d = ImageDraw.Draw(im)
    sh = P[name]
    if name in ("grass", "prairie", "plains", "savannah"):
        dark, light = shade(sh[0], 0.8), shade(sh[-1], 1.12)
        for _ in range({"grass": 10, "prairie": 9, "plains": 7, "savannah": 7}[name]):
            x, y = r.randrange(TS), r.randrange(TS)
            px(d, x, y, dark); px(d, x + 2, y, dark); px(d, x + 1, y - 1, light)
        if name == "plains":
            for _ in range(6):
                x, y = r.randrange(TS), r.randrange(TS)
                px(d, x, y, (226, 206, 96)); px(d, x, y + 1, (150, 120, 40))
        if name == "prairie":
            for _ in range(5):
                x, y = r.randrange(TS), r.randrange(TS)
                px(d, x, y, r.choice([(236, 226, 120), (240, 240, 230), (220, 120, 150)]))
    elif name == "desert":
        for _ in range(5):
            x, y = r.randrange(TS), r.randrange(TS)
            px(d, x, y, shade(sh[0], 0.85)); px(d, x + 1, y, shade(sh[0], 0.85)); px(d, x, y - 1, sh[-1])
    elif name == "tundra":
        for _ in range(5):
            x, y = r.randrange(TS), r.randrange(TS)
            px(d, x, y, (96, 96, 96)); px(d, x + 1, y, (150, 150, 150)); px(d, x, y + 1, (60, 60, 60))
    elif name in ("marsh", "swamp"):
        for _ in range(4):
            x, y = r.randrange(TS), r.randrange(TS)
            for k in range(r.randint(3, 6)):
                px(d, x + k, y, (52, 92, 170)); px(d, x + k, y + 1, (36, 66, 140))
            px(d, x + 1, y, (120, 160, 220))
        for _ in range(6):
            x, y = r.randrange(TS), r.randrange(TS)
            px(d, x, y, (30, 60, 30)); px(d, x, y - 1, (90, 130, 60)); px(d, x, y - 2, (130, 160, 80))
    elif name == "arctic":
        for _ in range(6):
            x, y = r.randrange(TS), r.randrange(TS)
            px(d, x, y, (255, 255, 255)); px(d, x + 1, y + 1, (150, 170, 200))
    elif name in ("ocean", "highseas", "shallow"):
        crest, under = (200, 220, 252), shade(sh[0], 0.85)
        for _ in range({"ocean": 4, "highseas": 3, "shallow": 4}[name]):
            x, y = r.randrange(TS), r.randrange(TS)
            w = r.randint(3, 5)
            for k in range(w):
                px(d, x + k, y - (1 if 0 < k < w - 1 else 0), crest if 0 < k < w - 1 else sh[-1])
                px(d, x + k, y + 1, under)


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3])


# ------------------------------------------------------------------ franges (transitions tramées)
def fringe_masks(seed=5, depth=9.0, wobble=8.0):
    """8 masques : N, E, S, O, NE, SE, SO, NO. 1 = la tuile voisine « déborde » ici."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:TS, 0:TS].astype(float)
    B = bayer(TS, TS)
    masks = {}
    dist = {"N": yy, "S": TS - 1 - yy, "O": xx, "E": TS - 1 - xx}
    for k, dd in dist.items():
        wob = tile_noise(rng, cells=4, octaves=2)
        g = 1 - (dd + (wob - 0.5) * wobble) / depth
        masks[k] = (g > B).astype(np.uint8)
    corners = {"NE": (TS - 1, 0), "SE": (TS - 1, TS - 1), "SO": (0, TS - 1), "NO": (0, 0)}
    for k, (cx, cy) in corners.items():
        wob = tile_noise(rng, cells=4, octaves=2)
        dd = np.hypot(xx - cx, yy - cy)
        g = 1 - (dd + (wob - 0.5) * wobble) / (depth * 1.25)
        masks[k] = (g > B).astype(np.uint8)
    return masks


def grow(a, n):
    for _ in range(n):
        b = a.copy()
        b[1:, :] |= a[:-1, :]; b[:-1, :] |= a[1:, :]; b[:, 1:] |= a[:, :-1]; b[:, :-1] |= a[:, 1:]
        a = b
    return a


DIRS = {"N": (0, -1), "E": (1, 0), "S": (0, 1), "O": (-1, 0), "NE": (1, -1), "SE": (1, 1), "SO": (-1, 1), "NO": (-1, -1)}


def coast_water(masks):
    """Sur une case d'EAU : la terre voisine avance (sable), écume, puis haut-fond tramé."""
    out = {}
    B = bayer(TS, TS)
    sp = np.array(P["sand"], np.uint8)
    sh = np.array(P["shallow"], np.uint8)
    for k, m in masks.items():
        sand = m.astype(bool)
        foam = grow(sand, 1) & ~sand
        near = grow(sand, 6) & ~sand & ~foam
        far = grow(sand, 12) & ~grow(sand, 6)
        far &= B < 0.5                       # bord du haut-fond tramé (un pixel sur deux)
        rgba = np.zeros((TS, TS, 4), np.uint8)
        rgba[sand, :3] = sp[np.clip((B * 3).astype(int), 0, 2)][sand]
        rgba[foam, :3] = (236, 244, 255)
        rgba[near, :3] = sh[np.where(B > 0.5, 2, 1)][near]
        rgba[far, :3] = sh[0]
        rgba[sand | foam | near | far, 3] = 255
        out[k] = Image.fromarray(rgba, "RGBA")
    return out


def coast_land(masks):
    """Sur une case de TERRE face à l'eau : une bande de plage tramée qui se fond dans le terrain."""
    out = {}
    B = bayer(TS, TS)
    sp = np.array(P["sand"], np.uint8)
    for k, m in masks.items():
        beach = m.astype(bool)
        rgba = np.zeros((TS, TS, 4), np.uint8)
        rgba[beach, :3] = sp[np.clip((B * 3).astype(int), 0, 2)][beach]
        rgba[beach, 3] = 255
        out[k] = Image.fromarray(rgba, "RGBA")
    return out


# ------------------------------------------------------------------ sprites (contours noirs)
def outline(im, col=OUTLINE):
    a = np.array(im)
    al = a[:, :, 3] > 0
    ring = np.zeros_like(al)
    ring[1:, :] |= al[:-1, :]; ring[:-1, :] |= al[1:, :]; ring[:, 1:] |= al[:, :-1]; ring[:, :-1] |= al[:, 1:]
    ring &= ~al
    a[ring] = col
    return Image.fromarray(a, "RGBA")


def comp(dst, src, x, y):
    """alpha_composite acceptant des coordonnées négatives (découpe)."""
    sx, sy = max(0, -x), max(0, -y)
    w = min(src.width - sx, dst.width - max(0, x))
    h = min(src.height - sy, dst.height - max(0, y))
    if w > 0 and h > 0:
        dst.alpha_composite(src.crop((sx, sy, sx + w, sy + h)), (max(0, x), max(0, y)))


def tree(kind, r):
    """Un arbre isolé (petit sprite), sans contour (ajouté sur le groupe)."""
    im = Image.new("RGBA", (12, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pal = {"decid": [(20, 76, 20), (36, 112, 28), (68, 148, 40), (120, 188, 72)],
           "decid_dark": [(16, 56, 28), (28, 84, 40), (48, 112, 52), (88, 148, 76)],
           "jungle": [(12, 60, 28), (20, 92, 36), (40, 128, 48), (84, 168, 64)],
           "conifer": [(10, 48, 32), (18, 72, 44), (32, 100, 56), (64, 132, 72)],
           "palm": [(28, 92, 28), (48, 128, 36), (84, 164, 52), (140, 196, 84)],
           "scrub": [(80, 92, 36), (108, 120, 48), (136, 148, 64), (172, 176, 92)]}[kind]
    trunk = (96, 60, 28)
    if kind == "conifer":
        d.line((5, 10, 5, 13), fill=trunk)
        for i, (w, y) in enumerate(((5, 0), (7, 3), (9, 6))):
            d.polygon([(5, y), (5 - w // 2, y + 4), (5 + w // 2, y + 4)], fill=pal[1])
            d.line((5 - w // 2 + 1, y + 4, 5, y + 1), fill=pal[3])
        d.line((6, 2, 7, 10), fill=pal[0])
    elif kind == "palm":
        d.line((5, 6, 6, 13), fill=trunk); d.point((6, 9), fill=(140, 96, 48))
        for dx, dy in ((-5, 2), (5, 2), (-4, -1), (4, -1), (0, -3)):
            d.line((5, 5, 5 + dx, 5 + dy), fill=pal[2])
        d.point((5, 5), fill=pal[3]); d.point((4, 4), fill=pal[3])
    elif kind == "scrub":
        d.ellipse((2, 6, 9, 12), fill=pal[1]); d.ellipse((3, 6, 6, 9), fill=pal[3])
        d.point((7, 11), fill=pal[0])
    else:
        d.line((5, 9, 5, 13), fill=trunk); d.point((6, 12), fill=(64, 40, 20))
        d.ellipse((0, 0, 10, 10), fill=pal[1])
        d.ellipse((6, 4, 10, 10), fill=pal[0])
        d.ellipse((1, 1, 6, 6), fill=pal[2])
        d.point((3, 2), fill=pal[3]); d.point((2, 3), fill=pal[3]); d.point((4, 2), fill=pal[3])
    return im


def forest(kind, seed):
    """Canopée continue et raccordable : des dizaines d'arbres qui se chevauchent, sol sombre dessous."""
    r = random.Random(seed)
    ground = {"palm": (60, 92, 36), "scrub": (120, 120, 60), "conifer": (14, 44, 28)}.get(kind, (16, 52, 18))
    im = Image.new("RGBA", (TS, TS), ground + (255,))
    n = {"scrub": 10, "palm": 14}.get(kind, 18)
    spots = []
    for _ in range(n):
        spots.append((r.randrange(TS), r.randrange(TS)))
    spots.sort(key=lambda p: p[1])
    layer = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    for x, y in spots:
        t = tree(kind, r)
        for dx in (-TS, 0, TS):
            for dy in (-TS, 0, TS):
                comp(layer, t, x - 6 + dx, y - 9 + dy)
    # contour sombre entre les arbres (lecture « années 90 »)
    a = np.array(layer)
    al = a[:, :, 3] > 0
    ring = grow(al, 1) & ~al
    a[ring] = (8, 28, 12, 255) if kind != "scrub" else (70, 70, 30, 255)
    layer = Image.fromarray(a, "RGBA")
    im.alpha_composite(layer)
    return im


def hills(base, seed):
    """Collines : deux ou trois croupes larges, ombrées par tramage, contour brun sombre."""
    r = random.Random(seed)
    yy, xx = np.mgrid[0:TS, 0:TS].astype(float)
    B = bayer(TS, TS)
    body = np.array([(96, 70, 34), (132, 98, 50), (164, 128, 72), (196, 164, 104)], np.uint8)
    a = np.zeros((TS, TS, 4), np.uint8)
    mounds = [(10 + r.randint(-1, 1), 22, 11, 11), (23 + r.randint(-1, 1), 20, 10, 10), (16, 31, 13, 8)]
    for cx, cy, rx, ry in mounds:
        inside = (((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1) & (yy <= cy)
        # éclairage venant du haut à gauche
        lx = -(xx - cx) / rx * 0.7 - (yy - cy) / ry * 0.5
        v = np.clip(0.5 + 0.45 * lx, 0, 1)
        idx = np.clip(np.floor(v * 3 + B).astype(int), 0, 3)
        ring = grow(inside, 1) & ~inside & (yy <= cy)
        a[ring] = (60, 40, 18, 255)
        a[inside, :3] = body[idx][inside]
        a[inside, 3] = 255
    return Image.fromarray(a, "RGBA")


def mound(r):
    """Une croupe de colline (sprite 14x9) éclairée en haut à gauche."""
    w, h = 20, 11
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    B = bayer(w, h)
    cx, cy, rx, ry = 9.5, 10.5, 8.5 + r.random(), 9.5
    inside = (((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2) <= 1
    body = np.array([(92, 66, 30), (128, 94, 46), (160, 124, 68), (192, 160, 100)], np.uint8)
    v = np.clip(0.55 - (xx - cx) / rx * 0.45 - (yy - cy) / ry * 0.35, 0, 1)
    idx = np.clip(np.floor(v * 3 + B).astype(int), 0, 3)
    a = np.zeros((h, w, 4), np.uint8)
    a[inside, :3] = body[idx][inside]
    a[inside, 3] = 255
    return Image.fromarray(a, "RGBA")


def hills_tile(seed):
    """Terrain de collines raccordable : croupes serrées sur un sol brun-vert."""
    r = random.Random(seed)
    rng = np.random.default_rng(seed)
    v = tile_noise(rng, cells=4, octaves=2)
    im = Image.fromarray(np.dstack([dither_shades(v, [(84, 112, 40), (104, 128, 48), (128, 144, 60)]),
                                    np.full((TS, TS), 255, np.uint8)]), "RGBA")
    layer = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    spots = [(4 + r.randint(-1, 1), 9), (20 + r.randint(-1, 1), 7), (12 + r.randint(-1, 1), 21),
             (28, 24), (-2, 26)]
    for x, y in sorted(spots, key=lambda p: p[1]):
        m = mound(r)
        for dx in (-TS, 0, TS):
            for dy in (-TS, 0, TS):
                comp(layer, m, x - 10 + dx, y - 5 + dy)
    a = np.array(layer)
    al = a[:, :, 3] > 0
    ring = grow(al, 1) & ~al
    a[ring] = (56, 38, 16, 255)
    im.alpha_composite(Image.fromarray(a, "RGBA"))
    return im


def mountains_tile(seed):
    """Sol rocheux raccordable sous les pics."""
    rng = np.random.default_rng(seed)
    v = tile_noise(rng, cells=4, octaves=3)
    img = dither_shades(v, [(92, 84, 72), (120, 108, 90), (148, 136, 116), (176, 166, 148)])
    return Image.fromarray(np.dstack([img, np.full((TS, TS), 255, np.uint8)]), "RGBA")


def mountain(seed, snowy=True):
    r = random.Random(seed)
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rock = [(84, 76, 72), (120, 112, 104), (160, 152, 140), (200, 192, 180)]
    peaks = [(16 + r.randint(-2, 2), 3 + r.randint(0, 2), 15), (7, 14, 8), (25, 13, 8)]
    for i, (px_, py, half) in enumerate(sorted(peaks, key=lambda p: p[1], reverse=True)):
        base = 31
        d.polygon([(px_, py), (px_ - half, base), (px_ + half, base)], fill=rock[2])
        d.polygon([(px_, py), (px_ + half, base), (px_ + 1, base)], fill=rock[1])
        d.line((px_, py, px_ - half + 2, base - 1), fill=rock[3])
        for _ in range(4):
            yy = r.randint(py + 4, base - 2)
            xx = px_ + r.randint(-(yy - py) // 3, (yy - py) // 3)
            d.point((xx, yy), fill=rock[0])
        if snowy and half > 9:
            s = 5
            d.polygon([(px_, py), (px_ - s, py + s + 1), (px_ - 2, py + s - 1), (px_, py + s + 2),
                       (px_ + 2, py + s - 1), (px_ + s, py + s + 1)], fill=(244, 248, 255))
            d.line((px_ + 1, py + 1, px_ + s - 1, py + s), fill=(176, 192, 220))
    return outline(im)


# ------------------------------------------------------------------ unités
def caravelle():
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    bois, sombre, clair = (128, 76, 34), (84, 48, 20), (184, 128, 64)
    voile, voile_ombre = (244, 240, 228), (196, 190, 176)
    # mâts
    d.line((13, 4, 13, 21), fill=sombre)
    d.line((21, 2, 21, 21), fill=sombre)
    # voile latine (triangle) sur le mât avant, voile carrée sur le grand mât
    d.polygon([(12, 5), (12, 18), (5, 18)], fill=voile)
    d.line((11, 8, 11, 17), fill=voile_ombre)
    d.polygon([(15, 5), (27, 5), (28, 17), (15, 17)], fill=voile)
    d.polygon([(24, 5), (27, 5), (28, 17), (24, 17)], fill=voile_ombre)
    d.line((16, 11, 23, 11), fill=voile_ombre)
    d.line((14, 5, 28, 5), fill=sombre)              # vergue
    d.polygon([(21, 0), (25, 1), (21, 2)], fill=(220, 40, 40))   # flamme en haut du mât
    # coque
    d.polygon([(3, 19), (29, 19), (26, 26), (7, 26)], fill=bois)
    d.line((4, 19, 28, 19), fill=clair)
    d.line((6, 22, 27, 22), fill=sombre)
    d.polygon([(24, 19), (29, 17), (29, 19)], fill=bois)      # château arrière
    for x in (9, 14, 19):
        d.point((x, 21), fill=(40, 24, 10))              # sabords
    im = outline(im)
    d = ImageDraw.Draw(im)
    # sillage
    for x, y in ((5, 28), (8, 28), (24, 28), (27, 28), (2, 27)):
        d.point((x, y), fill=(236, 244, 255))
    return im


def personnage(habit, chapeau="tricorne", objet=None):
    """Petit personnage de 3/4 : chapeau, visage, habit, jambes ; objet en main."""
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    peau, peau_o = (232, 184, 140), (188, 136, 96)
    h_clair, h_sombre = shade(habit, 1.25), shade(habit, 0.7)
    # jambes et bottes
    d.rectangle((13, 22, 14, 27), fill=(220, 212, 190)); d.rectangle((17, 22, 18, 27), fill=(200, 192, 170))
    d.rectangle((12, 27, 14, 29), fill=(40, 28, 18)); d.rectangle((17, 27, 19, 29), fill=(40, 28, 18))
    # habit (manteau long)
    d.polygon([(12, 13), (19, 13), (20, 23), (11, 23)], fill=habit)
    d.line((12, 14, 11, 22), fill=h_clair)
    d.line((19, 14, 20, 22), fill=h_sombre)
    d.line((15, 14, 15, 22), fill=h_sombre)
    d.point((16, 16), fill=(230, 200, 90)); d.point((16, 19), fill=(230, 200, 90))  # boutons
    # bras
    d.line((11, 14, 9, 20), fill=habit); d.point((9, 21), fill=peau)
    d.line((20, 14, 22, 20), fill=h_sombre); d.point((22, 21), fill=peau)
    # tête
    d.rectangle((13, 8, 18, 12), fill=peau)
    d.line((18, 9, 18, 12), fill=peau_o)
    d.point((14, 10), fill=(40, 30, 20)); d.point((17, 10), fill=(40, 30, 20))
    # chapeau
    if chapeau == "tricorne":
        d.polygon([(10, 8), (21, 8), (19, 5), (12, 5)], fill=(36, 30, 26))
        d.line((11, 8, 20, 8), fill=(70, 60, 50))
    elif chapeau == "large":
        d.rectangle((10, 7, 21, 8), fill=(110, 76, 40)); d.rectangle((13, 4, 18, 7), fill=(130, 90, 48))
    elif chapeau == "shako":
        d.rectangle((13, 3, 18, 8), fill=(30, 30, 40)); d.point((15, 4), fill=(230, 200, 90))
    # objet
    if objet == "mousquet":
        d.line((23, 6, 22, 24), fill=(90, 56, 26)); d.line((23, 4, 23, 8), fill=(170, 170, 180))
    elif objet == "pioche":
        # grande pioche portée sur l'épaule : long manche en diagonale, fer bien visible
        d.line((6, 26, 20, 6), fill=(120, 76, 32))
        d.line((7, 26, 21, 6), fill=(150, 100, 48))
        d.line((16, 3, 25, 9), fill=(196, 196, 206))
        d.line((16, 4, 24, 10), fill=(120, 120, 132))
        d.point((15, 3), fill=(220, 220, 230)); d.point((26, 10), fill=(220, 220, 230))
    elif objet == "baluchon":
        d.ellipse((21, 15, 26, 20), fill=(200, 180, 140)); d.line((22, 21, 24, 14), fill=(110, 70, 30))
    return outline(im)


def colonie(grande):
    """Colonie : maisons de pierre grise. Les toits sont dessinés à part (2e ligne de la planche),
    en niveaux de gris, pour être teintés dans le jeu à la couleur de la nation."""
    murs = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    toits = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    dm, dt = ImageDraw.Draw(murs), ImageDraw.Draw(toits)
    clair, ombre, sombre = (188, 186, 176), (136, 134, 128), (60, 56, 52)

    def maison(x, y, w, h):
        # murs : face éclairée à gauche, face à l'ombre à droite
        dm.rectangle((x, y, x + w - 1, y + h - 1), fill=clair)
        dm.rectangle((x + w * 2 // 3, y, x + w - 1, y + h - 1), fill=ombre)
        dm.rectangle((x + 2, y + h - 4, x + 3, y + h - 1), fill=sombre)       # porte
        dm.point((x + w - 3, y + 2), fill=(70, 90, 120))                      # fenêtre
        for i in range(0, w, 3):                                              # joints des pierres
            dm.point((x + i, y + h // 2), fill=ombre)
        # toit (gris = sera teinté) : pente claire à gauche, sombre à droite
        haut = y - (w // 2)
        dt.polygon([(x - 1, y), (x + w // 2, haut), (x + w, y)], fill=(255, 255, 255, 255))
        dt.polygon([(x + w // 2, haut), (x + w, y), (x + w // 2, y)], fill=(165, 165, 165, 255))
        dm.polygon([(x - 1, y), (x + w // 2, haut), (x + w, y)], fill=(1, 1, 1, 255))   # réserve la place

    if grande:
        maisons = [(17, 9, 9, 7), (3, 14, 10, 8), (20, 20, 10, 8), (8, 22, 11, 8)]
    else:
        maisons = [(14, 12, 9, 7), (5, 19, 10, 8), (17, 21, 10, 7)]
    for m in sorted(maisons, key=lambda m: m[1]):
        maison(*m)
    # contour commun aux murs et aux toits
    a = np.array(murs)
    t = np.array(toits)
    occupe = (a[:, :, 3] > 0) | (t[:, :, 3] > 0)
    ring = grow(occupe, 1) & ~occupe
    a[ring] = OUTLINE
    # là où il y a un toit, on retire le pixel « réservé » des murs
    a[t[:, :, 3] > 0] = (0, 0, 0, 0)
    return Image.fromarray(a, "RGBA"), Image.fromarray(t, "RGBA")


# ------------------------------------------------------------------ aménagements des pionniers
def labour(seed):
    """Sillons de labour (calque transparent posé sur le terrain)."""
    r = random.Random(seed)
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    terre, creux, crete = (122, 84, 44, 255), (84, 56, 28, 255), (164, 124, 74, 255)
    d.rectangle((3, 3, TS - 4, TS - 4), fill=terre)
    for y in range(5, TS - 4, 4):
        dec = r.randint(-1, 1)
        d.line((4, y + dec, TS - 5, y + dec - 1), fill=creux)
        d.line((4, y + dec + 1, TS - 5, y + dec), fill=crete)
    # bord irrégulier, tramé, pour que le champ se fonde dans le terrain
    a = np.array(im)
    B = bayer(TS, TS)
    yy, xx = np.mgrid[0:TS, 0:TS]
    bord = np.minimum(np.minimum(xx - 3, TS - 4 - xx), np.minimum(yy - 3, TS - 4 - yy))
    a[(bord < 2) & (B > 0.5)] = (0, 0, 0, 0)
    # quelques pousses vertes
    for _ in range(6):
        x, y = r.randint(5, TS - 6), r.randint(5, TS - 6)
        if a[y, x, 3]:
            a[y, x] = (96, 150, 52, 255)
    return Image.fromarray(a, "RGBA")


ORDRE_DIRS = ["N", "E", "S", "O", "NE", "SE", "SO", "NO"]


def routes():
    """9 calques : un tronçon du centre vers chacune des 8 directions, puis le carrefour central."""
    c = TS // 2
    bout = {"N": (c, -1), "E": (TS, c), "S": (c, TS), "O": (-1, c),
            "NE": (TS, -1), "SE": (TS, TS), "SO": (-1, TS), "NO": (-1, -1)}
    bord, terre, clair = (84, 58, 30, 255), (150, 112, 64, 255), (182, 146, 94, 255)
    images = []
    for k in ORDRE_DIRS + ["centre"]:
        im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if k == "centre":
            d.ellipse((c - 4, c - 4, c + 3, c + 3), fill=bord)
            d.ellipse((c - 3, c - 3, c + 2, c + 2), fill=terre)
            d.point((c - 1, c - 1), fill=clair)
        else:
            x, y = bout[k]
            d.line((c, c, x, y), fill=bord, width=6)
            d.line((c, c, x, y), fill=terre, width=4)
            d.line((c, c, x, y), fill=clair, width=1)
        images.append(im)
    return images


# Même ordre que Regles.ORDRE_SPECIALITES (scripts/regles.gd) : une ligne par spécialité.
SPECIALITES = [
    ('', 'Colon libre', (232, 228, 214)),
    ('pionnier', 'Pionnier expert', (176, 90, 40)),
    ('eclaireur', 'Éclaireur expert', (100, 120, 50)),
    ('fermier', 'Fermier expert', (176, 140, 60)),
    ('pecheur', 'Pêcheur expert', (60, 110, 150)),
    ('bucheron', 'Bûcheron expert', (150, 50, 40)),
    ('trappeur', 'Trappeur expert', (120, 100, 70)),
    ('mineur', 'Mineur expert', (90, 90, 96)),
    ('argentier', "Mineur d'argent", (170, 172, 186)),
    ('sucrier', 'Planteur de canne', (110, 160, 80)),
    ('tabaculteur', 'Planteur de tabac', (140, 110, 50)),
    ('cotonnier', 'Planteur de coton', (214, 206, 150)),
    ('charpentier', 'Maître charpentier', (160, 110, 50)),
    ('forgeron', 'Maître forgeron', (70, 70, 76)),
    ('armurier', 'Maître armurier', (80, 90, 120)),
    ('distillateur', 'Maître distillateur', (130, 70, 40)),
    ('tabagiste', 'Maître tabagiste', (110, 80, 50)),
    ('tisserand', 'Maître tisserand', (190, 80, 100)),
    ('pelletier', 'Maître pelletier', (130, 90, 60)),
    ('homme_etat', "Homme d'État", (60, 50, 90)),
    ('predicateur', 'Prédicateur', (40, 36, 36)),
    ('serviteur', 'Serviteur sous contrat', (150, 140, 120)),
    ('criminel', 'Petit criminel', (110, 100, 90)),
    ('converti', 'Converti', (176, 120, 80)),
    ('veteran', 'Soldat vétéran', (40, 78, 190)),
    ('continental', 'Armée continentale', (26, 40, 96)),
    ('royal', 'Troupes royales', (196, 34, 30)),
]


def cavalier(habit, arme=True, chapeau="shako"):
    """Cavalier sur un cheval brun, habit de sa spécialité.
    Dragon : shako et mousquet. Éclaireur : chapeau de sa spécialité, sans arme."""
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    robe, robe_o, criniere = (132, 84, 44), (92, 56, 28), (52, 32, 18)
    # cheval vu de profil, tête à droite
    d.rectangle((6, 16, 23, 22), fill=robe)                       # corps
    d.line((6, 22, 23, 22), fill=robe_o)
    d.polygon([(22, 17), (27, 10), (30, 11), (29, 14), (25, 19)], fill=robe)   # encolure et tête
    d.point((28, 11), fill=(20, 12, 6))                            # œil
    d.line((23, 12, 25, 10), fill=criniere); d.line((22, 14, 24, 12), fill=criniere)
    d.line((5, 16, 3, 22), fill=criniere)                          # queue
    for x in (7, 10, 19, 22):                                      # jambes et sabots
        d.line((x, 23, x, 28), fill=robe_o)
        d.point((x, 29), fill=(30, 20, 12))
    # cavalier
    h_clair, h_sombre = shade(habit, 1.25), shade(habit, 0.7)
    d.rectangle((12, 9, 17, 16), fill=habit)
    d.line((12, 9, 12, 15), fill=h_clair); d.line((17, 9, 17, 16), fill=h_sombre)
    d.line((13, 16, 13, 20), fill=(220, 212, 190))                 # jambe (culotte) et botte
    d.rectangle((12, 20, 14, 21), fill=(40, 28, 18))
    d.rectangle((13, 4, 17, 8), fill=(232, 184, 140))              # tête
    d.point((16, 6), fill=(40, 30, 20))
    if chapeau == "shako":
        d.rectangle((13, 0, 17, 4), fill=(30, 30, 40)); d.point((15, 1), fill=(230, 200, 90))
    elif chapeau == "tricorne":
        d.polygon([(11, 4), (19, 4), (18, 1), (12, 1)], fill=(36, 30, 26))
    else:   # chapeau large
        d.rectangle((11, 3, 19, 4), fill=(110, 76, 40)); d.rectangle((13, 1, 17, 3), fill=(130, 90, 48))
    if arme:
        d.line((19, 2, 18, 17), fill=(90, 56, 26)); d.line((19, 1, 19, 4), fill=(170, 170, 180))  # mousquet
    else:
        d.line((19, 11, 21, 13), fill=(232, 184, 140))   # bras tendu tenant les rênes
    return outline(im)


def personnages():
    """personnages.png : une LIGNE par spécialité (couleur de l'habit),
    une COLONNE par équipement :
      0 = sans équipement · 1 = outils (pionnier) · 2 = 50 mousquets (soldat)
      3 = 50 mousquets + 50 chevaux (dragon) · 4 = 50 chevaux (éclaireur)"""
    images = []
    for cle, _nom, couleur in SPECIALITES:
        chapeau = "tricorne" if cle == "" else "large"
        images.append(personnage(couleur, chapeau, "baluchon" if cle == "" else None))
        images.append(personnage(couleur, chapeau, "pioche"))
        images.append(personnage(couleur, "shako", "mousquet"))
        images.append(cavalier(couleur))
        images.append(cavalier(couleur, arme=False, chapeau=chapeau))
    return images


def unites():
    # Chaque unité a sa couleur ET sa silhouette, pour se reconnaître au premier coup d'œil.
    # L'apparence dépend de la SPÉCIALITÉ (la couleur de l'habit) et de l'ÉQUIPEMENT (l'objet) :
    #   0 caravelle · 1 colon · 2 soldat · 3 pionnier expert avec outils
    #   4 pionnier expert sans outils · 5 colon avec outils (pionnier ordinaire)
    lin, marron = (196, 182, 140), (176, 90, 40)
    return [caravelle(),
            personnage(lin, "tricorne", "baluchon"),
            personnage((40, 70, 170), "shako", "mousquet"),
            personnage(marron, "large", "pioche"),
            personnage(marron, "large", None),
            personnage(lin, "tricorne", "pioche"),
            artillerie(),
            navire("marchand"), navire("galion"), navire("corsaire"), navire("fregate"),
            chariot()]


def chariot():
    """Chariot bâché tiré par un cheval (index 11 de unites.png)."""
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    toile, toile_o = (234, 226, 200), (190, 180, 152)
    bois, bois_o = (128, 80, 38), (84, 50, 22)
    robe, robe_o, criniere = (132, 84, 44), (92, 56, 28), (52, 32, 18)
    # la bâche (demi-cercle) et ses arceaux
    d.pieslice((2, 6, 20, 26), 180, 360, fill=toile)
    d.rectangle((2, 15, 20, 17), fill=toile)
    for x in (6, 11, 16):
        d.line((x, 8, x, 17), fill=toile_o)
    # la caisse et les roues
    d.rectangle((1, 17, 21, 21), fill=bois)
    d.line((1, 21, 21, 21), fill=bois_o)
    for cx in (5, 17):
        d.ellipse((cx - 4, 19, cx + 4, 27), fill=bois_o)
        d.ellipse((cx - 2, 21, cx + 2, 25), fill=bois)
        d.point((cx, 23), fill=(40, 26, 12))
    d.line((21, 19, 25, 19), fill=bois_o)                         # timon
    # le cheval, à droite
    d.rectangle((23, 14, 29, 19), fill=robe)
    d.line((23, 19, 29, 19), fill=robe_o)
    d.polygon([(28, 15), (31, 9), (31, 13), (30, 16)], fill=robe)
    d.line((29, 10, 28, 13), fill=criniere)
    for x in (24, 28):
        d.line((x, 20, x, 26), fill=robe_o)
        d.point((x, 27), fill=(30, 20, 12))
    return outline(im)


def navire(genre):
    """Les autres navires (index 7 à 10 de unites.png), sur le modèle de la caravelle :
    marchand (2 mâts, coque ventrue), galion (3 mâts, haut château), corsaire (voiles
    sombres, coque fine), frégate (3 mâts, deux rangées de sabords)."""
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    bois, sombre, clair = (128, 76, 34), (84, 48, 20), (184, 128, 64)
    if genre == "corsaire":
        voile, voile_ombre = (96, 94, 100), (66, 64, 70)
        bois, sombre, clair = (70, 50, 36), (40, 28, 20), (110, 80, 56)
    else:
        voile, voile_ombre = (244, 240, 228), (196, 190, 176)
    mats = {"marchand": [11, 20], "galion": [8, 16, 24], "corsaire": [12, 21], "fregate": [8, 16, 24]}[genre]
    haut = {"marchand": 3, "galion": 1, "corsaire": 4, "fregate": 1}[genre]
    for i, x in enumerate(mats):
        d.line((x, haut, x, 21), fill=sombre)
        # voile carrée sur chaque mât ; la plus grande au milieu
        h = 12 if (len(mats) == 3 and i == 1) else 10
        y0 = haut + 2
        d.rectangle((x - 3, y0, x + 3, y0 + h), fill=voile)
        d.rectangle((x + 1, y0, x + 3, y0 + h), fill=voile_ombre)
        d.line((x - 4, y0, x + 4, y0), fill=sombre)                     # vergue
    flamme = (20, 20, 20) if genre == "corsaire" else (220, 40, 40)
    d.polygon([(mats[-1], haut - 1), (mats[-1] + 4, haut), (mats[-1], haut + 1)], fill=flamme)
    # coque
    if genre in ("galion", "fregate"):
        d.polygon([(1, 19), (30, 18), (27, 27), (5, 27)], fill=bois)
        d.polygon([(23, 15), (31, 15), (30, 19), (23, 19)], fill=bois)    # château arrière
        d.line((23, 15, 31, 15), fill=clair)
    elif genre == "marchand":
        d.polygon([(3, 19), (29, 19), (26, 27), (6, 27)], fill=bois)
    else:   # corsaire : coque basse et fine
        d.polygon([(2, 20), (30, 20), (26, 25), (6, 25)], fill=bois)
    d.line((3, 19, 28, 19), fill=clair)
    d.line((6, 22, 27, 22), fill=sombre)
    sabords = {"marchand": [10, 18], "galion": [7, 13, 19], "corsaire": [9, 15, 21],
               "fregate": [5, 9, 13, 17, 21, 25]}[genre]
    for x in sabords:
        d.point((x, 21), fill=(40, 24, 10))
        if genre == "fregate":
            d.point((x, 24), fill=(40, 24, 10))
    im = outline(im)
    d = ImageDraw.Draw(im)
    for x, y in ((4, 29), (8, 29), (24, 29), (28, 29)):
        d.point((x, y), fill=(236, 244, 255))
    return im


def artillerie():
    """Un canon sur son affût, vu de profil (index 6 de unites.png)."""
    im = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    bronze, bronze_c, bronze_o = (150, 118, 60), (204, 170, 96), (96, 72, 34)
    bois, bois_o = (116, 72, 34), (72, 44, 20)
    d.polygon([(6, 22), (22, 18), (24, 22), (8, 25)], fill=bois)          # affût
    d.line((8, 25, 24, 22), fill=bois_o)
    d.line((3, 26, 9, 23), fill=bois_o)                                  # flèche (crosse)
    d.rectangle((10, 13, 27, 17), fill=bronze)                           # fût du canon
    d.line((10, 13, 27, 13), fill=bronze_c)
    d.line((10, 17, 27, 17), fill=bronze_o)
    d.rectangle((26, 12, 28, 18), fill=bronze_o)                         # bouche
    d.ellipse((7, 13, 11, 17), fill=bronze)                              # culasse
    d.ellipse((12, 18, 22, 28), fill=bois)                               # roue
    d.ellipse((14, 20, 20, 26), fill=bois_o)
    d.point((17, 23), fill=(200, 190, 160))
    for x, y in ((17, 18), (17, 27), (12, 23), (22, 23)):
        d.point((x, y), fill=(40, 26, 12))                               # bandage de fer
    return outline(im)


def atlas(images, cols):
    rows = (len(images) + cols - 1) // cols
    w, h = images[0].size
    a = Image.new("RGBA", (cols * w, rows * h), (0, 0, 0, 0))
    for i, im in enumerate(images):
        a.paste(im, ((i % cols) * w, (i // cols) * h))
    return a


# ------------------------------------------------------------------ Amérindiens
def village(kind):
    """Village amérindien. Comme pour les colonies : la base (ligne 0 de la planche) et,
    à part, les parties en niveaux de gris (ligne 1) teintées dans le jeu à la couleur de la tribu.
    kind : "camp" (tipis), "village" (maisons longues), "ville" (pyramide à degrés), "brave" (guerrier)."""
    base = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    teinte = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
    db, dt = ImageDraw.Draw(base), ImageDraw.Draw(teinte)
    blanc, gris = (255, 255, 255, 255), (170, 170, 170, 255)
    if kind == "camp":
        cuir, cuir_o, cuir_c = (196, 164, 112), (140, 108, 66), (226, 204, 156)
        for x0, y0, h in ((3, 22, 13), (17, 27, 15), (11, 15, 11)):
            # tipi : triangle de peau, côté droit à l'ombre, porte sombre, perches qui dépassent
            db.polygon([(x0, y0), (x0 + h * 3 // 4, y0 - h), (x0 + h * 3 // 2, y0)], fill=cuir)
            db.polygon([(x0 + h * 3 // 4, y0 - h), (x0 + h * 3 // 2, y0), (x0 + h * 3 // 4, y0)], fill=cuir_o)
            db.line((x0 + 1, y0, x0 + h * 3 // 4, y0 - h + 1), fill=cuir_c)
            db.line((x0 + h * 3 // 4 - 2, y0 - h - 3, x0 + h * 3 // 4, y0 - h), fill=(90, 60, 34))
            db.line((x0 + h * 3 // 4 + 2, y0 - h - 3, x0 + h * 3 // 4, y0 - h), fill=(90, 60, 34))
            db.polygon([(x0 + h * 3 // 4 - 2, y0), (x0 + h * 3 // 4, y0 - 4), (x0 + h * 3 // 4 + 2, y0)],
                       fill=(60, 40, 22))
            # bande peinte aux couleurs de la tribu
            yb = y0 - h // 2
            dt.line((x0 + h * 3 // 8 + 1, yb, x0 + h * 9 // 8 - 1, yb), fill=blanc)
            dt.line((x0 + h * 3 // 8 + 2, yb + 1, x0 + h * 9 // 8 - 2, yb + 1), fill=gris)
        db.point((14, 29), fill=(240, 140, 40)); db.point((15, 28), fill=(250, 210, 90))   # feu
    elif kind == "village":
        ecorce, ecorce_o, ecorce_c = (132, 92, 52), (92, 62, 34), (172, 128, 80)
        for x0, y0, w in ((2, 10, 16), (14, 18, 16), (4, 23, 13)):
            # maison longue : toit arrondi d'écorce, nervures, porte au milieu
            db.rectangle((x0, y0 + 2, x0 + w - 1, y0 + 7), fill=ecorce)
            db.rectangle((x0 + 1, y0, x0 + w - 2, y0 + 2), fill=ecorce_c)
            db.line((x0, y0 + 7, x0 + w - 1, y0 + 7), fill=ecorce_o)
            for xx in range(x0 + 3, x0 + w - 1, 3):
                db.line((xx, y0 + 1, xx, y0 + 6), fill=ecorce_o)
            db.rectangle((x0 + w // 2 - 1, y0 + 4, x0 + w // 2, y0 + 7), fill=(50, 32, 18))
        # mât et fanion de la tribu
        db.line((27, 2, 27, 16), fill=(70, 46, 26))
        dt.polygon([(28, 2), (31, 4), (28, 6)], fill=blanc)
        dt.point((28, 5), fill=gris)
    elif kind == "ville":
        pierre, pierre_o, pierre_c = (190, 178, 150), (130, 120, 98), (226, 216, 192)
        for i, (w, h) in enumerate(((24, 5), (18, 5), (12, 5), (7, 4))):
            y = 28 - 5 * (i + 1)
            x = 16 - w // 2
            db.rectangle((x, y, x + w - 1, y + h - 1), fill=pierre)
            db.rectangle((x + w * 2 // 3, y, x + w - 1, y + h - 1), fill=pierre_o)
            db.line((x, y, x + w - 1, y), fill=pierre_c)
        db.rectangle((14, 9, 17, 27), fill=(150, 136, 110))     # escalier
        for y in range(10, 27, 2):
            db.line((14, y, 17, y), fill=(120, 108, 88))
        # temple au sommet, toit aux couleurs de la tribu
        dt.rectangle((12, 4, 19, 7), fill=blanc)
        dt.rectangle((16, 4, 19, 7), fill=gris)
        dt.polygon([(11, 4), (15, 1), (20, 4)], fill=blanc)
        # deux petites maisons au pied
        for hx in (1, 25):
            db.rectangle((hx, 23, hx + 5, 28), fill=(200, 186, 150))
            db.rectangle((hx, 22, hx + 5, 23), fill=(150, 130, 100))
            db.point((hx + 2, 27), fill=(60, 40, 22))
    elif kind == "ruines":
        # Ruines d'une cité oubliée : colonnes brisées, blocs épars, herbes folles.
        # (Rien à teinter : la ligne 1 reste vide.)
        pierre, pierre_o, pierre_c = (176, 168, 146), (120, 114, 98), (214, 206, 184)
        herbe = (78, 120, 46)
        db.rectangle((4, 24, 27, 27), fill=pierre_o)                     # dallage
        db.line((4, 24, 27, 24), fill=pierre)
        for x, h in ((6, 14), (13, 8), (20, 16), (25, 6)):              # colonnes brisées
            db.rectangle((x, 24 - h, x + 2, 23), fill=pierre)
            db.line((x + 2, 24 - h, x + 2, 23), fill=pierre_o)
            db.line((x, 24 - h, x + 1, 24 - h), fill=pierre_c)
            db.point((x + 1, 25 - h), fill=pierre_o)
        db.rectangle((5, 8, 15, 10), fill=pierre)                        # linteau encore debout
        db.line((5, 10, 15, 10), fill=pierre_o)
        for x, y in ((10, 27), (17, 26), (28, 25), (2, 26)):            # blocs tombés
            db.rectangle((x, y, x + 2, y + 2), fill=pierre_o)
            db.point((x, y), fill=pierre_c)
        for x, y in ((3, 23), (9, 22), (16, 23), (23, 22), (27, 23), (12, 21)):   # herbes
            db.line((x, y, x, y + 2), fill=herbe)
            db.point((x + 1, y + 1), fill=herbe)
    else:   # brave : guerrier à pied avec un arc, plume et pagne aux couleurs de la tribu
        peau, peau_o = (190, 120, 76), (146, 86, 50)
        db.rectangle((13, 22, 14, 28), fill=peau); db.rectangle((17, 22, 18, 28), fill=peau_o)
        db.rectangle((12, 28, 14, 29), fill=(120, 80, 40)); db.rectangle((17, 28, 19, 29), fill=(120, 80, 40))
        db.rectangle((12, 12, 19, 19), fill=peau)                 # torse
        db.line((19, 13, 19, 19), fill=peau_o)
        db.line((11, 13, 9, 19), fill=peau); db.line((20, 13, 22, 19), fill=peau_o)   # bras
        db.rectangle((13, 6, 18, 11), fill=peau)                  # tête
        db.rectangle((13, 5, 18, 7), fill=(30, 24, 20))           # cheveux
        db.line((13, 7, 13, 12), fill=(30, 24, 20))
        db.point((14, 9), fill=(30, 20, 12)); db.point((17, 9), fill=(30, 20, 12))
        # arc et carquois
        db.arc((20, 6, 28, 26), 270, 90, fill=(120, 76, 32))
        db.line((24, 6, 24, 26), fill=(220, 210, 180))
        db.line((10, 10, 13, 15), fill=(110, 70, 30))
        # partie teintée : plume, bandeau, pagne
        dt.line((16, 0, 16, 4), fill=blanc); dt.point((17, 1), fill=gris)
        dt.line((13, 6, 18, 6), fill=blanc)
        dt.rectangle((12, 19, 19, 22), fill=blanc)
        dt.rectangle((16, 19, 19, 22), fill=gris)
    # contour commun ; là où il y a de la teinte, la base est vide
    a, t = np.array(base), np.array(teinte)
    occupe = (a[:, :, 3] > 0) | (t[:, :, 3] > 0)
    a[grow(occupe, 1) & ~occupe] = OUTLINE
    a[t[:, :, 3] > 0] = (0, 0, 0, 0)
    return Image.fromarray(a, "RGBA"), Image.fromarray(t, "RGBA")


def villages():
    """villages.png : colonnes camp, village, ville, brave, ruines ;
    ligne 0 = base, ligne 1 = à teinter."""
    v = [village(k) for k in ("camp", "village", "ville", "brave", "ruines")]
    return atlas([x[0] for x in v] + [x[1] for x in v], 5)


if __name__ == "__main__":
    names = ["ocean", "highseas", "shallow"] + LAND
    tex = {n: [texture(n, i + 1, v) for v in range(4)] for i, n in enumerate(names)}
    atlas([im for n in names for im in tex[n]], 4).save(f"{OUT}/terrains.png")
    order = ["N", "E", "S", "O", "NE", "SE", "SO", "NO"]
    land_m = [fringe_masks(seed=10 + v) for v in range(3)]
    water_in = [fringe_masks(seed=20 + v, depth=6.0, wobble=7.0) for v in range(3)]
    land_out = [fringe_masks(seed=30 + v, depth=5.0, wobble=7.0) for v in range(3)]
    beach_m = [fringe_masks(seed=40 + v, depth=5.0, wobble=5.0) for v in range(3)]
    # masques : blanc, l'information est dans la transparence (canal alpha), comme l'attend Godot
    def alpha_mask(m):
        a = np.zeros((TS, TS, 4), np.uint8)
        a[:, :, :3] = 255
        a[:, :, 3] = m * 255
        return Image.fromarray(a, "RGBA")
    atlas([alpha_mask(m[k]) for m in land_m for k in order], 8).save(f"{OUT}/masques_franges.png")
    atlas([coast_water(m)[k] for m in land_out for k in order], 8).save(f"{OUT}/cotes_eau.png")
    atlas([coast_land(m)[k] for m in beach_m for k in order], 8).save(f"{OUT}/cotes_terre.png")
    kinds = ["decid", "decid_dark", "jungle", "conifer", "palm", "scrub"]
    atlas([forest(k, s) for k in kinds for s in range(4)], 4).save(f"{OUT}/forets.png")
    atlas([hills_tile(s) for s in range(4)] + [mountains_tile(s) for s in range(4)], 4).save(f"{OUT}/reliefs_sols.png")
    atlas([mountain(s) for s in range(4)] + [mountain(s + 9, False) for s in range(4)], 4).save(f"{OUT}/montagnes.png")
    atlas(unites(), 6).save(f"{OUT}/unites.png")
    atlas(personnages(), 5).save(f"{OUT}/personnages.png")
    atlas([labour(s) for s in range(2)], 2).save(f"{OUT}/labours.png")
    atlas(routes(), 9).save(f"{OUT}/routes.png")
    petite, grande = colonie(False), colonie(True)
    # ligne 0 : murs (petite, grande) ; ligne 1 : toits à teinter (petite, grande)
    atlas([petite[0], grande[0], petite[1], grande[1]], 2).save(f"{OUT}/colonies.png")
    villages().save(f"{OUT}/villages.png")
    print("ok")
