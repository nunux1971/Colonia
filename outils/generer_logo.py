"""Le LOGO du titre, « COLONIA », dans l'esprit de l'original : grandes capitales à
empattements bleu nuit, cernées d'or, avec un filet d'or à l'intérieur et une ombre portée.

  assets/interface/logo.png  (en petits pixels, affiché ×2 par l'écran de titre)

Lancer :  python3 outils/generer_logo.py      (nécessite numpy, pillow et la police
Liberation Serif, installée avec la plupart des distributions Linux)
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "interface")
POLICE = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
TEXTE = "COLONIA"


def dilater(m, n):
    """Grossit un masque de n pixels (dans les 8 directions)."""
    r = m.copy()
    for _ in range(n):
        g = r.copy()
        g[1:, :] |= r[:-1, :]; g[:-1, :] |= r[1:, :]
        g[:, 1:] |= r[:, :-1]; g[:, :-1] |= r[:, 1:]
        g[1:, 1:] |= r[:-1, :-1]; g[:-1, :-1] |= r[1:, 1:]
        g[1:, :-1] |= r[:-1, 1:]; g[:-1, 1:] |= r[1:, :-1]
        r = g
    return r


def eroder(m, n):
    return ~dilater(~m, n)


def logo():
    police = ImageFont.truetype(POLICE, 84)
    boite = police.getbbox(TEXTE)
    w, h = boite[2] - boite[0] + 24, boite[3] - boite[1] + 24
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).text((12 - boite[0], 12 - boite[1]), TEXTE, font=police, fill=255)
    m = np.array(im) >= 128                       # pas d'anticrénelage : de vrais pixels
    a = np.zeros((h, w, 4), np.uint8)
    # L'ombre portée, décalée en bas à droite.
    ombre = np.roll(np.roll(dilater(m, 2), 3, axis=0), 3, axis=1)
    a[ombre] = (20, 12, 6, 200)
    # Le liseré sombre, puis l'or autour des lettres.
    a[dilater(m, 2)] = (36, 22, 10, 255)
    a[dilater(m, 1)] = (232, 184, 72, 255)
    # Le bleu nuit des lettres, un peu plus clair en haut (un reflet).
    yy = np.arange(h)[:, None] * np.ones((1, w))
    haut = yy < h * 0.42
    a[m & haut] = (30, 46, 104, 255)
    a[m & ~haut] = (14, 24, 64, 255)
    # Le filet d'or intérieur.
    filet = eroder(m, 2) & ~eroder(m, 3)
    a[filet] = (214, 166, 60, 255)
    Image.fromarray(a, "RGBA").save(f"{OUT}/logo.png")


if __name__ == "__main__":
    logo()
    print("ok")
