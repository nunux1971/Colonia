"""Le CONGRÈS CONTINENTAL, dans l'esprit de l'original :

  assets/interface/salle_congres.png : la salle du Congrès (caissons et lustres, fenêtres
                                       cintrées, porte à fronton, balustrades, damier), 400 × 250, affichée ×3 ;
  assets/interface/peres.png         : les 25 pères fondateurs en pied, 40 × 64 chacun,
                                       5 par rangée, dans l'ordre de PERES ci-dessous ;
  assets/interface/congres_fond.png  : une gravure sépia en hachures (la Cloche de la Liberté,
                                       une fenêtre, la table du député), fond de l'écran « Activités du Congrès ».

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
    """La salle du Congrès (Independence Hall, en plus simple) : un plafond à caissons et
    son lustre, des murs clairs rythmés de pilastres, deux hautes fenêtres cintrées à
    rideaux rouges de chaque côté, une porte à fronton classique au fond, une balustrade
    de part et d'autre, et un dallage en damier vu en perspective."""
    W, H = 400, 250
    s = Toile(W, H)
    CREME, CREME_C, CREME_O = (232, 226, 196), (246, 242, 218), (196, 188, 156)
    BOIS, BOIS_O, BOIS_C = (122, 84, 52), (92, 62, 38), (156, 112, 72)
    ROUGE, ROUGE_O = (150, 40, 34), (110, 26, 22)
    LAITON = (214, 176, 80)
    # Le mur et le plafond (les dégradés sont tramés après coup, plus bas).
    s.rect(0, 0, W, 168, CREME)
    # Les caissons du plafond.
    s.rect(0, 0, W, 26, CREME_C)
    for x in range(0, W, 40):
        s.rect(x + 4, 4, x + 35, 20, CREME_O)
        s.rect(x + 6, 6, x + 33, 18, CREME_C)
    # La corniche à denticules.
    s.rect(0, 26, W, 33, BOIS_C); s.rect(0, 33, W, 36, BOIS_O)
    for x in range(0, W, 5):
        s.rect(x, 30, x + 2, 32, BOIS_O)
    # Les pilastres (colonnes plates) entre les travées.
    for x in (6, 94, 300, 388):
        s.rect(x - 5, 36, x + 5, 150, CREME_C)
        s.rect(x + 3, 36, x + 5, 150, CREME_O)
        s.rect(x - 7, 36, x + 7, 41, CREME_O)                  # chapiteau
        s.rect(x - 7, 144, x + 7, 150, CREME_O)                # base
    # Les fenêtres cintrées, avec leurs rideaux rouges noués.
    for x0 in (26, 316):
        s.ellipse(x0, 46, x0 + 50, 96, BOIS)                   # le cintre
        s.rect(x0, 70, x0 + 50, 140, BOIS)
        s.ellipse(x0 + 3, 49, x0 + 47, 93, (176, 204, 230))
        s.rect(x0 + 3, 70, x0 + 47, 137, (176, 204, 230))
        for k in range(1, 4):                                  # petits bois
            s.ligne(x0 + 3, 70 + k * 17, x0 + 47, 70 + k * 17, CREME_C)
        s.ligne(x0 + 25, 49, x0 + 25, 137, CREME_C)
        s.rect(x0 + 6, 72, x0 + 10, 130, (214, 230, 244))     # reflet
        for cote in (0, 1):                                    # rideaux
            xa = x0 - 8 if cote == 0 else x0 + 42
            s.poly([(xa, 40), (xa + 16, 40), (xa + 14 - cote * 4, 100), (xa + 8, 146), (xa, 146)] if cote == 0 else
                   [(xa, 40), (xa + 16, 40), (xa + 16, 146), (xa + 8, 146), (xa + 2 + cote * 4, 100)], ROUGE)
            s.ligne(xa + 5, 40, xa + 5, 146, ROUGE_O)
            s.ligne(xa + 11, 40, xa + 11, 146, ROUGE_O)
        s.rect(x0 - 10, 38, x0 + 60, 43, ROUGE_O)              # la cantonnière
    # La porte au fond, encadrée de pilastres, sous un fronton triangulaire.
    cx = 200
    s.rect(cx - 44, 74, cx + 44, 150, CREME_C)                 # l'encadrement
    for x in (cx - 42, cx + 32):
        s.rect(x, 74, x + 10, 150, CREME_C); s.rect(x + 8, 74, x + 10, 150, CREME_O)
    s.rect(cx - 48, 66, cx + 48, 74, CREME_O)                  # l'entablement
    s.rect(cx - 48, 66, cx + 48, 67, CREME_C)
    s.poly([(cx - 52, 66), (cx, 44), (cx + 52, 66)], CREME_C)  # le fronton…
    s.poly([(cx - 42, 64), (cx, 50), (cx + 42, 64)], CREME)    # … et son tympan
    s.ligne(cx - 52, 66, cx, 44, CREME_O); s.ligne(cx, 44, cx + 52, 66, CREME_O)
    s.ellipse(cx - 6, 54, cx + 6, 63, LAITON)                  # un médaillon doré
    s.rect(cx - 28, 82, cx + 28, 150, BOIS)                    # les deux battants
    s.ligne(cx, 82, cx, 150, BOIS_O)
    for x in (cx - 24, cx + 4):
        for y in (88, 118):
            s.rect(x, y, x + 20, y + 24, BOIS_O); s.rect(x + 1, y + 1, x + 19, y + 23, BOIS_C)
            s.rect(x + 2, y + 2, x + 18, y + 22, BOIS)
    s.rect(cx - 4, 116, cx - 2, 120, LAITON); s.rect(cx + 2, 116, cx + 4, 120, LAITON)
    s.ellipse(cx - 24, 76, cx + 24, 90, BOIS_O)                # l'imposte en éventail
    s.ellipse(cx - 21, 78, cx + 21, 92, (176, 204, 230))
    s.rect(cx - 28, 85, cx + 28, 90, BOIS)
    # Le lambris bas, puis l'estrade et ses balustrades.
    s.rect(0, 150, W, 168, BOIS_C); s.rect(0, 150, W, 152, BOIS_O); s.rect(0, 166, W, 168, BOIS_O)
    for x0, x1 in ((14, 146), (254, 386)):
        s.rect(x0, 128, x1, 132, CREME_C); s.rect(x0, 132, x1, 133, CREME_O)
        for x in range(x0 + 3, x1 - 2, 7):
            s.rect(x, 133, x + 3, 150, CREME_C); s.rect(x + 3, 133, x + 3, 150, CREME_O)
            s.rect(x - 1, 140, x + 4, 142, CREME_C)            # le renflement du balustre
    # Deux lustres, de part et d'autre de la porte : chaîne, couronne de laiton, bougies.
    for lx in (cx - 82, cx + 82):
        s.ligne(lx, 26, lx, 40, (90, 80, 60))
        s.ellipse(lx - 22, 40, lx + 22, 49, LAITON)
        s.ellipse(lx - 18, 42, lx + 18, 47, (150, 116, 40))
        s.rect(lx - 3, 46, lx + 3, 55, LAITON)
        s.ellipse(lx - 4, 53, lx + 4, 59, LAITON)
        for k in range(5):
            x = lx - 18 + k * 9
            s.rect(x, 35, x + 1, 41, (246, 240, 220))
            s.px(x, 33, (255, 214, 120)); s.px(x, 34, (255, 236, 170)); s.px(x + 1, 34, (255, 214, 120))
    a = np.array(s.im)[:, :, :3].astype(float)
    # Une lumière chaude autour du lustre, plus d'ombre vers le haut des murs.
    yy, xx = np.mgrid[0:H, 0:W]
    halo = np.exp(-(((xx - cx + 82) / 60.0) ** 2 + ((yy - 40) / 40.0) ** 2)) \
        + np.exp(-(((xx - cx - 82) / 60.0) ** 2 + ((yy - 40) / 40.0) ** 2))
    a = a * (0.9 + 0.12 * halo[..., None]) + np.array([20, 12, 0]) * halo[..., None]
    # Le dallage en perspective : la profondeur d'une ligne est inversement
    # proportionnelle à sa distance à l'horizon (ici à y = 110).
    y_sol = np.arange(168, H)
    prof = 900.0 / (y_sol - 110.0)                         # de loin (15) à près (6)
    for k, y in enumerate(y_sol):
        u = (np.arange(W) - W / 2) / (W / 2) * prof[k] * 0.9
        case = (np.floor(u) + np.floor(prof[k] * 0.6)).astype(int) % 2
        clair = np.where(case == 0, 1.0, 0.0)
        lum = 0.8 + (y - 168) / 400.0
        couleur = np.where(clair[:, None] > 0, np.array([226, 222, 206]), np.array([150, 140, 126]))
        a[y] = couleur * lum
    a[168] = (70, 50, 32)
    seuil = np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W][..., None]
    a = np.clip(a + (seuil - 0.5) * 10, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGB").save(f"{OUT}/salle_congres.png")


def gravure():
    """Une GRAVURE sépia, comme les illustrations de l'original : la Cloche de la Liberté
    suspendue à sa poutre, une fenêtre à petits carreaux d'où tombe la lumière, et la
    table du député (la Déclaration, la plume dans l'encrier, une chandelle).

    On procède comme un graveur :
      1. on peint d'abord les VALEURS (du noir 0 au blanc 1), sans couleur ;
      2. on les traduit en HACHURES : plus c'est sombre, plus il y a de traits
         (diagonales, puis contre-diagonales, puis un trait sur deux) ;
      3. on encre les CONTOURS (là où la valeur change brusquement) ;
      4. on tire l'épreuve : encre brune sur papier crème, un peu jauni sur les bords."""
    W, H = 400, 250
    v = np.full((H, W), 0.74)
    yy, xx = np.mgrid[0:H, 0:W]
    v -= (yy / H) * 0.12                                  # le mur s'assombrit vers le bas
    # La lumière de la fenêtre, en biais sur le mur et le plancher.
    rayon = (xx - 0.55 * yy > 60) & (xx - 0.55 * yy < 230) & (yy > 150)
    v[rayon] += 0.08
    # Le lambris, sous la cimaise.
    v[160:200] = 0.48
    v[160:162] = 0.25
    for x in range(10, W, 46):
        v[168:194, x:x + 38] = 0.55
        v[168, x:x + 38] = 0.75; v[193, x:x + 38] = 0.3
    # Le plancher, ses lames en perspective vers le centre.
    for y in range(200, H):
        v[y] = 0.42 + (y - 200) / 260.0
    for k in range(-12, 13):
        x0 = W / 2 + k * 12
        for y in range(200, H):
            x = int(x0 + (x0 - W / 2) * (y - 200) / 18.0)
            if 0 <= x < W and (y % 3):
                v[y, x] = 0.3
    # La fenêtre : quatre colonnes de petits carreaux très clairs.
    v[24:150, 24:126] = 0.22
    for cx in range(28, 126, 24):
        for cy in range(28, 148, 30):
            v[cy:cy + 26, cx:cx + 20] = 0.97 - (cy - 28) / 900.0
    v[150:156, 18:132] = 0.8                            # l'appui de fenêtre
    v[156:158, 18:132] = 0.2
    # La poutre et ses deux montants, en bois sombre (éclairés à gauche).
    v[34:46, 168:300] = 0.34; v[34:36, 168:300] = 0.55
    for x0 in (172, 286):
        v[46:205, x0:x0 + 10] = 0.32
        v[46:205, x0:x0 + 3] = 0.5
        v[200:206, x0 - 6:x0 + 16] = 0.28
    # La cloche : un profil qui s'évase, ombrée comme un cylindre (lumière à gauche).
    cx = 234
    for y in range(52, 150):
        t_ = (y - 52) / 98.0
        # Le profil d'une cloche : une couronne arrondie, une « taille » presque droite,
        # puis la panse qui s'évase jusqu'à la lèvre.
        if t_ < 0.12:
            demi = 14 + 12 * (t_ / 0.12) ** 0.5
        elif t_ < 0.6:
            demi = 26 + 5 * (t_ - 0.12) / 0.48
        else:
            demi = 31 + 15 * ((t_ - 0.6) / 0.4) ** 1.8
        if y > 142:
            demi += 3                                             # la lèvre
        for x in range(int(cx - demi), int(cx + demi) + 1):
            u = (x - cx) / demi                               # -1 (gauche) … 1 (droite)
            # Du bronze sombre, plus noir à droite, avec un reflet clair à gauche.
            reflet = 0.6 if -0.58 < u < -0.46 else (0.16 if -0.7 < u < -0.34 else 0.0)
            v[y, x] = np.clip(0.2 - 0.1 * u + reflet, 0.03, 0.95)
    v[46:52, cx - 10:cx + 10] = 0.3                         # l'anse
    # Les cordons en relief (ils accrochent la lumière) : sous la couronne, autour de
    # l'inscription, et au-dessus de la lèvre.
    for y0, demi_c in ((66, 27), (71, 27), (79, 28), (137, 42)):
        v[y0, cx - demi_c:cx + demi_c] = 0.62
    x, y = cx - 6, 150                                       # la fameuse fêlure
    for etape in range(22):
        v[y, x:x + 2] = 0.04
        y -= 2; x += (1, 0, 1, -1)[etape % 4]
    # La table du député, à droite : la Déclaration, la plume, la chandelle.
    v[178:250, 304:400] = 0.3; v[178:181, 300:400] = 0.6
    v[184:204, 316:372] = 0.93
    for k in range(5):
        v[188 + k * 3, 320:368] = 0.5
    v[190:200, 378:388] = 0.12                               # l'encrier
    for k in range(18):                                     # la plume
        v[190 - k, 383 + k // 3] = 0.85
    v[140:178, 352:358] = 0.9                                # la chandelle
    v[132:140, 353:357] = 1.0
    halo = ((xx - 355) ** 2 + (yy - 135) ** 2) < 26 ** 2
    v[halo & (v < 0.8)] += 0.12
    v = np.clip(v, 0, 1)

    # 2. Les hachures, en deux encres : un brun moyen pour les traits des demi-teintes,
    #    le brun foncé pour les ombres pleines et les contours (plus lisible à l'écran).
    trait = np.zeros((H, W), bool)
    trait |= ((xx + yy) % 4 == 0) & (v < 0.8)
    trait |= ((xx - yy) % 4 == 0) & (v < 0.55)
    encre = (v < 0.22) | (((xx + yy) % 2 == 0) & (v < 0.34))
    # 3. Les contours : un pixel encré là où la valeur saute de plus de 0,18.
    saut = np.zeros((H, W))
    saut[:, 1:] = np.abs(np.diff(v, axis=1))
    saut[1:, :] = np.maximum(saut[1:, :], np.abs(np.diff(v, axis=0)))
    encre |= saut > 0.18
    # 4. L'épreuve : encre brune, papier crème jauni vers les bords (vignette).
    bord = np.minimum(np.minimum(xx, W - 1 - xx) / 60.0, np.minimum(yy, H - 1 - yy) / 40.0)
    jauni = np.clip(bord, 0, 1)[..., None]
    papier = np.array([226, 196, 148]) * (1 - jauni) + np.array([240, 220, 180]) * jauni
    im = np.where(trait[..., None], np.array([168, 120, 80]), papier)
    im = np.where(encre[..., None], np.array([84, 46, 26]), im).astype(np.uint8)
    Image.fromarray(im, "RGB").save(f"{OUT}/congres_fond.png")


def generer():
    os.makedirs(OUT, exist_ok=True)
    peres()
    salle()
    gravure()


if __name__ == "__main__":
    generer()
    print("ok")
