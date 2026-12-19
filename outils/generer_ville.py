"""Les dessins de la VILLE LIBRE de l'écran de colonie (comme dans l'original : des
bâtiments posés en vrac sur le sable, des bosquets là où rien n'est encore construit).

Lancer :  python3 outils/generer_ville.py        (nécessite numpy et pillow)
Sorties (assets/interface/), dessinées en petit puis agrandies ×2 :
  ville_bosquets.png  : 3 bosquets d'arbres (96 × 48 chacun) pour les emplacements vides ;
  ville_entrepot.png  : entrepôt, puis entrepôt agrandi ;
  ville_presse.png    : presse à imprimer, puis journal ;
  ville_docks.png     : docks (un quai), cale sèche (une coque sur son ber), chantier naval ;
  ville_enclos.png    : l'enclos des chevaux, vide puis avec ses chevaux ;
  ville_defense.png   : le mur au bas de la ville (505 × 40 par ligne) : haie, palissade,
                        fort, forteresse ;
  sol_ville_libre.png : le sable de la ville (1010 × 630) avec trois rues de terre.
Les petits dessins réutilisent les outils de generer_batiments.py (Dessin, palette…).
"""
import os
import random

import numpy as np
from PIL import Image

from generer_batiments import (Dessin, L, H, SOL, OUT, CONTOUR, TERRE, TERRE_O, RONDIN, RONDIN_O,
                               RONDIN_C, CREPI, CREPI_O, POUTRE, BRIQUE, BRIQUE_O, PIERRE, PIERRE_O,
                               PIERRE_C, TUILE, TUILE_O, ARDOISE, ARDOISE_O, BARDEAU, BARDEAU_O,
                               VITRE, PORTE, tonneaux, cote, pan_du_fond, teinte_bat, PROF_X, PROF_Y)

FEUILLES = [(52, 96, 44), (70, 122, 54), (96, 148, 66), (128, 172, 84)]
TRONC = (96, 66, 38)


def planche(dessins, sortie):
    """Met des dessins (images L × H) côte à côte, agrandis ×2."""
    out = Image.new("RGBA", (L * len(dessins), H), (0, 0, 0, 0))
    for i, im in enumerate(dessins):
        out.paste(im, (i * L, 0))
    out.resize((out.width * 2, out.height * 2), Image.NEAREST).save(os.path.join(OUT, sortie))


def fini(d, cour=True):
    """Le dessin terminé ; « cour » : avec la petite cour de terre battue sous lui."""
    if cour:
        return Image.fromarray(d.fini(), "RGBA")
    a = np.array(d.im)
    plein = a[:, :, 3] > 0
    g = np.zeros_like(plein)
    g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
    g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
    a[g & ~plein] = (*CONTOUR, 255)
    return Image.fromarray(a, "RGBA")


# ====================================================================== bosquets

def arbre(d, cx, pied, rayon, r, sapin=False):
    """Un arbre : son ombre, son tronc, puis le feuillage (clair en haut à gauche)."""
    for x in range(cx - rayon, cx + rayon + 1):
        d.px(x, pied, (150, 124, 86))
    d.rect(cx - 1, pied - rayon, cx, pied - 1, TRONC)
    if sapin:
        for k in range(rayon * 2):
            demi = (k * rayon) // (rayon * 2) + 1
            y = pied - rayon * 3 + k
            for x in range(cx - demi, cx + demi + 1):
                c = FEUILLES[1] if (x - cx) < 0 else FEUILLES[0]
                if (x + y) % 5 == 0:
                    c = FEUILLES[2]
                d.px(x, y, c)
        return
    centre = pied - rayon - rayon
    for y in range(centre - rayon, centre + rayon + 1):
        for x in range(cx - rayon - 1, cx + rayon + 2):
            dist = ((x - cx) ** 2 + ((y - centre) * 1.15) ** 2) ** 0.5
            if dist <= rayon + r.random() * 0.8:
                lum = 0.55 - ((x - cx) + (y - centre)) / (2.6 * rayon) + r.random() * 0.3
                d.px(x, y, FEUILLES[int(np.clip(lum * 4, 0, 3))])


def buisson(d, cx, pied, r):
    for y in range(pied - 4, pied + 1):
        for x in range(cx - 4, cx + 5):
            if ((x - cx) / 4.5) ** 2 + ((y - pied + 2) / 2.6) ** 2 <= 1:
                d.px(x, y, FEUILLES[1] if r.random() < 0.6 else FEUILLES[2])


def bosquet(graine):
    """Un emplacement vide : quelques arbres et buissons, en désordre."""
    r = random.Random(graine)
    d = Dessin()
    # Un bosquet bien fourni : deux rangées d'arbres (le fond plus haut, plus petit),
    # dessinées du fond vers l'avant pour que les plus proches passent devant.
    places = [(12 + k * 15 + r.randint(-3, 3), SOL - 9 - r.randint(0, 3), r.randint(6, 8)) for k in range(6)]
    places += [(18 + k * 17 + r.randint(-4, 4), SOL - r.randint(0, 3), r.randint(7, 10)) for k in range(5)]
    for x, pied, rayon in places:
        arbre(d, x, pied, rayon, r, sapin=r.random() < 0.25)
    for _ in range(4):
        buisson(d, r.randint(8, 88), SOL + 1 - r.randint(0, 2), r)
    return fini(d, cour=False)


# ====================================================================== bâtiments

def entrepot(agrandi):
    """Une grange à marchandises : grandes portes, caisses ; agrandi : une aile de plus."""
    d = Dessin()
    x0, x1 = (10, 62) if not agrandi else (6, 58)
    y = SOL - 20
    d.rect(x0, y, x1, SOL - 1, RONDIN)
    for yy in range(y + 2, SOL, 3):
        d.ligne(x0, yy, x1, yy, RONDIN_O)
    if not agrandi:                                             # vue de trois quarts (0.25.0)
        cote(d, x1, y, RONDIN, "rondin")
    pan_du_fond(d, ((x0 + x1) // 2, y - 12), (x1 + 3, y), BARDEAU_O, teinte_bat(BARDEAU_O, 0.85))
    d.poly([(x0 - 3, y), ((x0 + x1) // 2, y - 12), (x1 + 3, y)], BARDEAU)
    for k in range(2, 12, 3):
        d.ligne(x0 - 3 + k * 2, y - k, x1 + 3 - k * 2, y - k, BARDEAU_O)
    m = (x0 + x1) // 2
    d.rect(m - 8, SOL - 14, m + 8, SOL - 1, PORTE)              # la grande porte
    d.ligne(m - 8, SOL - 14, m + 8, SOL - 1, (70, 46, 28))
    d.ligne(m + 8, SOL - 14, m - 8, SOL - 1, (70, 46, 28))
    d.rect(m - 3, y - 8, m + 3, y - 4, PORTE)                   # la lucarne du grenier
    if agrandi:
        d.rect(x1 + 1, y + 6, x1 + 26, SOL - 1, CREPI)          # l'aile en colombages
        cote(d, x1 + 26, y + 6, CREPI, "colombage")
        for x in range(x1 + 1, x1 + 27, 6):
            d.ligne(x, y + 6, x, SOL - 1, POUTRE)
        d.poly([(x1 + 24, y - 1), (x1 + 29, y + 6), (x1 + 29 + PROF_X, y + 6 - PROF_Y), (x1 + 24 + PROF_X, y - 1 - PROF_Y),
                (x1 + 6 + PROF_X, y - 1 - PROF_Y), (x1 + 6, y - 1)], TUILE_O)
        d.poly([(x1 - 1, y + 6), (x1 + 6, y - 1), (x1 + 24, y - 1), (x1 + 29, y + 6)], TUILE)
    # Des caisses et des sacs devant.
    for x, h in ((x1 + 2 if not agrandi else 2, 6), (x1 + 9 if not agrandi else 8, 5)):
        d.rect(x, SOL - h, x + 5, SOL - 1, RONDIN_C)
        d.ligne(x, SOL - h, x + 5, SOL - 1, RONDIN_O)
    return fini(d)


def presse(journal):
    """La presse à imprimer : une petite maison de brique, une enseigne à la plume ;
    le journal : un étage de plus et une enseigne « GAZETTE » (des feuilles au vent)."""
    d = Dessin()
    haut = 20 if not journal else 28
    y = SOL - haut
    d.rect(26, y, 70, SOL - 1, BRIQUE)
    for yy in range(y + 3, SOL, 4):
        for x in range(26 + (yy // 4) % 2 * 3, 70, 6):
            d.px(x, yy, BRIQUE_O)
    cote(d, 70, y, BRIQUE, "brique")                            # vue de trois quarts (0.25.0)
    pan_du_fond(d, (48, y - 10), (73, y), ARDOISE_O, teinte_bat(ARDOISE_O, 0.85))
    d.poly([(23, y), (48, y - 10), (73, y)], ARDOISE)
    d.ligne(23, y, 48, y - 10, ARDOISE_O)
    d.rect(42, SOL - 11, 52, SOL - 1, PORTE)
    for x in (30, 57):
        d.rect(x, SOL - 14, x + 6, SOL - 8, VITRE)
        if journal:
            d.rect(x, y + 4, x + 6, y + 10, VITRE)
    # L'enseigne : un panneau crème avec une plume (presse) ou des lignes d'écriture.
    d.rect(36, y + (3 if not journal else 12), 60, y + (9 if not journal else 18), (236, 226, 196))
    ys = y + (5 if not journal else 14)
    if journal:
        for k in range(3):
            d.ligne(39, ys + k * 1 - 1 + k, 57, ys + k * 1 - 1 + k, (60, 50, 40))
    else:
        d.ligne(44, ys + 3, 52, ys - 1, (60, 50, 40))
        d.px(52, ys - 1, (120, 120, 160))
    # Des feuilles qui sèchent sur un fil, à côté.
    d.ligne(82, SOL - 18, 92, SOL - 18, (90, 80, 70))
    d.ligne(82, SOL - 18, 82, SOL - 1, POUTRE); d.ligne(92, SOL - 18, 92, SOL - 1, POUTRE)
    for x in range(84, 91, 4):
        d.rect(x, SOL - 17, x + 2, SOL - 13, (240, 236, 222))
    return fini(d)


def docks(niveau):
    """Un quai de planches sur pilotis qui avance dans l'eau, une grue et des tonneaux ;
    cale sèche : une coque sur son ber ; chantier naval : la coque sous un échafaudage."""
    d = Dessin()
    # L'eau, à droite, et le quai.
    for y in range(SOL - 10, H):
        for x in range(40, L):
            if x - 40 > (SOL - y) * 1.2 - 4:
                d.px(x, y, (74, 120, 176) if (x + y) % 5 else (110, 150, 200))
    d.rect(18, SOL - 6, 94, SOL - 3, RONDIN)
    for x in range(18, 95, 4):
        d.ligne(x, SOL - 6, x, SOL - 3, RONDIN_O)
    for x in range(22, 95, 12):
        d.rect(x, SOL - 2, x + 1, H - 1, RONDIN_O)               # les pilotis
    # La grue de bois et sa charge.
    d.rect(24, SOL - 26, 26, SOL - 7, POUTRE)
    d.ligne(25, SOL - 26, 40, SOL - 22, POUTRE)
    d.ligne(40, SOL - 22, 40, SOL - 14, (150, 140, 120))
    d.rect(38, SOL - 14, 42, SOL - 11, RONDIN_C)
    tonneaux(d, 4, SOL - 2)
    if niveau >= 2:
        # Une coque sur son ber, au fond.
        d.poly([(48, SOL - 18), (86, SOL - 18), (80, SOL - 9), (54, SOL - 9)], (120, 78, 44))
        d.ligne(48, SOL - 18, 86, SOL - 18, (160, 110, 64))
        for x in (56, 66, 76):
            d.ligne(x, SOL - 9, x, SOL - 7, POUTRE)
    if niveau >= 3:
        # L'échafaudage du chantier naval, et un mât qu'on dresse.
        for x in (46, 66, 88):
            d.ligne(x, SOL - 34, x, SOL - 7, POUTRE)
        for y in (SOL - 30, SOL - 22):
            d.ligne(46, y, 88, y, POUTRE)
        d.ligne(67, SOL - 40, 67, SOL - 18, (110, 80, 50))
    return fini(d, cour=False)


def enclos(avec_chevaux):
    """L'enclos : une barrière de bois, une petite écurie, et des chevaux s'il y en a."""
    d = Dessin()
    # L'écurie, à gauche.
    y = SOL - 16
    d.rect(6, y, 32, SOL - 1, RONDIN)
    for yy in range(y + 2, SOL, 3):
        d.ligne(6, yy, 32, yy, RONDIN_O)
    d.poly([(3, y), (19, y - 8), (35, y)], BARDEAU)
    d.rect(14, SOL - 10, 24, SOL - 1, PORTE)
    d.ligne(14, SOL - 6, 24, SOL - 6, (70, 46, 28))
    # La barrière : deux lisses sur des piquets, du bord de l'écurie jusqu'au bout.
    for x in range(36, 92, 7):
        d.rect(x, SOL - 9, x + 1, SOL - 1, RONDIN_O)
    for yy in (SOL - 8, SOL - 4):
        d.ligne(35, yy, 92, yy, RONDIN_C)
    d.ligne(92, SOL - 9, 92, SOL - 22, RONDIN_O); d.ligne(35, SOL - 22, 92, SOL - 22, RONDIN_C)
    d.ligne(35, SOL - 18, 92, SOL - 18, RONDIN_C)
    for x in range(36, 92, 7):
        d.ligne(x, SOL - 22, x, SOL - 18, RONDIN_O)
    if avec_chevaux:
        for cx, robe in ((48, (150, 96, 56)), (70, (230, 226, 214)), (82, (92, 62, 40))):
            # Un cheval de profil : corps, cou, tête, quatre jambes, la queue.
            d.rect(cx - 6, SOL - 15, cx + 3, SOL - 11, robe)
            d.rect(cx + 3, SOL - 19, cx + 5, SOL - 13, robe)
            d.rect(cx + 5, SOL - 19, cx + 7, SOL - 17, robe)
            for x in (cx - 5, cx - 3, cx + 1, cx + 3):
                d.rect(x, SOL - 10, x, SOL - 7, robe)
            d.ligne(cx - 7, SOL - 15, cx - 8, SOL - 11, (60, 40, 26))
            d.px(cx + 6, SOL - 18, (30, 20, 16))
    return fini(d, cour=False)


# ====================================================================== défense

def defense():
    """Le mur au bas de la ville, une ligne par niveau (505 × 40, agrandi ×2) :
    0 haie, 1 palissade de pieux, 2 fort (mur de pierre blonde et tours),
    3 forteresse (pierre grise, bastions et canons)."""
    W, Hd = 505, 40
    lignes = []
    r = random.Random(7)
    for niveau in range(4):
        im = Image.new("RGBA", (W, Hd), (0, 0, 0, 0))
        a = np.array(im)
        base = Hd - 6
        if niveau == 0:
            for x in range(0, W):
                h = 7 + int(3 * np.sin(x / 7.0) + 2 * np.sin(x / 3.1))
                for y in range(base - h, base):
                    c = FEUILLES[1] if (x * 3 + y) % 7 else FEUILLES[2]
                    if y < base - h + 2:
                        c = FEUILLES[2]
                    a[y, x] = (*c, 255)
        elif niveau == 1:
            for x in range(0, W - 3, 4):
                h = 13 + r.randint(-2, 2)
                a[base - h:base, x:x + 3] = (*RONDIN, 255)
                a[base - h:base, x + 2] = (*RONDIN_O, 255)
                a[base - h - 2:base - h, x + 1] = (*RONDIN_C, 255)    # la pointe
            a[base - 9:base - 7, :] = (*RONDIN_O, 255)               # la traverse
        else:
            clair, ombre, joint = ((214, 198, 160), (176, 160, 124), (140, 126, 96)) if niveau == 2 \
                else ((160, 166, 180), (120, 126, 142), (88, 92, 106))
            haut = 12 if niveau == 2 else 15
            a[base - haut:base, :] = (*clair, 255)
            for y in range(base - haut, base, 4):
                for x in range((y // 4) % 2 * 5, W, 10):
                    a[y, x:x + 9] = (*clair, 255)
                    a[y + 3, x:x + 9] = (*joint, 255)
                    a[y:y + 4, x] = (*joint, 255)
            for x in range(0, W, 6):                               # les créneaux
                a[base - haut - 4:base - haut, x:x + 3] = (*clair, 255)
            tours = range(30, W, 120)
            for x in tours:
                largeur = 14 if niveau == 2 else 18
                th = haut + (6 if niveau == 2 else 9)
                a[base - th:base, x:x + largeur] = (*clair, 255)
                a[base - th:base, x + largeur - 4:x + largeur] = (*ombre, 255)
                for k in range(x, x + largeur, 4):
                    a[base - th - 3:base - th, k:k + 2] = (*clair, 255)
                a[base - th + 6:base - th + 10, x + largeur // 2 - 1:x + largeur // 2 + 1] = (30, 30, 36, 255)
                if niveau == 3:                                    # un canon sur chaque tour
                    a[base - th - 6:base - th - 3, x + 4:x + 14] = (40, 40, 46, 255)
                    a[base - th - 5:base - th - 4, x + 14:x + 18] = (40, 40, 46, 255)
            if niveau == 3:                                        # le fossé devant
                a[base:base + 4, :] = (66, 100, 134, 255)
                a[base + 1, ::3] = (110, 146, 180, 255)
        # Le contour sombre, comme les autres dessins.
        plein = a[:, :, 3] > 0
        g = np.zeros_like(plein)
        g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
        g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
        a[g & ~plein] = (*CONTOUR, 255)
        lignes.append(a)
    out = np.concatenate(lignes, axis=0)
    Image.fromarray(out, "RGBA").resize((W * 2, Hd * 2 * 4), Image.NEAREST).save(os.path.join(OUT, "ville_defense.png"))


# ====================================================================== sol

## Les lignes des trois rues (en pixels de l'écran, dans le repère du sol) : sous les
## pieds des ouvriers de chaque rangée. Les mêmes valeurs sont dans scripts/passants.gd.
RUES = (150, 315, 480)


def sol_libre():
    """Le sable de la ville (1010 × 630, dessiné à moitié puis doublé) et trois rues de
    terre où passent les passants.
    0.24.0 : un sol plus vivant. Les rues ont des ornières, des cailloux et une lisière
    d'herbe ; le sable est moucheté de touffes et de fleurs ; et la bande vide au bas de
    la ville (sous la dernière rue) devient un potager et un verger clos, avec un puits."""
    w, h = 505, 315
    r = np.random.default_rng(5)
    a = np.zeros((h, w, 3), np.uint8)
    bruit = r.random((h, w))
    sable = [(208, 186, 138), (220, 200, 152), (230, 212, 166), (238, 222, 180)]
    yy, xx = np.mgrid[0:h, 0:w]
    lisse = (np.sin(xx / 23.0) + np.sin(yy / 17.0 + xx / 41.0)) * 0.25 + 0.5
    niveau = np.clip(lisse * 0.7 + bruit * 0.3, 0, 0.999)
    a[:] = np.array(sable)[(niveau * 4).astype(int)]

    # Comme dans l'original : le sable reste nu, seulement moucheté de touffes d'herbe,
    # de quelques fleurs et de cailloux (la verdure est autour des bâtiments).
    herbe = np.zeros((h, w), bool)
    for _ in range(420):
        x, y = r.integers(2, w - 2), r.integers(3, h - 1)
        a[y, x] = (120, 146, 74); a[y - 1, x] = (138, 160, 84)
        if r.random() < 0.5:
            a[y, x + 1] = (104, 132, 66); a[y - 2, x] = (150, 170, 96)
        herbe[y, x] = True
    for _ in range(70):
        x, y = r.integers(1, w - 1), r.integers(1, h - 1)
        a[y, x] = [(214, 92, 74), (236, 206, 90), (244, 240, 228)][r.integers(0, 3)]
    # Des cailloux sur la terre.
    for _ in range(260):
        x, y = r.integers(1, w - 1), r.integers(1, h - 1)
        if not herbe[y, x]:
            a[y, x] = (170, 156, 132); a[y, x - 1] = (196, 184, 160)

    for ligne in RUES:
        y0 = ligne // 2
        bord = y0 - 5 + 1.5 * np.sin(xx / 13.0 + y0)
        bas = y0 + 6 + 1.5 * np.sin(xx / 9.0 + 2 * y0)
        rue = (yy >= bord) & (yy <= bas)
        a[rue] = np.array([(170, 132, 88), (182, 144, 98)])[(bruit[rue] > 0.5).astype(int)]
        # Le milieu, bombé, plus clair ; deux ornières de roues, plus sombres.
        milieu = rue & (np.abs(yy - (bord + bas) / 2) < 1.0)
        a[milieu] = (190, 154, 108)
        for decal in (-2.6, 2.6):
            orniere = rue & (np.abs(yy - ((bord + bas) / 2 + decal)) < 0.6) & (bruit > 0.12)
            a[orniere] = (148, 112, 72)
        bords = rue & ~(np.roll(rue, 1, 0) & np.roll(rue, -1, 0))
        a[bords] = (146, 112, 74)
        # La lisière : des brins d'herbe qui débordent sur le bord des rues.
        for x in range(w):
            for y_bord, sens in ((int(bord[0, x]) - 1, -1), (int(bas[0, x]) + 1, 1)):
                if 0 <= y_bord < h and bruit[y_bord, x] < 0.45:
                    a[y_bord, x] = (128, 150, 80)
                    if bruit[y_bord, x] < 0.15 and 0 <= y_bord + sens < h:
                        a[y_bord + sens, x] = (110, 138, 70)
        for _ in range(90):                                  # des cailloux dans la rue
            x = r.integers(1, w - 1)
            y = int(r.uniform(bord[0, x] + 1, bas[0, x]))
            a[y, x] = (204, 190, 166); a[y + 1, x] = (130, 100, 66)

    # (Le mur de défense, posé par-dessus, commence vers y = 283 : on reste au-dessus.)
    potager(a, r, 24, 254, 200, 22)
    puits_du_sol(a, 250, 265)
    potager(a, r, 290, 253, 112, 24, vergers=True)
    Image.fromarray(a, "RGB").resize((1010, 630), Image.NEAREST).save(os.path.join(OUT, "sol_ville_libre.png"))


def potager(a, r, x0, y0, largeur, hauteur, vergers=False):
    """Un potager clos d'une barrière de bois : des rangs de légumes (ou, en verger, des
    pommiers en quinconce) sur la terre brune."""
    terre = [(150, 112, 70), (136, 100, 62)]
    for y in range(y0, y0 + hauteur):
        for x in range(x0, x0 + largeur):
            a[y, x] = terre[(x + y) % 2 == 0 and (x * 7 + y) % 5 == 0]
    if not vergers:
        legumes = [(92, 140, 56), (120, 164, 70), (176, 82, 60), (220, 180, 70)]
        for i, y in enumerate(range(y0 + 3, y0 + hauteur - 2, 4)):
            couleur = legumes[0] if i % 3 else legumes[(i // 3) % 2 + 2]
            for x in range(x0 + 2, x0 + largeur - 2):
                if (x + i) % 3:
                    a[y, x] = legumes[1] if (x + i) % 3 == 1 else legumes[0]
                    a[y - 1, x] = legumes[1] if r.random() < 0.3 else a[y - 1, x]
                if i % 3 == 0 and x % 6 == 0:
                    a[y, x] = couleur
    else:
        for j, y in enumerate(range(y0 + 12, y0 + hauteur, 13)):
            for x in range(x0 + 8 + (j % 2) * 9, x0 + largeur - 6, 18):
                for dy in range(-5, 1):
                    for dx in range(-4, 5):
                        if dx * dx / 16 + (dy + 2.5) ** 2 / 9 <= 1:
                            a[y + dy - 2, x + dx] = (76, 128, 52) if dx + dy < -1 else (58, 104, 44)
                a[y - 1:y + 2, x] = (96, 66, 38)
                for k in range(3):
                    a[y - 5 + r.integers(0, 4), x + r.integers(-3, 4)] = (206, 54, 42)
    bois = (126, 88, 52)
    for x in range(x0 - 1, x0 + largeur + 1):
        for y in (y0 - 1, y0 + hauteur):
            a[y, x] = bois
            if (x - x0) % 5 == 0:
                a[y - 1, x] = (152, 112, 70)
    for y in range(y0 - 1, y0 + hauteur + 1):
        a[y, x0 - 1] = bois; a[y, x0 + largeur] = bois
    for y in range(y0 + hauteur // 2 - 2, y0 + hauteur // 2 + 3):    # la porte du potager
        a[y, x0 + largeur] = (176, 140, 96)


def puits_du_sol(a, cx, cy):
    """Un puits de pierre, vu d'en haut, avec son seau."""
    for y in range(cy - 7, cy + 8):
        for x in range(cx - 7, cx + 8):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d <= 7:
                a[y, x] = (176, 170, 156) if d > 4.5 else ((40, 60, 90) if d <= 3.5 else (120, 114, 104))
                if d > 4.5 and (x + y) % 3 == 0:
                    a[y, x] = (146, 140, 128)
    for y in range(cy - 5, cy + 6):                                # l'ombre, à droite
        x = cx + 8
        a[y, x] = (a[y, x] * 0.8).astype(np.uint8)
    a[cy - 1:cy + 2, cx + 9:cx + 12] = (120, 84, 50)               # le seau
    a[cy - 1, cx + 9:cx + 12] = (170, 170, 178)


def generer():
    planche([bosquet(g) for g in (3, 11, 27)], "ville_bosquets.png")
    planche([entrepot(False), entrepot(True)], "ville_entrepot.png")
    planche([presse(False), presse(True)], "ville_presse.png")
    planche([docks(n) for n in (1, 2, 3)], "ville_docks.png")
    planche([enclos(False), enclos(True)], "ville_enclos.png")
    defense()
    sol_libre()


if __name__ == "__main__":
    generer()
    print("ok")
