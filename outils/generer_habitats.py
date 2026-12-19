"""Les HABITATS de Nouveau Monde : colonies européennes, villages amérindiens, ruines,
fortifications. Dessinés pixel par pixel, éclairés d'en haut à gauche.

Lancer :  python3 outils/generer_habitats.py      (nécessite numpy et pillow)
Sortie :  assets/tuiles/habitats.png et assets/tuiles/fortifications.png

Chaque dessin occupe un carré de 48 × 48 : la case de la carte (32 × 32) en est la
partie (8, 12) → (40, 44). Le dessin peut donc déborder un peu autour de sa case
(un clocher monte plus haut, une palissade est plus large).

Comme avant, les parties à la couleur du propriétaire (toits des colonies, peintures
des tipis, fanions…) sont dessinées À PART, en niveaux de gris, sur la ligne du dessous :
le jeu les multiplie par la couleur de la nation ou de la tribu.
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

C = 48                         # taille d'un dessin
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "tuiles")
CONTOUR = (22, 18, 12, 255)
BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16
BLANC, GRIS_CLAIR, GRIS, GRIS_FONCE = (255, 255, 255, 255), (214, 214, 214, 255), (168, 168, 168, 255), (120, 120, 120, 255)


def sombre(c, f=0.75):
    return tuple(int(v * f) for v in c[:3]) + (255,)


class Dessin:
    """Deux calques de 48 × 48 : la BASE (couleurs définitives) et la TEINTE (gris,
    multiplié en jeu par la couleur du propriétaire)."""

    def __init__(self):
        self.base = Image.new("RGBA", (C, C), (0, 0, 0, 0))
        # Le SOL (clairière, chemins) : un calque à part, sous tout le reste et sans contour.
        self.sol = Image.new("RGBA", (C, C), (0, 0, 0, 0))
        self.teinte = Image.new("RGBA", (C, C), (0, 0, 0, 0))
        self.b = ImageDraw.Draw(self.base)
        self.t = ImageDraw.Draw(self.teinte)

    def px(self, x, y, c, teinte=False):
        if 0 <= x < C and 0 <= y < C:
            (self.teinte if teinte else self.base).putpixel((int(x), int(y)), c)
            if not teinte:
                self.teinte.putpixel((int(x), int(y)), (0, 0, 0, 0))

    def poly(self, pts, c, teinte=False):
        """Un polygone : sur la base il efface la teinte dessous, et inversement (le plus
        récent est devant)."""
        masque = Image.new("L", (C, C), 0)
        ImageDraw.Draw(masque).polygon(pts, fill=255)
        m = np.array(masque) > 0
        dst, autre = (self.teinte, self.base) if teinte else (self.base, self.teinte)
        a, o = np.array(dst), np.array(autre)
        a[m] = c
        o[m] = 0
        dst.paste(Image.fromarray(a, "RGBA"))
        autre.paste(Image.fromarray(o, "RGBA"))

    def rect(self, x0, y0, x1, y1, c, teinte=False):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], c, teinte)

    def contour(self, sauf_dessous=None):
        a, t = np.array(self.base), np.array(self.teinte)
        plein = (a[:, :, 3] == 255) | (t[:, :, 3] == 255)
        g = np.zeros_like(plein)
        g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
        g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
        bord = g & ~plein
        if sauf_dessous is not None:
            bord[sauf_dessous:, :] = False
        a[bord] = CONTOUR
        self.base = Image.fromarray(a, "RGBA")
        self.b = ImageDraw.Draw(self.base)

    def images(self):
        sol = self.sol.copy()
        sol.alpha_composite(self.base)
        a, t = np.array(sol), np.array(self.teinte)
        a[t[:, :, 3] > 0] = 0          # sous la teinte, la base reste vide
        return a, t


# ====================================================================== sol

def clairiere(d, cx, cy, rx, ry, couleurs, r):
    """Une clairière de terre battue sous les maisons, au bord tramé pour se fondre
    dans le sol de la carte."""
    for y in range(C):
        for x in range(C):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            dist = dx * dx + dy * dy
            if dist > 1.0:
                continue
            if dist > 0.7 and BAYER4[y % 4][x % 4] < (dist - 0.7) / 0.3:
                continue
            k = 0 if dist > 0.8 else (2 if r.random() < 0.08 else 1)
            d.sol.putpixel((x, y), couleurs[k])


def chemin(d, x0, y0, x1, y1, c):
    n = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(n + 1):
        x = round(x0 + (x1 - x0) * i / n); y = round(y0 + (y1 - y0) * i / n)
        for xx in (x, x + 1):
            if 0 <= xx < C and 0 <= y < C:
                d.sol.putpixel((xx, y), c)


# ====================================================================== maisons

MUR_BOIS = [(150, 104, 62, 255), (118, 80, 46, 255), (92, 60, 34, 255)]     # clair, ombre, joints
MUR_CREPI = [(226, 214, 186, 255), (178, 164, 136, 255), (128, 90, 56, 255)]
MUR_PIERRE = [(184, 178, 164, 255), (138, 132, 120, 255), (104, 98, 88, 255)]


def maison(d, x, y, w, h, prof, faitage, mur, r, cheminee=True, colombages=False, etage=False):
    """Une maison vue de trois quarts. (x, y) : coin avant-gauche AU SOL.
    w : largeur de la façade, h : hauteur des murs, prof : profondeur (la maison
    s'enfonce vers le haut à droite), faitage : hauteur du toit au-dessus des murs.
    Le toit (pente avant + bout du pignon) est sur le calque de TEINTE."""
    ox, oy = prof, -prof // 2                     # vecteur « vers le fond »
    av_g, av_d = (x, y), (x + w, y)
    ht_g, ht_d = (x, y - h), (x + w, y - h)
    fd_d = (x + w + ox, y - h + oy)
    fd_bas = (x + w + ox, y + oy)
    # Le faîte, à mi-profondeur, au-dessus des murs.
    fa_g = (x + ox // 2 - 1, y - h + oy // 2 - faitage)
    fa_d = (x + w + ox // 2 + 1, y - h + oy // 2 - faitage)
    clair, ombre, joint = mur
    # Mur de côté (à l'ombre) puis façade (au soleil).
    d.poly([av_d, ht_d, fd_d, fd_bas], ombre)
    d.poly([(x + w, y - h), (x + w + ox, y - h + oy), (fa_d[0] - 1, fa_d[1] + 1)], ombre)   # pignon
    d.rect(x, y - h, x + w - 1, y - 1, clair)
    # Détails de façade.
    if mur is MUR_BOIS:
        for yy in range(y - h + 2, y, 2):
            for xx in range(x, x + w):
                if (xx + yy) % 7:
                    d.px(xx, yy, joint)
    if mur is MUR_PIERRE:
        for yy in range(y - h + 1, y, 2):
            for xx in range(x + (yy % 4) // 2, x + w, 3):
                d.px(xx, yy, joint)
    if colombages:
        for xx in range(x, x + w, 4):
            for yy in range(y - h, y):
                d.px(xx, yy, joint)
        for xx in range(x, x + w):
            d.px(xx, y - h, joint)
            if etage:
                d.px(xx, y - h // 2, joint)
    # Le pied des murs, à l'ombre ; l'arête gauche, au soleil.
    for xx in range(x, x + w):
        d.px(xx, y - 1, sombre(clair, 0.82))
    for yy in range(y - h, y - 1):
        d.px(x, yy, tuple(min(255, int(v * 1.08)) for v in clair[:3]) + (255,))
    # Porte (avec son linteau) et fenêtres. Les VOLETS sont à la couleur de la nation
    # (calque de teinte) ; une fenêtre sur trois est éclairée, d'un jaune chaud.
    porte = x + w // 2 - 1
    d.rect(porte, y - 4, porte + 1, y - 1, (64, 40, 22, 255))
    d.px(porte, y - 5, joint); d.px(porte + 1, y - 5, joint)
    d.px(porte + 1, y - 3, (150, 120, 60, 255))                     # la poignée
    vitre = (70, 96, 132, 255)
    for fx in (x + 1, x + w - 3):
        if w >= 7 and not (porte - 1 <= fx <= porte + 2):
            rangs = [y - h + 2] + ([y - h // 2 + 2] if etage else [])
            for fy in rangs:
                allumee = r.random() < 0.33
                v = (240, 200, 110, 255) if allumee else vitre
                d.px(fx, fy, v); d.px(fx + 1, fy, v)
                d.px(fx, fy + 1, sombre(v)); d.px(fx + 1, fy + 1, sombre(v))
                if fx - 1 >= x:
                    d.px(fx - 1, fy, GRIS, teinte=True); d.px(fx - 1, fy + 1, GRIS_FONCE, teinte=True)
                if fx + 2 < x + w:
                    d.px(fx + 2, fy, GRIS, teinte=True); d.px(fx + 2, fy + 1, GRIS_FONCE, teinte=True)
    # Le toit, teinté : pente avant éclairée, débord d'un pixel sur les côtés.
    d.poly([(x - 1, y - h), (x + w, y - h), fa_d, fa_g], GRIS_CLAIR, teinte=True)
    d.poly([(x - 1, y - h), (x + w, y - h), (x + w, y - h + 1), (x - 1, y - h + 1)], GRIS, teinte=True)
    # Le bout du toit côté pignon : une bande plus sombre.
    d.poly([(x + w, y - h), fa_d, (fa_d[0] + 1, fa_d[1] + 1), (x + w + 1, y - h + 1)], GRIS_FONCE, teinte=True)
    # Des rangs de tuiles nets, parallèles à l'égout : une ligne plus sombre tous les deux
    # pixels, décalée comme des tuiles ; le faîte accroche la lumière.
    for k in range(1, faitage + 1):
        t = k / max(1, faitage)
        yy = round(y - h + (fa_g[1] - (y - h)) * t)
        xg = round(x - 1 + (fa_g[0] - (x - 1)) * t)
        xd = round(x + w + (fa_d[0] - (x + w)) * t)
        for xx in range(xg, xd + 1):
            if k == faitage:
                d.px(xx, yy, BLANC, teinte=True)
            elif k % 2 == 0 and (xx + k) % 3 != 0:
                d.px(xx, yy, GRIS, teinte=True)
    # Sous l'égout, une ombre sur le haut de la façade.
    for xx in range(x, x + w):
        d.px(xx, y - h + 1, sombre(clair, 0.7))
    if cheminee:
        cx = x + w - 3 + ox // 3
        cy = fa_d[1] + 1
        d.rect(cx, cy - 3, cx + 1, cy + 1, (140, 70, 50, 255))
        d.px(cx, cy - 3, (180, 100, 74, 255))
        if r.random() < 0.6:                       # un filet de fumée
            for k in range(3):
                d.px(cx + k % 2, cy - 5 - k * 2, (200, 200, 200, 200))


def eglise(d, x, y, r, pierre=False):
    """Une église : une nef et un clocher pointu surmonté d'une croix."""
    mur = MUR_PIERRE if pierre else MUR_CREPI
    maison(d, x + 4, y - 2, 9, 8, 10, 6, mur, r, cheminee=False)
    # Le clocher, devant à gauche.
    clair, ombre, _ = mur
    d.rect(x, y - 14, x + 4, y - 1, clair)
    d.rect(x + 5, y - 15, x + 6, y - 2, ombre)
    d.rect(x + 1, y - 11, x + 3, y - 9, (60, 50, 40, 255))     # l'abat-son
    d.px(x + 2, y - 4, (64, 40, 22, 255)); d.px(x + 2, y - 3, (64, 40, 22, 255)); d.px(x + 2, y - 2, (64, 40, 22, 255))
    # La flèche (ardoise, non teintée) et la croix.
    for k in range(9):
        demi = 3.5 * (1 - k / 9)
        for xx in range(int(x + 3 - demi), int(x + 3 + demi) + 1):
            d.px(xx, y - 15 - k, (96, 104, 124, 255) if xx <= x + 2 else (64, 70, 88, 255))
    d.px(x + 3, y - 25, (230, 200, 90, 255)); d.px(x + 3, y - 26, (230, 200, 90, 255))
    d.px(x + 3, y - 27, (230, 200, 90, 255)); d.px(x + 2, y - 26, (230, 200, 90, 255)); d.px(x + 4, y - 26, (230, 200, 90, 255))


# ====================================================================== la vie du village

VERT_POTAGER = [(70, 120, 46, 255), (104, 156, 60, 255), (52, 92, 38, 255)]
BOIS_CLOTURE = (120, 86, 50, 255)


def potager(d, x, y, w, h, r):
    """Un potager clos : des rangs de légumes verts sur la terre, une barrière de bois."""
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if (yy - y) % 2 == 0:
                d.sol.putpixel((xx, yy), VERT_POTAGER[r.randint(0, 1)])
            else:
                d.sol.putpixel((xx, yy), (110, 84, 52, 255))
    for xx in range(x - 1, x + w + 1):
        if 0 <= xx < C:
            d.sol.putpixel((xx, y + h), BOIS_CLOTURE)
            if (xx - x) % 3 == 0:
                d.sol.putpixel((xx, y + h - 1), BOIS_CLOTURE)
    for yy in range(y, y + h + 1):
        d.sol.putpixel((x - 1, yy), BOIS_CLOTURE); d.sol.putpixel((x + w, yy), BOIS_CLOTURE)


def puits(d, x, y):
    """Un puits de pierre et son petit toit."""
    d.rect(x, y - 2, x + 3, y, (150, 144, 132, 255))
    d.px(x, y - 2, (196, 190, 178, 255)); d.px(x + 3, y, (110, 104, 94, 255))
    d.px(x + 1, y - 2, (40, 50, 70, 255)); d.px(x + 2, y - 2, (40, 50, 70, 255))   # l'eau
    for yy in range(y - 6, y - 2):
        d.px(x, yy, (100, 70, 40, 255)); d.px(x + 3, yy, (100, 70, 40, 255))
    d.rect(x - 1, y - 7, x + 4, y - 7, GRIS, teinte=True)
    d.rect(x, y - 8, x + 3, y - 8, GRIS_CLAIR, teinte=True)


def tonneaux(d, x, y, n=2):
    for i in range(n):
        bx = x + i * 3
        d.rect(bx, y - 3, bx + 2, y, (150, 100, 52, 255))
        d.px(bx, y - 3, (186, 132, 76, 255)); d.px(bx + 2, y, (104, 68, 36, 255))
        d.px(bx + 1, y - 2, (90, 86, 80, 255))


def bois_coupe(d, x, y):
    """Un tas de bûches."""
    for j, n in enumerate((4, 3)):
        for i in range(n):
            bx, by = x + i * 2 + j, y - j * 2
            d.px(bx, by, (150, 106, 60, 255)); d.px(bx + 1, by, (196, 160, 110, 255))
            d.px(bx, by - 1, (120, 84, 46, 255)); d.px(bx + 1, by - 1, (150, 106, 60, 255))


def arbre_fruitier(d, x, y, r):
    """Un petit pommier rond, avec quelques fruits rouges."""
    d.px(x, y, (92, 62, 34, 255)); d.px(x, y - 1, (92, 62, 34, 255))
    for yy in range(y - 6, y - 1):
        for xx in range(x - 3, x + 4):
            dx, dy = (xx - x) / 3.4, (yy - (y - 4)) / 2.6
            if dx * dx + dy * dy <= 1.0:
                c = (78, 134, 50, 255) if dx + dy < 0.2 else (52, 98, 40, 255)
                d.px(xx, yy, c)
    for _ in range(3):
        d.px(x + r.randint(-2, 2), y - r.randint(3, 5), (204, 52, 40, 255))


def habitant(d, x, y, r):
    """Un petit habitant (2 × 4 pixels) qui passe dans la rue."""
    habit = r.choice([(170, 60, 50, 255), (60, 80, 140, 255), (200, 190, 160, 255), (110, 90, 60, 255)])
    d.px(x, y - 3, (230, 196, 160, 255))                       # la tête
    d.px(x, y - 2, habit); d.px(x + 1, y - 2, sombre(habit))
    d.px(x, y - 1, habit); d.px(x + 1, y - 1, sombre(habit))
    d.px(x, y, (60, 44, 30, 255))


def moulin(d, x, y, r):
    """Un moulin à vent de bois, ses quatre ailes en croix."""
    maison(d, x, y, 5, 9, 4, 3, MUR_BOIS, r, cheminee=False)
    cx, cy = x + 2, y - 11
    for dx, dy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        for k in range(1, 6):
            d.px(cx + dx * k, cy + dy * k, (236, 226, 200, 255))
    d.px(cx, cy, (90, 64, 40, 255))


def drapeau(d, x, y, hauteur=11):
    for k in range(hauteur):
        d.px(x, y - k, (90, 64, 40, 255))
    for j in range(4):
        for i in range(5 - (j % 2)):
            d.px(x + 1 + i, y - hauteur + 1 + j, BLANC if i < 3 else GRIS, teinte=True)


TERRE = [(148, 122, 82, 255), (128, 104, 70, 255), (170, 148, 106, 255)]


def colonie(niveau, graine):
    """niveau 0 : hameau (1 à 3 habitants) ; 1 : bourg (4 à 7) ; 2 : ville (8 et plus)."""
    r = random.Random(graine)
    d = Dessin()
    clairiere(d, 24, 32, 15 + 2 * niveau, 10 + niveau, TERRE, r)
    chemin(d, 24, 32, 24, 46, TERRE[1])
    if niveau == 0:
        # Le HAMEAU : trois cabanes de rondins, un potager, du bois coupé, un pommier.
        potager(d, 30, 31, 7, 5, r)
        maison(d, 13, 27, 8, 6, 6, 4, MUR_BOIS, r)
        maison(d, 26, 24, 9, 6, 6, 4, MUR_BOIS, r)
        arbre_fruitier(d, 36, 26, r)
        bois_coupe(d, 15, 33)
        maison(d, 22, 38, 9, 6, 6, 4, MUR_BOIS, r)
        habitant(d, 33, 41, r)
        drapeau(d, 12, 39)
    elif niveau == 1:
        # Le BOURG : l'église, des maisons à colombages, un puits sur la place, un potager.
        potager(d, 4, 35, 6, 4, r)
        eglise(d, 19, 26, r)
        maison(d, 8, 31, 8, 6, 6, 4, MUR_BOIS, r)
        maison(d, 31, 27, 8, 7, 6, 4, MUR_CREPI, r, colombages=True)
        puits(d, 23, 35)
        habitant(d, 20, 36, r)
        maison(d, 12, 41, 9, 6, 6, 4, MUR_CREPI, r, colombages=True)
        tonneaux(d, 22, 44)
        maison(d, 27, 41, 10, 7, 6, 5, MUR_BOIS, r)
        habitant(d, 41, 43, r)
        drapeau(d, 40, 37)
    else:
        # La VILLE : l'église de pierre, des maisons à étage, un moulin, la place animée.
        moulin(d, 36, 19, r)
        eglise(d, 18, 24, r, pierre=True)
        maison(d, 5, 29, 9, 9, 6, 5, MUR_PIERRE, r, etage=True)
        maison(d, 31, 26, 8, 7, 6, 4, MUR_CREPI, r, colombages=True)
        maison(d, 32, 36, 10, 10, 7, 5, MUR_CREPI, r, colombages=True, etage=True)
        puits(d, 21, 35)
        tonneaux(d, 25, 37, 3)
        habitant(d, 18, 37, r)
        habitant(d, 29, 39, r)
        maison(d, 7, 42, 10, 7, 6, 5, MUR_PIERRE, r)
        maison(d, 21, 44, 9, 7, 6, 4, MUR_CREPI, r, colombages=True)
        habitant(d, 18, 46, r)
        drapeau(d, 43, 45, 13)
    d.contour()
    return d.images()


# ====================================================================== fortifications

def fortification(genre):
    """Deux calques sans teinte : l'ARRIÈRE (dessiné avant les maisons) et l'AVANT
    (dessiné après). genre : palissade, fort, forteresse."""
    arriere, avant = Dessin(), Dessin()
    cx, cy = 24, 33
    rx, ry = {"palissade": (21, 13), "fort": (22, 14), "forteresse": (23, 15)}[genre]
    if genre == "palissade":
        bois, bois_o, pointe = (150, 108, 62, 255), (104, 72, 40, 255), (190, 150, 100, 255)
        n = 44
        for k in range(n):
            a = 2 * math.pi * k / n
            x = round(cx + rx * math.cos(a)); y = round(cy + ry * math.sin(a))
            if math.sin(a) > 0.93:                  # la porte, devant
                continue
            cible = avant if math.sin(a) > 0 else arriere
            h = 6
            for j in range(h):
                cible.px(x, y - j, bois if math.cos(a) < 0.3 else bois_o)
            cible.px(x, y - h, pointe)
        for cible in (arriere, avant):
            cible.contour()
        return arriere.images()[0], avant.images()[0]
    # Le fort : de la pierre blonde, des murs bas. La FORTERESSE se reconnaît de loin :
    # pierre grise bleutée, murs plus hauts, un fossé devant, de grands bastions en pointe
    # avec leurs canons, et un donjon rond qui dépasse derrière, avec son drapeau.
    pierre = [(150, 156, 170, 255), (108, 114, 130, 255), (80, 84, 98, 255)] if genre == "forteresse" \
        else [(170, 156, 128, 255), (130, 116, 92, 255), (100, 88, 70, 255)]
    clair, ombre, joint = pierre
    haut = 5 if genre == "fort" else 8
    if genre == "forteresse":
        # Le donjon, au fond (calque arrière : les maisons passent devant son pied).
        dx0, dy0 = cx + 9, cy - ry + 3
        arriere.rect(dx0 - 4, dy0 - 12, dx0 + 4, dy0, clair)
        arriere.rect(dx0 + 1, dy0 - 12, dx0 + 4, dy0, ombre)
        for i in range(dx0 - 4, dx0 + 5, 2):
            arriere.px(i, dy0 - 13, clair)
        arriere.rect(dx0 - 1, dy0 - 9, dx0, dy0 - 7, (30, 30, 36, 255))       # une meurtrière
        arriere.rect(dx0, dy0 - 19, dx0, dy0 - 13, (70, 50, 30, 255))         # la hampe
        arriere.rect(dx0 + 1, dy0 - 19, dx0 + 6, dy0 - 16, (236, 236, 228, 255))  # le drapeau
        arriere.px(dx0 + 1, dy0 - 16, (200, 200, 190, 255))
        # Le fossé : un arc d'eau sombre devant le mur.
        for k in range(80):
            a = math.pi * k / 79
            for e in (2, 3):
                x = round(cx + (rx + e) * math.cos(a)); y = round(cy + (ry + e) * math.sin(a))
                if math.sin(a) < 0.97:
                    avant.px(x, y + 1, (52, 80, 110, 255) if e == 2 else (70, 104, 136, 255))
    # Un mur en ellipse « polygonale » avec des bastions (des tours) aux 4 coins.
    coins = [math.radians(a) for a in (45, 135, 225, 315)]
    pts = []
    for k in range(64):
        a = 2 * math.pi * k / 64
        pts.append((cx + rx * math.cos(a), cy + ry * math.sin(a), a))
    for x, y, a in sorted(pts, key=lambda p: p[1]):
        if math.sin(a) > 0.95:
            continue                                  # la porte
        cible = avant if math.sin(a) > 0 else arriere
        x, y = round(x), round(y)
        for j in range(haut):
            c = clair if math.cos(a) < 0.2 else ombre
            if (j + x) % 3 == 0 and j % 2:
                c = joint
            cible.px(x, y - j, c); cible.px(x + 1, y - j, c)
        # Les créneaux.
        if x % 2 == 0:
            cible.px(x, y - haut, clair); cible.px(x + 1, y - haut, clair)
    for a in coins:
        x, y = round(cx + rx * math.cos(a)), round(cy + ry * math.sin(a))
        cible = avant if math.sin(a) > 0 else arriere
        largeur = 5 if genre == "fort" else 9
        th = haut + 3
        cible.rect(x - largeur // 2, y - th, x + largeur // 2, y, clair)
        cible.rect(x + 1, y - th, x + largeur // 2, y, ombre)
        for i in range(x - largeur // 2, x + largeur // 2 + 1, 2):
            cible.px(i, y - th - 1, clair)
        if genre == "forteresse":
            # Le bastion en pointe : un éperon qui avance vers l'extérieur.
            sens = 1 if math.cos(a) > 0 else -1
            for j in range(th):
                for e in range(1, 4 - abs(j - th // 2) // 2):
                    cible.px(x + sens * (largeur // 2 + e), y - j, ombre)
            # Un canon noir sur chaque bastion, le fût vers l'extérieur.
            cible.rect(x - 2, y - th - 3, x + 2, y - th - 2, (40, 40, 46, 255))
            cible.rect(x + sens * 3, y - th - 3, x + sens * 4, y - th - 3, (40, 40, 46, 255))
    # La porte : deux piliers et un linteau.
    gx, gy = cx, cy + ry
    for dx in (-3, 3):
        avant.rect(gx + dx - 1, gy - haut - 2, gx + dx, gy, clair)
    avant.rect(gx - 3, gy - haut - 2, gx + 3, gy - haut - 1, ombre)
    for cible in (arriere, avant):
        cible.contour()
    return arriere.images()[0], avant.images()[0]


# ====================================================================== Amérindiens

CUIR = [(204, 172, 120, 255), (150, 116, 72, 255), (232, 210, 166, 255)]


def tipi(d, x, y, h, r):
    """Un tipi : un cône de peaux, côté droit à l'ombre, perches au sommet, une bande
    peinte (teintée) et une porte."""
    demi = h * 0.55
    sx = x
    for j in range(h):
        yy = y - j
        largeur = demi * (1 - j / h)
        for xx in range(int(sx - largeur), int(sx + largeur) + 1):
            c = CUIR[0] if xx < sx + largeur * 0.15 else CUIR[1]
            if xx <= sx - largeur + 1:
                c = CUIR[2]
            d.px(xx, yy, c)
    for k in (-2, -1, 1, 2):                          # perches
        for j in range(3):
            d.px(sx + k * (j + 1) // 2, y - h - j, (96, 64, 36, 255))
    # Bande peinte.
    for bande in (0.35, 0.6):
        yy = round(y - h * bande)
        largeur = demi * (1 - bande)
        for xx in range(int(sx - largeur) + 1, int(sx + largeur)):
            d.px(xx, yy, BLANC if xx < sx + 1 else GRIS, teinte=True)
            if bande < 0.5 and (xx % 3 == 0):
                d.px(xx, yy + 1, GRIS_CLAIR, teinte=True)
    d.poly([(sx - 2, y), (sx, y - 5), (sx + 2, y)], (70, 44, 24, 255))


def maison_longue(d, x, y, w, r):
    ecorce = [(146, 104, 60, 255), (104, 72, 40, 255), (180, 140, 92, 255)]
    h = 7
    for xx in range(x, x + w):
        bombe = int(2.5 * math.sin(math.pi * (xx - x) / (w - 1)))
        for j in range(h + bombe):
            yy = y - j
            c = ecorce[2] if j >= h + bombe - 2 else ecorce[0]
            if (xx - x) % 3 == 0:
                c = ecorce[1]
            d.px(xx, yy, c)
    d.rect(x + w // 2 - 1, y - 4, x + w // 2 + 1, y - 1, (54, 34, 18, 255))
    # Motifs peints au-dessus de la porte (teintés).
    for xx in range(x + w // 2 - 3, x + w // 2 + 4):
        if xx % 2 == 0:
            d.px(xx, y - 6, BLANC, teinte=True)


def feu(d, x, y, r):
    for k, c in enumerate([(250, 220, 90, 255), (240, 140, 40, 255), (200, 70, 30, 255)]):
        d.px(x, y - k, c)
    d.px(x - 1, y, (240, 140, 40, 255)); d.px(x + 1, y, (200, 70, 30, 255))
    d.px(x - 2, y + 1, (90, 70, 60, 255)); d.px(x + 2, y + 1, (90, 70, 60, 255))
    for k in range(3):
        d.px(x + (k % 2), y - 5 - 2 * k, (190, 190, 190, 200))


def village_amerindien(genre, graine):
    r = random.Random(graine)
    d = Dessin()
    if genre == "camp":
        clairiere(d, 24, 33, 17, 10, [(150, 132, 88, 255), (134, 114, 74, 255), (166, 150, 108, 255)], r)
        tipi(d, 15, 30, 15, r)
        tipi(d, 33, 28, 13, r)
        feu(d, 24, 36, r)
        tipi(d, 20, 44, 14, r)
        tipi(d, 36, 42, 12, r)
        # Un séchoir à peaux.
        for xx in (5, 10):
            for j in range(7):
                d.px(xx, 40 - j, (96, 64, 36, 255))
        d.rect(5, 34, 10, 34, (96, 64, 36, 255))
        d.rect(6, 35, 9, 38, CUIR[2])
    elif genre == "village":
        clairiere(d, 24, 33, 18, 11, [(140, 118, 78, 255), (120, 98, 64, 255), (158, 136, 96, 255)], r)
        maison_longue(d, 7, 29, 15, r)
        maison_longue(d, 27, 27, 14, r)
        feu(d, 24, 36, r)
        maison_longue(d, 12, 43, 16, r)
        maison_longue(d, 31, 41, 12, r)
        # Un mât totem aux couleurs de la tribu.
        for j in range(16):
            d.px(41, 44 - j, (110, 74, 40, 255))
        for k, yy in enumerate((30, 33, 36)):
            for i in range(-1, 2):
                d.px(41 + i, yy, BLANC if k % 2 == 0 else GRIS, teinte=True)
        d.poly([(42, 29), (46, 30), (42, 32)], BLANC, teinte=True)
    else:   # cité : pyramide à degrés, temple au sommet, maisons de pierre
        clairiere(d, 24, 33, 19, 12, [(176, 160, 124, 255), (156, 140, 106, 255), (196, 182, 146, 255)], r)
        pierre = [(206, 192, 160, 255), (150, 138, 112, 255), (234, 224, 198, 255)]
        etages = [(30, 5), (24, 5), (18, 5), (12, 4)]
        base_y = 40
        for i, (w, h) in enumerate(etages):
            y1 = base_y - 5 * i
            x0 = 24 - w // 2
            d.rect(x0, y1 - h + 1, x0 + w - 1, y1, pierre[0])
            d.rect(x0 + w * 2 // 3, y1 - h + 1, x0 + w - 1, y1, pierre[1])
            d.rect(x0, y1 - h + 1, x0 + w - 1, y1 - h + 1, pierre[2])
            for xx in range(x0 + 1, x0 + w - 1, 4):
                d.px(xx, y1 - 2, pierre[1])
        # L'escalier central.
        for yy in range(base_y - 18, base_y + 1):
            for xx in range(22, 27):
                d.px(xx, yy, pierre[2] if yy % 2 else pierre[1])
        # Le temple au sommet (toit teinté).
        d.rect(19, 18, 28, 22, pierre[0])
        d.rect(26, 18, 28, 22, pierre[1])
        d.rect(22, 20, 24, 22, (60, 40, 30, 255))
        d.poly([(18, 18), (23, 13), (29, 18)], GRIS_CLAIR, teinte=True)
        d.poly([(23, 13), (29, 18), (24, 18)], GRIS, teinte=True)
        for hx, hy in ((5, 42), (38, 40), (9, 30)):
            d.rect(hx, hy - 4, hx + 5, hy, (214, 198, 162, 255))
            d.rect(hx + 4, hy - 4, hx + 5, hy, (166, 150, 118, 255))
            d.rect(hx - 1, hy - 5, hx + 6, hy - 5, GRIS_CLAIR, teinte=True)
            d.px(hx + 2, hy, (60, 40, 30, 255)); d.px(hx + 2, hy - 1, (60, 40, 30, 255))
    d.contour()
    return d.images()


def ruines(graine):
    r = random.Random(graine)
    d = Dessin()
    pierre, pierre_o, pierre_c = (180, 172, 150, 255), (124, 118, 102, 255), (218, 210, 188, 255)
    herbe, herbe_c = (70, 112, 42, 255), (104, 146, 56, 255)
    d.rect(10, 36, 38, 40, pierre_o)                   # dallage
    d.rect(10, 36, 38, 36, pierre)
    for xx in range(11, 38, 4):
        d.px(xx, 38, pierre)
    for x, h in ((12, 18), (19, 10), (27, 20), (34, 8)):     # colonnes brisées
        d.rect(x, 36 - h, x + 2, 35, pierre)
        d.rect(x + 2, 36 - h, x + 3, 35, pierre_o)
        d.rect(x - 1, 36 - h, x + 4, 36 - h, pierre_c)
        for yy in range(36 - h + 2, 35, 3):
            d.px(x + 1, yy, pierre_o)
    d.rect(10, 16, 31, 18, pierre)                     # un linteau encore debout
    d.rect(10, 18, 31, 18, pierre_o)
    d.rect(10, 16, 31, 16, pierre_c)
    for x, y in ((8, 42), (22, 43), (36, 42), (40, 38), (16, 44)):    # blocs tombés
        d.rect(x, y - 2, x + 3, y, pierre_o)
        d.rect(x, y - 2, x + 2, y - 2, pierre_c)
    d.contour()
    for _ in range(18):                                # herbes et lierre
        x, y = r.randint(8, 40), r.randint(20, 44)
        if d.base.getpixel((x, y))[3]:
            d.px(x, y, herbe); d.px(x, y - 1, herbe_c)
    return d.images()


# ====================================================================== planches

def planche(paires, colonnes):
    """Ligne 0 : les bases ; ligne 1 : les teintes."""
    out = np.zeros((2 * C, colonnes * C, 4), np.uint8)
    for i, (base, teinte) in enumerate(paires):
        out[0:C, i * C:(i + 1) * C] = base
        out[C:2 * C, i * C:(i + 1) * C] = teinte
    return Image.fromarray(out, "RGBA")


def generer():
    os.makedirs(OUT, exist_ok=True)
    # habitats.png : hameau, bourg, ville, campement, village, cité, ruines.
    paires = [colonie(n, 10 + n) for n in range(3)]
    paires += [village_amerindien(g, 20 + i) for i, g in enumerate(("camp", "village", "ville"))]
    paires.append(ruines(30))
    planche(paires, 7).save(f"{OUT}/habitats.png")
    # fortifications.png : palissade, fort, forteresse ; ligne 0 arrière, ligne 1 avant.
    planche([fortification(g) for g in ("palissade", "fort", "forteresse")], 3).save(f"{OUT}/fortifications.png")


if __name__ == "__main__":
    generer()
    print("ok")
