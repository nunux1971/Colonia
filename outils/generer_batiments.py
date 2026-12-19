"""Les illustrations des BÂTIMENTS de l'écran de colonie : comme dans l'original, les
ouvriers se tiennent devant leur bâtiment.

Lancer :  python3 outils/generer_batiments.py      (nécessite numpy et pillow)
Sortie :  assets/interface/batiments.png : une LIGNE par bâtiment (ordre de
          Regles.ORDRE_BATIMENTS), une COLONNE par niveau (1 à 3) ; dessins de 96 × 48,
          enregistrés agrandis ×2 (192 × 96), sur fond transparent (posés sur le sable de la ville).

Les couleurs restent douces (le dessin est un FOND : les jetons des colons passent devant).
Le niveau se lit à l'architecture : cabane de rondins (1), atelier à colombages (2),
manufacture de briques à cheminées (3) ; l'accessoire dit le métier (rondins, enclume…).
"""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw

L, H = 96, 48
SOL = 44                        # ligne du sol
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "interface")
CONTOUR = (60, 44, 30)
ORDRE = ["hotel", "chapelle", "charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet", "ecole"]

# Palette douce (un peu délavée, pour rester derrière les colons).
CIEL = (226, 214, 184)
TERRE, TERRE_O = (176, 150, 106), (150, 124, 86)
RONDIN, RONDIN_O, RONDIN_C = (156, 112, 72), (122, 84, 52), (184, 140, 96)
CREPI, CREPI_O, POUTRE = (234, 222, 190), (204, 188, 154), (120, 84, 52)
BRIQUE, BRIQUE_O, BRIQUE_C = (178, 98, 72), (146, 76, 56), (204, 130, 100)
PIERRE, PIERRE_O, PIERRE_C = (196, 188, 168), (160, 152, 134), (220, 214, 196)
TUILE, TUILE_O = (168, 90, 64), (136, 70, 50)
ARDOISE, ARDOISE_O = (112, 112, 128), (88, 88, 104)
BARDEAU, BARDEAU_O = (128, 100, 70), (104, 80, 56)
VITRE, PORTE = (96, 116, 140), (90, 60, 38)


class Dessin:
    def __init__(self):
        self.im = Image.new("RGBA", (L, H), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def rect(self, x0, y0, x1, y1, c):
        self.d.rectangle((x0, y0, x1, y1), fill=c)

    def poly(self, pts, c):
        self.d.polygon(pts, fill=c)

    def ligne(self, x0, y0, x1, y1, c, w=1):
        self.d.line((x0, y0, x1, y1), fill=c, width=w)

    def px(self, x, y, c):
        if 0 <= x < L and 0 <= y < H:
            self.im.putpixel((int(x), int(y)), c if len(c) == 4 else c + (255,))

    def fini(self):
        """Contour doux, puis une petite cour de terre battue sous le bâtiment, au bord
        tramé ; le ciel reste TRANSPARENT : le bâtiment se pose sur le sable de la ville
        (écran de colonie), comme dans l'original."""
        a = eclairer(np.array(self.im))
        a = verdure(a)
        plein = a[:, :, 3] > 0
        g = np.zeros_like(plein)
        g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
        g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
        bord = g & ~plein
        fond = np.zeros((H, L, 4), np.uint8)
        colonnes = np.where(plein.any(axis=0))[0]
        gauche, droite = (colonnes.min(), colonnes.max()) if len(colonnes) else (0, L - 1)
        for y in range(SOL - 1, H):
            for x in range(max(0, gauche - 5), min(L, droite + 6)):
                # Les deux pixels extrêmes de chaque côté sont tramés (un sur deux).
                dehors = min(x - (gauche - 5), (droite + 5) - x)
                if dehors < 2 and (x + y) % 2:
                    continue
                c = TERRE if (x * 7 + y * 3) % 11 else TERRE_O
                fond[y, x] = (*c, 255)
        # L'ombre portée (0.24.0) : le soleil vient d'en haut à gauche, chaque bâtiment
        # jette son ombre sur la cour, à sa droite et à son pied.
        haut_de = np.where(plein[:SOL - 1].any(axis=0))[0]
        if len(haut_de):
            debout = np.zeros(L, bool)
            debout[haut_de] = True
            for x in range(L):
                portee = debout[max(0, x - 8):x].any() and not debout[x]
                for y in range(SOL - 1, H):
                    if fond[y, x, 3] == 0:
                        continue
                    pres = debout[x] and y <= SOL
                    if portee or pres:
                        fond[y, x, :3] = (fond[y, x, :3] * 0.74).astype(np.uint8)
        fond[bord] = (*CONTOUR, 255)
        fond[plein] = a[plein]
        return fond


FEUILLAGE = [(52, 96, 44), (70, 122, 54), (96, 148, 66), (128, 172, 84)]


def verdure(a):
    """La VERDURE au pied des bâtiments (0.24.0), comme dans l'original : un buisson à
    chaque coin du bâtiment, et parfois des brins d'herbe le long du mur. Le tirage dépend
    du dessin lui-même : le même bâtiment a toujours les mêmes buissons."""
    a = a.copy()
    h, w = a.shape[:2]
    r = random.Random(int(a[:, :, :3].sum()) % 100003)
    rangee = a[SOL - 2, :, 3] > 0
    colonnes = np.where(rangee)[0]
    if len(colonnes) == 0:
        return a
    gauche, droite = int(colonnes.min()), int(colonnes.max())

    def buisson(cx, largeur, hauteur):
        for y in range(SOL - hauteur, SOL + 1):
            for x in range(cx - largeur, cx + largeur + 1):
                dx, dy = (x - cx) / (largeur + 0.5), (y - (SOL - hauteur / 2)) / (hauteur / 2 + 0.5)
                if dx * dx + dy * dy > 1 or not (0 <= x < w and 0 <= y < h):
                    continue
                k = 3 if dx + dy < -0.7 else (2 if dx + dy < 0 else (1 if dx + dy < 0.7 else 0))
                if r.random() < 0.15:
                    k = max(0, k - 1)
                a[y, x] = (*FEUILLAGE[k], 255)
        for _ in range(largeur // 2):                                  # quelques fleurs
            if r.random() < 0.4:
                x, y = cx + r.randint(-largeur + 1, largeur - 1), SOL - r.randint(1, hauteur - 1)
                if 0 <= x < w and a[y, x, 3]:
                    a[y, x] = (*r.choice([(230, 90, 80), (240, 220, 110), (250, 246, 236)]), 255)

    def arbre(cx, sapin):
        """Un arbre DERRIÈRE le bâtiment : il ne pousse que sur les pixels encore vides."""
        hauteur = r.randint(16, 24)
        vide = a[:, :, 3] == 0
        for y in range(SOL - 4, SOL + 1):                                 # le tronc
            for x in (cx, cx + 1):
                if 0 <= x < w and vide[y, x]:
                    a[y, x] = (96, 66, 38, 255) if x == cx else (70, 46, 26, 255)
        for y in range(SOL - hauteur, SOL - 3):
            t = (y - (SOL - hauteur)) / (hauteur - 3)
            demi = (1 + t * 5.5) if sapin else 6 * math.sin(math.pi * min(1, t * 1.1 + 0.05))
            for x in range(int(cx - demi), int(cx + demi) + 2):
                if not (0 <= x < w and vide[y, x]):
                    continue
                k = 3 if x < cx - demi / 3 else (2 if x < cx + demi / 3 else 1)
                if sapin and (y - (SOL - hauteur)) % 4 == 3:
                    k = 0
                if r.random() < 0.12:
                    k = max(0, k - 1)
                a[y, x] = (*FEUILLAGE[k], 255)

    # Un arbre d'un côté, s'il y a la place (ou à moitié caché derrière le toit).
    if gauche >= 8 and r.random() < 0.7:
        arbre(gauche - 3, r.random() < 0.4)
    elif droite <= w - 9 and r.random() < 0.7:
        arbre(droite + 2, r.random() < 0.4)
    buisson(gauche + r.randint(0, 2), r.randint(4, 5), r.randint(5, 7))
    buisson(droite - r.randint(0, 2), r.randint(4, 6), r.randint(5, 8))
    # Des brins d'herbe au pied du mur, ici et là.
    for x in range(gauche + 5, droite - 5):
        if r.random() < 0.18 and a[SOL - 1, x, 3]:
            a[SOL - 1, x] = (*FEUILLAGE[2], 255)
            if r.random() < 0.5:
                a[SOL - 2, x] = (*FEUILLAGE[3], 255)
    return a


# Les familles de couleurs, pour l'éclairage (voir eclairer).
MURS = {RONDIN, RONDIN_O, RONDIN_C, CREPI, CREPI_O, BRIQUE, BRIQUE_O, BRIQUE_C, PIERRE, PIERRE_O, PIERRE_C}
TOITS = {TUILE, TUILE_O, ARDOISE, ARDOISE_O, BARDEAU, BARDEAU_O}


def eclairer(a):
    """L'ÉCLAIRAGE des bâtiments (0.24.0), passé sur le dessin fini, sans changer sa
    silhouette : le soleil vient d'en haut à gauche.
    - sous l'avancée du toit, une bande d'ombre sur le haut du mur ;
    - le bord droit des murs passe à l'ombre (le volume), le bord gauche s'éclaire ;
    - le faîte des toits accroche la lumière ;
    - chaque vitre a un reflet de ciel dans son coin haut gauche ;
    - le pied des murs s'assombrit un peu, là où il touche le sol."""
    a = a.copy()
    h, w = a.shape[:2]
    couleur = [[tuple(int(v) for v in a[y, x, :3]) if a[y, x, 3] else None for x in range(w)] for y in range(h)]

    def fois(y, x, f):
        a[y, x, :3] = np.clip(a[y, x, :3].astype(float) * f, 0, 255).astype(np.uint8)

    for y in range(h):
        for x in range(w):
            c = couleur[y][x]
            if c is None:
                continue
            dessus = couleur[y - 1][x] if y > 0 else None
            dessus2 = couleur[y - 2][x] if y > 1 else None
            if c in MURS:
                if dessus in TOITS or dessus2 in TOITS:
                    fois(y, x, 0.72)
                elif x + 2 < w and (couleur[y][x + 1] not in MURS or couleur[y][x + 2] not in MURS) \
                        and couleur[y][x + 1] != VITRE:
                    fois(y, x, 0.8)
                elif x > 0 and couleur[y][x - 1] is None:
                    fois(y, x, 1.14)
                if y >= SOL - 2:
                    fois(y, x, 0.9)
            elif c in TOITS:
                if dessus is None:
                    fois(y, x, 1.18)
            elif c == VITRE:
                gauche = couleur[y][x - 1] if x > 0 else None
                if gauche != VITRE and dessus != VITRE:
                    a[y, x, :3] = (176, 200, 222)
                elif dessus != VITRE:
                    a[y, x, :3] = (130, 152, 178)
    return a


# ====================================================================== la profondeur (vue de trois quarts)

## 0.25.0 : comme dans l'original, les bâtiments sont vus de TROIS QUARTS. La façade reste
## de face ; on voit en plus le mur de côté (à droite, à l'ombre : le soleil vient d'en
## haut à gauche) et le pan du toit qui s'enfonce vers le fond. Le fond recule de PROF_X
## pixels vers la droite et de PROF_Y vers le haut.
PROF_X, PROF_Y = 8, 4


def teinte_bat(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3])


def cote(d, x1, y_haut, couleur, motif=None, y_bas=SOL - 1):
    """Le mur de CÔTÉ, à droite de la façade (x1 = son dernier pixel) : un parallélogramme
    à l'ombre, qui monte vers le fond. « motif » : "rondin", "brique", "pierre",
    "colombage" ou None."""
    ombre = teinte_bat(couleur, 0.72)
    x0 = x1 + 1
    d.poly([(x0, y_bas), (x0 + PROF_X - 1, y_bas - PROF_Y), (x0 + PROF_X - 1, y_haut - PROF_Y),
            (x0, y_haut)], ombre)
    joint = teinte_bat(couleur, 0.56)
    for k in range(PROF_X):
        x = x0 + k
        dy = k * PROF_Y // PROF_X
        if motif == "rondin":
            for yy in range(y_haut + 2, y_bas + 1, 3):
                d.px(x, yy - dy, joint)
        elif motif == "brique":
            for yy in range(y_haut + 2, y_bas + 1, 3):
                if (k + yy) % 5 == 0:
                    d.px(x, yy - dy, joint)
        elif motif == "pierre":
            for yy in range(y_haut + 3, y_bas + 1, 4):
                if (k + yy // 4) % 6:
                    d.px(x, yy - dy, joint)
        elif motif == "colombage":
            d.px(x, y_haut - dy, POUTRE)
            d.px(x, (y_haut + y_bas) // 2 - dy, POUTRE)
    if motif == "colombage":
        d.ligne(x0 + PROF_X - 1, y_haut - PROF_Y, x0 + PROF_X - 1, y_bas - PROF_Y, POUTRE)
    # Une petite fenêtre sur le côté, si le mur est assez haut.
    if y_bas - y_haut >= 12:
        fx, fy = x0 + 3, y_haut + 4 - 3 * PROF_Y // PROF_X
        d.rect(fx, fy, fx + 2, fy + 3, teinte_bat(VITRE, 0.8))


def pan_du_fond(d, sommet, coin, couleur, lignes=None):
    """Le pan du toit qui s'enfonce vers le fond, à droite : de l'arête (du sommet du
    pignon jusqu'au coin de l'avant-toit) vers le fond. À dessiner AVANT le pignon."""
    (xs, ys), (xc, yc) = sommet, coin
    d.poly([(xs, ys), (xc, yc), (xc + PROF_X, yc - PROF_Y), (xs + PROF_X, ys - PROF_Y)], couleur)
    if lignes:
        for k in range(2, PROF_X, 3):                     # les rangs de tuiles, vers le fond
            d.ligne(xs + k, ys - k * PROF_Y // PROF_X, xc + k, yc - k * PROF_Y // PROF_X, lignes)
    d.ligne(xs, ys, xs + PROF_X, ys - PROF_Y, teinte_bat(couleur, 1.25))   # le faîte, au soleil


# ====================================================================== architectures

def cabane(d, x0, x1, haut=18, toit=10):
    """Niveau 1 : une cabane de rondins au toit de bardeaux."""
    y_toit = SOL - haut
    d.rect(x0, y_toit, x1, SOL - 1, RONDIN)
    for y in range(y_toit + 2, SOL, 3):
        d.ligne(x0, y, x1, y, RONDIN_O)
        d.px(x0, y - 1, RONDIN_C); d.px(x1, y - 1, RONDIN_C)
    cote(d, x1, y_toit, RONDIN, "rondin")
    milieu = (x0 + x1) // 2
    pan_du_fond(d, (milieu, y_toit - toit), (x1 + 3, y_toit), BARDEAU_O, teinte_bat(BARDEAU_O, 0.85))
    d.poly([(x0 - 3, y_toit), (milieu, y_toit - toit), (x1 + 3, y_toit)], BARDEAU)
    for k in range(2, toit, 3):
        d.ligne(x0 - 3 + k * 3 // 2, y_toit - k, x1 + 3 - k * 3 // 2, y_toit - k, BARDEAU_O)
    d.rect(milieu - 3, SOL - 9, milieu + 3, SOL - 1, PORTE)
    d.rect(x0 + 4, y_toit + 5, x0 + 8, y_toit + 9, VITRE)
    return y_toit


def atelier(d, x0, x1, haut=22, toit=12):
    """Niveau 2 : un atelier à colombages, toit de tuiles, grande porte."""
    y_toit = SOL - haut
    d.rect(x0, y_toit, x1, SOL - 1, CREPI)
    d.rect(x1 - 4, y_toit, x1, SOL - 1, CREPI_O)
    for x in range(x0, x1 + 1, 7):
        d.ligne(x, y_toit, x, SOL - 1, POUTRE)
    d.ligne(x0, y_toit, x1, y_toit, POUTRE); d.ligne(x0, y_toit + haut // 2, x1, y_toit + haut // 2, POUTRE)
    for x in range(x0, x1 - 6, 14):
        d.ligne(x, y_toit + haut // 2, x + 7, y_toit, POUTRE)
    milieu = (x0 + x1) // 2
    d.poly([(x0 - 3, y_toit), (x0 + 8, y_toit - toit), (x1 - 8, y_toit - toit), (x1 + 3, y_toit)], TUILE)
    for k in range(2, toit, 2):
        d.ligne(x0 - 3 + k, y_toit - k, x1 + 3 - k, y_toit - k, TUILE_O)
    d.rect(milieu - 6, SOL - 12, milieu + 6, SOL - 1, PORTE)
    d.ligne(milieu, SOL - 12, milieu, SOL - 1, (70, 46, 28))
    for fx in (x0 + 4, x1 - 10):
        d.rect(fx, y_toit + 3, fx + 5, y_toit + 7, VITRE)
    return y_toit


def manufacture(d, x0, x1, haut=20, fumee=True):
    """Niveau 3 : une manufacture de briques, rangées de fenêtres, deux cheminées."""
    y_toit = SOL - haut
    d.rect(x0, y_toit, x1, SOL - 1, BRIQUE)
    for y in range(y_toit + 2, SOL, 3):
        for x in range(x0 + (y % 2) * 2, x1, 5):
            d.px(x, y, BRIQUE_O)
    for rangee in (y_toit + 3, y_toit + 11):
        for x in range(x0 + 4, x1 - 4, 8):
            d.rect(x, rangee, x + 4, rangee + 5, VITRE)
            d.ligne(x, rangee, x + 4, rangee, BRIQUE_C)
    d.poly([(x0 - 2, y_toit), (x0 + 6, y_toit - 7), (x1 - 6, y_toit - 7), (x1 + 2, y_toit)], ARDOISE)
    d.ligne(x0 + 6, y_toit - 7, x1 - 6, y_toit - 7, ARDOISE_O)
    for cx in (x0 + 10, x1 - 14):
        d.rect(cx, y_toit - 14, cx + 4, y_toit - 6, BRIQUE_O)
        d.rect(cx - 1, y_toit - 15, cx + 5, y_toit - 14, BRIQUE_C)
        if fumee:
            for k in range(6):
                d.px(cx + 2 + int(2 * math.sin(k)), y_toit - 17 - k * 2, (190, 186, 180, 255))
                d.px(cx + 3 + int(2 * math.sin(k)), y_toit - 17 - k * 2, (210, 206, 200, 255))
    d.rect((x0 + x1) // 2 - 5, SOL - 11, (x0 + x1) // 2 + 5, SOL - 1, PORTE)
    return y_toit


# ====================================================================== accessoires des métiers

def rondins(d, x, y):
    for k, (dx, dy) in enumerate(((0, 0), (6, 0), (3, -4))):
        d.d.ellipse((x + dx, y + dy - 4, x + dx + 5, y + dy), fill=(220, 186, 130))
        d.d.ellipse((x + dx + 1, y + dy - 3, x + dx + 3, y + dy - 1), outline=(170, 128, 76))
    d.rect(x + 12, y - 4, x + 24, y, RONDIN)


def enclume(d, x, y, braises=True):
    d.poly([(x, y - 6), (x + 12, y - 6), (x + 9, y - 3), (x + 3, y - 3)], (80, 80, 90))
    d.rect(x + 4, y - 3, x + 8, y, (70, 70, 80))
    d.ligne(x, y - 6, x + 12, y - 6, (150, 150, 160))
    if braises:
        d.rect(x + 16, y - 6, x + 24, y, (110, 100, 96))
        d.rect(x + 17, y - 7, x + 23, y - 6, (240, 150, 60))
        d.px(x + 19, y - 8, (250, 220, 120))


def ratelier(d, x, y):
    d.rect(x, y - 2, x + 18, y, POUTRE)
    for k in range(4):
        d.ligne(x + 2 + k * 5, y - 2, x + 3 + k * 5, y - 16, (100, 70, 40))
        d.ligne(x + 3 + k * 5, y - 16, x + 3 + k * 5, y - 18, (200, 200, 210))
    d.ligne(x, y - 12, x + 18, y - 12, POUTRE)


def tonneaux(d, x, y):
    for dx, dy in ((0, 0), (9, 0), (4, -8)):
        d.rect(x + dx, y + dy - 7, x + dx + 7, y + dy, (150, 100, 56))
        d.ligne(x + dx, y + dy - 5, x + dx + 7, y + dy - 5, (90, 90, 96))
        d.ligne(x + dx, y + dy - 2, x + dx + 7, y + dy - 2, (90, 90, 96))
        d.ligne(x + dx + 1, y + dy - 7, x + dx + 1, y + dy, (180, 130, 80))


def sechoir_tabac(d, x, y):
    d.ligne(x, y, x, y - 18, POUTRE); d.ligne(x + 22, y, x + 22, y - 18, POUTRE)
    d.ligne(x, y - 17, x + 22, y - 17, POUTRE)
    for k in range(5):
        fx = x + 3 + k * 4
        d.poly([(fx, y - 16), (fx + 3, y - 16), (fx + 2, y - 7), (fx + 1, y - 7)],
               (170, 140, 60) if k % 2 else (140, 120, 50))


def etoffes(d, x, y):
    d.ligne(x, y, x, y - 18, POUTRE); d.ligne(x + 22, y, x + 22, y - 18, POUTRE)
    d.ligne(x, y - 17, x + 22, y - 17, POUTRE)
    for k, c in enumerate(((200, 100, 110), (110, 140, 190), (230, 220, 190))):
        d.rect(x + 2 + k * 7, y - 16, x + 7 + k * 7, y - 5 - k * 2, c)
    d.rect(x + 26, y - 6, x + 34, y, (220, 210, 180))     # rouleau de tissu
    d.ligne(x + 26, y - 3, x + 34, y - 3, (190, 180, 150))


def peaux(d, x, y):
    for k in range(2):
        cx = x + k * 13
        d.ligne(cx, y, cx, y - 18, POUTRE); d.ligne(cx + 10, y, cx + 10, y - 18, POUTRE)
        d.ligne(cx, y - 18, cx + 10, y - 18, POUTRE); d.ligne(cx, y - 2, cx + 10, y - 2, POUTRE)
        d.poly([(cx + 2, y - 16), (cx + 8, y - 16), (cx + 9, y - 10), (cx + 7, y - 4), (cx + 3, y - 4), (cx + 1, y - 10)],
               (150, 104, 62) if k else (120, 84, 50))


# ====================================================================== enseignes et détails
# L'emblème de chaque métier, en 5 × 4 pixels (# = dessiné), pour les enseignes.
EMBLEMES = {
    "charp": ["#...#", ".#.#.", "..#..", ".#.#."],      # deux scies croisées
    "forge": [".###.", "#...#", "#...#", "#...#"],      # un fer à cheval
    "armu": ["#...#", ".#.#.", "..#..", ".#.#."],       # deux mousquets croisés
    "distil": ["..#..", ".###.", ".###.", ".###."],     # une bouteille
    "tabagie": ["..#..", ".###.", "#####", "..#.."],    # une feuille
    "tisser": ["#####", ".###.", ".###.", "#####"],     # une bobine
    "pellet": [".###.", ".###.", "#####", "....."],     # un tricorne
}
COULEUR_EMBLEME = {"charp": (200, 200, 210), "forge": (70, 70, 80), "armu": (90, 60, 40),
                   "distil": (60, 120, 70), "tabagie": (120, 150, 60), "tisser": (170, 60, 60),
                   "pellet": (60, 50, 40)}


def emblème(d, x, y, cle):
    for j, ligne in enumerate(EMBLEMES[cle]):
        for i, ch in enumerate(ligne):
            if ch == "#":
                d.px(x + i, y + j, COULEUR_EMBLEME[cle])


def enseigne_pendue(d, x_mur, y, cle):
    """Niveau 2 : une enseigne de bois pendue à une potence, avec l'emblème du métier."""
    d.ligne(x_mur, y, x_mur + 9, y, (70, 50, 30))                 # la potence
    d.px(x_mur + 1, y + 1, (70, 50, 30))
    d.px(x_mur + 3, y + 1, (60, 60, 60)); d.px(x_mur + 8, y + 1, (60, 60, 60))   # chaînettes
    d.rect(x_mur + 2, y + 2, x_mur + 9, y + 8, (60, 40, 24))
    d.rect(x_mur + 3, y + 3, x_mur + 8, y + 7, (232, 214, 170))
    emblème(d, x_mur + 3, y + 3, cle)


def plaque(d, cx, y, cle):
    """Niveau 3 : une plaque peinte au-dessus de la porte de la manufacture."""
    d.rect(cx - 6, y, cx + 6, y + 6, (60, 40, 24))
    d.rect(cx - 5, y + 1, cx + 5, y + 5, (210, 180, 90))
    emblème(d, cx - 2, y + 1, cle)


def billot(d, x):
    """Niveau 1 : un billot et une hache plantée devant la cabane."""
    d.rect(x, SOL - 4, x + 4, SOL - 1, RONDIN_O)
    d.ligne(x, SOL - 4, x + 4, SOL - 4, RONDIN_C)
    d.ligne(x + 2, SOL - 4, x + 4, SOL - 8, (110, 80, 50))
    d.px(x + 4, SOL - 9, (170, 170, 180)); d.px(x + 5, SOL - 9, (170, 170, 180))


def volets(d, x, y):
    """Des volets ouverts de part et d'autre d'une fenêtre de 5 × 5."""
    d.rect(x - 2, y, x - 1, y + 4, (90, 110, 70))
    d.rect(x + 6, y, x + 7, y + 4, (90, 110, 70))


def jardiniere(d, x, y):
    """Une jardinière fleurie sous une fenêtre (niveau 2)."""
    d.rect(x - 1, y, x + 6, y + 1, (120, 80, 50))
    for k in range(0, 7, 2):
        d.px(x + k - 1, y - 1, (200, 60, 60) if k % 4 else (230, 200, 70))
        d.px(x + k, y - 1, (70, 130, 60))


def lucarne_poulie(d, cx, y_toit):
    """Niveau 3 : une lucarne de chargement avec sa poulie, au milieu du toit."""
    d.rect(cx - 4, y_toit - 9, cx + 4, y_toit - 1, BRIQUE)
    d.poly([(cx - 5, y_toit - 9), (cx, y_toit - 13), (cx + 5, y_toit - 9)], ARDOISE_O)
    d.rect(cx - 2, y_toit - 7, cx + 2, y_toit - 1, PORTE)
    d.ligne(cx, y_toit - 12, cx, y_toit - 15, (70, 50, 30))      # la potence de la poulie
    d.ligne(cx, y_toit - 15, cx + 6, y_toit - 15, (70, 50, 30))
    d.ligne(cx + 6, y_toit - 15, cx + 6, y_toit - 6, (150, 140, 120))   # la corde
    d.rect(cx + 5, y_toit - 6, cx + 7, y_toit - 4, (150, 104, 62))      # un ballot


# ====================================================================== bâtiments particuliers

def hotel_de_ville(d):
    y = SOL - 20
    d.rect(14, y, 82, SOL - 1, PIERRE)
    cote(d, 82, y, PIERRE, "pierre")
    for x in range(20, 76, 10):                          # arcades
        d.rect(x, SOL - 10, x + 6, SOL - 1, (110, 96, 80))
        d.d.ellipse((x, SOL - 13, x + 6, SOL - 7), fill=(110, 96, 80))
    for x in range(20, 76, 10):
        d.rect(x + 1, y + 4, x + 5, y + 8, VITRE)
    pan_du_fond(d, (48, y - 8), (84, y), ARDOISE_O, teinte_bat(ARDOISE_O, 0.85))
    d.poly([(12, y), (48, y - 8), (84, y)], ARDOISE)
    d.rect(42, y - 13, 54, y, PIERRE)                    # beffroi
    cote(d, 54, y - 13, PIERRE, None, y_bas=y - 9)
    d.d.ellipse((44, y - 11, 52, y - 3), fill=(240, 236, 220))
    d.ligne(48, y - 7, 48, y - 10, (40, 40, 40)); d.ligne(48, y - 7, 50, y - 7, (40, 40, 40))
    d.poly([(40, y - 13), (48, y - 19), (56, y - 13)], ARDOISE)
    d.ligne(48, y - 19, 48, y - 23, (60, 50, 40))
    d.poly([(48, y - 23), (55, y - 22), (48, y - 20)], (60, 80, 180))   # drapeau


def chapelle(d, niveau):
    if niveau == 1:
        y = cabane(d, 30, 66, 18, 12)
        d.rect(45, y - 17, 51, y - 10, RONDIN)           # petit clocher de bois
        d.poly([(43, y - 17), (48, y - 22), (53, y - 17)], BARDEAU)
        d.ligne(48, y - 22, 48, y - 26, (60, 50, 40)); d.ligne(46, y - 24, 50, y - 24, (60, 50, 40))
    else:
        y = SOL - 20
        d.rect(24, y, 72, SOL - 1, PIERRE)
        cote(d, 72, y, PIERRE, "pierre")
        pan_du_fond(d, (48, y - 12), (74, y), ARDOISE_O, teinte_bat(ARDOISE_O, 0.85))
        d.poly([(22, y), (48, y - 12), (74, y)], ARDOISE)
        for x in (30, 60):                               # vitraux
            d.rect(x, y + 4, x + 5, y + 14, (120, 90, 160))
            d.px(x + 2, y + 6, (220, 190, 90))
        d.rect(42, SOL - 12, 54, SOL - 1, PORTE)
        d.d.ellipse((42, SOL - 16, 54, SOL - 8), fill=PORTE)
        d.rect(10, y - 8, 22, SOL - 1, PIERRE)           # clocher et flèche
        d.poly([(23, y - 8), (26, y - 10), (26, y + 1), (23, y + 3)], PIERRE_O)   # son côté
        d.poly([(16, y - 20), (24, y - 8), (27, y - 10), (19, y - 22)], ARDOISE_O)
        d.poly([(8, y - 8), (16, y - 20), (24, y - 8)], ARDOISE)
        d.ligne(16, y - 20, 16, y - 24, (210, 180, 90)); d.ligne(14, y - 22, 18, y - 22, (210, 180, 90))


def ecole(d, niveau):
    if niveau == 1:
        y = cabane(d, 26, 70, 18, 11)
        d.rect(44, y - 17, 52, y - 9, CREPI)             # clocheton et cloche
        d.poly([(42, y - 17), (48, y - 22), (54, y - 17)], BARDEAU)
        d.rect(47, y - 15, 49, y - 12, (210, 180, 90))
        d.rect(74, SOL - 12, 84, SOL - 6, (40, 60, 40))  # tableau noir
        d.ligne(76, SOL - 10, 82, SOL - 10, (230, 230, 230))
    elif niveau == 2:
        y = SOL - 20
        d.rect(18, y, 78, SOL - 1, PIERRE_C)
        cote(d, 78, y, PIERRE_C, None)
        for x in range(22, 78, 9):                       # colonnade
            d.rect(x, y + 4, x + 3, SOL - 1, (236, 230, 214))
            d.ligne(x + 3, y + 4, x + 3, SOL - 1, PIERRE_O)
        d.rect(16, y, 80, y + 3, PIERRE)
        pan_du_fond(d, (48, y - 12), (80, y), ARDOISE, teinte_bat(ARDOISE, 0.85))
        d.poly([(16, y), (48, y - 12), (80, y)], PIERRE)
        d.poly([(24, y - 1), (48, y - 9), (72, y - 1)], PIERRE_C)
    else:
        y = SOL - 18
        d.rect(10, y, 86, SOL - 1, PIERRE_C)
        cote(d, 86, y, PIERRE_C, None)
        d.poly([(88, y), (88 + PROF_X - 2, y - PROF_Y), (88 + PROF_X - 2, y + 5 - PROF_Y), (88, y + 5)], PIERRE_O)
        for x in range(14, 86, 8):
            d.rect(x, y + 6, x + 3, SOL - 1, (236, 230, 214))
            d.ligne(x + 3, y + 6, x + 3, SOL - 1, PIERRE_O)
        d.rect(8, y, 88, y + 5, PIERRE)
        d.rect(38, y - 6, 58, y, PIERRE)                 # tambour et dôme
        d.d.chord((37, y - 20, 59, y - 2), 180, 360, fill=(120, 150, 140))
        d.ligne(48, y - 20, 48, y - 24, (210, 180, 90))
        d.px(44, y - 15, (160, 190, 180)); d.px(41, y - 12, (160, 190, 180))


def generer():
    os.makedirs(OUT, exist_ok=True)
    planche = Image.new("RGBA", (3 * L, len(ORDRE) * H), (0, 0, 0, 0))
    accessoire = {"charp": rondins, "forge": enclume, "armu": ratelier, "distil": tonneaux,
                  "tabagie": sechoir_tabac, "tisser": etoffes, "pellet": peaux}
    for ligne, cle in enumerate(ORDRE):
        for niveau in (1, 2, 3):
            d = Dessin()
            if cle == "hotel":
                hotel_de_ville(d)
            elif cle == "chapelle":
                chapelle(d, niveau)
            elif cle == "ecole":
                ecole(d, niveau)
            else:
                # Chaque métier a sa silhouette, à chaque niveau : voir generer_metiers.py.
                from generer_metiers import dessiner_metier
                dessiner_metier(d, cle, niveau)
            planche.paste(Image.fromarray(d.fini(), "RGBA"), ((niveau - 1) * L, ligne * H))
    # Enregistrée déjà agrandie ×2 (gros pixels) : le jeu l'affiche telle quelle.
    planche.resize((planche.width * 2, planche.height * 2), Image.NEAREST).save(f"{OUT}/batiments.png")


# ====================================================================== la douane

def douane_image():
    """La DOUANE, dessinée à part (assets/interface/douane.png, 192 × 96) : une maison
    de pierre à fronton, deux colonnes, une plaque à la BALANCE (l'emblème des douanes),
    le pavillon au mât, et devant, les caisses et tonneaux en attente d'expédition."""
    d = Dessin()
    y = SOL - 22
    d.rect(18, y, 70, SOL - 1, PIERRE)
    cote(d, 70, y + 3, PIERRE, "pierre")                        # vue de trois quarts (0.25.0)
    pan_du_fond(d, (44, y - 12), (74, y), ARDOISE_O, teinte_bat(ARDOISE_O, 0.85))
    d.poly([(74, y), (74 + PROF_X, y - PROF_Y), (74 + PROF_X, y + 2 - PROF_Y), (74, y + 2)], PIERRE_O)
    d.poly([(14, y), (44, y - 12), (74, y)], PIERRE_C)          # le fronton
    d.ligne(14, y, 44, y - 12, PIERRE_O); d.ligne(44, y - 12, 74, y, PIERRE_O)
    d.rect(14, y, 74, y + 2, PIERRE_O)                          # l'entablement
    for x in (26, 58):                                          # deux colonnes
        d.rect(x, y + 3, x + 3, SOL - 1, PIERRE_C)
        d.ligne(x + 3, y + 3, x + 3, SOL - 1, PIERRE_O)
    d.rect(38, SOL - 13, 50, SOL - 1, PORTE)                    # la porte
    d.rect(43, SOL - 13, 44, SOL - 1, (70, 46, 28))
    for x in (20, 63):                                          # fenêtres
        d.rect(x, y + 6, x + 4, y + 11, VITRE)
    # La plaque à la balance, dans le fronton.
    d.rect(39, y - 7, 49, y - 2, (210, 180, 90))
    d.ligne(44, y - 7, 44, y - 3, (70, 50, 30))
    d.ligne(40, y - 6, 48, y - 6, (70, 50, 30))
    d.px(40, y - 4, (70, 50, 30)); d.px(48, y - 4, (70, 50, 30))
    # Le mât et le pavillon.
    d.ligne(80, y - 14, 80, SOL - 1, (90, 70, 50))
    d.poly([(81, y - 14), (90, y - 12), (81, y - 9)], (60, 80, 180))
    # Les marchandises qui attendent : caisses et tonneaux.
    d.rect(4, SOL - 7, 11, SOL - 1, RONDIN); d.ligne(4, SOL - 7, 11, SOL - 1, RONDIN_O)
    d.ligne(11, SOL - 7, 4, SOL - 1, RONDIN_O)
    d.rect(6, SOL - 13, 12, SOL - 8, RONDIN_C); d.ligne(6, SOL - 13, 12, SOL - 8, RONDIN_O)
    tonneaux(d, 79, SOL)
    image = Image.fromarray(d.fini(), "RGBA")
    image.resize((L * 2, H * 2), Image.NEAREST).save(os.path.join(OUT, "douane.png"))


if __name__ == "__main__":
    generer()
    douane_image()
    print("ok")
