"""Le CONGRÈS CONTINENTAL, dans l'esprit de l'original :

  assets/interface/salle_congres.png : la salle du Congrès (boiseries, porte à fronton,
                                       balustrade, dallage), 400 × 250, affichée ×3 ;
  assets/interface/peres.png         : les 25 pères fondateurs en pied, 40 × 64 chacun,
                                       5 par rangée, dans l'ordre de PERES ci-dessous ;
  assets/interface/congres_fond.png  : une gravure sépia (un député écrit à sa table, près
                                       d'une fenêtre), fond de l'écran « Activités du Congrès ».

Lancer :  python3 outils/generer_congres.py      (nécessite numpy et pillow)

Les personnages ne sont pas des portraits : ce sont de petites silhouettes de leur époque
(perruque poudrée, fraise, armure de conquistador…) avec l'objet qui les résume.
"""
import os
import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "interface")
CONTOUR = (28, 20, 14, 255)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def t(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


class Toile:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def _c(self, c):
        return c if len(c) == 4 else c + (255,)

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((int(x), int(y)), self._c(c))

    def rect(self, x0, y0, x1, y1, c):
        self.d.rectangle((x0, y0, x1, y1), fill=self._c(c))

    def ligne(self, x0, y0, x1, y1, c, w=1):
        self.d.line((x0, y0, x1, y1), fill=self._c(c), width=w)

    def poly(self, pts, c):
        self.d.polygon(pts, fill=self._c(c))

    def ellipse(self, x0, y0, x1, y1, c):
        self.d.ellipse((x0, y0, x1, y1), fill=self._c(c))

    def contour(self):
        a = np.array(self.im)
        plein = a[:, :, 3] == 255
        g = np.zeros_like(plein)
        g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
        g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
        a[g & ~plein] = CONTOUR
        return Image.fromarray(a, "RGBA")


# ====================================================================== les pères

PEAU, PEAU_O = (232, 186, 146), (196, 146, 108)
PEAU_IND, PEAU_IND_O = (184, 116, 76), (146, 86, 54)
BLANC = (240, 238, 230)
OR = (226, 186, 70)


def personnage(habit, culotte=(230, 222, 200), bas="bottes", cheveux=("perruque", BLANC),
               chapeau=None, col=None, objet=None, barbe=None, cape=None, armure=False,
               robe=False, peau=(PEAU, PEAU_O), parements=None):
    """Un personnage en pied, 40 × 64, de face, légèrement tourné."""
    s = Toile(40, 64)
    cx = 20
    hc, ho = t(habit, 1.2), t(habit, 0.72)
    sk, sko = peau
    # La cape, derrière tout le reste.
    if cape:
        s.poly([(cx - 11, 22), (cx + 11, 22), (cx + 14, 58), (cx - 14, 58)], t(cape, 0.8))
        s.ligne(cx + 11, 22, cx + 14, 58, t(cape, 1.15))
    # Jambes et chaussures.
    if robe:
        s.poly([(cx - 9, 26), (cx + 9, 26), (cx + 12, 60), (cx - 12, 60)], habit)
        s.ligne(cx + 8, 28, cx + 11, 59, ho)
        s.ligne(cx - 8, 28, cx - 11, 59, hc)
        s.rect(cx - 6, 60, cx - 2, 61, (40, 30, 24)); s.rect(cx + 2, 60, cx + 6, 61, (40, 30, 24))
    else:
        for x0 in (cx - 6, cx + 1):
            s.rect(x0, 38, x0 + 4, 46, culotte)
            if bas == "bottes":
                s.rect(x0, 46, x0 + 4, 59, (44, 34, 28)); s.rect(x0, 46, x0 + 4, 47, (90, 70, 52))
            elif bas == "nus":
                s.rect(x0, 46, x0 + 4, 59, sk)
            else:
                s.rect(x0, 46, x0 + 4, 58, (236, 234, 226))
                s.rect(x0 - 1, 58, x0 + 4, 59, (30, 24, 20)); s.px(x0 + 2, 58, OR)
        s.ligne(cx + 5, 38, cx + 5, 46, t(culotte, 0.8))
    # Le corps : habit long à basques (ou armure, ou robe).
    if armure:
        s.poly([(cx - 8, 20), (cx + 8, 20), (cx + 7, 34), (cx - 7, 34)], (170, 172, 180))
        s.ligne(cx, 21, cx, 33, (220, 222, 230)); s.ligne(cx + 6, 21, cx + 6, 33, (120, 122, 132))
        s.poly([(cx - 9, 33), (cx + 9, 33), (cx + 10, 40), (cx - 10, 40)], habit)
        for x in range(cx - 8, cx + 9, 3):
            s.ligne(x, 34, x, 40, ho)
    elif not robe:
        s.poly([(cx - 8, 19), (cx + 8, 19), (cx + 10, 44), (cx + 2, 44), (cx, 36),
                (cx - 2, 44), (cx - 10, 44)], habit)
        s.ligne(cx + 8, 20, cx + 10, 43, ho); s.ligne(cx - 8, 20, cx - 9, 40, hc)
        # Le gilet et les boutons.
        s.poly([(cx - 3, 20), (cx + 3, 20), (cx + 2, 36), (cx - 2, 36)], parements or t(habit, 1.45))
        for y in range(22, 36, 3):
            s.px(cx + 3, y, OR)
    else:
        s.poly([(cx - 8, 19), (cx + 8, 19), (cx + 9, 28), (cx - 9, 28)], habit)
    if parements and not robe and not armure:
        s.ligne(cx - 8, 19, cx - 3, 30, parements, 2)
        s.ligne(cx + 8, 19, cx + 3, 30, parements, 2)
    # Les bras : le gauche le long du corps, le droit tient l'objet.
    bras = OR if armure and False else habit
    s.ligne(cx - 9, 20, cx - 11, 34, t(bras, 0.9), 3)
    s.ligne(cx + 9, 20, cx + 12, 32, t(bras, 0.75), 3)
    s.rect(cx - 12, 34, cx - 10, 36, sk)
    s.rect(cx + 11, 32, cx + 13, 34, sk)
    _objet(s, objet, cx)
    # Le col : fraise, rabat, jabot.
    if col == "fraise":
        s.ellipse(cx - 6, 15, cx + 6, 20, BLANC); s.ligne(cx - 5, 18, cx + 5, 18, (200, 198, 190))
    elif col == "rabat":
        s.poly([(cx - 6, 18), (cx + 6, 18), (cx + 4, 23), (cx - 4, 23)], BLANC)
    elif col == "jabot":
        s.poly([(cx - 2, 18), (cx + 2, 18), (cx + 1, 24), (cx - 1, 24)], BLANC)
    # La tête.
    s.rect(cx - 2, 15, cx + 2, 18, sko)
    s.ellipse(cx - 5, 5, cx + 5, 16, sk)
    s.ligne(cx + 4, 8, cx + 4, 14, sko)
    s.px(cx - 2, 10, (30, 22, 18)); s.px(cx + 2, 10, (30, 22, 18))
    s.ligne(cx - 1, 14, cx + 1, 14, t(sko, 0.85))
    # Cheveux.
    genre, coul = cheveux
    if genre == "perruque":
        s.rect(cx - 5, 4, cx + 5, 7, coul)
        s.ellipse(cx - 7, 8, cx - 4, 12, coul); s.ellipse(cx + 4, 8, cx + 7, 12, coul)
        s.ligne(cx - 1, 13, cx - 1, 17, coul)
    elif genre == "longs":
        s.rect(cx - 5, 4, cx + 5, 7, coul)
        s.rect(cx - 6, 6, cx - 5, 20, coul); s.rect(cx + 5, 6, cx + 6, 20, coul)
    elif genre == "courts":
        s.rect(cx - 5, 4, cx + 5, 7, coul); s.px(cx - 5, 8, coul); s.px(cx + 5, 8, coul)
    elif genre == "chauve":
        s.rect(cx - 6, 8, cx - 5, 16, coul); s.rect(cx + 5, 8, cx + 6, 16, coul)
    elif genre == "tonsure":
        s.ellipse(cx - 6, 4, cx + 6, 9, coul); s.ellipse(cx - 3, 3, cx + 3, 6, sk)
    elif genre == "natte":
        s.rect(cx - 5, 4, cx + 5, 7, coul)
        s.rect(cx - 7, 6, cx - 5, 30, coul); s.rect(cx + 5, 6, cx + 7, 30, coul)
    if barbe:
        s.poly([(cx - 5, 12), (cx + 5, 12), (cx + 3, 18), (cx - 3, 18)], barbe)
        s.ligne(cx - 1, 13, cx + 1, 13, t(sk, 0.8))
    # Chapeau.
    if chapeau == "tricorne":
        s.poly([(cx - 9, 6), (cx + 9, 6), (cx + 5, 1), (cx, 3), (cx - 5, 1)], (34, 28, 26))
        s.ligne(cx - 9, 6, cx + 9, 6, OR)
    elif chapeau == "bicorne":
        s.poly([(cx - 11, 6), (cx + 11, 6), (cx + 6, 0), (cx - 6, 0)], (30, 28, 34))
        s.ligne(cx - 11, 6, cx + 11, 6, OR); s.px(cx, 2, (220, 60, 50))
    elif chapeau == "puritain":
        s.rect(cx - 10, 6, cx + 10, 7, (26, 24, 24)); s.rect(cx - 5, -1, cx + 5, 6, (26, 24, 24))
        s.rect(cx - 2, 3, cx + 2, 5, (200, 190, 120))
    elif chapeau == "large":
        s.ellipse(cx - 11, 4, cx + 11, 8, (60, 52, 46)); s.rect(cx - 5, 0, cx + 5, 5, (60, 52, 46))
    elif chapeau == "plume":
        s.ellipse(cx - 10, 3, cx + 10, 7, (40, 36, 60)); s.rect(cx - 5, 0, cx + 5, 4, (40, 36, 60))
        s.ligne(cx + 4, 1, cx + 11, -2, (236, 230, 220), 2)
    elif chapeau == "morion":
        s.ellipse(cx - 10, 4, cx + 10, 8, (176, 178, 186)); s.ellipse(cx - 5, -1, cx + 5, 6, (176, 178, 186))
        s.ligne(cx, -1, cx, 4, (220, 222, 230)); s.ligne(cx + 2, 0, cx + 6, -3, (200, 40, 40), 2)
    elif chapeau == "beret":
        s.ellipse(cx - 7, 1, cx + 7, 6, (40, 30, 40)); s.px(cx + 6, 2, (236, 230, 220))
    elif chapeau == "toque":
        s.ellipse(cx - 6, 0, cx + 6, 7, (120, 86, 52)); s.ligne(cx - 5, 5, cx + 5, 5, (90, 62, 36))
    elif chapeau == "plumes":
        s.ligne(cx - 5, 6, cx + 5, 6, (190, 60, 40))
        for x in (cx - 2, cx + 1):
            s.ligne(x, 5, x + 1, -1, (240, 236, 220))
    return s.contour()


def _objet(s, objet, cx):
    x, y = cx + 12, 32
    if objet == "epee":
        s.ligne(x + 1, y - 2, x + 1, y + 20, (210, 212, 222)); s.ligne(x - 2, y, x + 4, y, OR)
    elif objet == "livre":
        s.rect(x - 1, y - 4, x + 4, y + 3, (60, 30, 24)); s.ligne(x - 1, y - 4, x - 1, y + 3, OR)
    elif objet == "parchemin":
        s.rect(x - 1, y - 6, x + 3, y + 6, (236, 224, 186)); s.ligne(x - 1, y - 6, x + 3, y - 6, (180, 160, 120))
    elif objet == "plume":
        s.rect(x - 1, y - 2, x + 3, y + 6, (236, 224, 186)); s.ligne(x + 3, y - 1, x + 6, y - 8, BLANC)
    elif objet == "lanterne":
        s.ligne(x + 1, y, x + 1, y + 3, (40, 30, 20))
        s.rect(x - 2, y + 3, x + 4, y + 10, (36, 30, 26)); s.rect(x - 1, y + 4, x + 3, y + 9, (246, 214, 90))
    elif objet == "sac":
        s.ellipse(x - 3, y, x + 5, y + 8, (176, 136, 70)); s.ligne(x, y, x + 2, y, OR); s.px(x + 1, y + 4, OR)
    elif objet == "canne":
        s.ligne(x + 1, y, x + 2, y + 27, (90, 60, 36)); s.px(x + 1, y, OR)
    elif objet == "longue_vue":
        s.ligne(x, y, x + 6, y - 6, (150, 120, 60), 2); s.px(x + 6, y - 6, (220, 220, 230))
    elif objet == "croix":
        s.ligne(x + 1, y - 6, x + 1, y + 4, OR); s.ligne(x - 2, y - 3, x + 4, y - 3, OR)
    elif objet == "carte":
        s.rect(x - 3, y - 2, x + 6, y + 7, (226, 210, 160)); s.ligne(x - 2, y + 1, x + 4, y + 4, (150, 90, 50))
    elif objet == "ancre":
        s.ligne(x + 1, y - 2, x + 1, y + 10, (110, 110, 120), 2)
        s.ligne(x - 3, y + 8, x + 5, y + 8, (110, 110, 120)); s.ligne(x - 3, y + 8, x - 3, y + 5, (110, 110, 120))
        s.ligne(x + 5, y + 8, x + 5, y + 5, (110, 110, 120))
    elif objet == "fleurs":
        s.ligne(x, y, x + 2, y - 5, (70, 120, 50)); s.px(x + 2, y - 6, (220, 80, 120)); s.px(x + 3, y - 5, (240, 200, 80))


# Même ordre que Congres.PERES (congres.gd).
PERES = {
    "smith": dict(habit=(120, 84, 56), bas="bas", objet="livre"),
    "stuyvesant": dict(habit=(36, 34, 40), col="rabat", chapeau="large", objet="canne", cheveux=("longs", (120, 80, 40))),
    "minuit": dict(habit=(56, 90, 60), chapeau="plume", objet="sac", cheveux=("longs", (90, 60, 30)), barbe=(90, 60, 30)),
    "dewitt": dict(habit=(30, 28, 34), col="rabat", cheveux=("longs", (80, 56, 34)), objet="parchemin"),
    "fugger": dict(habit=(120, 40, 36), robe=True, chapeau="beret", cheveux=("courts", (100, 70, 40)), objet="sac"),
    "jefferson": dict(habit=(110, 70, 50), bas="bas", cheveux=("courts", (196, 96, 50)), col="jabot", objet="plume"),
    "paine": dict(habit=(100, 100, 96), bas="bas", cheveux=("courts", (90, 70, 50)), col="jabot", objet="parchemin"),
    "bolivar": dict(habit=(30, 40, 90), parements=OR, cape=(20, 20, 30), cheveux=("courts", (30, 24, 20)), objet="epee"),
    "franklin": dict(habit=(130, 96, 60), bas="bas", cheveux=("chauve", (210, 206, 196)), objet="canne"),
    "washington": dict(habit=(40, 56, 120), parements=(210, 186, 130), culotte=(220, 200, 150), cape=(26, 30, 60), objet="epee"),
    "revere": dict(habit=(40, 120, 50), culotte=(200, 90, 30), chapeau="tricorne", cheveux=("courts", (120, 90, 60)), objet="lanterne"),
    "cortes": dict(habit=(90, 40, 40), armure=True, chapeau="morion", cheveux=("courts", (30, 24, 20)), barbe=(36, 28, 24), objet="epee"),
    "drake": dict(habit=(110, 34, 40), col="fraise", cheveux=("courts", (150, 90, 40)), barbe=(150, 90, 40), objet="epee"),
    "jones": dict(habit=(30, 40, 90), parements=OR, culotte=(236, 234, 226), chapeau="bicorne", cheveux=("courts", (90, 60, 40)), objet="longue_vue"),
    "penn": dict(habit=(110, 110, 104), bas="bas", chapeau="large", cheveux=("longs", (110, 80, 50)), objet="parchemin"),
    "brewster": dict(habit=(30, 28, 28), col="rabat", chapeau="puritain", cheveux=("longs", (180, 120, 60)), objet="livre"),
    "pocahontas": dict(habit=(196, 170, 120), robe=True, bas="nus", peau=(PEAU_IND, PEAU_IND_O), chapeau="plumes",
                       cheveux=("natte", (26, 20, 18)), objet="fleurs"),
    "desoto": dict(habit=(60, 60, 90), armure=True, chapeau="plume", cheveux=("courts", (40, 30, 24)), barbe=(40, 30, 24), objet="carte"),
    "hudson": dict(habit=(90, 70, 50), chapeau="toque", cheveux=("courts", (120, 90, 60)), barbe=(120, 90, 60), objet="longue_vue"),
    "lasalle": dict(habit=(50, 70, 140), parements=(230, 220, 200), chapeau="tricorne", cheveux=("longs", (80, 50, 30)), objet="carte"),
    "magellan": dict(habit=(50, 40, 50), col="fraise", chapeau="beret", cheveux=("courts", (30, 24, 20)), barbe=(30, 24, 20), objet="ancre"),
    "coronado": dict(habit=(140, 100, 40), armure=True, chapeau="morion", cheveux=("courts", (60, 40, 30)), barbe=(60, 40, 30), objet="epee"),
    "brebeuf": dict(habit=(26, 24, 26), robe=True, cheveux=("courts", (70, 50, 40)), barbe=(70, 50, 40), objet="croix"),
    "sepulveda": dict(habit=(70, 30, 40), robe=True, chapeau="beret", cheveux=("courts", (30, 24, 20)), objet="livre"),
    "lascasas": dict(habit=(226, 222, 210), robe=True, cape=(30, 28, 30), cheveux=("tonsure", (70, 56, 46)), objet="croix"),
}


def peres():
    planche = Image.new("RGBA", (5 * 40, 5 * 64), (0, 0, 0, 0))
    for i, (cle, p) in enumerate(PERES.items()):
        planche.paste(personnage(**p), ((i % 5) * 40, (i // 5) * 64))
    planche.save(f"{OUT}/peres.png")


# ====================================================================== la salle

def tramer(v, couleurs, x0=0, y0=0):
    h, w = v.shape
    n = len(couleurs) - 1
    seuil = np.tile(BAYER, (h // 4 + 2, w // 4 + 2))[y0 % 4:y0 % 4 + h, x0 % 4:x0 % 4 + w]
    i = np.clip(np.floor(v * n + seuil - 0.5).astype(int), 0, n)
    return np.array(couleurs, dtype=np.uint8)[i]


def salle():
    W, H = 400, 250
    a = np.zeros((H, W, 3), np.uint8)
    # Le plafond et la corniche.
    a[0:30] = tramer(np.linspace(0.2, 1, 30)[:, None] * np.ones((1, W)), [(214, 206, 150), (232, 226, 176), (244, 240, 200)])
    a[30:38] = (120, 84, 52); a[30] = (160, 120, 80); a[37] = (80, 54, 32)
    # Les murs lambrissés.
    mur = tramer(np.linspace(0.8, 0.3, 112)[:, None] * np.ones((1, W)), [(206, 200, 150), (222, 216, 168), (234, 228, 182)])
    a[38:150] = mur
    for x in range(10, W, 64):                         # panneaux moulurés
        a[48:140, x:x + 1] = (190, 182, 132); a[48:140, x + 52:x + 53] = (246, 242, 206)
        a[48, x:x + 53] = (190, 182, 132); a[139, x:x + 53] = (246, 242, 206)
    # La porte à fronton, au fond.
    px0, px1 = 165, 235
    a[70:150, px0:px1] = (120, 82, 50)
    a[70:150, px0 + 6:px1 - 6] = (140, 100, 64)
    for (x0, y0) in ((px0 + 10, 76), (px0 + 38, 76), (px0 + 10, 112), (px0 + 38, 112)):
        a[y0:y0 + 30, x0:x0 + 22] = (128, 90, 58); a[y0, x0:x0 + 22] = (100, 68, 40)
    milieu = (px0 + px1) // 2
    for k in range(18):                               # le fronton triangulaire
        a[52 + k, milieu - 4 - k * 3: milieu + 4 + k * 3] = (120, 82, 50)
        a[52 + k, milieu - 4 - k * 3] = (90, 60, 36); a[52 + k, milieu + 3 + k * 3] = (90, 60, 36)
    a[69, px0 - 8:px1 + 8] = (90, 60, 36)
    # L'estrade et sa balustrade.
    a[150:168] = (150, 110, 50); a[150] = (180, 140, 70); a[167] = (110, 80, 36)
    for x in range(30, 160, 6):
        a[132:150, x:x + 3] = (236, 228, 196); a[132:150, x + 2] = (200, 190, 160)
    a[130:133, 26:162] = (230, 222, 190)
    # Le dallage, en perspective.
    yy, xx = np.mgrid[168:H, 0:W]
    prof = (yy - 160) / 90.0
    case = ((xx - W / 2) / (30 * prof + 10)).astype(int) + ((yy - 168) / (8 + prof * 14)).astype(int)
    sol = np.where(case % 2 == 0, 0.75, 0.45) + (yy - 168) / 400.0
    a[168:H] = tramer(sol, [(150, 148, 132), (176, 174, 158), (196, 194, 178), (214, 212, 198)])
    Image.fromarray(a, "RGB").save(f"{OUT}/salle_congres.png")


def gravure():
    """Une gravure sépia : fenêtre à petits carreaux et rideau à gauche, horloge au mur,
    un député penché sur sa table qui écrit à la plume, une chandelle."""
    W, H = 400, 250
    s = Toile(W, H)
    sep = [(120, 54, 30), (156, 78, 44), (190, 104, 62), (214, 134, 88), (232, 168, 124), (242, 196, 160)]
    f = lambda i: sep[i]
    s.rect(0, 0, W, H, f(3))
    # La fenêtre et ses carreaux.
    s.rect(30, 20, 170, 150, f(5))
    for x in range(30, 171, 35):
        s.ligne(x, 20, x, 150, f(1), 3)
    for y in range(20, 151, 32):
        s.ligne(30, y, 170, y, f(1), 3)
    # Le rideau, à grands plis.
    for k in range(6):
        x = 150 + k * 14
        s.poly([(x, 0), (x + 14, 0), (x + 18, 200), (x + 2, 200)], f(1 + (k % 2)))
        s.ligne(x + 3, 0, x + 6, 200, f(3))
    # L'horloge au mur.
    s.ellipse(330, 20, 380, 70, f(2)); s.ellipse(335, 25, 375, 65, f(4))
    s.ligne(355, 45, 355, 30, f(0), 2); s.ligne(355, 45, 366, 48, f(0), 2)
    s.rect(345, 70, 365, 130, f(2)); s.ellipse(350, 105, 360, 115, f(4))
    # La table, le papier, la chandelle.
    s.rect(0, 175, W, 250, f(1)); s.ligne(0, 175, W, 175, f(3), 2)
    s.poly([(40, 190), (180, 180), (200, 215), (60, 228)], f(5))
    for k in range(6):
        s.ligne(70, 196 + k * 5, 170, 190 + k * 5, f(3))
    s.rect(340, 130, 348, 178, f(5)); s.ellipse(339, 118, 349, 132, (250, 220, 170))
    s.ellipse(330, 172, 358, 182, f(2))
    # Le député : perruque, habit, la main sur la plume.
    s.ellipse(225, 60, 285, 125, f(4))                 # tête
    s.ellipse(210, 55, 300, 100, f(5))                 # perruque
    s.ellipse(205, 85, 228, 120, f(5)); s.ellipse(282, 85, 305, 120, f(5))
    s.ellipse(225, 75, 285, 130, f(3))
    s.ligne(240, 100, 250, 100, f(1), 2); s.ligne(262, 100, 272, 100, f(1), 2)
    s.ligne(250, 118, 262, 118, f(1), 2)
    s.poly([(190, 130), (320, 130), (350, 250), (160, 250)], f(2))   # habit
    s.poly([(240, 128), (270, 128), (262, 160), (248, 160)], f(5))   # jabot
    s.ligne(200, 150, 150, 200, f(1), 14)                             # bras
    s.ellipse(135, 192, 160, 210, f(4))                               # main
    s.ligne(150, 195, 128, 160, f(5), 2)                              # plume
    im = np.array(s.im)[:, :, :3].astype(float)
    # Grain de gravure : on trame légèrement.
    seuil = np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W][..., None]
    im = np.clip(im + (seuil - 0.5) * 18, 0, 255).astype(np.uint8)
    Image.fromarray(im, "RGB").save(f"{OUT}/congres_fond.png")


def generer():
    os.makedirs(OUT, exist_ok=True)
    peres()
    salle()
    gravure()


if __name__ == "__main__":
    generer()
    print("ok")
