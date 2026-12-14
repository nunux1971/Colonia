"""Le décor du PORT D'EUROPE (La Rochelle), en pixel art, dans l'esprit de l'original :
la pleine mer à gauche (on y voit passer les navires en traversée), et à droite la ville
sur son grand QUAI DE PIERRE, où attendent les colons et où accostent les navires.
Trois bâtiments du quai servent de boutons dans le jeu : la TAVERNE (recruter),
l'ARSENAL avec sa grue (acheter) et l'ACADÉMIE à coupole (former).

Lancer :  python3 outils/generer_port.py      (nécessite numpy et pillow)
Sortie :  assets/interface/port_europe.png (800 × 500, affiché agrandi ×2 dans le jeu)

Repères (en pixels de l'image ; ×2 à l'écran, voir EcranEurope) :
  - horizon : y = 190 ;
  - le quai : x de 400 à 800 ; on s'y tient à y = 300 ; son mur tombe dans l'eau à y = 330 ;
  - taverne x 432-500, arsenal x 516-640, académie x 656-784 (pied à y = 296) ;
  - bande du marché, en bas : y = 460 à 500 (recouverte par l'interface).
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

L, H = 800, 500
HORIZON = 190
QUAI_Y = 300           # là où se tiennent les colons
QUAI_BAS = 330         # le pied du mur du quai, dans l'eau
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


def taverne(d, x0, base):
    """La taverne (on y recrute) : colombages, enseigne au tonneau, fenêtres éclairées."""
    d.rectangle((x0, base - 40, x0 + 68, base - 1), fill=(232, 220, 188))
    for xx in range(x0, x0 + 69, 9):
        d.line((xx, base - 40, xx, base - 1), fill=(110, 76, 46))
    for yy in (base - 40, base - 26, base - 13):
        d.line((x0, yy, x0 + 68, yy), fill=(110, 76, 46))
    for xx in range(x0 + 4, x0 + 64, 9):
        d.rectangle((xx + 1, base - 22, xx + 5, base - 16), fill=(250, 210, 110))      # fenêtres éclairées
        d.rectangle((xx + 1, base - 36, xx + 5, base - 30), fill=(60, 70, 92))
    d.polygon([(x0 - 3, base - 40), (x0 + 34, base - 62), (x0 + 71, base - 40)], fill=(150, 70, 50))
    d.line((x0 - 3, base - 40, x0 + 34, base - 62), fill=(184, 96, 70))
    d.rectangle((x0 + 30, base - 11, x0 + 38, base - 1), fill=(70, 46, 28))
    d.line((x0 + 68, base - 30, x0 + 80, base - 30), fill=(70, 50, 30))                 # potence
    d.ellipse((x0 + 72, base - 29, x0 + 80, base - 21), fill=(150, 100, 56))           # tonneau-enseigne
    d.line((x0 + 72, base - 25, x0 + 80, base - 25), fill=(80, 80, 86))
    for xx in (x0 + 4, x0 + 12):                                                        # tonneaux devant
        d.rectangle((xx, base - 8, xx + 6, base - 1), fill=(140, 92, 46))
        d.line((xx, base - 5, xx + 6, base - 5), fill=(80, 80, 86))


def arsenal(d, x0, base):
    """L'arsenal du port (on y achète navires, artillerie, marchandises) : un grand hangar
    de pierre, des canons devant, et la GRUE de bois qui charge les navires."""
    d.rectangle((x0, base - 44, x0 + 96, base - 1), fill=(178, 168, 146))
    d.rectangle((x0 + 84, base - 44, x0 + 96, base - 1), fill=(140, 130, 112))
    for yy in range(base - 41, base, 5):
        for xx in range(x0 + (yy // 5) % 3, x0 + 84, 6):
            d.point((xx, yy), fill=(150, 140, 120))
    d.polygon([(x0 - 3, base - 44), (x0 + 10, base - 56), (x0 + 86, base - 56), (x0 + 99, base - 44)], fill=(84, 84, 98))
    for k, xx in enumerate(range(x0 + 10, x0 + 86, 24)):                                # grandes arcades
        d.rectangle((xx, base - 24, xx + 14, base - 1), fill=(56, 44, 34))
        d.ellipse((xx, base - 30, xx + 14, base - 18), fill=(56, 44, 34))
    for xx in range(x0 + 8, x0 + 88, 12):
        d.rectangle((xx, base - 38, xx + 4, base - 33), fill=(60, 70, 92))
    # La grue, sur le bord du quai.
    gx = x0 + 112
    d.rectangle((gx, base - 64, gx + 3, base - 1), fill=(110, 76, 46))
    d.line((gx + 1, base - 64, gx - 30, base - 52), fill=(110, 76, 46), width=2)
    d.line((gx - 28, base - 53, gx - 28, base - 30), fill=(150, 140, 120))
    d.rectangle((gx - 32, base - 30, gx - 24, base - 24), fill=(176, 140, 84))
    for xx in (x0 + 2, x0 + 22):                                                        # deux canons
        d.rectangle((xx, base - 6, xx + 12, base - 3), fill=(56, 56, 62))
        d.ellipse((xx + 1, base - 6, xx + 6, base - 1), outline=(110, 76, 44))


def academie(d, x0, base):
    """L'académie (on y forme des experts) : une façade classique à colonnes et sa coupole."""
    d.rectangle((x0, base - 40, x0 + 128, base - 1), fill=(236, 230, 212))
    d.rectangle((x0 + 116, base - 40, x0 + 128, base - 1), fill=(206, 198, 178))
    d.rectangle((x0 - 3, base - 44, x0 + 131, base - 40), fill=(206, 198, 178))         # entablement
    d.polygon([(x0 + 40, base - 44), (x0 + 64, base - 58), (x0 + 88, base - 44)], fill=(226, 220, 200))
    d.line((x0 + 40, base - 44, x0 + 64, base - 58), fill=(180, 172, 150))
    for xx in range(x0 + 42, x0 + 88, 9):                                               # colonnes
        d.rectangle((xx, base - 38, xx + 3, base - 4), fill=(250, 246, 234))
        d.line((xx + 3, base - 38, xx + 3, base - 4), fill=(200, 192, 172))
    for xx in list(range(x0 + 6, x0 + 38, 10)) + list(range(x0 + 92, x0 + 124, 10)):
        d.rectangle((xx, base - 32, xx + 5, base - 22), fill=(60, 70, 92))
        d.rectangle((xx, base - 16, xx + 5, base - 6), fill=(60, 70, 92))
    d.rectangle((x0 + 50, base - 66, x0 + 78, base - 58), fill=(236, 230, 212))         # tambour
    d.pieslice((x0 + 48, base - 86, x0 + 80, base - 54), 180, 360, fill=(110, 150, 140))  # coupole de cuivre vert
    d.arc((x0 + 48, base - 86, x0 + 80, base - 54), 200, 260, fill=(150, 190, 176))
    d.line((x0 + 64, base - 86, x0 + 64, base - 92), fill=(220, 190, 90))
    d.rectangle((x0 - 3, base - 3, x0 + 131, base - 1), fill=(206, 198, 178))           # marches


def generer():
    r = random.Random(1628)          # (le grand siège de La Rochelle)
    img = np.zeros((H, L, 3), np.uint8)
    # --- le ciel
    degrade(img, 0, HORIZON, [(112, 152, 214), (128, 166, 222), (146, 182, 230), (166, 198, 236), (186, 212, 240)])
    for cx, cy, w in ((120, 40, 110), (360, 30, 80), (600, 50, 120), (250, 100, 140), (70, 140, 60),
                      (480, 120, 100), (720, 110, 60), (330, 160, 90)):
        nuage(img, r, cx, cy, w)
    # --- la mer : une brume claire à l'horizon, puis de plus en plus profonde
    degrade(img, HORIZON, H, [(196, 220, 240), (150, 186, 226), (104, 148, 208), (70, 116, 188),
                              (52, 94, 170), (40, 78, 154)])
    for _ in range(520):                                         # vaguelettes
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

    # --- au loin, sur l'horizon : la côte et des voiles
    for x in range(0, 300):
        h = int(4 + 3 * math.sin(x / 23.0) + 2 * math.sin(x / 7.0))
        d.line((x, HORIZON - h, x, HORIZON), fill=(150, 170, 186))
    for x in (120, 200, 330):
        d.polygon([(x, HORIZON + 4), (x + 3, HORIZON - 6), (x + 6, HORIZON + 4)], fill=(236, 236, 240))

    # --- la ville, derrière le quai : des rangées de maisons de plus en plus proches
    facades = [(226, 214, 186), (214, 176, 120), (176, 96, 70), (190, 190, 196), (160, 172, 188),
               (232, 200, 176), (204, 150, 100), (150, 120, 96), (236, 226, 200)]
    toits = [(70, 70, 84), (150, 70, 50), (96, 90, 96), (170, 86, 56)]
    for base, hmin, hmax in ((QUAI_Y - 52, 20, 34), (QUAI_Y - 30, 26, 40)):
        x = 400
        while x < L:
            w = r.randint(14, 24)
            maison(d, x, base, w, r.randint(hmin, hmax), r.choice(facades), r.choice(toits), r,
                   pignon=r.random() < 0.6)
            x += w + r.choice([0, 1, 2])
    tour(d, 590, QUAI_Y - 70, 12, 50, (170, 162, 146), crenaux=False, fleche=True)   # le clocher
    # --- le quai de pierre : le dessus (où l'on marche), puis le mur qui plonge dans l'eau
    d.rectangle((400, QUAI_Y - 4, L, QUAI_Y + 6), fill=(186, 176, 152))
    for xx in range(402, L, 11):
        d.line((xx, QUAI_Y - 3, xx, QUAI_Y + 5), fill=(166, 156, 134))
    d.rectangle((400, QUAI_Y + 6, L, QUAI_BAS), fill=(150, 140, 120))
    for yy in range(QUAI_Y + 9, QUAI_BAS, 6):
        for xx in range(400 + (yy // 6) % 2 * 6, L, 12):
            d.line((xx, yy, xx + 10, yy), fill=(128, 118, 100))
            d.line((xx, yy, xx, yy + 5), fill=(128, 118, 100))
    d.line((400, QUAI_Y + 6, L, QUAI_Y + 6), fill=(110, 100, 84))
    for xx in range(430, L, 60):                                  # anneaux d'amarrage
        d.ellipse((xx, QUAI_Y + 12, xx + 5, QUAI_Y + 17), outline=(70, 66, 60))
    d.rectangle((400, QUAI_BAS - 2, L, QUAI_BAS + 2), fill=(90, 110, 120))   # l'eau verdie au pied du mur
    # Les trois bâtiments du quai (ce sont des boutons dans le jeu).
    taverne(d, 432, QUAI_Y - 4)
    arsenal(d, 516, QUAI_Y - 4)
    academie(d, 656, QUAI_Y - 4)
    # La tour Saint-Nicolas, au bout du quai, qui garde l'entrée du port.
    tour(d, 392, QUAI_BAS, 30, 96, (178, 168, 146))
    # Les mouettes.
    for x, y in ((240, 70), (252, 66), (520, 90), (610, 150), (300, 220)):
        d.line((x - 3, y - 1, x, y), fill=(60, 60, 70)); d.line((x, y, x + 3, y - 1), fill=(60, 60, 70))

    os.makedirs(OUT, exist_ok=True)
    im.save(f"{OUT}/port_europe.png")

if __name__ == "__main__":
    generer()
    print("ok")
