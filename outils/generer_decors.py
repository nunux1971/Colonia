"""Les graphismes de la CARTE de Nouveau Monde (sols, transitions, côtes, arbres, reliefs).

Lancer :  python3 outils/generer_decors.py      (nécessite numpy et pillow)
Sortie :  assets/tuiles/ (sols.png, masques_eau.png, masques_sol.png, cotes.png,
          decors.png, labours.png, routes.png, ressources.png)

LA GRILLE DUALE
---------------
On ne dessine pas la carte case par case, mais par « cases duales » : des carrés de
32 × 32 pixels décalés d'une demi-case, dont les 4 COINS sont les centres de 4 cases
de la carte. Chaque case duale ne dépend que de ses 4 coins : 16 combinaisons
possibles (terre ou eau à chaque coin). Pour chacune, on calcule à l'avance la forme
de la côte : une fonction continue (interpolation entre les 4 coins + un peu de
bruit) coupée à un seuil. Comme deux cases duales voisines partagent 2 coins et le
même bruit, leurs bords se raccordent exactement : la côte est une courbe continue
qui ne suit plus le quadrillage.

Le bruit est périodique sur 64 pixels (2 cases) : une case duale prend une des
4 « fenêtres » de ce bruit selon la parité de sa position, ce qui varie les formes
sans jamais créer de raccord.

Les sols sont des textures de 128 × 128 pixels raccordables (4 × 4 cases) : on
ne voit jamais la même tuile répétée deux fois côte à côte.
"""
import os, math, random
import numpy as np
from PIL import Image

T = 32                       # taille d'une case
GRANDE = 128                 # taille d'une texture de sol (4 × 4 cases)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "tuiles")
os.makedirs(OUT, exist_ok=True)

BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16


def bayer(h, w):
    return np.tile(BAYER4, (h // 4 + 1, w // 4 + 1))[:h, :w]


# ====================================================================== bruits

def bruit_periodique(rng, taille, cellules, octaves=3, persistance=0.5):
    """Bruit de valeur raccordable : le motif se répète exactement tous les `taille` pixels."""
    acc = np.zeros((taille, taille))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = cellules * 2 ** o
        g = rng.random((c, c))
        p = np.arange(taille) * c / taille
        i0 = np.floor(p).astype(int)
        f = p - i0
        f = f * f * (3 - 2 * f)
        i1 = (i0 + 1) % c
        a = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]
        b = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
        acc += amp * (a * (1 - f)[:, None] + b * f[:, None])
        tot += amp
        amp *= persistance
    acc /= tot
    return (acc - acc.min()) / (acc.max() - acc.min() + 1e-9)


def posteriser(v, teintes, tramage=0.35):
    """v ∈ [0,1] → couleurs de la palette. Le tramage n'agit qu'aux frontières entre
    deux teintes (sur une bande de largeur `tramage`) : de grands aplats nets, comme
    un graphiste les aurait peints, avec un damier seulement aux transitions."""
    n = len(teintes)
    x = v * n
    i = np.floor(x).astype(int)
    frac = x - i
    seuil = 1 - tramage / 2 + (bayer(*v.shape) - 0.5) * tramage
    i = np.where(frac > seuil, i + 1, i)
    i = np.clip(i, 0, n - 1)
    return np.array(teintes, dtype=np.uint8)[i]


def teinte(c, f):
    return tuple(max(0, min(255, int(round(v * f)))) for v in c[:3])


def melange(a, b, t):
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3))


# ====================================================================== sols

# Palettes : du plus sombre au plus clair. Inspirées des jeux VGA de 1994, mais
# plus douces (moins saturées) pour un rendu agréable en grand.
PAL = {
    "haute_mer": [(16, 34, 92), (20, 42, 106), (24, 50, 118)],
    "ocean":     [(22, 54, 128), (28, 64, 142), (34, 74, 154)],
    "plaine":    [(150, 146, 62), (172, 164, 72), (192, 182, 86), (210, 198, 104)],
    "herbage":   [(54, 104, 44), (66, 122, 50), (82, 138, 58), (100, 154, 68)],
    "prairie":   [(98, 140, 52), (118, 156, 60), (138, 170, 70), (160, 184, 84)],
    "savane":    [(160, 138, 64), (180, 156, 74), (198, 174, 88), (214, 190, 106)],
    "desert":    [(196, 162, 108), (212, 180, 124), (226, 196, 142), (238, 212, 162)],
    "toundra":   [(104, 114, 96), (122, 130, 108), (140, 146, 122), (158, 162, 138)],
    "marais":    [(70, 102, 62), (84, 116, 70), (98, 128, 78), (112, 140, 88)],
    "marecage":  [(42, 70, 48), (52, 82, 54), (62, 94, 60), (74, 106, 66)],
    "arctique":  [(186, 200, 222), (208, 220, 236), (226, 234, 246), (244, 248, 252)],
    "collines":  [(118, 116, 64), (138, 132, 74), (156, 148, 86), (172, 164, 100)],
    "montagnes": [(112, 104, 92), (128, 120, 106), (144, 136, 122), (160, 152, 138)],
    "foret_feuillus":         [(40, 74, 34), (48, 86, 38), (58, 98, 44)],
    "foret_feuillus_sombres": [(32, 60, 34), (40, 70, 38), (48, 80, 44)],
    "foret_jungle":           [(26, 62, 30), (34, 74, 36), (42, 86, 42)],
    "foret_coniferes":        [(38, 64, 44), (46, 74, 50), (56, 86, 58)],
    "foret_palmiers":         [(116, 120, 56), (132, 134, 62), (148, 148, 72)],
    "foret_broussailles":     [(176, 150, 98), (190, 164, 110), (204, 178, 124)],
}
# L'ordre des textures dans sols.png (une texture de 128 × 128 par ligne de la planche)…
SOLS = ["haute_mer", "ocean", "marecage", "marais", "herbage", "prairie", "plaine", "savane",
        "desert", "toundra", "arctique", "foret_broussailles", "foret_palmiers", "foret_feuillus",
        "foret_feuillus_sombres", "foret_jungle", "foret_coniferes", "collines", "montagnes"]
# … qui est AUSSI l'ordre de priorité : un sol déborde sur ceux qui le précèdent.


def poser(img, x, y, c):
    """Pose un pixel en bouclant sur les bords : la texture reste raccordable."""
    img[y % img.shape[0], x % img.shape[1]] = c


def sol(nom, graine):
    rng = np.random.default_rng(graine)
    r = random.Random(graine)
    pal = PAL[nom]
    eau = nom in ("ocean", "haute_mer")
    v = 0.6 * bruit_periodique(rng, GRANDE, 4, 3) + 0.4 * bruit_periodique(rng, GRANDE, 16, 2)
    img = posteriser(v, pal, 0.45 if eau else 0.3).copy()
    sombre, clair = teinte(pal[0], 0.82), teinte(pal[-1], 1.10)

    if eau:
        # Des vaguelettes : de petits arcs clairs, alignés en rangées décalées.
        for k in range(26 if nom == "ocean" else 18):
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            w = r.choice([3, 4, 5])
            for i in range(w):
                poser(img, x + i, y - (1 if 0 < i < w - 1 else 0), clair if 0 < i < w - 1 else pal[-1])
            for i in range(1, w - 1):
                poser(img, x + i, y + 1, sombre)
    elif nom in ("herbage", "prairie", "plaine", "savane", "marais"):
        # Touffes d'herbe en « V » (2 pixels sombres, un clair au-dessus).
        n = {"herbage": 70, "prairie": 60, "plaine": 40, "savane": 45, "marais": 30}[nom]
        for _ in range(n):
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            poser(img, x, y, sombre); poser(img, x + 2, y, sombre)
            poser(img, x + 1, y - 1, sombre); poser(img, x + 1, y - 2, clair)
        if nom == "plaine":
            # Épis de blé sauvage.
            for _ in range(45):
                x, y = r.randrange(GRANDE), r.randrange(GRANDE)
                poser(img, x, y, (230, 212, 120)); poser(img, x, y + 1, (196, 170, 80))
                poser(img, x, y + 2, (150, 130, 60))
        if nom == "prairie":
            # Fleurs des champs.
            for _ in range(40):
                x, y = r.randrange(GRANDE), r.randrange(GRANDE)
                poser(img, x, y, r.choice([(240, 226, 110), (246, 246, 236), (226, 128, 150), (170, 150, 230)]))
                poser(img, x, y + 1, teinte(pal[0], 0.9))
        if nom == "savane":
            for _ in range(10):         # petits buissons secs
                x, y = r.randrange(GRANDE), r.randrange(GRANDE)
                for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, -1)):
                    poser(img, x + dx, y + dy, (120, 112, 52))
                poser(img, x, y - 1, (150, 140, 64)); poser(img, x + 1, y + 1, (96, 80, 40))
        if nom == "marais":
            _flaques(img, r, 12, (62, 104, 140), (90, 136, 170), (44, 76, 104))
            _roseaux(img, r, 40, (60, 90, 40), (150, 160, 80))
    elif nom == "marecage":
        _flaques(img, r, 16, (40, 70, 80), (64, 100, 110), (28, 50, 56))
        _roseaux(img, r, 50, (30, 56, 30), (96, 120, 56))
    elif nom == "desert":
        # Rides du sable : des lignes ondulées claires et sombres.
        for k in range(14):
            y0, x0 = r.randrange(GRANDE), r.randrange(GRANDE)
            longueur = r.randint(10, 22)
            for i in range(longueur):
                y = y0 + int(round(1.5 * math.sin((x0 + i) / 5.0)))
                poser(img, x0 + i, y, clair); poser(img, x0 + i, y + 1, sombre)
        for _ in range(10):              # cailloux
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            poser(img, x, y, (150, 120, 86)); poser(img, x + 1, y, (120, 96, 70)); poser(img, x, y - 1, (240, 222, 184))
    elif nom == "toundra":
        for _ in range(30):              # lichens et cailloux
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            if r.random() < 0.5:
                poser(img, x, y, (96, 96, 92)); poser(img, x + 1, y, (150, 150, 146)); poser(img, x, y + 1, (70, 70, 66))
            else:
                poser(img, x, y, (150, 140, 80)); poser(img, x + 1, y, (124, 116, 70))
        for _ in range(16):              # névés
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            for i in range(r.randint(2, 5)):
                poser(img, x + i, y, (226, 232, 238))
    elif nom == "arctique":
        for _ in range(18):              # crevasses bleutées
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            for i in range(r.randint(3, 8)):
                poser(img, x + i, y + (i // 3), (150, 170, 204))
                poser(img, x + i, y + (i // 3) - 1, (255, 255, 255))
    elif nom == "collines" or nom == "montagnes":
        for _ in range(40):
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            poser(img, x, y, sombre); poser(img, x + 1, y, sombre); poser(img, x, y - 1, clair)
    elif nom.startswith("foret_"):
        # Le sous-bois : feuilles mortes et mousses.
        for _ in range(80):
            x, y = r.randrange(GRANDE), r.randrange(GRANDE)
            poser(img, x, y, r.choice([sombre, clair, teinte(pal[1], 1.2)]))
    return img


def _flaques(img, r, n, eau, reflet, bord):
    for _ in range(n):
        x, y = r.randrange(GRANDE), r.randrange(GRANDE)
        w, h = r.randint(4, 8), r.randint(2, 3)
        for j in range(h):
            for i in range(w):
                if (j == 0 or j == h - 1) and (i == 0 or i == w - 1):
                    continue
                poser(img, x + i, y + j, eau)
        for i in range(1, w - 1):
            poser(img, x + i, y + h, bord)
        poser(img, x + 1, y + 1, reflet); poser(img, x + 2, y + 1, reflet)


def _roseaux(img, r, n, tige, epi):
    for _ in range(n):
        x, y = r.randrange(GRANDE), r.randrange(GRANDE)
        for j in range(r.randint(2, 4)):
            poser(img, x, y - j, tige)
        poser(img, x, y - 4, epi)


def planche_sols():
    """sols.png : une ligne de 128 pixels de haut par sol. Chaque texture est DÉCALÉE
    d'une demi-case (16 px) : ainsi la case duale (i, j) prend directement le carré
    ((i mod 4) × 32, (j mod 4) × 32) de la texture, et tout se raccorde."""
    lignes = []
    for k, nom in enumerate(SOLS):
        tex = sol(nom, 1000 + k * 17)
        lignes.append(np.roll(tex, (T // 2, T // 2), axis=(0, 1)))
    rgb = np.concatenate(lignes, axis=0)
    a = np.dstack([rgb, np.full(rgb.shape[:2], 255, np.uint8)])
    return Image.fromarray(a, "RGBA")


# ====================================================================== grille duale

def _champ(combinaison, fenetre, bruit, amplitude):
    """La fonction continue d'une case duale : interpolation lissée entre ses 4 coins
    (bit 0 = haut-gauche, 1 = haut-droite, 2 = bas-gauche, 3 = bas-droite), plus le bruit
    de la fenêtre choisie (fenêtre 0 à 3 = parité x, y de la case duale)."""
    c = [(combinaison >> b) & 1 for b in range(4)]
    s = (np.arange(T) + 0.5) / T
    s = s * s * (3 - 2 * s)
    sx, sy = s[None, :], s[:, None]
    f = (c[0] * (1 - sx) * (1 - sy) + c[1] * sx * (1 - sy) + c[2] * (1 - sx) * sy + c[3] * sx * sy)
    fx, fy = (fenetre % 2) * T, (fenetre // 2) * T
    n = bruit[fy:fy + T, fx:fx + T] - 0.5
    # Le bruit s'annule aux coins (là où tout est déjà décidé) pour que les combinaisons
    # « toute terre » et « toute eau » restent pleines.
    return f + amplitude * n * (1 - np.abs(2 * f - 1) ** 2)


def _image_masque(m):
    a = np.zeros((T, T, 4), np.uint8)
    a[:, :, :3] = 255
    a[:, :, 3] = np.where(m, 255, 0)
    return a


def masques(graine, seuil, amplitude, tramage, cellules=4):
    """64 masques (16 combinaisons × 4 fenêtres), dans l'ordre combinaison × 4 + fenêtre."""
    bruit = bruit_periodique(np.random.default_rng(graine), 2 * T, cellules, 3, 0.55)
    images = []
    for comb in range(16):
        for fen in range(4):
            f = _champ(comb, fen, bruit, amplitude)
            if tramage > 0:
                f = f + (bayer(T, T) - 0.5) * tramage
            images.append(_image_masque(f > seuil))
    return images


SEUIL_COTE = 0.44
BRUIT_COTE = 0.65
GRAINE_COTE = 77


def cotes():
    """Le décor du rivage, posé par-dessus les sols : plage côté terre, écume puis
    hauts-fonds (un voile turquoise tramé) côté mer. Même champ que masques_eau :
    tout est exactement aligné sur le trait de côte."""
    bruit = bruit_periodique(np.random.default_rng(GRAINE_COTE), 2 * T, 4, 3, 0.55)
    b = bayer(T, T)
    images = []
    for comb in range(16):
        for fen in range(4):
            f = _champ(comb, fen, bruit, BRUIT_COTE)
            a = np.zeros((T, T, 4), np.uint8)
            d = f - SEUIL_COTE                     # > 0 : terre ; < 0 : eau
            if comb not in (0, 15):
                # Côté terre : sable mouillé au bord, puis sable sec, qui se fond en tramé.
                a[(d > 0) & (d <= 0.035)] = (176, 150, 100, 255)
                a[(d > 0.035) & (d <= 0.10)] = (226, 204, 148, 255)
                a[(d > 0.10) & (d <= 0.15) & (b < 0.5)] = (226, 204, 148, 255)
                # Côté mer : l'écume, puis les hauts-fonds de plus en plus légers.
                a[(d <= 0) & (d > -0.03)] = (236, 244, 250, 255)
                a[(d <= -0.03) & (d > -0.07) & (b < 0.5)] = (190, 220, 240, 255)
                haut = (d <= -0.03) & (d > -0.13)
                force = np.clip((d + 0.13) / 0.10, 0, 1)
                voile = haut & (b < force * 0.9 + 0.1) & ~((d > -0.07) & (b < 0.5))
                a[voile] = (64, 136, 196, 150)
            images.append(a)
    return images


def planche(images, colonnes, taille=T):
    lignes = (len(images) + colonnes - 1) // colonnes
    out = np.zeros((lignes * taille, colonnes * taille, 4), np.uint8)
    for i, im in enumerate(images):
        x, y = (i % colonnes) * taille, (i // colonnes) * taille
        out[y:y + taille, x:x + taille] = im
    return Image.fromarray(out, "RGBA")


# ====================================================================== décors (sprites)

CASE_DECOR = 48              # chaque décor est dans un carré de 48 × 48 de decors.png…
ANCRE = (24, 44)             # … et son « pied » est à ce pixel (posé sur le sol).
CONTOUR = (22, 20, 14)
OMBRE = (0, 0, 0, 80)


class Toile:
    """Une petite image RGBA avec des outils de dessin pixel par pixel."""

    def __init__(self, taille=CASE_DECOR):
        self.a = np.zeros((taille, taille, 4), np.uint8)
        self.taille = taille

    def px(self, x, y, c):
        if 0 <= x < self.taille and 0 <= y < self.taille:
            self.a[y, x] = (*c[:3], c[3] if len(c) > 3 else 255)

    def vide(self, x, y):
        return not (0 <= x < self.taille and 0 <= y < self.taille) or self.a[y, x, 3] == 0

    def contour(self, couleur=CONTOUR):
        """Un trait d'un pixel autour de tout ce qui est opaque (pas autour de l'ombre)."""
        plein = self.a[:, :, 3] == 255
        g = np.zeros_like(plein)
        g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
        g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
        bord = g & ~plein
        self.a[bord] = (*couleur, 255)

    def sans_contour_dessous(self, y):
        """Efface le trait de contour à partir de la ligne y : le pied du dessin se fond
        dans le sol au lieu d'être posé sur une ligne noire."""
        zone = self.a[y:]
        trait = (zone[:, :, 0] == CONTOUR[0]) & (zone[:, :, 1] == CONTOUR[1]) & (zone[:, :, 3] == 255)
        zone[trait] = 0

    def ombre_portee(self, dx=3, dy=2, ecrasement=0.5):
        """Une ombre portée vers le bas à droite (le soleil est en haut à gauche) :
        la silhouette écrasée verticalement, posée SOUS le dessin."""
        plein = self.a[:, :, 3] == 255
        ys, xs = np.nonzero(plein)
        if len(ys) == 0:
            return
        pied = ys.max()
        ombre = np.zeros_like(plein)
        for y, x in zip(ys, xs):
            oy = pied - int((pied - y) * ecrasement) + dy
            ox = x + dx + int((pied - y) * 0.4)
            if 0 <= oy < self.taille and 0 <= ox < self.taille:
                ombre[oy, ox] = True
        ombre &= ~plein
        self.a[ombre] = OMBRE


def disque_eclaire(t, cx, cy, rx, ry, teintes, r, rugueux=0.0):
    """Un volume rond éclairé d'en haut à gauche : la teinte dépend de la direction
    de la normale (approximation d'une sphère), avec un léger tramage."""
    n = len(teintes)
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d2 = dx * dx + dy * dy
            bord = 1 + rugueux * (r.random() - 0.5)
            if d2 > bord:
                continue
            nz = math.sqrt(max(0.0, 1 - min(d2, 1)))
            lum = (-0.6 * dx - 0.7 * dy + 0.9 * nz) / 1.4       # lumière venant du haut-gauche
            lum = lum + (BAYER4[y % 4][x % 4] - 0.5) * 0.25
            i = int(np.clip((lum + 0.25) / 1.0 * n, 0, n - 1))
            t.px(x, y, teintes[i])


def feuillage(t, cx, cy, rx, ry, teintes, r, touffes=7):
    """Une ramure EN TOUFFES : un volume rond éclairé d'en haut à gauche, dont la surface
    est faite de petites touffes de feuilles (chacune claire en haut à gauche, sombre en
    bas à droite), avec quelques reflets de soleil. Le bord est découpé par les touffes."""
    n = len(teintes)
    paquets = [(cx + r.uniform(-0.75, 0.75) * rx, cy + r.uniform(-0.75, 0.6) * ry, r.uniform(1.8, 2.8))
               for _ in range(touffes)]
    for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
        for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d2 = dx * dx + dy * dy
            relief = 0.0
            bosse = False
            for px_, py_, pr in paquets:                 # la touffe la plus proche
                ex, ey = (x + 0.5 - px_) / pr, (y + 0.5 - py_) / pr
                e2 = ex * ex + ey * ey
                if e2 < 1.0:
                    relief = max(relief, (-0.6 * ex - 0.7 * ey) * (1 - e2) * 0.55 + 0.08)
                    bosse = True
            if d2 > 1.0 and not (bosse and d2 < 1.35):
                continue
            nz = math.sqrt(max(0.0, 1 - min(d2, 1)))
            lum = (-0.6 * dx - 0.75 * dy + 0.85 * nz) / 1.45 + relief
            lum += (BAYER4[y % 4][x % 4] - 0.5) * 0.18
            i = int(np.clip((lum + 0.02) / 1.0 * n, 0, n - 1))
            t.px(x, y, teintes[i])
    # Des reflets : quelques feuilles en plein soleil, en haut à gauche.
    for _ in range(4):
        x, y = int(cx - rx * r.uniform(0.1, 0.6)), int(cy - ry * r.uniform(0.2, 0.7))
        if not t.vide(x, y):
            t.px(x, y, teinte(teintes[-1], 1.12))


def feuillu(r, teintes, tronc=(92, 62, 34), taille=1.0):
    t = Toile()
    ax, ay = ANCRE
    h = int(5 * taille)
    for j in range(h):                               # le tronc, éclairé à gauche
        t.px(ax, ay - j, tronc); t.px(ax - 1, ay - j, teinte(tronc, 1.25)); t.px(ax + 1, ay - j, teinte(tronc, 0.7))
    t.px(ax - 2, ay, teinte(tronc, 0.9)); t.px(ax + 2, ay, teinte(tronc, 0.7))        # racines
    rx, ry = 6.8 * taille, 5.8 * taille
    cy = ay - h - ry + 2
    # La ramure : une grande masse, et parfois une ou deux plus petites qui la débordent.
    masses = [(0, 0, 1.0)] + [(r.uniform(-3.5, 3.5) * taille, r.uniform(-3.0, 0.5) * taille, r.uniform(0.55, 0.7))
                              for _ in range(r.randint(0, 2))]
    for bx, by, s in sorted(masses, key=lambda b: -b[2]):
        feuillage(t, ax + bx, cy + by, rx * s, ry * s, teintes, r, touffes=int(7 * s) + 2)
    # L'ombre de la ramure sur le haut du tronc.
    for j in range(h - 2, h):
        if t.vide(ax, ay - j) or tuple(t.a[ay - j, ax, :3]) == tronc:
            t.px(ax, ay - j, teinte(tronc, 0.6))
    t.contour()
    t.ombre_portee()
    return t.a


def conifere(r, teintes, taille=1.0, neige=False):
    t = Toile()
    ax, ay = ANCRE
    t.px(ax, ay, (80, 56, 32)); t.px(ax, ay - 1, (80, 56, 32)); t.px(ax - 1, ay, (60, 42, 24))
    hauteur = int(r.randint(14, 17) * taille)
    base = ay - 2
    n = len(teintes)
    for j in range(hauteur):
        y = base - j
        # Des étages : la largeur diminue en dents de scie vers la pointe.
        etage = (j % 5) / 5.0
        demi = (hauteur - j) / hauteur * 5.5 * taille * (1.0 - 0.35 * etage) + 0.6
        for x in range(int(ax - demi), int(ax + demi) + 1):
            dx = (x + 0.5 - ax) / max(demi, 1)
            lum = -0.8 * dx + 0.3 * (1 - etage) + (BAYER4[y % 4][x % 4] - 0.5) * 0.3
            i = int(np.clip((lum + 0.6) / 1.4 * n, 0, n - 1))
            c = teintes[i]
            if neige and etage < 0.25 and dx < 0.3:
                c = (232, 238, 244)
            t.px(x, y, c)
    t.contour()
    t.ombre_portee(ecrasement=0.4)
    return t.a


def palmier(r):
    t = Toile()
    ax, ay = ANCRE
    h = r.randint(14, 18)
    courbe = r.choice([-1, 1])
    tete = (ax, ay - h)
    for j in range(h):                               # stipe courbé, annelé
        x = ax + int(round(courbe * 2.0 * (j / h) ** 2))
        c = (140, 104, 60) if j % 2 else (112, 82, 46)
        t.px(x, ay - j, c)
        tete = (x, ay - j)
    vert = [(36, 92, 34), (56, 120, 40), (88, 150, 52)]
    for ang in (-160, -120, -70, -20, 20, 60, 110, 150, 180):
        a = math.radians(ang)
        for k in range(1, 10):
            x = tete[0] + int(round(math.cos(a) * k))
            y = tete[1] + int(round(math.sin(a) * k * 0.6 + 0.08 * k * k))   # les palmes retombent
            t.px(x, y, vert[2] if ang < 0 and k < 5 else vert[1] if k < 8 else vert[0])
            if k < 8:
                t.px(x, y + 1, vert[0])
    t.px(tete[0], tete[1] + 1, (110, 70, 30)); t.px(tete[0] + 1, tete[1] + 1, (90, 56, 24))   # noix
    t.contour()
    t.ombre_portee()
    return t.a


def buisson(r, sec=True):
    t = Toile()
    ax, ay = ANCRE
    teintes = [(96, 96, 48), (124, 120, 58), (150, 144, 72)] if sec else [(40, 84, 36), (58, 108, 42), (82, 134, 54)]
    for _ in range(r.randint(2, 3)):
        disque_eclaire(t, ax + r.uniform(-4, 4), ay - 3 + r.uniform(-1, 1), r.uniform(3, 4.5), r.uniform(2.5, 3.5),
                       teintes, r, 0.5)
    if sec and r.random() < 0.6:                     # un cactus
        cx = ax + r.choice([-5, 5])
        for j in range(9):
            t.px(cx, ay - j, (70, 130, 64)); t.px(cx + 1, ay - j, (44, 96, 46))
        for j in range(3):
            t.px(cx - 2, ay - 4 - j, (70, 130, 64)); t.px(cx + 3, ay - 5 - j, (44, 96, 46))
        t.px(cx - 1, ay - 4, (70, 130, 64)); t.px(cx + 2, ay - 5, (44, 96, 46))
    t.contour()
    t.ombre_portee()
    return t.a


def arbre_jungle(r):
    t = Toile()
    ax, ay = ANCRE
    h = r.randint(8, 11)
    for j in range(h):
        t.px(ax, ay - j, (96, 70, 44)); t.px(ax + 1, ay - j, (70, 50, 30))
    teintes = [(18, 64, 30), (30, 88, 36), (48, 116, 44), (78, 146, 56)]
    cy = ay - h - 3
    for bx, by, rx, ry in [(-4, 1, 5, 3.5), (4, 1, 5, 3.5), (0, -2, 6.5, 4.5)]:
        disque_eclaire(t, ax + bx + r.uniform(-1, 1), cy + by, rx, ry, teintes, r, 0.5)
    for _ in range(3):                               # lianes
        x = ax + r.randint(-5, 5)
        for j in range(r.randint(2, 5)):
            t.px(x, cy + 3 + j, (40, 100, 40))
    t.contour()
    t.ombre_portee()
    return t.a


def colline(r, teintes):
    """Une colline : une butte arrondie, herbeuse au sommet, avec un flanc ombré."""
    t = Toile()
    ax, ay = ANCRE
    rx, ry = r.uniform(10, 13), r.uniform(7, 9.5)
    cx, cy = ax + r.uniform(-1, 1), ay - 1
    n = len(teintes)
    for y in range(int(cy - ry), int(cy) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dx * dx + dy * dy > 1:
                continue
            nz = math.sqrt(max(0.0, 1 - dx * dx - dy * dy))
            lum = (-0.7 * dx - 0.5 * dy + 0.6 * nz) / 1.2 + (BAYER4[y % 4][x % 4] - 0.5) * 0.25
            i = int(np.clip((lum + 0.2) * n, 0, n - 1))
            t.px(x, y, teintes[i])
    # L'herbe : de petits traits verticaux sombres et clairs, plus serrés à l'ombre.
    for _ in range(int(rx * ry * 0.35)):
        x, y = int(cx + r.uniform(-rx * 0.85, rx * 0.85)), int(cy - r.uniform(0.5, ry * 0.9))
        if t.vide(x, y) or t.vide(x, y - 1):
            continue
        clair = x < cx - rx * 0.1 and r.random() < 0.6
        t.px(x, y, teinte(teintes[-1], 1.08) if clair else teinte(teintes[0], 0.86))
    # Le liseré éclairé du sommet (le soleil accroche la crête), et des touffes qui dépassent.
    for x in range(int(cx - rx), int(cx + rx) + 1):
        for y in range(int(cy - ry) - 1, int(cy) + 1):
            if not t.vide(x, y):
                if x < cx + rx * 0.3:
                    t.px(x, y, teinte(teintes[-1], 1.06))
                if r.random() < 0.25 and y > 1:
                    t.px(x, y - 1, teintes[-2] if x < cx else teintes[1])
                break
    # Deux ou trois cailloux sur le flanc.
    for _ in range(r.randint(1, 3)):
        x, y = int(cx + r.uniform(-rx * 0.5, rx * 0.6)), int(cy - r.uniform(1, ry * 0.5))
        if not t.vide(x, y) and not t.vide(x + 1, y):
            t.px(x, y, (176, 170, 158)); t.px(x + 1, y, (120, 114, 104)); t.px(x, y + 1, (100, 94, 86))
    t.contour()
    t.sans_contour_dessous(int(cy) + 1)
    t.ombre_portee(5, 0, 0.35)
    return t.a


def _pic(r, roche, sx, base, h, demi, neige):
    """Un pic : versant gauche éclairé, versant droit dans l'ombre, une arête en zigzag,
    des strates tramées et de la neige au sommet. Dessiné sur sa propre toile."""
    t = Toile()
    sy = base - h
    gauche, droite = [], []
    for j in range(h + 1):
        p = j / h
        gauche.append(sx - demi * p ** 0.85 + 1.6 * math.sin(j * 1.7 + r.random() * 6) * p)
        droite.append(sx + demi * p ** 0.85 + 1.6 * math.sin(j * 1.3 + r.random() * 6) * p)
    arete = [sx + 3.5 * (j / h) + 1.3 * math.sin(j * 0.8 + 1) for j in range(h + 1)]
    ligne_neige = h * r.uniform(0.28, 0.4)
    for j in range(h + 1):
        y = sy + j
        for x in range(int(math.floor(gauche[j])), int(math.ceil(droite[j])) + 1):
            eclaire = x < arete[j]
            if eclaire:
                k = (x - gauche[j]) / max(1, arete[j] - gauche[j])
                c = roche[3] if k > 0.6 else roche[2]
            else:
                k = (x - arete[j]) / max(1, droite[j] - arete[j])
                c = roche[1] if k < 0.55 else roche[0]
            if j > 3 and (j + int(x * 0.3)) % 6 == 0 and BAYER4[y % 4][x % 4] < 0.6:
                c = teinte(c, 0.84)
            if neige and j < ligne_neige + 1.8 * math.sin(x * 1.1):
                c = (246, 250, 255) if eclaire else (172, 188, 214)
            t.px(x, y, c)
    t.contour()
    t.sans_contour_dessous(base + 1)
    return t


def montagne(r, roche, neige=True, petite=False):
    """Un massif : un grand pic devant, un ou deux pics plus petits derrière."""
    t = Toile()
    ax, ay = ANCRE
    e = 0.62 if petite else 1.0
    pics = []
    if not petite:
        for cote in r.sample([-1, 1], r.randint(1, 2)):
            pics.append((ax + cote * r.randint(8, 11), ay - 2, int(r.randint(15, 20) * e), int(r.randint(10, 13) * e)))
    pics.append((ax + r.randint(-2, 2), ay, int(r.randint(25, 31) * e), int(r.randint(15, 18) * e)))
    for sx, base, h, demi in pics:          # de l'arrière vers l'avant
        pic = _pic(r, roche, sx, base, h, demi, neige and (h > 14))
        opaque = pic.a[:, :, 3] > 0
        t.a[opaque] = pic.a[opaque]
    t.ombre_portee(6, 0, 0.25)
    return t.a


def decors():
    """decors.png : 8 colonnes de 48 × 48.
      ligne 0 : feuillus (8)          ligne 1 : feuillus sombres (8)
      ligne 2 : jungle (8)            ligne 3 : conifères (8)
      ligne 4 : palmiers (8)          ligne 5 : broussailles et cactus (8)
      ligne 6 : collines (8)          ligne 7 : collines arides (8)
      ligne 8 : montagnes enneigées (4) + petites (4)
      ligne 9 : montagnes du désert (4) + petites (4)"""
    r = random.Random(2024)
    feuillus = [(28, 66, 28), (40, 88, 34), (56, 112, 42), (78, 136, 52), (106, 160, 64), (140, 184, 82)]
    sombres = [(20, 48, 28), (28, 64, 34), (38, 82, 40), (52, 100, 48), (70, 120, 56), (94, 140, 66)]
    sapins = [(20, 50, 34), (30, 68, 42), (44, 88, 52), (64, 110, 62)]
    herbe = [(62, 88, 38), (84, 112, 46), (108, 136, 56), (134, 158, 68), (162, 178, 88)]
    aride = [(118, 92, 56), (146, 118, 72), (174, 146, 92), (198, 172, 114), (220, 198, 140)]
    roche = [(70, 66, 64), (96, 90, 84), (132, 124, 114), (168, 160, 148)]
    roche_rouge = [(110, 66, 44), (140, 88, 58), (178, 120, 80), (206, 152, 106)]
    images = []
    images += [feuillu(r, feuillus, taille=r.uniform(0.85, 1.1)) for _ in range(8)]
    images += [feuillu(r, sombres, (70, 50, 30), r.uniform(0.95, 1.2)) for _ in range(8)]
    images += [arbre_jungle(r) for _ in range(8)]
    images += [conifere(r, sapins, r.uniform(0.85, 1.1), neige=(i >= 6)) for i in range(8)]
    images += [palmier(r) for _ in range(8)]
    images += [buisson(r, sec=True) for _ in range(8)]
    images += [colline(r, herbe) for _ in range(8)]
    images += [colline(r, aride) for _ in range(8)]
    images += [montagne(r, roche) for _ in range(4)] + [montagne(r, roche, petite=True) for _ in range(4)]
    images += [montagne(r, roche_rouge, neige=False) for _ in range(4)] + \
              [montagne(r, roche_rouge, neige=False, petite=True) for _ in range(4)]
    return planche(images, 8, CASE_DECOR)


# ====================================================================== aménagements

def labour(graine):
    """Un champ labouré (calque posé sur le sol) : des sillons de terre retournée où
    lèvent des pousses, avec un bord irrégulier tramé qui se fond dans le terrain."""
    r = random.Random(graine)
    a = np.zeros((T, T, 4), np.uint8)
    terre, creux, crete = (128, 92, 54), (92, 62, 34), (166, 128, 80)
    pousse, pousse_c = (86, 136, 46), (126, 170, 62)
    bruit = bruit_periodique(np.random.default_rng(graine), T, 4, 2)
    b = bayer(T, T)
    for y in range(T):
        for x in range(T):
            # Distance au bord du champ, déformée par le bruit : un contour organique.
            d = min(x - 2, T - 3 - x, y - 3, T - 3 - y) + (bruit[y, x] - 0.5) * 5
            if d < 0 or (d < 2 and b[y, x] > d / 2):
                continue
            rang = (y + (x // 11)) % 4               # sillons légèrement décalés
            c = creux if rang == 0 else crete if rang == 1 else terre
            if rang == 2 and (x * 7 + y * 3 + graine) % 5 == 0:
                c = pousse_c if (x + y) % 2 else pousse
            a[y, x] = (*c, 255)
    return a


def routes():
    """9 calques : un tronçon du centre vers chacune des 8 directions (N E S O NE SE SO NO),
    puis le carrefour. Une piste de terre claire et plus étroite (5 à 6 pixels), avec deux ornières
    et des bords tramés : un réseau de routes dense ne fait plus un grillage sombre."""
    c = T / 2 - 0.5
    bouts = [(c, -1.5), (T + 0.5, c), (c, T + 0.5), (-1.5, c),
             (T + 0.5, -1.5), (T + 0.5, T + 0.5), (-1.5, T + 0.5), (-1.5, -1.5)]
    terre, bord, orniere, clair = (176, 148, 104), (146, 116, 76), (140, 110, 72), (200, 176, 130)
    b = bayer(T, T)
    images = []
    for k in range(9):
        a = np.zeros((T, T, 4), np.uint8)
        for y in range(T):
            for x in range(T):
                if k == 8:
                    d = math.hypot(x - c, y - c) - 0.8
                    t_le_long = 0
                else:
                    bx, by = bouts[k]
                    vx, vy = bx - c, by - c
                    longueur = math.hypot(vx, vy)
                    t_le_long = ((x - c) * vx + (y - c) * vy) / (longueur * longueur)
                    if t_le_long < 0 or t_le_long > 1:
                        continue
                    d = abs((x - c) * vy - (y - c) * vx) / longueur
                if d > 2.8 or (d > 2.1 and b[y, x] < 0.5):
                    continue
                col = bord if d > 1.7 else terre
                if 0.6 < d < 1.3 and k != 8:
                    col = orniere
                if d < 0.5 and (x + y) % 3 == 0:
                    col = clair
                a[y, x] = (*col, 255)
        images.append(a)
    return images


# ====================================================================== ressources

def ressources():
    """ressources.png : 8 médaillons de 20 × 20 (poisson, chênes, gibier, tabac, coton,
    canne à sucre, minerai, argent), posés dans le coin bas-droit des cases riches."""
    icones = []

    def toile():
        return Image.new("RGBA", (16, 16), (0, 0, 0, 0))

    def fin(im):
        a = np.array(im)
        plein = a[:, :, 3] == 255
        g = np.zeros_like(plein)
        g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
        g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
        a[g & ~plein] = (20, 16, 12, 255)
        return a

    from PIL import ImageDraw as D
    # 1. Poisson qui saute, avec ses éclaboussures.
    im = toile(); d = D.Draw(im)
    d.ellipse((2, 5, 12, 10), fill=(170, 190, 210, 255))
    d.ellipse((3, 5, 11, 7), fill=(220, 232, 244, 255))
    d.polygon([(11, 7), (15, 4), (15, 11)], fill=(140, 160, 186, 255))
    d.point((4, 7), fill=(20, 20, 30, 255))
    d.line((2, 13, 5, 13), fill=(236, 246, 255, 255)); d.line((9, 13, 13, 13), fill=(236, 246, 255, 255))
    icones.append(fin(im))
    # 2. Chênes : une bille de bois coupée, cernes visibles.
    im = toile(); d = D.Draw(im)
    d.rectangle((1, 6, 11, 12), fill=(128, 84, 44, 255)); d.line((1, 6, 11, 6), fill=(160, 112, 62, 255))
    d.ellipse((9, 5, 15, 13), fill=(220, 186, 128, 255))
    d.ellipse((11, 7, 13, 11), outline=(170, 128, 76, 255)); d.point((12, 9), fill=(150, 104, 56, 255))
    d.line((2, 9, 9, 9), fill=(100, 64, 32, 255))
    icones.append(fin(im))
    # 3. Gibier : une tête de cerf et ses bois.
    im = toile(); d = D.Draw(im)
    d.ellipse((5, 6, 10, 13), fill=(150, 100, 56, 255)); d.rectangle((6, 11, 9, 14), fill=(180, 130, 80, 255))
    d.point((6, 9), fill=(20, 16, 12, 255)); d.point((9, 9), fill=(20, 16, 12, 255))
    for x0, sens in ((5, -1), (10, 1)):
        d.line((x0, 6, x0 + 2 * sens, 2), fill=(214, 196, 150, 255))
        d.line((x0 + sens, 4, x0 + 3 * sens, 4), fill=(214, 196, 150, 255))
    icones.append(fin(im))
    # 4. Tabac : une grande feuille dorée et sa nervure.
    im = toile(); d = D.Draw(im)
    d.ellipse((3, 2, 12, 14), fill=(176, 150, 52, 255)); d.ellipse((4, 3, 9, 10), fill=(214, 190, 80, 255))
    d.line((7, 2, 8, 15), fill=(120, 96, 30, 255))
    icones.append(fin(im))
    # 5. Coton : trois capsules blanches sur leur tige.
    im = toile(); d = D.Draw(im)
    d.line((8, 6, 8, 15), fill=(90, 120, 50, 255)); d.line((8, 10, 4, 7), fill=(90, 120, 50, 255))
    d.line((8, 9, 12, 6), fill=(90, 120, 50, 255))
    for cx, cy in ((4, 5), (12, 5), (8, 3)):
        d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=(250, 250, 246, 255))
        d.point((cx + 1, cy + 1), fill=(200, 200, 196, 255))
    icones.append(fin(im))
    # 6. Canne à sucre : des tiges vertes à nœuds.
    im = toile(); d = D.Draw(im)
    for x in (4, 8, 12):
        d.line((x, 3, x, 15), fill=(120, 176, 70, 255)); d.line((x + 1, 3, x + 1, 15), fill=(80, 130, 50, 255))
        for y in (6, 10):
            d.line((x, y, x + 1, y), fill=(220, 210, 120, 255))
        d.line((x, 3, x - 2, 1), fill=(120, 176, 70, 255))
    icones.append(fin(im))
    # 7. Minerai : un tas de pierres sombres veinées de rouille.
    im = toile(); d = D.Draw(im)
    d.polygon([(2, 14), (5, 7), (9, 5), (13, 8), (15, 14)], fill=(110, 104, 100, 255))
    d.polygon([(5, 7), (9, 5), (8, 10)], fill=(150, 144, 138, 255))
    for x, y in ((6, 11), (11, 10), (9, 13), (12, 12)):
        d.point((x, y), fill=(176, 90, 50, 255))
    icones.append(fin(im))
    # 8. Argent : une pépite brillante.
    im = toile(); d = D.Draw(im)
    d.polygon([(3, 11), (6, 5), (11, 4), (14, 9), (10, 14), (5, 14)], fill=(176, 182, 196, 255))
    d.polygon([(6, 5), (11, 4), (9, 8)], fill=(236, 240, 250, 255))
    d.point((11, 7), fill=(255, 255, 255, 255)); d.point((7, 11), fill=(130, 136, 150, 255))
    d.line((12, 1, 12, 3), fill=(255, 255, 230, 255)); d.line((11, 2, 13, 2), fill=(255, 255, 230, 255))
    icones.append(fin(im))
    # Chaque icône est posée sur un MÉDAILLON clair cerclé de sombre (20 × 20), pour bien
    # se détacher sur n'importe quel sol, même sous les arbres.
    medailles = []
    yy, xx = np.mgrid[0:20, 0:20]
    d2 = (xx - 9.5) ** 2 + (yy - 9.5) ** 2
    for icone in icones:
        m = np.zeros((20, 20, 4), np.uint8)
        m[d2 <= 9.8 ** 2] = (24, 18, 12, 255)
        m[d2 <= 8.8 ** 2] = (238, 226, 186, 255)
        m[(d2 <= 8.8 ** 2) & (yy > 11)] = (214, 198, 150, 255)       # ombre du bas
        opaque = icone[:, :, 3] > 0
        zone = m[2:18, 2:18]
        zone[opaque] = icone[opaque]
        medailles.append(m)
    return planche(medailles, 8, 20)


# ====================================================================== tout générer

def generer():
    planche_sols().save(f"{OUT}/sols.png")
    # Le trait de côte, en négatif : le masque couvre l'EAU de la case duale. On peint
    # d'abord la terre partout, puis l'eau par-dessus à travers ce masque.
    cote = masques(GRAINE_COTE, SEUIL_COTE, BRUIT_COTE, 0.0)
    negatif = [np.dstack([m[:, :, :3], 255 - m[:, :, 3]]) for m in cote]
    planche(negatif, 8).save(f"{OUT}/masques_eau.png")
    # Entre deux sols de terre (ou deux eaux) : une frontière plus ondulée, tramée.
    planche(masques(91, 0.5, 1.1, 0.25, 6), 8).save(f"{OUT}/masques_sol.png")
    planche(cotes(), 8).save(f"{OUT}/cotes.png")
    decors().save(f"{OUT}/decors.png")
    planche([labour(1), labour(2)], 2).save(f"{OUT}/labours.png")
    planche(routes(), 9).save(f"{OUT}/routes.png")
    ressources().save(f"{OUT}/ressources.png")


if __name__ == "__main__":
    generer()
    print("ok")
