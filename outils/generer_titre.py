"""L'illustration de l'ÉCRAN TITRE : un galion toutes voiles dehors, au soleil couchant,
devant les côtes du Nouveau Monde.

Lancer :  python3 outils/generer_titre.py      (nécessite numpy et pillow)
Sortie :  assets/interface/titre.png (800 × 500, affiché agrandi ×2)

Le haut (ciel, y < 150) reste assez calme pour y écrire le titre, et le centre de la
mer pour y poser le menu.
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

L, H = 800, 500
HORIZON = 300
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "interface")
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16
CONTOUR = (26, 16, 20)


def bayer(h, w):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def degrade(img, y0, y1, couleurs):
    h = y1 - y0
    t = (np.arange(h) / max(1, h - 1))[:, None] * (len(couleurs) - 1)
    t = np.repeat(t, L, axis=1)
    i = np.floor(t).astype(int)
    i = np.where(t - i > bayer(h, L), i + 1, i)
    img[y0:y1] = np.array(couleurs, np.uint8)[np.clip(i, 0, len(couleurs) - 1)]


def contour(a, masque, couleur=CONTOUR):
    g = np.zeros_like(masque)
    g[1:, :] |= masque[:-1, :]; g[:-1, :] |= masque[1:, :]
    g[:, 1:] |= masque[:, :-1]; g[:, :-1] |= masque[:, 1:]
    a[g & ~masque] = couleur


def generer():
    r = random.Random(1492)
    img = np.zeros((H, L, 3), np.uint8)
    # --- le ciel du soir : bleu nuit en haut, puis violet, rose, orangé vers l'horizon
    degrade(img, 0, HORIZON, [(28, 30, 72), (48, 42, 96), (86, 56, 116), (140, 72, 116), (196, 98, 104),
                              (232, 136, 92), (248, 180, 100), (252, 214, 140)])
    # Quelques étoiles tout en haut.
    for _ in range(60):
        x, y = r.randrange(L), r.randrange(70)
        img[y, x] = (230, 230, 250) if r.random() < 0.5 else (170, 170, 210)
    # Le soleil, à demi couché sur l'horizon, à droite.
    sx, sy, rs = 450, HORIZON + 6, 30
    yy, xx = np.mgrid[0:HORIZON, 0:L]
    d = np.hypot(xx - sx, (yy - sy) * 1.0)
    img[:HORIZON][d < rs] = (255, 238, 170)
    img[:HORIZON][(d < rs) & (d > rs - 4) & (bayer(HORIZON, L) < 0.5)] = (255, 210, 130)
    # Des nuages étirés, éclairés par en dessous.
    a = Image.fromarray(img, "RGB")
    dr = ImageDraw.Draw(a)
    for cx, cy, w, c_haut, c_bas in ((180, 150, 220, (110, 64, 112), (236, 140, 110)),
                                     (520, 120, 260, (100, 58, 108), (226, 126, 106)),
                                     (700, 200, 160, (150, 76, 104), (250, 170, 110)),
                                     (330, 230, 180, (170, 84, 100), (252, 190, 120))):
        for k in range(5):
            ox = cx + r.randint(-w // 3, w // 3)
            ww = r.randint(w // 3, w // 2)
            dr.rectangle((ox - ww // 2, cy + k * 3 - 2, ox + ww // 2, cy + k * 3), fill=c_haut)
            dr.line((ox - ww // 2 + 4, cy + k * 3 + 1, ox + ww // 2 - 4, cy + k * 3 + 1), fill=c_bas)
    img = np.array(a)

    # --- la mer : reflets du couchant, plus sombre vers le bas
    degrade(img[HORIZON:], 0, H - HORIZON, [(150, 96, 120), (92, 70, 118), (52, 56, 110), (32, 44, 94), (22, 32, 72)]) \
        if False else None
    mer = np.zeros((H - HORIZON, L, 3), np.uint8)
    h = H - HORIZON
    t = (np.arange(h) / (h - 1))[:, None] * 4
    t = np.repeat(t, L, axis=1)
    i = np.floor(t).astype(int)
    i = np.where(t - i > bayer(h, L), i + 1, i)
    pal = np.array([(160, 100, 120), (96, 72, 120), (56, 58, 112), (34, 44, 96), (22, 32, 74)], np.uint8)
    mer[:] = pal[np.clip(i, 0, 4)]
    img[HORIZON:] = mer
    # Le chemin de lumière du soleil sur l'eau : des traits dorés qui s'élargissent.
    for y in range(HORIZON + 1, H, 2):
        p = (y - HORIZON) / (H - HORIZON)
        largeur = 16 + p * 140
        for _ in range(int(3 + p * 6)):
            x0 = int(sx + r.uniform(-largeur, largeur))
            n = r.randint(3, int(5 + p * 14))
            c = (255, 226, 150) if r.random() < 0.6 else (240, 160, 100)
            img[y, max(0, x0):min(L, x0 + n)] = c
    # Vaguelettes.
    for _ in range(500):
        y = r.randint(HORIZON + 4, H - 1)
        x = r.randrange(L)
        p = (y - HORIZON) / (H - HORIZON)
        n = int(2 + p * 8)
        img[y, x:min(L, x + n)] = (120, 100, 150) if r.random() < 0.5 else (18, 24, 56)

    # --- la côte du Nouveau Monde, à droite : collines sombres, forêt, palmiers
    a = Image.fromarray(img, "RGB")
    dr = ImageDraw.Draw(a)
    pts = [(470, HORIZON + 2)]
    for x in range(470, L + 1, 6):
        y = HORIZON - 6 - 22 * math.sin((x - 470) / 330 * math.pi) ** 0.7 - 6 * math.sin(x / 17.0) - r.randint(0, 3)
        pts.append((x, y))
    pts.append((L, HORIZON + 6))
    dr.polygon(pts, fill=(44, 36, 60))
    for x in range(476, L, 7):                                  # la lisière de la forêt
        y = int(HORIZON - 4 - 20 * math.sin((x - 470) / 330 * math.pi) ** 0.7)
        dr.ellipse((x - 5, y - 6 - r.randint(0, 4), x + 5, y + 2), fill=(36, 30, 52))
    for x in (520, 548, 700, 742):                              # palmiers en ombre chinoise
        base = HORIZON - 2
        top = base - r.randint(20, 28)
        dr.line((x, base, x + 3, top), fill=(28, 22, 40), width=2)
        for ang in (-150, -110, -60, -20, 20, 60):
            a_ = math.radians(ang)
            dr.line((x + 3, top, x + 3 + 10 * math.cos(a_), top + 5 * math.sin(a_) + 4), fill=(28, 22, 40))
    # Une fumée de village qui monte dans le soir.
    for k in range(14):
        dr.point((660 + int(3 * math.sin(k / 2)) + k // 4, HORIZON - 26 - k * 3), fill=(170, 130, 140))
    dr.rectangle((470, HORIZON + 2, L, HORIZON + 4), fill=(200, 140, 110))   # le liseré de plage
    img = np.array(a)

    # --- le galion, au premier plan à gauche
    navire = Image.new("RGBA", (L, H), (0, 0, 0, 0))
    nd = ImageDraw.Draw(navire)
    bois, bois_o, bois_c, bois_n = (110, 62, 36), (72, 40, 24), (150, 92, 52), (44, 24, 16)
    dore = (226, 182, 86)
    eau = 420                                                   # ligne de flottaison
    # La coque : longue, avec un haut château arrière (à gauche) et une proue relevée.
    coque = [(60, 330), (110, 336), (300, 344), (380, 330), (360, eau), (110, eau + 6)]
    nd.polygon(coque, fill=bois)
    nd.polygon([(60, 270), (130, 276), (130, 338), (62, 334)], fill=bois)        # château arrière
    nd.polygon([(320, 320), (384, 300), (384, 332), (320, 344)], fill=bois)      # château avant
    for y in range(340, eau, 6):                                                  # bordages
        nd.line((80, y, 360, y - 8 + (y - 340) // 10), fill=bois_o)
    nd.line((60, 330, 380, 330), fill=bois_c, width=2)
    nd.line((90, 356, 350, 352), fill=dore, width=2)                              # préceinte dorée
    for x in range(140, 320, 26):                                                 # sabords
        nd.rectangle((x, 362, x + 9, 370), fill=bois_n)
        nd.rectangle((x - 1, 361, x + 10, 361), fill=dore)
        nd.line((x + 4, 366, x + 14, 368), fill=(40, 40, 44), width=3)            # bouche de canon
    for x in range(72, 124, 12):                                                  # galerie de poupe
        nd.rectangle((x, 286, x + 6, 296), fill=(250, 214, 120))                   # fenêtres éclairées
    nd.rectangle((64, 278, 128, 280), fill=dore)
    nd.polygon([(64, 270), (72, 256), (80, 270)], fill=dore)                      # fanal
    nd.line((384, 300, 470, 250), fill=bois_o, width=3)                           # beaupré
    # Les mâts.
    mats = [(150, 110), (240, 70), (320, 130)]
    for x, haut in mats:
        nd.line((x, eau - 70, x, haut), fill=bois_n, width=4)
        nd.line((x - 1, eau - 70, x - 1, haut), fill=bois_o)
    # Les voiles : gonflées, éclairées par le couchant (côté droit doré, gauche dans l'ombre).
    voile_c, voile, voile_o = (252, 226, 184), (222, 186, 150), (160, 120, 120)
    for x, haut in mats:
        etages = [(haut + 8, haut + 52, 34), (haut + 60, haut + 116, 46), (haut + 124, haut + 180, 52)]
        if x == 320:
            etages = etages[:2]
        for y0, y1, demi in etages:
            if y1 > eau - 76:
                continue
            for y in range(y0, y1):
                p = (y - y0) / (y1 - y0)
                bombe = int(8 * math.sin(math.pi * p))
                x0, x1 = x - demi + bombe // 2, x + demi + bombe
                for xx in range(x0, x1):
                    k = (xx - x0) / (x1 - x0)
                    c = voile_o if k < 0.25 else voile if k < 0.6 else voile_c
                    if BAYER[y % 4][xx % 4] < 0.3 and 0.2 < k < 0.3:
                        c = voile
                    navire.putpixel((xx, y), c + (255,))
            nd.line((x - demi - 2, y0, x + demi + 2, y0), fill=bois_n, width=2)  # vergue
            if x == 240 and y0 > haut + 50:                                        # croix sur la grand-voile
                nd.line((x + 4, y0 + 8, x + 4, y1 - 6), fill=(180, 50, 50), width=3)
                nd.line((x - 16, (y0 + y1) // 2, x + 24, (y0 + y1) // 2), fill=(180, 50, 50), width=3)
    # Le foc, triangulaire, à l'avant.
    nd.polygon([(330, 150), (462, 256), (336, 270)], fill=voile_c + (255,))
    nd.line((330, 150, 336, 270), fill=voile_o, width=2)
    # Les haubans et le gréement.
    for x, haut in mats:
        for dx in (-50, -30, 30, 50):
            nd.line((x, haut + 10, x + dx, 334), fill=(60, 40, 40))
    # Les flammes au sommet des mâts.
    for x, haut in mats:
        nd.polygon([(x, haut - 2), (x + 26, haut + 2), (x, haut + 6)], fill=(220, 60, 50, 255))
    # Contour sombre du navire, puis on le pose sur la scène.
    na = np.array(navire)
    plein = na[:, :, 3] > 0
    contour(na[:, :, :3], plein)
    na[:, :, 3][np.any(na[:, :, :3] == CONTOUR, axis=2) & ~plein] = 255
    opaque = na[:, :, 3] > 0
    img[opaque] = na[:, :, :3][opaque]
    # Le reflet sombre de la coque et l'écume à l'étrave.
    for y in range(eau + 1, eau + 28):
        for x in range(110 + (y - eau), 360 - (y - eau) * 2):
            if BAYER[y % 4][x % 4] < 0.5 - (y - eau) / 60:
                img[y, x] = (30, 26, 50)
    for k in range(40):
        x = 340 + r.randint(0, 50)
        y = eau - 4 + r.randint(0, 10)
        img[y, x] = (240, 236, 230)
    for x in range(100, 370, 3):
        img[eau + 1, x] = (220, 214, 220)

    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(img, "RGB").save(f"{OUT}/titre.png")


if __name__ == "__main__":
    generer()
    print("ok")
