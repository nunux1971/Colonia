"""Les ATELIERS de la ville, chacun avec SA silhouette (comme dans l'original, où l'on
reconnaît la forge, la distillerie ou le tissage sans lire leur nom).

Chaque métier a trois niveaux, de plus en plus grands :
  charpentier : appentis de sciage → scierie à roue à aubes → grande scierie ;
  forge       : forge en plein air sous sa hotte → forge de pierre à grosse cheminée →
                fonderie de brique à deux hautes cheminées ;
  armurerie   : cabane et râtelier → armurerie à colombages et boulets → arsenal crénelé
                avec son canon ;
  distillerie : alambic de cuivre dehors → distillerie de brique et tonneaux → grande
                distillerie à cuve de cuivre et haute cheminée ;
  tabagie     : séchoir de chaume aux feuilles pendues → maison du tabagiste → manufacture
                de cigares aux nombreuses fenêtres ;
  tissage     : chaumière au rouet → maison du tisserand aux grandes fenêtres et aux
                étoffes → filature à étages avec roue à aubes ;
  fourrures   : cabane du trappeur aux peaux tendues → comptoir à véranda → manufacture
                de manteaux à vitrine.

Utilisé par generer_batiments.py (fonction dessiner_metier). Dessins de 96 × 48, sol à 44.
"""
import math

from generer_batiments import (L, SOL, RONDIN, RONDIN_O, RONDIN_C, CREPI, CREPI_O, POUTRE, BRIQUE,
                               BRIQUE_O, BRIQUE_C, PIERRE, PIERRE_O, PIERRE_C, TUILE, TUILE_O,
                               ARDOISE, ARDOISE_O, BARDEAU, BARDEAU_O, VITRE, PORTE, tonneaux,
                               rondins, enclume, ratelier, sechoir_tabac, etoffes, peaux,
                               cote, pan_du_fond, teinte_bat, PROF_X, PROF_Y)

CHAUME, CHAUME_O = (196, 168, 96), (160, 132, 70)
CUIVRE, CUIVRE_C, CUIVRE_O = (196, 116, 60), (232, 160, 96), (140, 76, 40)
BRAISE, BRAISE_C = (236, 120, 40), (252, 210, 110)
FUMEE = [(150, 146, 142), (176, 172, 168), (200, 196, 192)]
EAU, EAU_C = (74, 120, 176), (130, 170, 210)
OCRE, OCRE_O = (222, 196, 130), (190, 162, 100)


# ====================================================================== briques de base

def murs(d, x0, x1, haut, style):
    """Les murs d'un bâtiment, du sol jusqu'à SOL - haut : la façade, et (0.25.0, vue de
    trois quarts) le mur de côté à droite, à l'ombre. Renvoie le haut du mur.
    Retient la couleur du mur (d.mur) : le pignon du toit est fait du même mur."""
    y = SOL - haut
    if style == "rondin":
        d.rect(x0, y, x1, SOL - 1, RONDIN)
        for yy in range(y + 2, SOL, 3):
            d.ligne(x0, yy, x1, yy, RONDIN_O)
            d.px(x0, yy - 1, RONDIN_C); d.px(x1, yy - 1, RONDIN_C)
        d.mur = (RONDIN, "rondin")
    elif style == "colombage" or style == "ocre":
        fond = CREPI if style == "colombage" else OCRE
        d.rect(x0, y, x1, SOL - 1, fond)
        for x in range(x0, x1 + 1, 7):
            d.ligne(x, y, x, SOL - 1, POUTRE)
        d.ligne(x0, y, x1, y, POUTRE)
        d.ligne(x0, y + haut // 2, x1, y + haut // 2, POUTRE)
        d.ligne(x1, y, x1, SOL - 1, POUTRE)
        d.mur = (fond, "colombage")
    elif style == "brique":
        d.rect(x0, y, x1, SOL - 1, BRIQUE)
        for yy in range(y + 2, SOL, 3):
            for x in range(x0 + (yy % 2) * 2, x1, 5):
                d.px(x, yy, BRIQUE_O)
        d.mur = (BRIQUE, "brique")
    elif style == "pierre":
        d.rect(x0, y, x1, SOL - 1, PIERRE)
        for yy in range(y + 3, SOL, 4):
            for x in range(x0 + (yy // 4 % 2) * 3, x1 - 3, 7):
                d.ligne(x, yy, x + 5, yy, PIERRE_O)
        d.mur = (PIERRE, "pierre")
    cote(d, x1, y, d.mur[0], d.mur[1])
    return y


def toit(d, x0, x1, y, h, couleur, ombre, deborde=3):
    """Un toit à deux pans, PIGNON DE FACE (0.25.0, vue de trois quarts) : le pan droit
    s'enfonce vers le fond ; devant, le pignon est fait du mur de la maison (d.mur),
    bordé de deux planches de rive, avec un petit œil-de-bœuf."""
    m = (x0 + x1) // 2
    pan_du_fond(d, (m, y - h), (x1 + deborde, y), couleur, ombre)
    mur = getattr(d, "mur", None)
    if mur is None:
        d.poly([(x0 - deborde, y), (m, y - h), (x1 + deborde, y)], couleur)
        for k in range(2, h, 2):
            d.ligne(x0 - deborde + k * (m - x0 + deborde) // h, y - k,
                    x1 + deborde - k * (x1 + deborde - m) // h, y - k, ombre)
        return
    d.poly([(x0, y), (m, y - h + 2), (x1, y)], mur[0])
    if mur[1] == "rondin":
        for yy in range(y - 1, y - h + 2, -3):
            demi = (yy - (y - h + 2)) * (x1 - x0) // (2 * max(1, h - 2))
            d.ligne(m - demi + 1, yy, m + demi - 1, yy, RONDIN_O)
    elif mur[1] == "colombage":
        d.ligne(m, y - h + 2, m, y, POUTRE)
    d.ligne(x0 - deborde, y, m, y - h, couleur, 2)              # les planches de rive
    d.ligne(m, y - h, x1 + deborde, y, couleur, 2)
    d.ligne(x0 - deborde, y + 1, m, y - h + 1, ombre)
    if h >= 9:
        d.rect(m - 1, y - h // 2 - 1, m + 1, y - h // 2 + 1, teinte_bat(VITRE, 0.8))   # l'œil-de-bœuf
    d.mur = None


def toit_long(d, x0, x1, y, h, couleur, ombre):
    """Un toit vu de long : un trapèze ; à droite (0.25.0), sa croupe à l'ombre recule
    vers le fond, et le faîte se prolonge."""
    d.poly([(x1 - h, y - h), (x1 + 2, y), (x1 + 2 + PROF_X, y - PROF_Y), (x1 - h + PROF_X, y - h - PROF_Y),
            (x0 + h + PROF_X, y - h - PROF_Y), (x0 + h, y - h)], teinte_bat(couleur, 0.78))
    d.ligne(x0 + h + PROF_X, y - h - PROF_Y, x1 - h + PROF_X, y - h - PROF_Y, teinte_bat(couleur, 1.2))
    d.poly([(x0 - 2, y), (x0 + h, y - h), (x1 - h, y - h), (x1 + 2, y)], couleur)
    d.mur = None
    d.ligne(x0 + h, y - h, x1 - h, y - h, ombre)
    for k in range(2, h, 2):
        d.ligne(x0 - 2 + k, y - k, x1 + 2 - k, y - k, ombre)


def appentis(d, x0, x1, y_haut, y_bas, couleur, ombre):
    """Un toit en pente sur des poteaux (un abri ouvert)."""
    d.poly([(x0 - 2, y_haut), (x1 + 2, y_bas), (x1 + 2, y_bas + 3), (x0 - 2, y_haut + 3)], couleur)
    d.ligne(x0 - 2, y_haut + 3, x1 + 2, y_bas + 3, ombre)
    for x in (x0, x1):
        yy = y_haut + 3 + (y_bas - y_haut) * (x - x0) // max(1, x1 - x0)
        d.rect(x, yy, x + 1, SOL - 1, POUTRE)


def fumee(d, x, y, n=7, sombre=False):
    for k in range(n):
        c = FUMEE[k % 3] if not sombre else (110 + k * 8, 106 + k * 8, 104 + k * 8)
        d.px(x + int(2 * math.sin(k * 0.9)), y - k * 2, c)
        d.px(x + 1 + int(2 * math.sin(k * 0.9)), y - k * 2, c)
        if k > 2:
            d.px(x + 2 + int(2 * math.sin(k * 0.9)), y - k * 2 - 1, c)


def cheminee(d, x, y_bas, h, couleur=BRIQUE_O, large=4, sombre=False):
    d.rect(x, y_bas - h, x + large, y_bas, couleur)
    d.rect(x - 1, y_bas - h - 1, x + large + 1, y_bas - h, BRIQUE_C if couleur != PIERRE_O else PIERRE_C)
    fumee(d, x + large // 2, y_bas - h - 3, sombre=sombre)


def fenetres(d, x0, x1, y, pas=8, l=4, h=5):
    for x in range(x0, x1 - l, pas):
        d.rect(x, y, x + l, y + h, VITRE)


def porte(d, cx, h=10, l=5):
    d.rect(cx - l, SOL - h, cx + l, SOL - 1, PORTE)
    d.ligne(cx, SOL - h, cx, SOL - 1, (70, 46, 28))


def roue_a_eau(d, cx, cy, r):
    """Une roue à aubes sur son bief d'eau."""
    for y in range(cy, SOL + 2):
        for x in range(cx - r - 3, cx + r + 4):
            d.px(x, y, EAU if (x + y) % 4 else EAU_C)
    for k in range(24):
        a = 2 * math.pi * k / 24
        d.px(cx + round(r * math.cos(a)), cy + round(r * math.sin(a)), RONDIN_O)
    for k in range(8):
        a = 2 * math.pi * k / 8
        d.ligne(cx, cy, cx + round(r * math.cos(a)), cy + round(r * math.sin(a)), RONDIN)
        d.rect(cx + round((r + 1) * math.cos(a)) - 1, cy + round((r + 1) * math.sin(a)) - 1,
               cx + round((r + 1) * math.cos(a)), cy + round((r + 1) * math.sin(a)), RONDIN_C)
    d.rect(cx - 1, cy - 1, cx + 1, cy + 1, (60, 50, 40))


def planches(d, x, n=4):
    for k in range(n):
        d.rect(x, SOL - 2 - k * 2, x + 14, SOL - 1 - k * 2, (214, 176, 120) if k % 2 else (196, 156, 102))


def alambic(d, x, grand=False):
    """Un alambic de cuivre : la cuve ronde, le chapiteau, le col de cygne, le serpentin."""
    r = 6 if not grand else 9
    cx, cy = x + r, SOL - r - 2
    d.d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=CUIVRE)
    d.d.ellipse((cx - r + 2, cy - r + 2, cx - 1, cy), fill=CUIVRE_C)
    d.rect(cx - 2, cy - r - 4, cx + 2, cy - r, CUIVRE_O)
    d.ligne(cx + 2, cy - r - 3, cx + r + 6, cy - 2, CUIVRE_O)
    d.rect(cx + r + 5, cy - 2, cx + r + 10, SOL - 1, (120, 100, 80))
    for yy in range(cy, SOL - 1, 2):
        d.ligne(cx + r + 5, yy, cx + r + 10, yy, CUIVRE)
    d.rect(cx - r + 1, SOL - 2, cx + r - 1, SOL - 1, BRAISE)


def rouet(d, x):
    cx, cy, r = x + 6, SOL - 9, 6
    for k in range(20):
        a = 2 * math.pi * k / 20
        d.px(cx + round(r * math.cos(a)), cy + round(r * math.sin(a)), (110, 76, 44))
    for k in range(4):
        a = math.pi * k / 4
        d.ligne(cx - round(r * math.cos(a)), cy - round(r * math.sin(a)), cx + round(r * math.cos(a)),
                cy + round(r * math.sin(a)), (140, 100, 60))
    d.ligne(cx, cy, cx - 2, SOL - 1, (110, 76, 44)); d.ligne(cx, cy, cx + 4, SOL - 1, (110, 76, 44))
    d.rect(x + 13, SOL - 5, x + 17, SOL - 1, (236, 230, 214))      # un panier de laine


def peau_tendue(d, cx, cy, r=5):
    """Une peau tendue sur un cadre rond."""
    for k in range(20):
        a = 2 * math.pi * k / 20
        d.px(cx + round(r * math.cos(a)), cy + round(r * math.sin(a)), (110, 76, 44))
    d.d.ellipse((cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2), fill=(176, 130, 82))
    d.ligne(cx, cy + r, cx, SOL - 1, (110, 76, 44))


def boulets(d, x):
    for rang, n in enumerate((3, 2, 1)):
        for k in range(n):
            d.rect(x + rang * 2 + k * 4, SOL - 3 - rang * 3, x + rang * 2 + k * 4 + 2, SOL - 1 - rang * 3, (50, 50, 56))


def canon(d, x):
    d.rect(x, SOL - 7, x + 14, SOL - 4, (60, 60, 66))
    d.rect(x + 13, SOL - 8, x + 15, SOL - 3, (80, 80, 86))
    for cx in (x + 3, x + 10):
        d.d.ellipse((cx - 3, SOL - 6, cx + 3, SOL), outline=(110, 76, 44))
        d.px(cx, SOL - 3, (110, 76, 44))


def feuilles_pendues(d, x0, x1, y):
    for x in range(x0, x1, 3):
        d.ligne(x, y, x, y + 5, (120, 140, 60) if x % 2 else (150, 120, 60))


# ====================================================================== les métiers

def charpentier(d, n):
    if n == 1:
        appentis(d, 8, 48, SOL - 18, SOL - 12, BARDEAU, BARDEAU_O)
        d.rect(18, SOL - 7, 38, SOL - 6, (214, 176, 120))            # un tréteau et sa planche
        for x in (20, 36):
            d.ligne(x, SOL - 6, x - 2, SOL - 1, POUTRE); d.ligne(x, SOL - 6, x + 2, SOL - 1, POUTRE)
        d.ligne(26, SOL - 12, 28, SOL - 6, (200, 200, 210))           # la scie
        rondins(d, 54, SOL); planches(d, 78, 3)
    elif n == 2:
        y = murs(d, 8, 42, 24, "rondin")
        toit(d, 8, 42, y, 14, BARDEAU, BARDEAU_O)
        porte(d, 25, 11, 5)
        fenetres(d, 12, 42, y + 4, 18)
        roue_a_eau(d, 54, SOL - 12, 10)
        planches(d, 70, 5); rondins(d, 70, SOL - 10)
    else:
        y = murs(d, 4, 40, 18, "pierre")
        y2 = murs(d, 6, 38, 30, "rondin") if False else y
        d.rect(4, y - 12, 40, y - 1, RONDIN)                         # l'étage de bois
        for yy in range(y - 10, y, 3):
            d.ligne(4, yy, 40, yy, RONDIN_O)
        cote(d, 40, y - 12, RONDIN, "rondin", y_bas=y - 1)
        d.mur = (RONDIN, "rondin")
        toit(d, 4, 40, y - 12, 12, BARDEAU, BARDEAU_O)
        fenetres(d, 9, 40, y + 4, 9)
        porte(d, 22, 10, 5)
        roue_a_eau(d, 54, SOL - 14, 13)
        planches(d, 72, 6); planches(d, 80, 4)


def forge(d, n):
    if n == 1:
        d.rect(10, SOL - 12, 24, SOL - 1, PIERRE)                    # le foyer de pierre
        d.poly([(8, SOL - 12), (17, SOL - 26), (26, SOL - 12)], PIERRE_O)   # sa hotte
        d.rect(15, SOL - 34, 19, SOL - 26, PIERRE_O)
        fumee(d, 17, SOL - 37)
        d.rect(13, SOL - 9, 21, SOL - 6, BRAISE); d.px(17, SOL - 10, BRAISE_C)
        appentis(d, 24, 54, SOL - 20, SOL - 14, BARDEAU, BARDEAU_O)
        enclume(d, 32, SOL, braises=False)
        d.rect(58, SOL - 6, 66, SOL - 1, (120, 120, 130))            # un baquet d'eau
    elif n == 2:
        y = murs(d, 8, 54, 18, "pierre")
        toit(d, 8, 54, y, 9, ARDOISE, ARDOISE_O)
        cheminee(d, 42, y - 2, 16, PIERRE_O, large=6)
        d.rect(20, SOL - 13, 36, SOL - 1, (40, 24, 16))              # la grande porte ouverte…
        d.rect(24, SOL - 7, 32, SOL - 3, BRAISE); d.px(28, SOL - 8, BRAISE_C)   # … sur le feu
        fenetres(d, 11, 18, y + 4, 8)
        enclume(d, 60, SOL, braises=False)
        for k in range(3):                                           # des fers à cheval
            d.px(78 + k * 4, SOL - 12, (70, 70, 80)); d.px(79 + k * 4, SOL - 13, (70, 70, 80))
    else:
        y = murs(d, 4, 62, 20, "brique")
        toit_long(d, 4, 62, y, 6, ARDOISE, ARDOISE_O)
        for cx in (12, 48):                                          # deux hautes cheminées rondes
            d.rect(cx, 2, cx + 5, y - 1, BRIQUE_O)
            d.rect(cx - 1, 1, cx + 6, 3, BRIQUE_C)
            fumee(d, cx + 2, 0, n=2, sombre=True)
        for x in range(10, 58, 9):                                   # fenêtres rougeoyantes
            d.rect(x, y + 5, x + 4, y + 10, BRAISE)
            d.px(x + 2, y + 7, BRAISE_C)
        porte(d, 33, 12, 6)
        for k in range(4):                                           # des barres de fer
            d.rect(68, SOL - 2 - k * 2, 88, SOL - 1 - k * 2, (90, 90, 100) if k % 2 else (120, 120, 130))


def armurerie(d, n):
    if n == 1:
        y = murs(d, 10, 42, 16, "rondin")
        toit(d, 10, 42, y, 9, BARDEAU, BARDEAU_O)
        porte(d, 26, 9, 4)
        ratelier(d, 48, SOL)
        d.rect(72, SOL - 7, 79, SOL - 1, (60, 44, 30))               # un tonnelet de poudre
        d.ligne(72, SOL - 5, 79, SOL - 5, (90, 90, 96))
    elif n == 2:
        y = murs(d, 12, 46, 24, "colombage")
        toit(d, 12, 46, y, 14, TUILE, TUILE_O)
        porte(d, 29, 11, 5)
        # Deux mousquets croisés sur le pignon.
        d.ligne(22, y - 2, 36, y - 10, (90, 60, 36)); d.ligne(22, y - 10, 36, y - 2, (90, 60, 36))
        ratelier(d, 52, SOL)
        boulets(d, 76)
    else:
        y = murs(d, 4, 58, 22, "pierre")
        for x in range(4, 59, 6):                                    # les créneaux
            d.rect(x, y - 4, x + 3, y - 1, PIERRE)
        d.rect(42, y - 14, 58, y - 1, PIERRE)                        # une tour
        d.rect(54, y - 14, 58, y - 1, PIERRE_O)
        for x in range(42, 59, 5):
            d.rect(x, y - 17, x + 2, y - 15, PIERRE)
        d.rect(48, y - 9, 50, y - 5, (30, 30, 36))
        fenetres(d, 8, 40, y + 5, 9, 3, 6)
        porte(d, 24, 12, 6)
        canon(d, 64)
        boulets(d, 82)


def distillerie(d, n):
    if n == 1:
        y = murs(d, 6, 36, 15, "rondin")
        toit(d, 6, 36, y, 8, BARDEAU, BARDEAU_O)
        porte(d, 21, 9, 4)
        alambic(d, 42)
        tonneaux(d, 70, SOL)
    elif n == 2:
        y = murs(d, 6, 50, 20, "brique")
        toit_long(d, 6, 50, y, 7, TUILE, TUILE_O)
        d.rect(24, y - 12, 32, y - 6, TUILE_O)                       # la lanterne d'aération
        d.poly([(22, y - 12), (28, y - 16), (34, y - 12)], TUILE)
        fumee(d, 28, y - 18)
        fenetres(d, 10, 48, y + 4, 10)
        porte(d, 28, 10, 5)
        tonneaux(d, 56, SOL); tonneaux(d, 74, SOL)
    else:
        y = murs(d, 4, 60, 22, "brique")
        toit_long(d, 4, 60, y, 7, ARDOISE, ARDOISE_O)
        # La grande cuve de cuivre qui sort du toit.
        d.d.ellipse((18, y - 20, 40, y + 2), fill=CUIVRE)
        d.d.ellipse((21, y - 17, 29, y - 9), fill=CUIVRE_C)
        d.rect(27, y - 25, 31, y - 19, CUIVRE_O)
        cheminee(d, 50, y - 4, 22, BRIQUE_O, large=4)
        fenetres(d, 8, 58, y + 8, 9)
        porte(d, 32, 10, 5)
        tonneaux(d, 64, SOL); tonneaux(d, 80, SOL); tonneaux(d, 72, SOL - 9)


def tabagie(d, n):
    if n == 1:
        # Un grand séchoir ouvert au toit de chaume, des feuilles pendues dessous.
        for x in (8, 30, 52):
            d.rect(x, SOL - 16, x + 1, SOL - 1, POUTRE)
        d.poly([(4, SOL - 16), (30, SOL - 28), (56, SOL - 16)], CHAUME)
        for k in range(2, 12, 3):
            d.ligne(4 + k * 2, SOL - 16 - k, 56 - k * 2, SOL - 16 - k, CHAUME_O)
        feuilles_pendues(d, 10, 52, SOL - 15)
        feuilles_pendues(d, 10, 52, SOL - 8)
        sechoir_tabac(d, 64, SOL)
    elif n == 2:
        y = murs(d, 8, 46, 20, "ocre")
        toit(d, 8, 46, y, 11, TUILE, TUILE_O)
        porte(d, 27, 10, 5)
        fenetres(d, 12, 46, y + 3, 22)
        # Une enseigne à la pipe.
        d.rect(48, y + 2, 58, y + 8, (236, 226, 196))
        d.ligne(50, y + 6, 55, y + 6, (90, 60, 36)); d.rect(55, y + 4, 56, y + 6, (90, 60, 36))
        sechoir_tabac(d, 64, SOL)
    else:
        y = murs(d, 2, 70, 22, "brique")
        toit_long(d, 2, 70, y, 6, TUILE, TUILE_O)
        d.poly([(28, y), (36, y - 10), (44, y)], BRIQUE)             # le pignon central
        d.rect(34, y - 6, 38, y - 2, (236, 226, 196))
        for rangee in (y + 3, y + 11):
            fenetres(d, 6, 68, rangee, 6, 3, 4)
        porte(d, 36, 9, 4)
        for k in range(3):                                           # des caisses de cigares
            d.rect(74 + k * 7, SOL - 5, 79 + k * 7, SOL - 1, (150, 100, 56))
            d.ligne(74 + k * 7, SOL - 4, 79 + k * 7, SOL - 4, (230, 200, 120))


def tissage(d, n):
    if n == 1:
        y = murs(d, 8, 40, 15, "colombage")
        toit(d, 8, 40, y, 10, CHAUME, CHAUME_O)
        porte(d, 24, 9, 4)
        rouet(d, 46)
        etoffes(d, 70, SOL)
    elif n == 2:
        y = murs(d, 6, 50, 20, "colombage")
        toit_long(d, 6, 50, y, 7, TUILE, TUILE_O)
        # Les grandes fenêtres de l'atelier, où l'on voit le métier à tisser.
        for x in (10, 32):
            d.rect(x, y + 4, x + 12, y + 12, VITRE)
            d.ligne(x + 2, y + 5, x + 2, y + 11, POUTRE); d.ligne(x + 10, y + 5, x + 10, y + 11, POUTRE)
            for k in range(x + 3, x + 10, 2):
                d.ligne(k, y + 6, k, y + 10, (230, 220, 200))
        porte(d, 27, 8, 3)
        etoffes(d, 58, SOL); etoffes(d, 76, SOL)
    else:
        y = SOL - 34                                                 # une haute filature à étages
        d.rect(8, y, 48, SOL - 1, BRIQUE)
        d.rect(44, y, 48, SOL - 1, BRIQUE_O)
        for rangee in range(y + 3, SOL - 10, 8):
            fenetres(d, 11, 44, rangee, 6, 3, 5)
        toit_long(d, 8, 48, y, 5, ARDOISE, ARDOISE_O)
        d.rect(25, y - 12, 31, y - 5, PIERRE_C)                      # le clocheton
        d.poly([(23, y - 12), (28, y - 17), (33, y - 12)], ARDOISE)
        d.rect(27, y - 10, 29, y - 7, (210, 180, 90))
        porte(d, 28, 9, 4)
        roue_a_eau(d, 60, SOL - 12, 11)
        etoffes(d, 78, SOL)


def fourrures(d, n):
    if n == 1:
        y = murs(d, 8, 40, 14, "rondin")
        toit(d, 8, 40, y, 8, BARDEAU, BARDEAU_O)
        porte(d, 24, 9, 4)
        d.ligne(20, y - 4, 24, y - 1, (230, 220, 200)); d.ligne(28, y - 4, 24, y - 1, (230, 220, 200))  # bois de cerf
        peau_tendue(d, 50, SOL - 12); peau_tendue(d, 64, SOL - 10, 6); peau_tendue(d, 79, SOL - 12)
    elif n == 2:
        y = murs(d, 6, 50, 18, "rondin")
        toit_long(d, 6, 50, y, 6, BARDEAU, BARDEAU_O)
        # La véranda du comptoir : un auvent sur poteaux, des peaux pendues à la rambarde.
        d.poly([(4, y + 4), (54, y + 4), (60, y + 9), (0, y + 9)], BARDEAU_O)
        for x in (4, 22, 38, 56):
            d.rect(x, y + 9, x + 1, SOL - 1, POUTRE)
        d.ligne(2, SOL - 8, 58, SOL - 8, POUTRE)
        for x in range(8, 54, 9):
            d.rect(x, SOL - 7, x + 4, SOL - 3, (150, 100, 60) if x % 2 else (120, 82, 50))
        porte(d, 30, 8, 4)
        peaux(d, 66, SOL)
    else:
        y = murs(d, 6, 60, 22, "brique")
        toit_long(d, 6, 60, y, 6, ARDOISE, ARDOISE_O)
        cheminee(d, 50, y - 2, 10)
        # Une vitrine où l'on voit des manteaux (et un tricorne).
        d.rect(12, SOL - 16, 40, SOL - 4, VITRE)
        for k, c in enumerate(((120, 82, 50), (70, 60, 90), (150, 100, 60))):
            d.rect(15 + k * 8, SOL - 13, 20 + k * 8, SOL - 5, c)
            d.rect(16 + k * 8, SOL - 15, 19 + k * 8, SOL - 13, (226, 182, 140))
        d.rect(10, SOL - 3, 42, SOL - 2, POUTRE)
        fenetres(d, 10, 58, y + 3, 10)
        porte(d, 50, 12, 4)
        peaux(d, 66, SOL)


METIERS = {"charp": charpentier, "forge": forge, "armu": armurerie, "distil": distillerie,
           "tabagie": tabagie, "tisser": tissage, "pellet": fourrures}


def dessiner_metier(d, cle, niveau):
    METIERS[cle](d, niveau)
