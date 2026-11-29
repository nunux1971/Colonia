"""Le décor du PORT D'EUROPE (La Rochelle), en pixel art : ciel nuageux, mer, la ville
avec ses tours, la plage et le ponton où attendent les colons.

Lancer :  python3 outils/generer_port.py      (nécessite numpy et pillow)
Sortie :  assets/interface/port_europe.png (800 × 500, affiché agrandi ×2 dans le jeu)

Repères (en pixels de l'image ; ×2 à l'écran) :
  - horizon : y = 260 ;
  - ponton des quais : plancher à y = 430, de x = 640 à 800 ;
  - bande du marché, en bas : y = 460 à 500 (recouverte par l'interface).
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

L, H = 800, 500
HORIZON = 260
PONTON_Y = 430
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "interface")
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16


def bayer(h, w):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def degrade(img, y0, y1, couleurs, x0=0, x1=L):
    """Un dégradé vertical en bandes de couleurs tramées (pas de mélange lisse : du pixel art)."""
    h = y1 - y0
    t = (np.arange(h) / max(1, h - 1))[:, None] * (len(couleurs) - 1)
    t = np.repeat(t, x1 - x0, axis=1)
    i = np.floor(t).astype(int)
    frac = t - i
    i = np.where(frac > bayer(h, x1 - x0), i + 1, i)
    i = np.clip(i, 0, len(couleurs) - 1)
    img[y0:y1, x0:x1] = np.array(couleurs, np.uint8)[i]


def nuage(img, r, cx, cy, largeur):
    """Un nuage : des boules qui se chevauchent, le haut éclairé, le dessous gris bleuté,
    les bords tramés."""
    blanc, ombre, bord = (240, 244, 250), (206, 218, 238), (186, 204, 232)
    boules = [(cx + r.uniform(-largeur / 2, largeur / 2), cy + r.uniform(-5, 1), r.uniform(7, 15))
              for _ in range(int(largeur / 9) + 2)]
    for y in range(int(cy - 20), int(cy + 12)):
        for x in range(int(cx - largeur / 2 - 16), int(cx + largeur / 2 + 16)):
            if not (0 <= x < L and 0 <= y < HORIZON):
                continue
            dedans = max(1 - ((x - bx) / (rr * 1.8)) ** 2 - ((y - by) / rr) ** 2 for bx, by, rr in boules)
            if dedans <= 0:
                continue
            if y > cy + 5:                       # le dessous est plat
                continue
            if dedans < 0.25 and BAYER[y % 4][x % 4] > dedans * 4:
                continue
            haut = min(((y - by) / rr) for bx, by, rr in boules if abs(x - bx) < rr * 1.8)
            img[y, x] = blanc if haut < -0.1 else ombre if y < cy + 2 else bord


def maison(d, x, base, w, h, facade, toit, r, pignon=True):
    """Une maison de la ville : façade, fenêtres en grille, toit pentu ou pignon à redents."""
    clair = tuple(min(255, int(c * 1.12)) for c in facade)
    ombre = tuple(int(c * 0.78) for c in facade)
    d.rectangle((x, base - h, x + w - 1, base - 1), fill=facade)
    d.line((x, base - h, x, base - 1), fill=clair)
    d.line((x + w - 1, base - h, x + w - 1, base - 1), fill=ombre)
    # Fenêtres : un étage tous les 7 pixels.
    vitre, cadre = (60, 70, 92), (236, 230, 214)
    for ey in range(base - h + 4, base - 6, 7):
        for ex in range(x + 2, x + w - 3, 5):
            d.rectangle((ex, ey, ex + 2, ey + 3), fill=cadre)
            d.rectangle((ex + 1, ey + 1, ex + 1, ey + 3), fill=vitre)
    # Porte (ou arcade au rez-de-chaussée, comme sous les arcades de La Rochelle).
    d.rectangle((x + w // 2 - 2, base - 6, x + w // 2 + 1, base - 1), fill=(54, 40, 30))
    toit_c = tuple(min(255, int(c * 1.15)) for c in toit)
    if pignon:
        haut = w // 2 + 2
        d.polygon([(x - 1, base - h), (x + w // 2, base - h - haut), (x + w, base - h)], fill=toit)
        d.line((x - 1, base - h, x + w // 2, base - h - haut), fill=toit_c)
        d.point((x + w // 2, base - h - haut + 3), fill=(30, 26, 24))   # lucarne
    else:
        d.rectangle((x - 1, base - h - 6, x + w, base - h), fill=toit)
        d.line((x - 1, base - h - 6, x + w, base - h - 6), fill=toit_c)
        cx = x + r.randint(2, w - 4)
        d.rectangle((cx, base - h - 10, cx + 2, base - h - 6), fill=(150, 80, 60))     # cheminée


def tour(d, x, base, w, h, pierre, crenaux=True, fleche=False):
    clair = tuple(min(255, int(c * 1.15)) for c in pierre)
    ombre = tuple(int(c * 0.72) for c in pierre)
    d.rectangle((x, base - h, x + w - 1, base - 1), fill=pierre)
    d.rectangle((x + w * 2 // 3, base - h, x + w - 1, base - 1), fill=ombre)
    d.line((x, base - h, x, base - 1), fill=clair)
    for yy in range(base - h + 3, base, 5):                  # assises de pierre
        for xx in range(x + (yy // 5) % 3, x + w, 4):
            d.point((xx, yy), fill=ombre)
    for yy in (base - h + 10, base - h + 24):                 # meurtrières
        d.rectangle((x + w // 3, yy, x + w // 3, yy + 3), fill=(30, 26, 24))
    if crenaux:
        d.rectangle((x - 2, base - h - 2, x + w + 1, base - h), fill=clair)
        for xx in range(x - 2, x + w + 2, 4):
            d.rectangle((xx, base - h - 5, xx + 1, base - h - 3), fill=pierre)
    if fleche:
        for k in range(18):
            demi = (w / 2) * (1 - k / 18)
            d.line((x + w / 2 - demi, base - h - k, x + w / 2 + demi, base - h - k),
                   fill=(96, 92, 100) if k % 3 else (120, 116, 124))
        d.line((x + w // 2, base - h - 18, x + w // 2, base - h - 22), fill=(220, 190, 90))


def generer():
    r = random.Random(1628)          # (le grand siège de La Rochelle)
    img = np.zeros((H, L, 3), np.uint8)
    # --- le ciel
    degrade(img, 0, HORIZON, [(112, 152, 214), (128, 166, 222), (146, 182, 230), (166, 198, 236), (186, 212, 240)])
    for cx, cy, w in ((160, 60, 110), (420, 40, 80), (650, 70, 120), (300, 130, 140), (90, 170, 60),
                      (560, 160, 100), (720, 150, 60), (380, 210, 90), (230, 230, 70)):
        nuage(img, r, cx, cy, w)
    # --- la mer : une brume claire à l'horizon, puis de plus en plus profonde
    degrade(img, HORIZON, H, [(196, 220, 240), (150, 186, 226), (104, 148, 208), (70, 116, 188),
                              (52, 94, 170), (40, 78, 154)])
    for _ in range(420):                                         # vaguelettes
        y = r.randint(HORIZON + 8, H - 1)
        x = r.randrange(L)
        prof = (y - HORIZON) / (H - HORIZON)
        w = int(2 + prof * 7)
        c = (220, 234, 248) if r.random() < 0.6 else (60, 100, 170)
        for k in range(w):
            if 0 <= x + k < L:
                img[y, x + k] = c
    im = Image.fromarray(img, "RGB")
    d = ImageDraw.Draw(im)

    # --- la ville, sur son quai de pierre, à droite
    quai_y = HORIZON + 30
    d.rectangle((470, HORIZON + 6, L, quai_y), fill=(150, 140, 120))
    d.line((470, HORIZON + 6, L, HORIZON + 6), fill=(186, 176, 152))
    for xx in range(472, L, 9):
        d.line((xx, HORIZON + 8, xx, quai_y - 1), fill=(128, 118, 100))
    d.rectangle((470, quai_y - 4, L, quai_y), fill=(110, 100, 84))
    base = HORIZON + 6
    # Au fond : le clocher et une rangée de toits plus lointains.
    tour(d, 690, base - 30, 10, 40, (170, 162, 146), crenaux=False, fleche=True)
    facades = [(226, 214, 186), (214, 176, 120), (176, 96, 70), (190, 190, 196), (160, 172, 188),
               (232, 200, 176), (204, 150, 100), (150, 120, 96), (236, 226, 200)]
    toits = [(70, 70, 84), (150, 70, 50), (96, 90, 96), (170, 86, 56)]
    x = 560
    while x < L:
        w = r.randint(14, 24)
        h = r.randint(26, 46)
        maison(d, x, base, w, h, r.choice(facades), r.choice(toits), r, pignon=r.random() < 0.6)
        x += w + r.choice([0, 0, 1])
    # Les tours du vieux port, de part et d'autre de l'entrée.
    tour(d, 486, base + 4, 30, 64, (178, 168, 146))          # tour Saint-Nicolas
    tour(d, 532, base + 4, 22, 48, (170, 160, 140))          # tour de la Chaîne
    # La chaîne qui fermait le port, tendue entre les deux tours.
    for xx in range(516, 532, 2):
        d.point((xx, base - 8 + int(3 * math.sin((xx - 516) / 16 * math.pi))), fill=(60, 56, 52))

    # --- la plage et la colline, en bas à droite
    a = np.array(im)
    terre = [(150, 118, 70), (176, 140, 86), (200, 166, 108), (224, 196, 138)]
    for y in range(quai_y, H):
        bord = int(800 - (y - quai_y) * 0.62 - 14 * math.sin((y - quai_y) / 23))
        for x in range(bord, L):
            dist = x - bord
            if dist < 4:
                c = (230, 238, 246) if (x + y) % 3 else (196, 216, 236)      # écume
            elif dist < 12:
                c = terre[3] if BAYER[y % 4][x % 4] < 0.6 else terre[2]       # sable mouillé
            else:
                k = min(3, int((dist - 12) / 30))
                c = terre[2 - min(2, k)] if BAYER[y % 4][x % 4] < 0.7 else terre[1]
                if dist > 80 and (x * 7 + y * 13) % 41 == 0:
                    c = (90, 130, 60)                                         # touffes d'herbe
            a[y, x] = c
    im = Image.fromarray(a, "RGB")
    d = ImageDraw.Draw(im)
    # Une barque échouée sur la plage.
    d.polygon([(748, 396), (788, 396), (782, 404), (754, 404)], fill=(120, 76, 40))
    d.line((748, 396, 788, 396), fill=(170, 120, 70))

    # --- le ponton des quais, sur pilotis
    bois, bois_c, bois_o = (128, 86, 48), (166, 120, 72), (84, 54, 28)
    for xx in range(646, L, 18):
        d.rectangle((xx, PONTON_Y + 4, xx + 3, PONTON_Y + 30), fill=bois_o)
        d.line((xx, PONTON_Y + 4, xx, PONTON_Y + 30), fill=bois)
    d.rectangle((636, PONTON_Y, L, PONTON_Y + 5), fill=bois)
    d.line((636, PONTON_Y, L, PONTON_Y), fill=bois_c)
    for xx in range(640, L, 7):
        d.line((xx, PONTON_Y + 1, xx, PONTON_Y + 5), fill=bois_o)
    for xx in range(636, L, 24):                                   # garde-corps
        d.rectangle((xx, PONTON_Y - 10, xx + 1, PONTON_Y - 1), fill=bois_o)
    d.line((636, PONTON_Y - 9, L, PONTON_Y - 9), fill=bois)
    # Des tonneaux et une caisse au bout du ponton.
    for xx in (778, 787):
        d.rectangle((xx, PONTON_Y - 9, xx + 7, PONTON_Y - 1), fill=(140, 92, 46))
        d.line((xx, PONTON_Y - 6, xx + 7, PONTON_Y - 6), fill=(80, 80, 86))
    d.rectangle((770, PONTON_Y - 7, 777, PONTON_Y - 1), fill=(176, 140, 84))
    d.line((770, PONTON_Y - 7, 777, PONTON_Y - 1), fill=(120, 90, 50))

    # Les mouettes.
    for x, y in ((240, 100), (252, 96), (520, 120), (610, 200)):
        d.line((x - 3, y - 1, x, y), fill=(60, 60, 70)); d.line((x, y, x + 3, y - 1), fill=(60, 60, 70))

    os.makedirs(OUT, exist_ok=True)
    im.save(f"{OUT}/port_europe.png")


if __name__ == "__main__":
    generer()
    print("ok")
