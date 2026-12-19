"""Les UNITÉS de Nouveau Monde : colons, soldats, cavaliers, navires, chariot, canon.

Lancer :  python3 outils/generer_unites.py      (nécessite numpy et pillow)
Sortie :  assets/tuiles/personnages.png, unites.png et guerrier.png

Dessins de 32 × 32, éclairés d'en haut à gauche, avec un contour sombre et une petite
ombre au sol. Le fanion de la nation est ajouté par le jeu en haut à gauche : on laisse
ce coin à peu près libre.

personnages.png : une LIGNE par spécialité (couleur de l'habit, même ordre que
Regles.ORDRE_SPECIALITES), une COLONNE par équipement :
  0 = sans équipement (avec l'outil de son métier) · 1 = outils (pionnier)
  2 = mousquets (soldat) · 3 = mousquets + chevaux (dragon) · 4 = chevaux (éclaireur)
unites.png : 6 par rangée : caravelle, (5 colons, gardés pour compatibilité), canon,
navire marchand, galion, corsaire, frégate, chariot, convoi de trésor, vaisseau de ligne.
"""
import os, math
import numpy as np
from PIL import Image, ImageDraw

T = 32
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "tuiles")
CONTOUR = (24, 18, 12, 255)
OMBRE = (0, 0, 0, 70)
PEAU, PEAU_O, PEAU_C = (234, 186, 142), (190, 138, 98), (250, 212, 172)


def teinte(c, f):
    return tuple(max(0, min(255, int(round(v * f)))) for v in c[:3]) + (255,)


class Toile:
    def __init__(self):
        self.im = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def px(self, x, y, c):
        if 0 <= x < T and 0 <= y < T:
            self.im.putpixel((int(x), int(y)), c if len(c) == 4 else c + (255,))

    def rect(self, x0, y0, x1, y1, c):
        self.d.rectangle((x0, y0, x1, y1), fill=c if len(c) == 4 else c + (255,))

    def ligne(self, x0, y0, x1, y1, c, w=1):
        self.d.line((x0, y0, x1, y1), fill=c if len(c) == 4 else c + (255,), width=w)

    def poly(self, pts, c):
        self.d.polygon(pts, fill=c if len(c) == 4 else c + (255,))

    def ellipse(self, x0, y0, x1, y1, c):
        self.d.ellipse((x0, y0, x1, y1), fill=c if len(c) == 4 else c + (255,))

    def finir(self, ombre=(16, 29, 9, 2), sillage=False):
        """Contour d'un pixel autour du dessin, puis l'ombre au sol (ou le sillage) dessous."""
        a = np.array(self.im)
        plein = a[:, :, 3] == 255
        g = np.zeros_like(plein)
        g[1:, :] |= plein[:-1, :]; g[:-1, :] |= plein[1:, :]
        g[:, 1:] |= plein[:, :-1]; g[:, :-1] |= plein[:, 1:]
        a[g & ~plein] = CONTOUR
        if ombre:
            cx, cy, rx, ry = ombre
            yy, xx = np.mgrid[0:T, 0:T]
            dans = ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2 <= 1
            vide = a[:, :, 3] == 0
            a[dans & vide] = OMBRE
        if sillage:
            for x, y, c in sillage:
                if 0 <= x < T and 0 <= y < T and a[y, x, 3] < 255:
                    a[y, x] = c
        return Image.fromarray(a, "RGBA")


# ====================================================================== personnages

def chapeau(t, genre, cx, haut):
    """haut : la ligne du haut du crâne."""
    noir, noir_c = (38, 32, 28), (74, 64, 56)
    if genre == "tricorne":
        t.poly([(cx - 5, haut + 2), (cx + 4, haut + 2), (cx + 3, haut - 1), (cx - 4, haut - 1)], noir)
        t.ligne(cx - 5, haut + 2, cx + 4, haut + 2, noir_c)
        t.px(cx - 1, haut - 2, noir)
    elif genre == "large":
        t.rect(cx - 5, haut + 1, cx + 4, haut + 2, (112, 78, 42))
        t.rect(cx - 3, haut - 2, cx + 2, haut + 1, (138, 96, 52))
        t.ligne(cx - 3, haut, cx + 2, haut, (90, 60, 30))
    elif genre == "shako":
        t.rect(cx - 3, haut - 4, cx + 2, haut + 1, (32, 32, 44))
        t.rect(cx - 3, haut + 1, cx + 3, haut + 2, (20, 20, 28))
        t.px(cx - 1, haut - 3, (232, 202, 92)); t.px(cx, haut - 3, (232, 202, 92))
        t.px(cx - 1, haut - 5, (220, 40, 40)); t.px(cx - 1, haut - 6, (240, 240, 240))
    elif genre == "bonnet":                              # bonnet de laine (trappeur, pêcheur)
        t.rect(cx - 3, haut - 1, cx + 2, haut + 1, (170, 60, 40))
        t.px(cx + 3, haut, (170, 60, 40)); t.px(cx + 4, haut + 1, (140, 44, 30))
    elif genre == "toque":                               # toque de fourrure
        t.rect(cx - 3, haut - 2, cx + 2, haut + 1, (120, 86, 52))
        t.px(cx - 2, haut - 2, (160, 120, 80)); t.ligne(cx + 3, haut, cx + 5, haut + 4, (110, 78, 46))
    elif genre == "ourson":                              # bonnet à poil des troupes royales
        t.rect(cx - 3, haut - 5, cx + 2, haut + 1, (30, 26, 24))
        t.px(cx - 2, haut - 4, (60, 54, 50)); t.px(cx - 3, haut - 2, (60, 54, 50))
    elif genre == "nu":
        t.rect(cx - 3, haut, cx + 2, haut + 1, (70, 46, 26))
    elif genre == "paille":                              # chapeau de paille (planteurs)
        t.rect(cx - 6, haut + 1, cx + 5, haut + 2, (226, 198, 112))
        t.ligne(cx - 6, haut + 2, cx + 5, haut + 2, (188, 160, 80))
        t.rect(cx - 3, haut - 2, cx + 2, haut + 1, (236, 212, 130))
        t.ligne(cx - 3, haut, cx + 2, haut, (150, 60, 40))          # ruban
    elif genre == "raton":                               # bonnet en raton laveur, queue rayée
        t.rect(cx - 3, haut - 2, cx + 2, haut + 1, (128, 112, 92))
        t.px(cx - 2, haut - 2, (168, 152, 128)); t.px(cx, haut - 1, (168, 152, 128))
        for k, c in enumerate([(70, 58, 46), (176, 160, 136), (70, 58, 46), (176, 160, 136), (40, 32, 26)]):
            t.px(cx - 4 - k // 2, haut + 1 + k, c)
            t.px(cx - 5 - k // 2, haut + 1 + k, c)



def pieton(habit, coiffe="tricorne", objet=None, culotte=(222, 214, 192), baudrier=False, cheveux=(70, 46, 26),
           tablier=None):
    """Un personnage debout, de trois quarts : tête, habit long, culottes, bottes."""
    t = Toile()
    cx = 16
    hc, ho, hs = teinte(habit, 1.22), teinte(habit, 0.74), teinte(habit, 0.55)
    # Jambes et bottes.
    t.rect(cx - 3, 21, cx - 2, 26, culotte); t.rect(cx + 1, 21, cx + 2, 26, teinte(culotte, 0.85))
    t.rect(cx - 4, 26, cx - 1, 28, (44, 32, 22)); t.rect(cx + 1, 26, cx + 3, 28, (34, 24, 16))
    t.px(cx - 4, 26, (80, 60, 44))
    # Le manteau : basques évasées, revers clairs, boutons.
    t.poly([(cx - 4, 12), (cx + 3, 12), (cx + 5, 23), (cx - 6, 23)], habit)
    t.ligne(cx - 4, 13, cx - 6, 22, hc)
    t.poly([(cx + 2, 12), (cx + 3, 12), (cx + 5, 23), (cx + 2, 23)], ho)
    t.ligne(cx, 14, cx, 22, hs)
    t.ligne(cx - 1, 13, cx - 1, 17, hc)
    for y in (15, 17, 19):
        t.px(cx + 1, y, (232, 204, 96))
    t.rect(cx - 4, 18, cx + 3, 18, teinte(habit, 0.62))     # ceinture
    if tablier:                                             # tablier de cuir des artisans
        tc, to = teinte(tablier, 1.18), teinte(tablier, 0.72)
        t.poly([(cx - 3, 14), (cx + 2, 14), (cx + 3, 24), (cx - 4, 24)], tablier)
        t.ligne(cx - 3, 14, cx - 4, 24, tc)
        t.ligne(cx + 2, 14, cx + 3, 24, to)
        t.ligne(cx - 3, 13, cx - 1, 11, to); t.ligne(cx + 2, 13, cx, 11, to)      # bretelles
        t.ligne(cx - 4, 18, cx + 3, 18, to)                                        # cordon
    if baudrier:                                            # baudriers blancs croisés
        for k in range(8):
            t.px(cx - 4 + k, 12 + k, (236, 232, 220))
            t.px(cx + 3 - k, 12 + k, (210, 206, 196))
    # Bras : gauche le long du corps, droit légèrement en avant.
    t.ligne(cx - 5, 13, cx - 6, 19, hc, 2)
    t.px(cx - 6, 20, PEAU); t.px(cx - 5, 20, PEAU_O)
    t.ligne(cx + 4, 13, cx + 5, 19, ho, 2)
    t.px(cx + 5, 20, PEAU_O); t.px(cx + 6, 20, PEAU_O)
    # Cou, tête, cheveux.
    t.rect(cx - 1, 11, cx + 1, 12, PEAU_O)
    t.rect(cx - 3, 5, cx + 2, 10, PEAU)
    t.ligne(cx + 2, 6, cx + 2, 10, PEAU_O)
    t.px(cx - 3, 5, PEAU_C)
    t.px(cx - 2, 7, (40, 30, 22)); t.px(cx + 1, 7, (40, 30, 22))
    t.px(cx - 1, 9, PEAU_O)
    t.rect(cx - 3, 4, cx + 2, 5, cheveux); t.px(cx + 3, 6, cheveux); t.px(cx + 3, 7, cheveux)
    chapeau(t, coiffe, cx, 4)
    outil(t, objet, cx)
    return t.finir()


def outil(t, objet, cx):
    bois, bois_c, fer, fer_c = (118, 78, 38), (156, 108, 56), (130, 132, 142), (214, 216, 226)
    if objet == "mousquet":                     # sur l'épaule, baïonnette au canon
        t.ligne(cx + 6, 3, cx + 5, 22, bois)
        t.ligne(cx + 7, 3, cx + 6, 20, (80, 52, 26))
        t.ligne(cx + 6, 0, cx + 6, 3, fer_c)
        t.px(cx + 5, 22, (70, 46, 22)); t.px(cx + 6, 23, (70, 46, 22))
    elif objet == "pioche":                     # pioche sur l'épaule
        t.ligne(cx - 10, 26, cx + 4, 6, bois)
        t.ligne(cx - 9, 26, cx + 5, 6, bois_c)
        t.ligne(cx, 3, cx + 9, 9, fer)
        t.ligne(cx, 2, cx + 9, 8, fer_c)
        t.px(cx - 1, 2, fer_c); t.px(cx + 10, 9, fer)
    elif objet == "baluchon":                   # bâton et baluchon
        t.ligne(cx + 9, 6, cx + 5, 21, bois)
        t.ellipse(cx + 7, 3, cx + 12, 8, (206, 186, 146))
        t.px(cx + 8, 4, (236, 222, 190)); t.px(cx + 11, 7, (160, 140, 104))
    elif objet == "fourche":
        t.ligne(cx + 7, 2, cx + 6, 26, bois)
        for dx in (-1, 1, 3):
            t.ligne(cx + 6 + dx, 0, cx + 6 + dx, 3, fer_c)
        t.ligne(cx + 5, 3, cx + 9, 3, fer)
    elif objet == "canne":                      # canne à pêche et poisson
        t.ligne(cx + 5, 22, cx + 12, 1, bois_c)
        t.ligne(cx + 12, 1, cx + 13, 10, (220, 220, 220, 180))
        t.rect(cx + 12, 10, cx + 14, 11, (150, 170, 190))
    elif objet == "hache":
        t.ligne(cx + 7, 8, cx + 5, 24, bois)
        t.poly([(cx + 7, 6), (cx + 11, 5), (cx + 11, 11), (cx + 7, 10)], fer)
        t.ligne(cx + 11, 5, cx + 11, 11, fer_c)
    elif objet == "peaux":                      # ballot de fourrures sur l'épaule
        t.ellipse(cx + 2, 9, cx + 10, 15, (140, 100, 60))
        t.px(cx + 4, 10, (180, 140, 96)); t.px(cx + 7, 13, (100, 70, 40)); t.px(cx + 9, 11, (180, 140, 96))
    elif objet == "lanterne":                   # pic de mineur et lanterne
        t.ligne(cx + 7, 10, cx + 6, 24, bois)
        t.ligne(cx + 4, 9, cx + 11, 12, fer)
        t.rect(cx - 9, 18, cx - 7, 21, (230, 200, 80)); t.px(cx - 8, 17, (60, 50, 40))
    elif objet == "argent":                     # pépite d'argent
        t.ligne(cx + 7, 10, cx + 6, 24, bois)
        t.ligne(cx + 4, 9, cx + 11, 12, fer)
        t.ellipse(cx - 9, 18, cx - 6, 21, (210, 214, 226))
    elif objet == "plante":                     # gerbe (canne, tabac, coton)
        t.ligne(cx + 7, 8, cx + 6, 22, (90, 140, 50))
        t.ellipse(cx + 5, 4, cx + 10, 10, (110, 170, 60)); t.px(cx + 7, 5, (160, 210, 90))
    elif objet == "coton":
        t.ligne(cx + 7, 8, cx + 6, 22, (100, 80, 50))
        for x, y in ((cx + 6, 5), (cx + 9, 7), (cx + 5, 8)):
            t.ellipse(x - 1, y - 1, x + 1, y + 1, (246, 246, 240))
    elif objet == "marteau":
        t.ligne(cx + 7, 12, cx + 5, 22, bois)
        t.rect(cx + 5, 9, cx + 10, 12, fer); t.ligne(cx + 5, 9, cx + 10, 9, fer_c)
    elif objet == "scie":
        t.poly([(cx + 4, 8), (cx + 11, 18), (cx + 9, 19), (cx + 3, 10)], fer_c)
        t.rect(cx + 3, 7, cx + 5, 9, bois)
    elif objet == "tonneau":
        t.rect(cx + 5, 16, cx + 10, 22, (140, 92, 46)); t.ligne(cx + 5, 18, cx + 10, 18, fer)
        t.ligne(cx + 5, 21, cx + 10, 21, fer)
    elif objet == "rouleau":                    # rouleau de tissu
        t.rect(cx + 5, 14, cx + 11, 18, (200, 90, 110)); t.ligne(cx + 5, 14, cx + 11, 14, (236, 150, 164))
    elif objet == "livre":
        t.rect(cx + 5, 15, cx + 9, 19, (110, 30, 30)); t.ligne(cx + 6, 16, cx + 6, 18, (230, 220, 190))
    elif objet == "plume":                      # rouleau de parchemin
        t.rect(cx + 5, 14, cx + 9, 19, (240, 230, 200)); t.ligne(cx + 10, 10, cx + 7, 16, (250, 250, 250))
    elif objet == "croix":
        t.ligne(cx + 7, 4, cx + 7, 22, bois)
        t.ligne(cx + 5, 8, cx + 9, 8, bois)
    elif objet == "longue_vue":
        t.ligne(cx + 4, 8, cx + 10, 5, (180, 150, 80), 2)
    elif objet == "chaines":
        for k in range(4):
            t.px(cx - 7 + k * 2, 21, (120, 120, 130)); t.px(cx - 6 + k * 2, 22, (90, 90, 100))
    elif objet == "canne_sucre":                # trois hautes cannes à sucre, à nœuds
        for dx, haut in ((5, 1), (8, 0), (11, 3)):
            t.ligne(cx + dx, haut, cx + dx - 1, 23, (196, 206, 96))
            for y in range(haut + 2, 23, 3):
                t.px(cx + dx - (1 if y > 12 else 0), y, (120, 140, 50))
        t.ligne(cx + 8, 0, cx + 12, -1, (90, 160, 60)); t.ligne(cx + 5, 1, cx + 2, 0, (90, 160, 60))
        t.ligne(cx + 11, 3, cx + 14, 1, (90, 160, 60))
    elif objet == "tabac_feuilles":             # un bâton de séchage : grandes feuilles pointues pendues
        t.ligne(cx + 2, 4, cx + 13, 3, (120, 84, 40))
        for x, c in ((cx + 3, (120, 160, 56)), (cx + 7, (170, 160, 60)), (cx + 11, (150, 110, 50))):
            t.poly([(x - 2, 4), (x + 2, 4), (x + 1, 13), (x, 16), (x - 1, 13)], c)
            t.ligne(x, 5, x, 14, teinte(c, 0.68))
    elif objet == "coton_panier":               # tige de coton et panier de capsules
        t.ligne(cx + 7, 8, cx + 6, 22, (100, 80, 50))
        for x, y in ((cx + 6, 5), (cx + 9, 7), (cx + 5, 8)):
            t.ellipse(x - 1, y - 1, x + 1, y + 1, (246, 246, 240))
        t.rect(cx - 10, 19, cx - 5, 24, (176, 136, 76)); t.ligne(cx - 10, 21, cx - 5, 21, (140, 104, 56))
        t.ellipse(cx - 10, 17, cx - 5, 20, (246, 246, 240))
    elif objet == "cigare":                     # cigare à la bouche, fumée, boîte de cigares
        t.ligne(cx + 2, 9, cx + 4, 9, (120, 72, 36)); t.px(cx + 5, 9, (236, 90, 40))
        for x, y in ((cx + 6, 7), (cx + 7, 5), (cx + 6, 3)):
            t.px(x, y, (220, 220, 220, 200))
        t.rect(cx + 5, 15, cx + 11, 19, (150, 40, 34)); t.rect(cx + 6, 16, cx + 10, 17, (236, 206, 110))
        t.ligne(cx + 5, 15, cx + 11, 15, (196, 80, 60))
    elif objet == "piege":                      # ballot de peaux et piège de fer à mâchoires
        t.ellipse(cx + 2, 9, cx + 10, 15, (140, 100, 60))
        t.px(cx + 4, 10, (180, 140, 96)); t.px(cx + 7, 13, (100, 70, 40)); t.px(cx + 9, 11, (180, 140, 96))
        t.d.arc((cx - 12, 17, cx - 4, 25), 180, 360, fill=(150, 152, 162, 255))
        t.ligne(cx - 12, 21, cx - 4, 21, (110, 112, 120))
        for x in range(cx - 11, cx - 4, 2):
            t.px(x, 20, (214, 216, 226))
    elif objet == "manteau":                    # un manteau de fourrure fini, présenté sur un cintre
        fauve, fauve_o, blanc = (204, 156, 96), (160, 116, 64), (244, 240, 230)
        t.ligne(cx + 5, 8, cx + 11, 8, (120, 84, 40)); t.px(cx + 8, 7, (120, 84, 40))
        t.poly([(cx + 5, 9), (cx + 11, 9), (cx + 13, 23), (cx + 3, 23)], fauve)
        t.ligne(cx + 8, 10, cx + 8, 22, fauve_o)
        t.rect(cx + 5, 9, cx + 11, 10, blanc)                                     # col d'hermine
        t.ligne(cx + 3, 23, cx + 13, 23, blanc)                                   # bordure
        t.ligne(cx + 7, 11, cx + 6, 22, blanc)                                    # parement
        t.px(cx + 10, 14, fauve_o); t.px(cx + 11, 18, fauve_o)
    elif objet == "fer_cheval":                 # marteau levé et fer rougi
        t.ligne(cx + 7, 12, cx + 5, 22, bois)
        t.rect(cx + 5, 8, cx + 10, 12, fer); t.ligne(cx + 5, 8, cx + 10, 8, fer_c)
        t.d.arc((cx - 11, 17, cx - 5, 23), 200, 340, fill=(236, 120, 40, 255))
        t.d.arc((cx - 10, 18, cx - 6, 22), 200, 340, fill=(252, 210, 110, 255))
    elif objet == "mousquet_neuf":              # un mousquet neuf tenu à l'horizontale
        t.ligne(cx - 9, 17, cx + 11, 14, (100, 64, 30), 2)
        t.ligne(cx - 1, 15, cx + 12, 13, fer)
        t.ligne(cx + 12, 13, cx + 13, 13, fer_c)
        t.rect(cx - 10, 17, cx - 7, 19, (80, 50, 24))                              # crosse
    elif objet == "tonneau_bouteille":          # tonneau de rhum et bouteille
        t.rect(cx + 5, 16, cx + 10, 22, (140, 92, 46)); t.ligne(cx + 5, 18, cx + 10, 18, fer)
        t.ligne(cx + 5, 21, cx + 10, 21, fer)
        t.rect(cx - 8, 15, cx - 6, 20, (60, 130, 70)); t.px(cx - 7, 14, (60, 130, 70))
        t.px(cx - 7, 13, (150, 110, 60)); t.px(cx - 8, 16, (140, 200, 150))
    elif objet == "lingot":                     # pic et lingot d'argent étincelant
        t.ligne(cx + 7, 10, cx + 6, 24, bois)
        t.ligne(cx + 4, 9, cx + 11, 12, fer)
        t.poly([(cx - 10, 21), (cx - 5, 21), (cx - 6, 18), (cx - 9, 18)], (210, 214, 230))
        t.ligne(cx - 9, 18, cx - 6, 18, (250, 250, 255))
        t.px(cx - 11, 16, (255, 255, 255)); t.px(cx - 12, 15, (230, 236, 255)); t.px(cx - 10, 15, (230, 236, 255))
    elif objet == "seau":                       # un seau d'eau (serviteur)
        t.rect(cx - 10, 19, cx - 6, 23, (140, 100, 56)); t.ligne(cx - 10, 21, cx - 6, 21, fer)
        t.d.arc((cx - 10, 16, cx - 6, 22), 180, 360, fill=(90, 90, 100, 255))
        t.ligne(cx - 9, 19, cx - 7, 19, (120, 170, 220))
    elif objet == "boulet":                     # fers aux poignets et boulet au pied
        t.ligne(cx - 6, 20, cx + 6, 20, (120, 120, 130))
        t.px(cx - 6, 20, (180, 180, 190)); t.px(cx + 6, 20, (180, 180, 190))
        for k in range(4):
            t.px(cx + 3 + k, 25 + (k % 2), (110, 110, 120))
        t.ellipse(cx + 7, 24, cx + 11, 28, (54, 54, 60)); t.px(cx + 8, 25, (110, 110, 120))
    elif objet == "arc":
        t.d.arc((cx + 3, 4, cx + 11, 24), 270, 90, fill=(120, 76, 32, 255))
        t.ligne(cx + 7, 4, cx + 7, 24, (220, 210, 180))


def cavalier(habit, coiffe="shako", arme=True, robe=(134, 86, 46), baudrier=False):
    """Un cavalier, cheval de profil tourné vers la droite."""
    t = Toile()
    ro, rc, crin = teinte(robe, 0.7), teinte(robe, 1.2), (48, 30, 16)
    # Jambes (arrière plus sombres), sabots.
    for x, c in ((8, ro), (11, robe), (20, ro), (23, robe)):
        t.ligne(x, 22, x, 27, c, 2)
        t.rect(x, 28, x + 1, 28, (34, 24, 14))
    # Corps arrondi, croupe, poitrail.
    t.ellipse(6, 14, 25, 24, robe)
    t.ligne(8, 15, 22, 15, rc)
    t.ligne(7, 22, 24, 22, ro)
    # Encolure et tête.
    t.poly([(21, 17), (25, 9), (28, 8), (31, 12), (30, 14), (27, 13), (25, 19)], robe)
    t.ligne(25, 10, 28, 9, rc)
    t.px(28, 10, (16, 10, 6)); t.px(30, 13, ro)
    t.ligne(22, 12, 25, 8, crin, 2)                  # crinière
    t.ligne(6, 15, 3, 23, crin, 2)                   # queue
    # Tapis de selle aux couleurs de l'habit.
    t.rect(11, 14, 17, 19, teinte(habit, 0.8)); t.ligne(11, 19, 17, 19, (230, 200, 90))
    # Le cavalier.
    hc, ho = teinte(habit, 1.22), teinte(habit, 0.72)
    t.rect(12, 7, 17, 15, habit)
    t.ligne(12, 7, 12, 14, hc); t.ligne(17, 8, 17, 15, ho)
    if baudrier:
        for k in range(6):
            t.px(12 + k, 8 + k, (236, 232, 220))
    t.ligne(14, 15, 15, 20, (222, 214, 192), 2)       # jambe
    t.rect(14, 20, 16, 22, (40, 28, 18))              # botte
    t.ligne(18, 9, 20, 13, ho, 2)                     # bras vers les rênes
    t.ligne(20, 13, 25, 11, (60, 40, 20))             # rênes
    t.rect(13, 2, 17, 6, PEAU); t.ligne(17, 3, 17, 6, PEAU_O)
    t.px(16, 4, (40, 30, 22))
    t.rect(13, 1, 17, 2, (70, 46, 26))
    chapeau(t, coiffe, 15, 1)
    if arme:                                          # mousquet porté droit
        t.ligne(11, 0, 10, 16, (100, 64, 30))
        t.ligne(11, 0, 11, 2, (214, 216, 226))
    _harnacher(t, robe, ro, rc, crin, arme)
    return t.finir(ombre=(16, 29, 12, 2))


def _harnacher(t, robe, ro, rc, crin, arme):
    """Les détails du cheval et de sa sellerie (0.22.0), sans toucher à la silhouette :
    une robe modelée, des articulations, une crinière et une queue en mèches, la bride,
    l'étrier, et selon le cavalier un sabre au côté (dragon) ou un paquetage (éclaireur)."""
    # La robe : un reflet sur la croupe et l'épaule, une ombre sous le ventre.
    t.ligne(8, 16, 10, 16, teinte(robe, 1.35)); t.px(22, 16, teinte(robe, 1.35))
    t.ligne(10, 23, 21, 23, teinte(robe, 0.55))
    # Les genoux et les jarrets, et le bas des jambes plus clair (balzanes) sur l'avant.
    for x in (8, 11, 20, 23):
        t.px(x, 25, teinte(robe, 0.6))
    t.ligne(23, 26, 24, 26, (226, 218, 200)); t.ligne(11, 26, 12, 26, (226, 218, 200))
    # La crinière et la queue en mèches : quelques pixels plus clairs.
    t.px(23, 10, teinte(crin, 1.8)); t.px(24, 9, teinte(crin, 1.8))
    t.px(5, 18, teinte(crin, 1.8)); t.px(4, 21, teinte(crin, 1.8))
    # La tête : le chanfrein éclairé, la bride de cuir.
    t.ligne(29, 11, 30, 12, rc)
    t.ligne(27, 9, 27, 12, (60, 40, 20)); t.ligne(27, 12, 30, 13, (60, 40, 20))
    t.px(30, 13, (200, 200, 210))                     # le mors
    # La selle et l'étrier.
    t.ligne(11, 14, 17, 14, (96, 60, 30))
    t.px(13, 22, (180, 180, 190)); t.px(17, 22, (180, 180, 190))
    if arme:
        # Le sabre du dragon, au côté : fourreau noir, garde dorée.
        t.ligne(9, 19, 13, 24, (30, 26, 24)); t.ligne(10, 19, 14, 24, (150, 150, 160))
        t.px(13, 18, (230, 196, 90)); t.px(12, 18, (230, 196, 90))
    else:
        # Le paquetage de l'éclaireur : une couverture roulée derrière la selle.
        t.rect(8, 13, 10, 15, (150, 60, 50)); t.ligne(8, 13, 10, 13, (190, 90, 76))
        t.px(9, 14, (80, 50, 30))


# Les MAÎTRES ARTISANS (ceux des ateliers) portent un tablier de cuir : on les distingue
# d'un coup d'œil des gens des champs, même quand le produit se ressemble (le planteur de
# tabac tient des feuilles, le maître tabagiste fume un cigare devant sa boîte de cigares).
ARTISANS = ("charpentier", "forgeron", "armurier", "distillateur", "tabagiste", "tisserand", "pelletier")
TABLIER = (120, 82, 46)

# Même ordre que Regles.ORDRE_SPECIALITES : (clé, couleur de l'habit, coiffe, outil).
SPECIALITES = [
    ("", (232, 228, 214), "tricorne", "baluchon"),
    ("pionnier", (176, 90, 40), "large", None),          # sans outils : les mains vides
    ("eclaireur", (100, 120, 50), "large", "longue_vue"),
    ("fermier", (176, 140, 60), "large", "fourche"),
    ("pecheur", (60, 110, 150), "bonnet", "canne"),
    ("bucheron", (150, 50, 40), "bonnet", "hache"),
    ("trappeur", (112, 96, 64), "raton", "piege"),
    ("mineur", (90, 90, 96), "large", "lanterne"),
    ("argentier", (60, 72, 100), "large", "lingot"),
    ("sucrier", (96, 150, 70), "paille", "canne_sucre"),
    ("tabaculteur", (196, 168, 96), "paille", "tabac_feuilles"),
    ("cotonnier", (214, 206, 150), "paille", "coton_panier"),
    ("charpentier", (160, 110, 50), "tricorne", "scie"),
    ("forgeron", (70, 70, 76), "nu", "fer_cheval"),
    ("armurier", (80, 90, 120), "tricorne", "mousquet_neuf"),
    ("distillateur", (130, 70, 40), "tricorne", "tonneau_bouteille"),
    ("tabagiste", (120, 44, 44), "tricorne", "cigare"),
    ("tisserand", (190, 80, 100), "tricorne", "rouleau"),
    ("pelletier", (70, 56, 46), "tricorne", "manteau"),
    ("homme_etat", (60, 50, 90), "tricorne", "plume"),
    ("predicateur", (40, 36, 36), "large", "croix"),
    ("serviteur", (150, 140, 120), "nu", "seau"),
    ("criminel", (110, 100, 90), "nu", "boulet"),
    ("converti", (176, 120, 80), "nu", "arc"),
    ("veteran", (40, 78, 190), "tricorne", None),
    ("continental", (26, 40, 96), "tricorne", None),
    ("royal", (196, 34, 30), "ourson", None),
]


def personnages():
    images = []
    for cle, couleur, coiffe, objet in SPECIALITES:
        militaire = cle in ("veteran", "continental", "royal")
        culotte = (236, 222, 180) if cle == "continental" else (222, 214, 192)
        coiffe_soldat = "tricorne" if cle in ("veteran", "continental") else ("ourson" if cle == "royal" else "shako")
        cheveux = (24, 20, 16) if cle == "converti" else (70, 46, 26)
        images.append(pieton(couleur, coiffe, objet, culotte, baudrier=militaire, cheveux=cheveux,
                             tablier=TABLIER if cle in ARTISANS else None))
        images.append(pieton(couleur, coiffe if coiffe != "nu" else "large", "pioche", culotte, cheveux=cheveux))
        images.append(pieton(couleur, coiffe_soldat, "mousquet", culotte, baudrier=True, cheveux=cheveux))
        images.append(cavalier(couleur, coiffe_soldat, True, baudrier=True))
        images.append(cavalier(couleur, coiffe if coiffe not in ("nu",) else "large", False,
                               robe=(170, 140, 100) if cle == "eclaireur" else (134, 86, 46)))
    return images


# ====================================================================== navires

BOIS = [(132, 82, 40), (92, 56, 26), (176, 122, 66), (60, 36, 16)]   # coque : base, ombre, clair, très sombre
VOILE = [(246, 242, 230), (206, 198, 180), (170, 160, 140)]


def voile(t, x0, y0, x1, y1, couleurs=VOILE, gonflee=True):
    """Une voile carrée gonflée par le vent : bord gauche éclairé, ventre ombré à droite."""
    for y in range(y0, y1 + 1):
        bombe = int(1.5 * math.sin(math.pi * (y - y0) / max(1, y1 - y0))) if gonflee else 0
        for x in range(x0, x1 + 1 + bombe):
            k = (x - x0) / max(1, x1 + bombe - x0)
            c = couleurs[0] if k < 0.55 else couleurs[1] if k < 0.85 else couleurs[2]
            t.px(x, y, c)
    t.ligne(x0 - 1, y0, x1 + 1, y0, BOIS[3])         # vergue


def coque(t, x0, x1, y_pont, y_quille, chateau_arriere=0, chateau_avant=0, sabords=0, bande=None, couleurs=BOIS):
    base, ombre, clair, noir = couleurs
    t.poly([(x0, y_pont), (x1, y_pont), (x1 - 3, y_quille), (x0 + 4, y_quille)], base)
    if chateau_arriere:
        t.rect(x0, y_pont - chateau_arriere, x0 + 6, y_pont, base)
        t.ligne(x0, y_pont - chateau_arriere, x0 + 6, y_pont - chateau_arriere, clair)
        t.px(x0 + 2, y_pont - chateau_arriere + 1, (230, 200, 100))   # fanal
    if chateau_avant:
        t.rect(x1 - 5, y_pont - chateau_avant, x1, y_pont, base)
    t.ligne(x0, y_pont, x1, y_pont, clair)
    t.ligne(x0 + 4, y_quille, x1 - 3, y_quille, noir)
    t.ligne(x0 + 2, y_quille - 1, x1 - 2, y_quille - 1, ombre)
    if bande:
        t.ligne(x0 + 1, y_pont + 2, x1 - 1, y_pont + 2, bande)
    for k in range(sabords):
        x = x0 + 5 + k * ((x1 - x0 - 8) // max(1, sabords))
        t.rect(x, y_pont + 2, x + 1, y_pont + 3, (30, 18, 8))
    # Beaupré.
    t.ligne(x1, y_pont, x1 + 3, y_pont - 4, ombre)


def mat(t, x, haut, bas):
    t.ligne(x, haut, x, bas, BOIS[3])


# --- Les détails qui font un vrai navire (ajoutés en 0.22.0). Tous sont dessinés en
# demi-transparence ou SUR la coque déjà peinte : ils ne changent pas la silhouette, donc
# ni le contour, ni la place du drapeau que le jeu pose en haut du grand mât (Unite.MATS).

CORDAGE = (54, 38, 24, 150)
OR = (232, 196, 90)


def haubans(t, mats, x_arriere, x_avant, y_pont):
    """Le gréement : des haubans du haut de chaque mât vers le pont, de part et d'autre,
    et l'étai qui relie les mâts entre eux. À dessiner AVANT les voiles (elles les cachent
    en partie, comme en vrai)."""
    for x, haut in mats:
        t.ligne(x, haut + 1, max(x_arriere, x - 5), y_pont, CORDAGE)
        t.ligne(x, haut + 1, min(x_avant, x + 5), y_pont, CORDAGE)
    for (xa, ha), (xb, hb) in zip(mats, mats[1:]):
        t.ligne(xa, ha + 1, xb, hb + 2, CORDAGE)
    xd, hd = mats[-1]
    t.ligne(xd, hd + 2, x_avant + 3, y_pont - 4, CORDAGE)          # vers le beaupré


def coutures(t, x0, y0, x1, y1):
    """Les laizes de la voile : une couture plus sombre tous les 3 pixels, et une ombre
    sous la vergue."""
    for x in range(x0 + 2, x1, 3):
        for y in range(y0 + 1, y1 + 1):
            c = t.im.getpixel((x, y)) if 0 <= x < T and 0 <= y < T else (0, 0, 0, 0)
            if c[3] == 255 and c[:3] in [v for v in VOILE] + [(74, 72, 72), (54, 52, 52)]:
                t.px(x, y, teinte(c, 0.9))
    for x in range(x0, x1 + 1):
        c = t.im.getpixel((x, y0 + 1)) if 0 <= x < T and 0 <= y0 + 1 < T else (0, 0, 0, 0)
        if c[3] == 255:
            t.px(x, y0 + 1, teinte(c, 0.86))


def bordages(t, y_pont, y_quille, couleurs=BOIS):
    """Les planches de la coque : une ligne plus sombre tous les deux pixels, avec des
    joints décalés ; seulement sur le bois de base (pas sur les sabords ni les bandes)."""
    base = couleurs[0]
    for y in range(y_pont + 1, y_quille - 1):
        if (y - y_pont) % 2:
            continue
        for x in range(T):
            c = t.im.getpixel((x, y))
            if c[3] == 255 and c[:3] == tuple(base):
                if (x + y * 3) % 9 != 0:
                    t.px(x, y, teinte(base, 0.84))


def poupe(t, x0, y_pont, hauteur, sabords_rouges=False):
    """Le château arrière : une rangée de fenêtres dorées et une moulure d'or."""
    if hauteur >= 3:
        for x in range(x0 + 1, x0 + 6, 2):
            t.px(x, y_pont - hauteur + 2, OR)
    t.ligne(x0, y_pont - 1, x0 + 6, y_pont - 1, teinte(OR, 0.8))


def figure_de_proue(t, x1, y_pont):
    t.px(x1, y_pont + 1, OR); t.px(x1 + 1, y_pont, OR)


def flamme(t, x, y, longueur=3, couleur=(200, 40, 36)):
    """Une petite flamme (banderole) au vent, en haut d'un mât de misaine ou d'artimon."""
    for k in range(longueur):
        t.px(x + 1 + k, y + (k // 2) % 2, couleur)


VAGUES = [(236, 244, 255, 255), (180, 210, 240, 200)]


def sillage(y, x0, x1):
    """L'écume le long de la coque : des petites vagues irrégulières, plus fortes à la proue
    (à droite, le navire avance vers la droite)."""
    pts = []
    motif = [0, 1, 1, 0, 2, 1, 0, 0, 1, 2]
    for x in range(x0, x1):
        k = motif[x % len(motif)]
        if k == 1:
            pts.append((x, y, VAGUES[0]))
        elif k == 2:
            pts.append((x, y - 1, VAGUES[0])); pts.append((x, y, VAGUES[1]))
    for k in range(3):                                   # la vague d'étrave
        pts.append((x1 - k, y - 2 - k, VAGUES[0]))
    for x in range(x0 + 3, x1 - 3):                      # le reflet sombre de la coque
        if (x * 7) % 5:
            pts.append((x, y + 1, (10, 24, 50, 90)))
    for k in range(4):                                   # le sillage, derrière (à gauche)
        pts.append((x0 - k + 1, y - (k % 2), VAGUES[1]))
    return pts


def caravelle():
    t = Toile()
    haubans(t, [(12, 5), (21, 2)], 4, 28, 20)
    mat(t, 12, 5, 20); mat(t, 21, 2, 20)
    t.poly([(11, 6), (11, 19), (4, 19)], VOILE[0])               # voile latine
    t.ligne(10, 9, 10, 18, VOILE[1])
    t.ligne(11, 6, 4, 19, VOILE[2])                              # la ralingue, à l'ombre
    voile(t, 15, 5, 26, 16)
    coutures(t, 15, 5, 26, 16)
    t.ligne(20, 8, 20, 13, (196, 40, 40)); t.ligne(18, 10, 22, 10, (196, 40, 40))
    t.poly([(21, 0), (25, 1), (21, 2)], (220, 40, 40))           # flamme
    coque(t, 3, 29, 20, 26, chateau_arriere=3, sabords=3)
    bordages(t, 20, 26)
    poupe(t, 3, 20, 3)
    figure_de_proue(t, 29, 20)
    return t.finir(ombre=None, sillage=sillage(28, 2, 30))


def marchand():
    t = Toile()
    haubans(t, [(11, 4), (21, 2)], 3, 28, 19)
    mat(t, 11, 4, 19); mat(t, 21, 2, 19)
    voile(t, 6, 5, 15, 11); voile(t, 6, 13, 15, 17)
    voile(t, 16, 3, 26, 10); voile(t, 16, 12, 26, 17)
    for v in ((6, 5, 15, 11), (6, 13, 15, 17), (16, 3, 26, 10), (16, 12, 26, 17)):
        coutures(t, *v)

    flamme(t, 11, 3)
    coque(t, 2, 29, 19, 26, chateau_arriere=3, bande=(220, 190, 110))
    bordages(t, 19, 26)
    poupe(t, 2, 19, 3)
    for x in (8, 14, 20):                                        # caisses sur le pont
        t.rect(x, 17, x + 2, 18, (170, 130, 70))
        t.px(x, 17, (204, 168, 106))
    t.rect(24, 17, 25, 18, (110, 70, 34)); t.px(24, 17, (150, 100, 52))   # un tonneau
    return t.finir(ombre=None, sillage=sillage(28, 1, 30))


def galion():
    t = Toile()
    haubans(t, [(8, 5), (16, 1), (24, 4)], 2, 29, 18)
    mat(t, 8, 5, 18); mat(t, 16, 1, 18); mat(t, 24, 4, 18)
    voile(t, 4, 6, 11, 11); voile(t, 4, 13, 11, 16)
    voile(t, 12, 2, 20, 8); voile(t, 12, 10, 20, 16)
    voile(t, 21, 5, 28, 10); voile(t, 21, 12, 28, 16)
    for v in ((4, 6, 11, 11), (4, 13, 11, 16), (12, 2, 20, 8), (12, 10, 20, 16), (21, 5, 28, 10), (21, 12, 28, 16)):
        coutures(t, *v)
    for x0 in (4, 12, 21):                                       # croix rouges
        t.ligne(x0 + 3, 11 if x0 != 12 else 9, x0 + 3, 16, (200, 40, 40))
    t.ligne(13, 12, 19, 12, (200, 40, 40))                       # la grande croix

    flamme(t, 8, 4); flamme(t, 24, 3)
    coque(t, 1, 30, 18, 27, chateau_arriere=5, chateau_avant=2, sabords=5, bande=(220, 190, 80))
    bordages(t, 18, 27)
    poupe(t, 1, 18, 5)
    figure_de_proue(t, 30, 18)
    return t.finir(ombre=None, sillage=sillage(29, 0, 31))


def corsaire():
    t = Toile()
    sombre = [(74, 72, 72), (54, 52, 52), (40, 38, 38)]
    haubans(t, [(12, 3), (21, 1)], 4, 28, 19)
    mat(t, 12, 3, 19); mat(t, 21, 1, 19)
    voile(t, 7, 4, 16, 10, sombre); voile(t, 7, 12, 16, 17, sombre)
    voile(t, 17, 2, 27, 9, sombre); voile(t, 17, 11, 27, 17, sombre)
    for v in ((7, 4, 16, 10), (7, 12, 16, 17), (17, 2, 27, 9), (17, 11, 27, 17)):
        coutures(t, *v)
    for x, y in ((9, 7), (13, 15), (24, 5), (19, 14)):           # des voiles rapiécées
        t.px(x, y, (104, 96, 84)); t.px(x + 1, y, (104, 96, 84))

    t.poly([(21, 0), (26, 0), (26, 2), (21, 2)], (20, 20, 20))   # pavillon noir
    t.px(23, 1, (240, 240, 240))
    coque(t, 3, 29, 19, 25, sabords=4, couleurs=[(72, 54, 40), (48, 34, 24), (104, 80, 60), (30, 20, 12)])
    bordages(t, 19, 25, [(72, 54, 40), (48, 34, 24), (104, 80, 60), (30, 20, 12)])
    return t.finir(ombre=None, sillage=sillage(27, 2, 30))


def fregate():
    t = Toile()
    haubans(t, [(8, 4), (16, 0), (24, 3)], 2, 29, 17)
    mat(t, 8, 4, 17); mat(t, 16, 0, 17); mat(t, 24, 3, 17)
    for x0, x1 in ((4, 12), (12, 20), (20, 28)):
        haut = 1 if x0 == 12 else 4
        voile(t, x0 + 1, haut + 1, x1 - 1, haut + 5)
        voile(t, x0, haut + 7, x1, haut + 12 if x0 != 12 else 15)
        coutures(t, x0 + 1, haut + 1, x1 - 1, haut + 5)
        coutures(t, x0, haut + 7, x1, haut + 12 if x0 != 12 else 15)

    flamme(t, 8, 3); flamme(t, 24, 2)
    sombre = [(70, 56, 46), (46, 34, 26), (110, 90, 70), (28, 18, 10)]
    coque(t, 1, 30, 18, 25, chateau_arriere=3, sabords=7, bande=(236, 226, 196), couleurs=sombre)
    bordages(t, 18, 25, sombre)
    poupe(t, 1, 18, 3)
    figure_de_proue(t, 30, 18)
    return t.finir(ombre=None, sillage=sillage(27, 0, 31))


def vaisseau():
    """Le VAISSEAU DE LIGNE du roi (guerre d'indépendance) : trois mâts, voiles hautes,
    coque noire à deux bandes jaunes percées de sabords, et une longue flamme rouge."""
    t = Toile()
    haubans(t, [(7, 3), (16, 0), (25, 2)], 1, 30, 16)
    mat(t, 7, 3, 16); mat(t, 16, 0, 16); mat(t, 25, 2, 16)
    for x0, x1, haut in ((3, 11, 3), (12, 21, 1), (21, 29, 2)):
        voile(t, x0 + 1, haut + 1, x1 - 1, haut + 4)
        voile(t, x0, haut + 6, x1, 14)
        coutures(t, x0 + 1, haut + 1, x1 - 1, haut + 4)
        coutures(t, x0, haut + 6, x1, 14)

    t.ligne(16, 0, 21, 0, (200, 30, 30)); t.ligne(16, 1, 19, 1, (200, 30, 30))   # flamme
    noir = [(40, 36, 34), (26, 22, 20), (70, 64, 58), (12, 8, 6)]
    coque(t, 0, 31, 16, 26, chateau_arriere=4, chateau_avant=2, couleurs=noir)
    for y in (18, 22):                                    # deux batteries de canons
        t.ligne(1, y, 29, y, (214, 176, 60))
        t.ligne(1, y + 1, 29, y + 1, (214, 176, 60))
        for x in range(4, 28, 3):
            t.rect(x, y, x + 1, y + 1, (20, 12, 6))
            t.px(x, y, (150, 40, 30))                     # le rouge de l'intérieur des sabords
    poupe(t, 0, 16, 4)
    figure_de_proue(t, 30, 16)
    return t.finir(ombre=None, sillage=sillage(28, 0, 31))


def chariot():
    """Un chariot bâché tiré par un cheval."""
    t = Toile()
    t.poly([(3, 9), (19, 9), (20, 19), (2, 19)], (238, 230, 206))       # bâche
    for x in (4, 9, 14, 19):
        t.ligne(x, 9, x - (1 if x < 11 else -1), 19, (200, 190, 164))
    t.ligne(3, 9, 19, 9, (250, 246, 232))
    t.rect(2, 19, 20, 22, BOIS[0]); t.ligne(2, 19, 20, 19, BOIS[2])
    for cx in (5, 17):                                                 # roues à rayons
        t.ellipse(cx - 4, 19, cx + 4, 27, (60, 38, 18))
        t.ellipse(cx - 3, 20, cx + 3, 26, (0, 0, 0, 0))
        t.d.ellipse((cx - 3, 20, cx + 3, 26), outline=(110, 72, 36, 255))
        t.ligne(cx - 3, 23, cx + 3, 23, (110, 72, 36)); t.ligne(cx, 20, cx, 26, (110, 72, 36))
    # Le cheval, devant.
    robe, ro = (134, 86, 46), (94, 60, 30)
    t.ellipse(20, 14, 29, 21, robe)
    t.poly([(26, 15), (29, 9), (31, 10), (31, 13), (29, 17)], robe)
    t.px(30, 11, (16, 10, 6))
    for x in (21, 23, 26, 28):
        t.ligne(x, 21, x, 26, ro); t.px(x, 27, (34, 24, 14))
    t.ligne(20, 18, 21, 18, (60, 40, 20))
    # Les détails (0.22.0) : la robe éclairée, la crinière et la queue, le collier et les
    # traits du harnais, le cocher sous la bâche, des cordes sur la bâche.
    t.ligne(21, 15, 26, 15, (168, 116, 70))                            # dos au soleil
    t.ligne(27, 13, 29, 9, (40, 26, 14)); t.px(26, 14, (40, 26, 14))   # crinière
    t.ligne(20, 16, 19, 21, (40, 26, 14))                              # queue
    t.ligne(26, 14, 28, 18, (150, 40, 30))                             # collier rouge
    t.ligne(20, 17, 26, 16, (64, 40, 20))                              # le trait
    t.px(31, 12, (64, 40, 20))                                         # la bride
    for x in (6, 16):
        t.px(x, 11, (150, 130, 100)); t.px(x, 15, (150, 130, 100))     # cordes de la bâche
    t.rect(16, 12, 18, 16, (70, 54, 40))                               # l'ouverture avant
    t.px(17, 13, (234, 186, 142)); t.rect(16, 14, 18, 16, (60, 80, 140))   # le cocher
    t.px(17, 12, (150, 110, 60))                                       # son chapeau
    for cx in (5, 17):
        t.px(cx, 23, (170, 120, 64))                                   # le moyeu
    return t.finir(ombre=(16, 28, 15, 2))


def convoi_tresor():
    """Le convoi de trésor : un chariot portant un grand coffre cerclé de fer, débordant d'or,
    tiré par une mule."""
    t = Toile()
    t.rect(3, 18, 21, 21, BOIS[0]); t.ligne(3, 18, 21, 18, BOIS[2])              # plateau
    t.rect(5, 9, 19, 17, (120, 70, 34))                                         # coffre
    t.rect(5, 9, 19, 10, (150, 92, 48))
    for x in (5, 12, 19):
        t.ligne(x, 9, x, 17, (90, 90, 100))                                     # cerclages
    t.rect(11, 12, 13, 14, (230, 190, 70))                                      # serrure
    for x, y in ((7, 8), (9, 7), (11, 8), (13, 7), (15, 8), (17, 7), (10, 6), (14, 6)):
        t.px(x, y, (250, 214, 80)); t.px(x + 1, y, (200, 150, 40))             # pièces d'or
    for cx in (6, 18):                                                          # roues
        t.ellipse(cx - 4, 19, cx + 4, 27, (60, 38, 18))
        t.d.ellipse((cx - 3, 20, cx + 3, 26), outline=(110, 72, 36, 255))
        t.ligne(cx - 3, 23, cx + 3, 23, (110, 72, 36)); t.ligne(cx, 20, cx, 26, (110, 72, 36))
    robe, ro = (120, 110, 100), (86, 78, 70)                                    # la mule
    t.ellipse(21, 14, 29, 21, robe)
    t.poly([(26, 15), (29, 9), (31, 10), (31, 13), (29, 17)], robe)
    t.ligne(28, 7, 28, 9, ro); t.ligne(30, 7, 30, 9, ro)                       # grandes oreilles
    t.px(30, 11, (16, 10, 6))
    for x in (22, 24, 26, 28):
        t.ligne(x, 21, x, 26, ro); t.px(x, 27, (34, 24, 14))
    t.ligne(20, 18, 21, 18, (60, 40, 20))
    return t.finir(ombre=(16, 28, 15, 2))


def canon():
    t = Toile()
    t.poly([(4, 21), (15, 13), (17, 15), (7, 24)], BOIS[0])               # affût
    t.ligne(4, 21, 15, 13, BOIS[2])
    t.ligne(7, 24, 17, 15, BOIS[1])
    t.poly([(11, 13), (27, 8), (28, 11), (12, 17)], (82, 84, 90))        # fût de bronze/fer
    t.ligne(11, 13, 27, 8, (150, 152, 160))
    t.ligne(12, 17, 28, 11, (48, 50, 56))
    t.rect(27, 8, 29, 11, (60, 62, 68))
    t.ellipse(8, 16, 18, 26, (70, 44, 20))                               # grande roue
    t.d.ellipse((10, 18, 16, 24), outline=(130, 88, 44, 255))
    t.ligne(9, 21, 17, 21, (130, 88, 44)); t.ligne(13, 17, 13, 25, (130, 88, 44))
    for x, y in ((21, 25), (23, 25), (22, 24)):                         # boulets
        t.px(x, y, (40, 40, 44))
    # Les détails (0.22.0) : les frettes et la bouche renforcée du fût, la lumière du
    # bronze, la roue cerclée de fer, le moyeu, l'écouvillon posé sur l'affût, un baril
    # de poudre.
    for k in (16, 21, 25):                                              # frettes
        y = 13 - (k - 11) * 5 // 16
        t.ligne(k, y - 1, k, y + 3, (110, 112, 120))
    t.ligne(14, 13, 24, 10, (196, 198, 206))                           # le reflet
    t.ellipse(8, 16, 18, 26, (70, 44, 20))
    t.d.ellipse((8, 16, 18, 26), outline=(90, 90, 98, 255))            # le cercle de fer
    t.d.ellipse((10, 18, 16, 24), outline=(130, 88, 44, 255))
    for x0, y0, x1, y1 in ((9, 21, 17, 21), (13, 17, 13, 25), (10, 18, 16, 24), (10, 24, 16, 18)):
        t.ligne(x0, y0, x1, y1, (130, 88, 44))
    t.rect(12, 20, 14, 22, (90, 90, 98)); t.px(12, 20, (150, 150, 160))   # le moyeu
    t.ligne(3, 19, 14, 11, (150, 110, 60))                             # l'écouvillon
    t.rect(2, 18, 3, 20, (60, 40, 30))
    t.rect(24, 19, 27, 23, (120, 76, 36)); t.ligne(24, 19, 27, 19, (160, 110, 60))   # baril
    t.ligne(24, 21, 27, 21, (70, 70, 76))
    return t.finir(ombre=(15, 27, 12, 2))


def unites():
    """unites.png, 6 par rangée. Les colonnes 1 à 5 de la 1re rangée ne servent plus
    (les personnages sont dans personnages.png) : on y met les colons de base."""
    perso = personnages()
    return [caravelle()] + perso[:5] + [canon(), marchand(), galion(), corsaire(), fregate(), chariot(),
                                         convoi_tresor(), vaisseau()]


# ====================================================================== guerrier amérindien

PEAU_IND, PEAU_IND_O, PEAU_IND_C = (184, 112, 70), (140, 80, 48), (212, 144, 96)
CHEVEUX_IND = (24, 20, 18)
GRIS, GRIS_C, BLANC = (170, 170, 170), (214, 214, 214), (250, 250, 250)


def _arme_a_pied(t, g, cx, arme):
    """Dans la main gauche : la lance (pointe de silex, fanion de plumes) ou un mousquet."""
    if arme:
        t.ligne(cx - 7, 5, cx - 7, 27, (110, 70, 34))           # le fût
        t.ligne(cx - 8, 20, cx - 8, 27, (140, 96, 52))          # la crosse, plus large
        t.ligne(cx - 7, 0, cx - 7, 5, (150, 152, 164))          # le canon
        t.px(cx - 7, 0, (220, 222, 232))
    else:
        t.ligne(cx - 7, 4, cx - 7, 28, (120, 80, 40))
        t.ligne(cx - 8, 9, cx - 8, 27, (150, 106, 60))
        t.poly([(cx - 9, 4), (cx - 7, -1), (cx - 5, 4)], (150, 150, 160))
        t.ligne(cx - 7, 0, cx - 7, 3, (210, 210, 220))
        g.ligne(cx - 6, 6, cx - 4, 9, GRIS_C); g.ligne(cx - 6, 7, cx - 4, 10, GRIS)


def _guerrier_a_pied(arme):
    t, g = Toile(), Toile()                   # base, teinte
    cx = 16
    peau, peau_o, peau_c = PEAU_IND, PEAU_IND_O, PEAU_IND_C
    cuir, cuir_o = (176, 136, 88), (130, 96, 58)
    # Jambes : jambières de cuir à franges (teintées) et mocassins.
    t.rect(cx - 3, 20, cx - 2, 26, cuir); t.rect(cx + 1, 20, cx + 2, 26, cuir_o)
    for y in (21, 23, 25):
        g.px(cx - 4, y, GRIS_C); g.px(cx + 3, y, GRIS)
    t.rect(cx - 4, 27, cx - 1, 28, (110, 76, 44)); t.rect(cx + 1, 27, cx + 3, 28, (90, 62, 36))
    # Le pagne (teinté), qui tombe entre les jambes.
    g.poly([(cx - 4, 17), (cx + 3, 17), (cx + 2, 23), (cx - 3, 23)], GRIS_C)
    g.ligne(cx - 4, 17, cx + 3, 17, GRIS)
    # Le torse nu, musclé : clair à gauche, ombré à droite ; un collier.
    t.poly([(cx - 4, 10), (cx + 3, 10), (cx + 3, 17), (cx - 4, 17)], peau)
    t.ligne(cx + 2, 11, cx + 3, 16, peau_o); t.ligne(cx - 4, 11, cx - 4, 15, peau_c)
    t.ligne(cx - 1, 12, cx - 1, 15, peau_o)
    for x in range(cx - 3, cx + 3):
        t.px(x, 11, (232, 220, 190) if x % 2 else (190, 60, 40))
    # Les bras : le gauche tient l'arme, le droit pend le long du corps.
    t.ligne(cx - 5, 11, cx - 6, 16, peau, 2)
    t.ligne(cx + 4, 11, cx + 5, 17, peau_o, 2)
    t.px(cx + 5, 18, peau_o)
    _arme_a_pied(t, g, cx, arme)
    # Le cou et la tête : longs cheveux noirs, une raie de peinture de guerre.
    t.rect(cx - 1, 9, cx + 1, 10, peau_o)
    t.rect(cx - 3, 3, cx + 2, 8, peau)
    t.ligne(cx + 2, 4, cx + 2, 8, peau_o)
    t.px(cx - 2, 5, (20, 14, 10)); t.px(cx + 1, 5, (20, 14, 10))
    t.ligne(cx - 2, 7, cx + 1, 7, (200, 40, 30))           # peinture de guerre
    t.rect(cx - 3, 2, cx + 2, 3, CHEVEUX_IND)
    t.ligne(cx - 4, 3, cx - 4, 11, CHEVEUX_IND); t.ligne(cx + 3, 3, cx + 3, 10, CHEVEUX_IND)
    # Le bandeau (teinté).
    g.ligne(cx - 4, 2, cx + 3, 2, GRIS)
    g.ligne(cx - 4, 1, cx + 3, 1, GRIS_C)
    # On descend tout le dessin de 2 pixels, pour laisser la place aux plumes au-dessus.
    for calque in (t, g):
        calque.im = Image.fromarray(np.roll(np.array(calque.im), 2, axis=0), "RGBA")
        calque.d = ImageDraw.Draw(calque.im)
    # Deux plumes dressées derrière la tête, blanches à pointe sombre (teintées).
    for x in (cx + 1, cx + 3):
        for j in range(4):
            g.px(x, 3 - j, BLANC if j < 3 else GRIS_C)
        t.px(x, 0, (30, 24, 20))
        g.px(x, 0, (0, 0, 0, 0))
    return t, g


def _guerrier_a_cheval(arme):
    """Le guerrier sur un cheval pie (blanc taché de brun), sans selle : une couverture
    aux couleurs de la tribu. Tourné vers la droite, comme nos cavaliers."""
    t, g = Toile(), Toile()
    robe, tache, crin = (228, 218, 200), (146, 92, 52), (60, 40, 24)
    ro = teinte(robe, 0.78)
    # Jambes (arrière plus sombres), sabots.
    for x, c in ((8, ro), (11, robe), (20, ro), (23, robe)):
        t.ligne(x, 22, x, 27, c, 2)
        t.rect(x, 28, x + 1, 28, (34, 24, 14))
    # Corps, encolure, tête.
    t.ellipse(6, 14, 25, 24, robe)
    t.ligne(7, 22, 24, 22, ro)
    t.poly([(21, 17), (25, 9), (28, 8), (31, 12), (30, 14), (27, 13), (25, 19)], robe)
    t.px(28, 10, (16, 10, 6)); t.px(30, 13, ro)
    # Les taches du cheval pie.
    t.ellipse(7, 16, 11, 21, tache); t.ellipse(19, 18, 23, 22, tache); t.ellipse(24, 9, 27, 12, tache)
    t.ligne(22, 12, 25, 8, crin, 2)                  # crinière
    t.ligne(6, 15, 3, 23, crin, 2)                   # queue
    # La couverture (teintée), bordée d'une frange.
    g.rect(10, 15, 18, 20, GRIS_C)
    g.ligne(10, 20, 18, 20, GRIS)
    # Le cavalier : jambe nue qui pend, torse, bras vers la crinière.
    t.ligne(15, 16, 16, 22, PEAU_IND_O, 2)
    t.rect(15, 23, 17, 24, (110, 76, 44))             # mocassin
    t.rect(12, 9, 17, 16, PEAU_IND)
    t.ligne(12, 9, 12, 15, PEAU_IND_C); t.ligne(17, 10, 17, 16, PEAU_IND_O)
    for x in range(13, 17):
        t.px(x, 10, (232, 220, 190) if x % 2 else (190, 60, 40))   # collier
    t.ligne(18, 11, 21, 14, PEAU_IND_O, 2)
    # La tête, les cheveux longs dans le dos, la peinture de guerre.
    t.rect(13, 4, 17, 8, PEAU_IND); t.ligne(17, 5, 17, 8, PEAU_IND_O)
    t.px(16, 6, (20, 14, 10))
    t.ligne(14, 7, 17, 7, (200, 40, 30))
    t.rect(13, 3, 17, 3, CHEVEUX_IND)
    t.ligne(12, 3, 12, 11, CHEVEUX_IND, 2)
    g.ligne(12, 2, 17, 2, GRIS_C)                     # bandeau
    for x in (13, 15):                                 # plumes
        for j in range(3):
            g.px(x, 1 - j + 1, BLANC if j < 2 else GRIS_C)
        t.px(x, 0, (30, 24, 20))
        g.px(x, 0, (0, 0, 0, 0))
    # L'arme, tenue droite dans la main gauche.
    if arme:
        t.ligne(10, 3, 10, 20, (110, 70, 34))
        t.ligne(9, 15, 9, 20, (140, 96, 52))
        t.ligne(10, 0, 10, 3, (150, 152, 164))
    else:
        t.ligne(10, 4, 10, 24, (120, 80, 40))
        t.poly([(8, 4), (10, 0), (12, 4)], (150, 150, 160))
        g.ligne(9, 6, 7, 9, GRIS_C); g.ligne(9, 7, 7, 10, GRIS)
    return t, g


def _assembler(t, g, ombre):
    """La base (avec un contour autour de TOUT le dessin, teinte comprise) au-dessus,
    la teinte en dessous."""
    base = t.finir(ombre=ombre)
    a, b = np.array(base), np.array(g.im)
    plein = (a[:, :, 3] == 255) | (b[:, :, 3] == 255)
    bord = np.zeros_like(plein)
    bord[1:, :] |= plein[:-1, :]; bord[:-1, :] |= plein[1:, :]
    bord[:, 1:] |= plein[:, :-1]; bord[:, :-1] |= plein[:, 1:]
    a[bord & ~plein] = CONTOUR
    a[b[:, :, 3] == 255] = 0                               # sous la teinte, la base est vide
    out = Image.new("RGBA", (T, 2 * T), (0, 0, 0, 0))
    out.paste(Image.fromarray(a, "RGBA"), (0, 0))
    out.paste(g.im, (0, T))
    return out


def guerrier():
    """Le guerrier amérindien (le « brave »). Chaque COLONNE est une variante, en deux
    calques de 32 × 32 : en haut la base (peau cuivrée, cheveux, arme, cheval), en bas la
    TEINTE, en gris, que le jeu multiplie par la couleur de la tribu (plumes, bandeau,
    pagne, franges, couverture du cheval).
      colonne 0 = à pied, lance · 1 = à pied, mousquet (armé)
      colonne 2 = à cheval, lance (monté) · 3 = à cheval, mousquet (armé et monté)"""
    out = Image.new("RGBA", (4 * T, 2 * T), (0, 0, 0, 0))
    for i, (arme, monte) in enumerate([(False, False), (True, False), (False, True), (True, True)]):
        if monte:
            im = _assembler(*_guerrier_a_cheval(arme), ombre=(16, 29, 12, 2))
        else:
            im = _assembler(*_guerrier_a_pied(arme), ombre=(16, 30, 9, 2))
        out.paste(im, (i * T, 0))
    return out


def planche(images, colonnes):
    lignes = (len(images) + colonnes - 1) // colonnes
    out = Image.new("RGBA", (colonnes * T, lignes * T), (0, 0, 0, 0))
    for i, im in enumerate(images):
        out.paste(im, ((i % colonnes) * T, (i // colonnes) * T))
    return out


def generer():
    os.makedirs(OUT, exist_ok=True)
    planche(personnages(), 5).save(f"{OUT}/personnages.png")
    planche(unites(), 6).save(f"{OUT}/unites.png")
    guerrier().save(f"{OUT}/guerrier.png")


if __name__ == "__main__":
    generer()
    print("ok")
