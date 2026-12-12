"""L'ICÔNE du jeu : un galion toutes voiles dehors dans un médaillon bleu nuit cerclé d'or
(les couleurs du logo COLONIA). Dessinée en 32 × 32 pixels, puis agrandie sans flou.

  icon.png  (256 × 256)        : l'icône du projet Godot et de la fenêtre du jeu ;
  icon.ico  (16, 32, 48, 256)  : pour l'exécutable Windows ;
  assets/interface/icone_64.png : une petite version (lanceur Linux, fichier .desktop).

Lancer :  python3 outils/generer_icone.py      (nécessite numpy et pillow)
"""
import os
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.join(ICI, "..")

N = 32
NUIT, NUIT_C = (14, 24, 64), (30, 46, 104)
OR, OR_F, BRUN = (232, 184, 72), (170, 120, 40), (36, 22, 10)
VOILE, VOILE_O = (246, 232, 200), (206, 186, 150)
COQUE, COQUE_C = (110, 64, 32), (150, 96, 50)
MER, MER_C = (40, 76, 150), (90, 130, 200)
ROUGE = (200, 40, 36)


def icone() -> Image.Image:
    a = np.zeros((N, N, 4), np.uint8)
    yy, xx = np.mgrid[0:N, 0:N]
    d = np.hypot(xx - 15.5, yy - 15.5)
    # Le médaillon : ciel bleu nuit (plus clair en haut), la mer en bas, cercle d'or.
    a[d <= 15.5] = (*BRUN, 255)
    a[d <= 14.6] = (*OR, 255)
    a[(d <= 14.6) & (d > 13.6) & (yy > 16)] = (*OR_F, 255)
    interieur = d <= 13.4
    a[interieur & (yy < 12)] = (*NUIT_C, 255)
    a[interieur & (yy >= 12)] = (*NUIT, 255)
    a[interieur & (yy >= 22)] = (*MER, 255)
    for x in range(4, 28, 3):                       # reflets sur la mer
        if interieur[24, x]:
            a[24, x] = (*MER_C, 255)
        if interieur[26, x + 1]:
            a[26, x + 1] = (*MER_C, 255)
    a[6, 22] = a[9, 8] = a[5, 12] = (*VOILE, 255)   # trois étoiles

    def px(x, y, c):
        if interieur[y, x]:
            a[y, x] = (*c, 255)

    def rect(x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px(x, y, c)
    # Les trois mâts et leurs voiles gonflées.
    for x, haut in ((9, 9), (16, 5), (23, 9)):
        rect(x, haut, x, 21, BRUN)
    # Deux voiles par mât, séparées par une vergue (on voit le mât entre elles), et un
    # pixel de ciel entre les mâts.
    for x0, y0, x1, y1 in ((7, 10, 11, 13), (6, 15, 12, 19), (14, 6, 18, 10), (13, 12, 19, 18),
            (21, 10, 25, 13), (20, 15, 26, 19)):
        rect(x0, y0, x1, y1, VOILE)
        rect(x1, y0, x1, y1, VOILE_O)
        rect(x0, y1, x1, y1, VOILE_O)
    # La croix rouge sur la grand-voile, et la flamme en tête de mât.
    rect(16, 13, 16, 17, ROUGE); rect(14, 15, 18, 15, ROUGE)
    rect(17, 4, 19, 4, ROUGE)
    # La coque, avec sa ligne de sabords dorée.
    rect(6, 21, 26, 23, COQUE)
    rect(6, 21, 26, 21, COQUE_C)
    rect(8, 24, 24, 24, COQUE)
    for x in range(8, 25, 3):
        px(x, 22, OR)
    rect(23, 19, 26, 20, COQUE)                     # le château arrière
    return Image.fromarray(a, "RGBA")


def generer():
    petite = icone()
    grande = petite.resize((256, 256), Image.NEAREST)
    grande.save(os.path.join(RACINE, "icon.png"))
    petite.resize((64, 64), Image.NEAREST).save(os.path.join(RACINE, "assets", "interface", "icone_64.png"))
    # Un .ico contient plusieurs tailles : Windows choisit la bonne selon l'affichage.
    grande.save(os.path.join(RACINE, "icon.ico"), sizes=[(16, 16), (32, 32), (48, 48), (256, 256)])


if __name__ == "__main__":
    generer()
    print("ok")
