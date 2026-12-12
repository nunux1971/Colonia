"""Fabrique les images de l'interface : assets/interface/*.png

  bois.png        : planches de bois, à répéter (fond du panneau latéral, des écrans) ;
  parchemin.png   : papier, à répéter ;
  cadre.png       : un cadre de bois biseauté autour d'un parchemin (style « 9 morceaux ») ;
  cadre_dore.png  : le cadre doré ouvragé des fenêtres (coins ornés d'un rubis) ;
  bouton.png, bouton_survol.png, bouton_appui.png : boutons en bois ;
  creux.png       : un cadre enfoncé (autour de la mini-carte).

Tout est dessiné à l'échelle 1 puis agrandi ×2 (pixels de 2 × 2, comme la police).
Lancer :  python3 outils/generer_interface.py
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "interface")
ECHELLE = 2
rng = np.random.default_rng(1492)


def bruit_doux(h, w, cellule, cellule_x=None):
    """Bruit de valeur répétable (les bords se raccordent), entre 0 et 1.
    « cellule_x » : une autre taille en largeur, pour un bruit étiré (les veines du bois)."""
    cellule_x = cellule_x or cellule
    gh, gw = max(1, h // cellule), max(1, w // cellule_x)
    g = rng.random((gh, gw))
    ys = np.arange(h) / cellule
    xs = np.arange(w) / cellule_x
    y0 = np.floor(ys).astype(int) % gh
    x0 = np.floor(xs).astype(int) % gw
    ty = ys - np.floor(ys)
    tx = xs - np.floor(xs)
    ty = ty * ty * (3 - 2 * ty)
    tx = tx * tx * (3 - 2 * tx)
    a = g[y0][:, x0] * (1 - tx) + g[y0][:, (x0 + 1) % gw] * tx
    b = g[(y0 + 1) % gh][:, x0] * (1 - tx) + g[(y0 + 1) % gh][:, (x0 + 1) % gw] * tx
    return a * (1 - ty[:, None]) + b * ty[:, None]


def tramer(valeurs, palette):
    """Valeurs 0..1 → couleurs d'une petite palette, avec un tramage de Bayer (rendu rétro)."""
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.5
    h, w = valeurs.shape
    seuil = bayer[np.arange(h)[:, None] % 4, np.arange(w)[None, :] % 4]
    n = len(palette)
    idx = np.clip(np.floor(valeurs * n + seuil * 0.9), 0, n - 1).astype(int)
    pal = np.array([list(c) + [255] for c in palette], dtype=np.uint8)
    return pal[idx]


def agrandir(a):
    return np.repeat(np.repeat(a, ECHELLE, axis=0), ECHELLE, axis=1)


def sauver(a, nom):
    Image.fromarray(agrandir(a).astype(np.uint8), "RGBA").save(os.path.join(OUT, nom))


# ------------------------------------------------------------------ bois
BOIS = [(58, 34, 18), (78, 47, 25), (98, 61, 33), (118, 76, 42), (136, 91, 52)]


def bois(w=64, h=64):
    # Les veines : un bruit étiré dans le sens des planches (horizontal).
    veines = bruit_doux(h, w, 2, 16)        # fines et très allongées
    taches = bruit_doux(h, w, 8)
    v = 0.6 * veines + 0.4 * taches
    lignes = (np.sin(np.arange(h)[:, None] * 1.7 + v * 6) + 1) / 2
    v = 0.6 * v + 0.4 * lignes
    a = tramer(v, BOIS)
    # Les joints entre planches (toutes les 16 lignes), décalés d'une planche à l'autre.
    for p in range(h // 16):
        y = p * 16
        a[y, :] = (40, 22, 12, 255)
        a[y + 1, :] = np.minimum(a[y + 1, :].astype(int) + 22, 255)
        x = (p * 23) % w
        a[y:y + 16, x] = (40, 22, 12, 255)
    # Quelques nœuds.
    for (cx, cy) in [(14, 7), (47, 25), (30, 42), (55, 57)]:
        for y in range(cy - 2, cy + 3):
            for x in range(cx - 3, cx + 4):
                d = ((x - cx) / 3.2) ** 2 + ((y - cy) / 2.2) ** 2
                if d < 1:
                    a[y % h, x % w] = BOIS[0] + (255,) if d < 0.4 else BOIS[1] + (255,)
    return a


# ------------------------------------------------------------------ parchemin
PARCHEMIN = [(196, 170, 120), (212, 188, 138), (224, 203, 155), (233, 215, 170)]


def parchemin(w=64, h=64):
    v = 0.6 * bruit_doux(h, w, 16) + 0.4 * bruit_doux(h, w, 4)
    return tramer(0.25 + v * 0.75, PARCHEMIN)


# ------------------------------------------------------------------ cadres et boutons

def biseau(a, epaisseur, clair, fonce, contour=(30, 16, 8, 255)):
    """Un cadre biseauté sur les bords de « a » : clair en haut à gauche, foncé en bas à droite."""
    h, w = a.shape[:2]
    a[0, :] = a[-1, :] = contour
    a[:, 0] = a[:, -1] = contour
    for i in range(1, epaisseur):
        a[i, i:w - i] = clair
        a[i:h - i, i] = clair
        a[h - 1 - i, i:w - i] = fonce
        a[i:h - i, w - 1 - i] = fonce
    return a


PARCHEMIN_UNI = (230, 211, 166, 255)


def cadre(taille=24, bord=5):
    """Un cadre biseauté autour d'un parchemin uni. Godot le découpe en « 9 morceaux » et
    ÉTIRE les bords et le centre : tout doit donc être uniforme dans le sens de la longueur
    (des bandes de couleur, sans motif), sinon l'étirement ou la répétition se verraient.
    De l'extérieur vers l'intérieur : contour noir, biseau (clair en haut à gauche, sombre
    en bas à droite), deux rangs de bois, un liseré, puis le parchemin."""
    a = np.zeros((taille, taille, 4), np.uint8)
    a[:, :] = PARCHEMIN_UNI
    bandes = [(30, 16, 8), None, (110, 70, 38), (96, 60, 32), (124, 94, 58)]
    for i, couleur in enumerate(bandes):
        if couleur is None:
            continue
        a[i, i:taille - i] = a[taille - 1 - i, i:taille - i] = couleur + (255,)
        a[i:taille - i, i] = a[i:taille - i, taille - 1 - i] = couleur + (255,)
    a = biseau_ligne(a, 1, (170, 120, 72, 255), (62, 36, 18, 255))
    return a


def biseau_ligne(a, i, clair, fonce):
    """Le rang « i » du cadre : clair en haut et à gauche, foncé en bas et à droite."""
    h, w = a.shape[:2]
    a[i, i:w - i] = clair
    a[i:h - i, i] = clair
    a[h - 1 - i, i:w - i] = fonce
    a[i:h - i, w - 1 - i] = fonce
    return a


def bouton(etat):
    """Bouton : bois uni (pour la même raison que le cadre), biseauté. Enfoncé, le biseau
    s'inverse : l'ombre passe en haut à gauche."""
    h, w = 16, 24
    teinte = {"normal": (112, 72, 40), "survol": (134, 90, 52), "appui": (92, 58, 31)}[etat]
    a = np.zeros((h, w, 4), np.uint8)
    a[:, :] = teinte + (255,)
    a[0, :] = a[-1, :] = (30, 16, 8, 255)
    a[:, 0] = a[:, -1] = (30, 16, 8, 255)
    if etat == "appui":
        a = biseau_ligne(a, 1, (60, 35, 18, 255), (150, 104, 62, 255))
    else:
        a = biseau_ligne(a, 1, (176, 126, 78, 255), (60, 35, 18, 255))
    return a


def creux(taille=16):
    a = np.zeros((taille, taille, 4), np.uint8)
    a[:, :] = (20, 12, 6, 255)
    return biseau(a, 2, (40, 24, 12, 255), (150, 102, 60, 255))


# ------------------------------------------------------------------ cadre doré
OR = [(44, 24, 6), (255, 236, 150), (232, 186, 70), (204, 152, 44), (160, 108, 26), (92, 56, 14)]


def cadre_dore(taille=32, bord=12):
    """Le cadre doré ouvragé des fenêtres, dans l'esprit de la frise du titre de Colonization.
    Les BORDS sont faits de bandes unies (contour, or clair, or, or sombre…), car Godot les
    étire ; tout l'ornement est dans les quatre COINS, qui ne sont jamais déformés :
    un bouton d'or carré, en relief, serti d'un losange rouge (un « rubis »).
    De l'extérieur vers l'intérieur : contour, quatre rangs d'or (du clair au sombre),
    un filet sombre, un filet rouge, un filet brun, puis le parchemin."""
    a = np.zeros((taille, taille, 4), np.uint8)
    a[:, :] = PARCHEMIN_UNI
    bandes = OR + [(120, 30, 20), (60, 34, 12), (150, 112, 66), (196, 168, 118), None, None]
    for i, couleur in enumerate(bandes[:bord]):
        if couleur is None:
            continue
        a[i, i:taille - i] = a[taille - 1 - i, i:taille - i] = couleur + (255,)
        a[i:taille - i, i] = a[i:taille - i, taille - 1 - i] = couleur + (255,)
    # Les coins : un bouton d'or de 10 × 10, puis un rubis en losange au milieu.
    bouton = np.zeros((10, 10, 4), np.uint8)
    bouton[:, :] = OR[2] + (255,)
    biseau(bouton, 3, OR[1] + (255,), OR[4] + (255,), OR[0] + (255,))
    for y in range(10):
        for x in range(10):
            d = abs(x - 4.5) + abs(y - 4.5)
            if d <= 2.0:
                bouton[y, x] = (196, 32, 28, 255)
            elif d <= 3.0:
                bouton[y, x] = (90, 14, 10, 255)
    bouton[3, 4] = bouton[4, 3] = (255, 150, 140, 255)          # reflet du rubis
    for coin_y, coin_x in [(0, 0), (0, 1), (1, 0), (1, 1)]:
        b = bouton[:, ::-1] if coin_x else bouton
        b = b[::-1, :] if coin_y else b
        y0 = taille - 10 if coin_y else 0
        x0 = taille - 10 if coin_x else 0
        a[y0:y0 + 10, x0:x0 + 10] = b
    return a


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sauver(bois(), "bois.png")
    sauver(parchemin(), "parchemin.png")
    sauver(cadre(), "cadre.png")
    sauver(cadre_dore(), "cadre_dore.png")
    for etat in ("normal", "survol", "appui"):
        sauver(bouton(etat), "bouton.png" if etat == "normal" else "bouton_%s.png" % etat)
    sauver(creux(), "creux.png")
    print("Interface écrite dans", os.path.abspath(OUT))
