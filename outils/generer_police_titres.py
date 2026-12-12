"""Fabrique la police des TITRES : assets/police/colonia_titres.ttf

Une police à empattements en pixels, assortie au logo COLONIA (qui est dessiné avec
Liberation Serif Bold). Plutôt que de dessiner chaque lettre à la main comme dans
generer_police.py, on « pixellise » Liberation Serif Bold à 16 pixels, sans
anticrénelage (chaque pixel est allumé ou éteint), puis chaque pixel allumé devient un
petit carré dans le fichier TrueType, exactement comme pour la police de base.

Chaque lettre est rendue SEULE, puis posée avec 1 pixel d'écart : l'espacement est
régulier (quand on rend une phrase entière d'un coup, certaines lettres se collent).

Dans Godot, la police est nette si sa taille est un multiple de LIGNE (affiché à la fin
du script) : LIGNE = ×1, 2 × LIGNE = ×2…

Lancer :  python3 outils/generer_police_titres.py   (nécessite Pillow et fontTools)
"""
import os

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from PIL import Image, ImageDraw, ImageFont

SOURCE = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
TAILLE = 16            # taille de rendu en pixels
PIXEL = 100            # unités de police par pixel
ESPACE = 1             # pixel vide entre deux lettres
CARACTERES = ("".join(chr(c) for c in range(33, 127))
              + "àâäéèêëîïôöùûüÿçñœæÀÂÄÉÈÊËÎÏÔÖÙÛÜŸÇÑŒÆ«»—–’·°")


def contour(pen, x, y):
    """Un carré d'un pixel ; (x, y) = coin bas-gauche, en pixels (y vers le haut)."""
    x0, y0, x1, y1 = x * PIXEL, y * PIXEL, (x + 1) * PIXEL, (y + 1) * PIXEL
    pen.moveTo((x0, y0))
    pen.lineTo((x0, y1))
    pen.lineTo((x1, y1))
    pen.lineTo((x1, y0))
    pen.closePath()


def construire(sortie):
    police = ImageFont.truetype(SOURCE, TAILLE)
    montee, descente = police.getmetrics()         # pixels au-dessus / au-dessous de la ligne de base
    ligne = montee + descente
    noms, cmap, glyphes, avances = [".notdef"], {}, {}, {}
    pen = TTGlyphPen(None)
    glyphes[".notdef"] = pen.glyph()
    avances[".notdef"] = (6 * PIXEL, 0)
    noms.append("space")
    cmap[32] = "space"
    glyphes["space"] = TTGlyphPen(None).glyph()
    avances["space"] = (4 * PIXEL, 0)
    for car in CARACTERES:
        im = Image.new("1", (TAILLE * 3, ligne + 4), 0)
        d = ImageDraw.Draw(im)
        d.fontmode = "1"                            # pas d'anticrénelage
        d.text((TAILLE, 2), car, font=police, fill=1)
        boite = im.getbbox()
        if boite is None:
            continue
        pen = TTGlyphPen(None)
        gauche = boite[0]
        for y in range(boite[1], boite[3]):
            for x in range(boite[0], boite[2]):
                if im.getpixel((x, y)):
                    # La ligne de base est à y = 2 + montee dans l'image.
                    contour(pen, x - gauche, (2 + montee) - y - 1)
        nom = "uni%04X" % ord(car)
        noms.append(nom)
        cmap[ord(car)] = nom
        glyphes[nom] = pen.glyph()
        avances[nom] = ((boite[2] - boite[0] + ESPACE) * PIXEL, 0)

    fb = FontBuilder(ligne * PIXEL, isTTF=True)
    fb.setupGlyphOrder(noms)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphes)
    fb.setupHorizontalMetrics(avances)
    fb.setupHorizontalHeader(ascent=montee * PIXEL, descent=-descente * PIXEL)
    fb.setupNameTable({"familyName": "Colonia Titres", "styleName": "Regular",
                       "copyright": "Pixellisée d'après Liberation Serif (licence SIL OFL)"})
    fb.setupOS2(sTypoAscender=montee * PIXEL, sTypoDescender=-descente * PIXEL, sTypoLineGap=0,
                usWinAscent=montee * PIXEL, usWinDescent=descente * PIXEL)
    fb.setupPost()
    fb.save(sortie)
    print("Police écrite :", sortie, "(%d caractères), LIGNE = %d" % (len(cmap), ligne))


if __name__ == "__main__":
    ICI = os.path.dirname(os.path.abspath(__file__))
    construire(os.path.join(ICI, "..", "assets", "police", "colonia_titres.ttf"))
