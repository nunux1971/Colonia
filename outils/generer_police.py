"""Fabrique la police pixel du jeu : assets/police/nouveau_monde.ttf

Chaque lettre est dessinée ci-dessous en « art ASCII » (# = pixel allumé). Le script
transforme chaque pixel en un petit carré dans un fichier TrueType : Godot l'affiche
ensuite parfaitement net si la taille est un multiple de 9 (9 = ×1, 18 = ×2, 27 = ×3),
avec l'anticrénelage désactivé (voir scripts/theme_jeu.gd).

Grille : 9 lignes par lettre.
  lignes 0 à 6 : la hauteur des majuscules (la ligne 6 repose sur la ligne de base) ;
  lignes 7 et 8 : les jambages (g, p, q, y, j, ç) ;
  les minuscules occupent les lignes 2 à 6 ; leurs accents la ligne 0.
  Les accents des majuscules sont ajoutés au-dessus (lignes -2 et -1).

Lancer :  python3 outils/generer_police.py   (nécessite fontTools)
"""
import os

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

PIXEL = 100            # unités de police par pixel
EM = 9 * PIXEL         # 1 em = 9 pixels : taille 18 dans Godot → pixels de 2 × 2
ASCENT = 9 * PIXEL     # 7 lignes de majuscules + 2 pour leurs accents
DESCENT = 2 * PIXEL
ESPACE = 1             # pixel vide entre deux lettres

# ------------------------------------------------------------------ les dessins
# Chaque lettre : 9 lignes ; toutes les lignes d'une lettre ont la même largeur.
G = {}


def lettre(car, *lignes):
    assert len(lignes) == 9, car
    largeur = max(len(l) for l in lignes)
    G[car] = [l.ljust(largeur, ".") for l in lignes]



# --- majuscules
lettre("A", ".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#", ".....", ".....")
lettre("B", "####.", "#...#", "#...#", "####.", "#...#", "#...#", "####.", ".....", ".....")
lettre("C", ".###.", "#...#", "#....", "#....", "#....", "#...#", ".###.", ".....", ".....")
lettre("D", "####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####.", ".....", ".....")
lettre("E", "#####", "#....", "#....", "####.", "#....", "#....", "#####", ".....", ".....")
lettre("F", "#####", "#....", "#....", "####.", "#....", "#....", "#....", ".....", ".....")
lettre("G", ".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###.", ".....", ".....")
lettre("H", "#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#", ".....", ".....")
lettre("I", "###", ".#.", ".#.", ".#.", ".#.", ".#.", "###", "...", "...")
lettre("J", "..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##..", ".....", ".....")
lettre("K", "#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#", ".....", ".....")
lettre("L", "#....", "#....", "#....", "#....", "#....", "#....", "#####", ".....", ".....")
lettre("M", "#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#", ".....", ".....")
lettre("N", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#", ".....", ".....")
lettre("O", ".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###.", ".....", ".....")
lettre("P", "####.", "#...#", "#...#", "####.", "#....", "#....", "#....", ".....", ".....")
lettre("Q", ".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#", ".....", ".....")
lettre("R", "####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#", ".....", ".....")
lettre("S", ".####", "#....", "#....", ".###.", "....#", "....#", "####.", ".....", ".....")
lettre("T", "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#..", ".....", ".....")
lettre("U", "#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###.", ".....", ".....")
lettre("V", "#...#", "#...#", "#...#", "#...#", ".#.#.", ".#.#.", "..#..", ".....", ".....")
lettre("W", "#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#", ".....", ".....")
lettre("X", "#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#", ".....", ".....")
lettre("Y", "#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#..", ".....", ".....")
lettre("Z", "#####", "....#", "...#.", "..#..", ".#...", "#....", "#####", ".....", ".....")
lettre("Œ", ".####", "#.#..", "#.#..", "#.###", "#.#..", "#.#..", ".####", ".....", ".....")
lettre("Æ", ".####", "#.#..", "#.#..", "#####", "#.#..", "#.#..", "#.###", ".....", ".....")

# --- minuscules
lettre("a", "....", "....", ".###", "...#", ".###", "#..#", ".###", "....", "....")
lettre("b", "#...", "#...", "###.", "#..#", "#..#", "#..#", "###.", "....", "....")
lettre("c", "....", "....", ".###", "#...", "#...", "#...", ".###", "....", "....")
lettre("d", "...#", "...#", ".###", "#..#", "#..#", "#..#", ".###", "....", "....")
lettre("e", "....", "....", ".##.", "#..#", "####", "#...", ".###", "....", "....")
lettre("f", "..#", ".#.", "###", ".#.", ".#.", ".#.", ".#.", "...", "...")
lettre("g", "....", "....", ".###", "#..#", "#..#", "#..#", ".###", "...#", "###.")
lettre("h", "#...", "#...", "###.", "#..#", "#..#", "#..#", "#..#", "....", "....")
lettre("i", ".", "#", ".", "#", "#", "#", "#", ".", ".")
lettre("j", "..", ".#", "..", ".#", ".#", ".#", ".#", ".#", "#.")
lettre("k", "#...", "#...", "#..#", "#.#.", "##..", "#.#.", "#..#", "....", "....")
lettre("l", "#.", "#.", "#.", "#.", "#.", "#.", ".#", "..", "..")
lettre("m", ".....", ".....", "####.", "#.#.#", "#.#.#", "#.#.#", "#.#.#", ".....", ".....")
lettre("n", "....", "....", "###.", "#..#", "#..#", "#..#", "#..#", "....", "....")
lettre("o", "....", "....", ".##.", "#..#", "#..#", "#..#", ".##.", "....", "....")
lettre("p", "....", "....", "###.", "#..#", "#..#", "#..#", "###.", "#...", "#...")
lettre("q", "....", "....", ".###", "#..#", "#..#", "#..#", ".###", "...#", "...#")
lettre("r", "...", "...", "#.#", "##.", "#..", "#..", "#..", "...", "...")
lettre("s", "....", "....", ".###", "#...", ".##.", "...#", "###.", "....", "....")
lettre("t", ".#.", ".#.", "###", ".#.", ".#.", ".#.", "..#", "...", "...")
lettre("u", "....", "....", "#..#", "#..#", "#..#", "#..#", ".###", "....", "....")
lettre("v", "...", "...", "#.#", "#.#", "#.#", "#.#", ".#.", "...", "...")
lettre("w", ".....", ".....", "#...#", "#...#", "#.#.#", "#.#.#", ".#.#.", ".....", ".....")
lettre("x", "...", "...", "#.#", "#.#", ".#.", "#.#", "#.#", "...", "...")
lettre("y", "....", "....", "#..#", "#..#", "#..#", "#..#", ".###", "...#", "###.")
lettre("z", "....", "....", "####", "...#", ".##.", "#...", "####", "....", "....")
lettre("œ", "......", "......", ".##.#.", "#..#.#", "#..###", "#..#..", ".##.##", "......", "......")
lettre("æ", "......", "......", ".##.#.", "...#.#", ".#####", "#..#..", ".##.##", "......", "......")

# --- chiffres
lettre("0", ".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###.", ".....", ".....")
lettre("1", ".#.", "##.", ".#.", ".#.", ".#.", ".#.", "###", "...", "...")
lettre("2", ".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####", ".....", ".....")
lettre("3", ".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###.", ".....", ".....")
lettre("4", "...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#.", ".....", ".....")
lettre("5", "#####", "#....", "####.", "....#", "....#", "#...#", ".###.", ".....", ".....")
lettre("6", "..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###.", ".....", ".....")
lettre("7", "#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#...", ".....", ".....")
lettre("8", ".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###.", ".....", ".....")
lettre("9", ".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##..", ".....", ".....")

# --- ponctuation et signes
lettre(" ", "...", "...", "...", "...", "...", "...", "...", "...", "...")
lettre(".", ".", ".", ".", ".", ".", ".", "#", ".", ".")
lettre(",", "..", "..", "..", "..", "..", "..", ".#", "#.", "..")
lettre(":", ".", ".", "#", ".", ".", ".", "#", ".", ".")
lettre(";", "..", "..", ".#", "..", "..", "..", ".#", "#.", "..")
lettre("!", "#", "#", "#", "#", "#", ".", "#", ".", ".")
lettre("?", ".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#..", ".....", ".....")
lettre("'", "#", "#", ".", ".", ".", ".", ".", ".", ".")
lettre("’", ".#", "#.", "..", "..", "..", "..", "..", "..", "..")
lettre("‘", "#.", ".#", "..", "..", "..", "..", "..", "..", "..")
lettre('"', "#.#", "#.#", "...", "...", "...", "...", "...", "...", "...")
lettre("“", ".#.#", "#.#.", "....", "....", "....", "....", "....", "....", "....")
lettre("”", ".#.#", "#.#.", "....", "....", "....", "....", "....", "....", "....")
lettre("(", ".#", "#.", "#.", "#.", "#.", "#.", "#.", ".#", "..")
lettre(")", "#.", ".#", ".#", ".#", ".#", ".#", ".#", "#.", "..")
lettre("[", "##", "#.", "#.", "#.", "#.", "#.", "#.", "##", "..")
lettre("]", "##", ".#", ".#", ".#", ".#", ".#", ".#", "##", "..")
lettre("{", "..#", ".#.", ".#.", "#..", ".#.", ".#.", "..#", "...", "...")
lettre("}", "#..", ".#.", ".#.", "..#", ".#.", ".#.", "#..", "...", "...")
lettre("-", "...", "...", "...", "###", "...", "...", "...", "...", "...")
lettre("–", "....", "....", "....", "####", "....", "....", "....", "....", "....")
lettre("—", "......", "......", "......", "######", "......", "......", "......", "......", "......")
lettre("_", "....", "....", "....", "....", "....", "....", "....", "####", "....")
lettre("+", ".....", ".....", "..#..", "..#..", "#####", "..#..", "..#..", ".....", ".....")
lettre("=", "....", "....", "....", "####", "....", "####", "....", "....", "....")
lettre("*", ".....", "#.#.#", ".###.", "#####", ".###.", "#.#.#", ".....", ".....", ".....")
lettre("/", "....#", "....#", "...#.", "..#..", ".#...", "#....", "#....", ".....", ".....")
lettre("\\", "#....", "#....", ".#...", "..#..", "...#.", "....#", "....#", ".....", ".....")
lettre("|", "#", "#", "#", "#", "#", "#", "#", "#", ".")
lettre("<", "...", "...", "..#", ".#.", "#..", ".#.", "..#", "...", "...")
lettre(">", "...", "...", "#..", ".#.", "..#", ".#.", "#..", "...", "...")
lettre("«", ".....", ".....", "..#.#", ".#.#.", "#.#..", ".#.#.", "..#.#", ".....", ".....")
lettre("»", ".....", ".....", "#.#..", ".#.#.", "..#.#", ".#.#.", "#.#..", ".....", ".....")
lettre("%", "##..#", "##..#", "...#.", "..#..", ".#...", "#..##", "#..##", ".....", ".....")
lettre("#", ".#.#.", ".#.#.", "#####", ".#.#.", "#####", ".#.#.", ".#.#.", ".....", ".....")
lettre("&", ".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#", ".....", ".....")
lettre("@", ".###.", "#...#", "#.###", "#.#.#", "#.###", "#....", ".####", ".....", ".....")
lettre("$", "..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#..", ".....", ".....")
lettre("€", "..###", ".#...", "####.", ".#...", "####.", ".#...", "..###", ".....", ".....")
lettre("^", ".#.", "#.#", "...", "...", "...", "...", "...", "...", "...")
lettre("`", "#.", ".#", "..", "..", "..", "..", "..", "..", "..")
lettre("~", "....", "....", "....", ".#.#", "#.#.", "....", "....", "....", "....")
lettre("·", ".", ".", ".", ".", "#", ".", ".", ".", ".")
lettre("…", ".....", ".....", ".....", ".....", ".....", ".....", "#.#.#", ".....", ".....")
lettre("×", "...", "...", "...", "#.#", ".#.", "#.#", "...", "...", "...")
lettre("°", "###", "#.#", "###", "...", "...", "...", "...", "...", "...")
lettre("→", "......", "......", "...#..", "....#.", "######", "....#.", "...#..", "......", "......")
lettre("←", "......", "......", "..#...", ".#....", "######", ".#....", "..#...", "......", "......")
lettre("↑", "..#..", ".###.", "#.#.#", "..#..", "..#..", "..#..", "..#..", ".....", ".....")
lettre("↓", "..#..", "..#..", "..#..", "..#..", "#.#.#", ".###.", "..#..", ".....", ".....")
lettre("✓", ".....", "....#", "....#", "...#.", "#.#..", ".#...", ".....", ".....", ".....")
lettre(" ", "...", "...", "...", "...", "...", "...", "...", "...", "...")      # espace insécable
lettre(" ", "..", "..", "..", "..", "..", "..", "..", "..", "..")              # espace fine

# ------------------------------------------------------------------ lettres accentuées
# Accents : dessinés sur 2 lignes (la 2e est souvent vide), centrés sur la lettre.
ACCENTS = {
    "aigu": ["..#", ".#."],
    "grave": ["#..", ".#."],
    "circ": [".#.", "#.#"],
    "trema": ["#.#", "..."],
    "rond": [".#.", "#.#"],
}


def accentuer(base, accent, car):
    """Ajoute un accent à une lettre de base. Pour une minuscule, l'accent prend les lignes
    0 et 1 (au-dessus de la lettre) ; pour une majuscule, il est posé au-dessus (lignes -2, -1)."""
    corps = list(G[base])
    motif = ACCENTS[accent]
    w = len(motif[0])
    if len(corps[0]) < w:                   # lettre étroite (i, I) : on l'élargit
        manque = w - len(corps[0])
        corps = ["." * (manque // 2) + l + "." * (manque - manque // 2) for l in corps]
    largeur = len(corps[0])
    x0 = (largeur - w + 1) // 2
    accent_lignes = ["." * x0 + m + "." * (largeur - w - x0) for m in motif]
    if base.islower():
        corps[0], corps[1] = accent_lignes     # (le point du i disparaît : remplacé)
        G[car] = corps
    else:
        G[car] = ("haut", accent_lignes, corps)


for base, accent, car in [
    ("a", "grave", "à"), ("a", "circ", "â"), ("a", "trema", "ä"), ("a", "aigu", "á"),
    ("e", "aigu", "é"), ("e", "grave", "è"), ("e", "circ", "ê"), ("e", "trema", "ë"),
    ("i", "circ", "î"), ("i", "trema", "ï"), ("i", "aigu", "í"),
    ("o", "circ", "ô"), ("o", "trema", "ö"), ("o", "aigu", "ó"),
    ("u", "grave", "ù"), ("u", "circ", "û"), ("u", "trema", "ü"), ("u", "aigu", "ú"),
    ("y", "trema", "ÿ"), ("n", "circ", "ñ"),
    ("A", "grave", "À"), ("A", "circ", "Â"), ("A", "trema", "Ä"), ("A", "aigu", "Á"),
    ("E", "aigu", "É"), ("E", "grave", "È"), ("E", "circ", "Ê"), ("E", "trema", "Ë"),
    ("I", "circ", "Î"), ("I", "trema", "Ï"), ("O", "circ", "Ô"), ("O", "trema", "Ö"),
    ("U", "grave", "Ù"), ("U", "circ", "Û"), ("U", "trema", "Ü"), ("Y", "trema", "Ÿ"),
]:
    accentuer(base, accent, car)
# Le tilde de ñ
G["ñ"][0] = ".#.#"[:len(G["ñ"][0])].ljust(len(G["ñ"][0]), ".")
G["ñ"][1] = "#.#."[:len(G["ñ"][1])].ljust(len(G["ñ"][1]), ".")

# Cédilles : une petite virgule sous la lettre.
for base, car in [("c", "ç"), ("C", "Ç")]:
    d = list(G[base])
    largeur = len(d[0])
    x = largeur // 2
    d[7] = "".join("#" if i == x else "." for i in range(largeur))
    d[8] = "".join("#" if i == x - 1 else "." for i in range(largeur))
    G[car] = d


# ------------------------------------------------------------------ construction du TTF

def contour(pen, x, y):
    """Un carré d'un pixel ; (x, y) = coin bas-gauche en pixels (y vers le haut).
    Sens des aiguilles d'une montre : c'est le sens des contours « pleins » en TrueType."""
    x0, y0, x1, y1 = x * PIXEL, y * PIXEL, (x + 1) * PIXEL, (y + 1) * PIXEL
    pen.moveTo((x0, y0))
    pen.lineTo((x0, y1))
    pen.lineTo((x1, y1))
    pen.lineTo((x1, y0))
    pen.closePath()


def glyphe(dessin):
    """Construit le glyphe ; renvoie (glyphe, largeur d'avance)."""
    pen = TTGlyphPen(None)
    if isinstance(dessin, tuple):          # majuscule accentuée : accent au-dessus
        _, accent, corps = dessin
        rangees = [(r - 2, l) for r, l in enumerate(accent)] + list(enumerate(corps))
    else:
        corps = dessin
        rangees = list(enumerate(corps))
    largeur = len(corps[0])
    vide = True
    for r, ligne in rangees:
        for x, ch in enumerate(ligne):
            if ch == "#":
                # ligne 6 = juste au-dessus de la ligne de base → y = 0 ; ligne 0 → y = 6
                contour(pen, x, 6 - r)
                vide = False
    g = pen.glyph()
    return g, (largeur + ESPACE) * PIXEL


def construire(sortie):
    noms = [".notdef"]
    cmap = {}
    glyphes = {}
    avances = {}
    # .notdef : un rectangle creux
    pen = TTGlyphPen(None)
    for y in range(7):
        for x in range(4):
            if x in (0, 3) or y in (0, 6):
                contour(pen, x, y)
    glyphes[".notdef"] = pen.glyph()
    avances[".notdef"] = (5 * PIXEL, 0)
    for car, dessin in sorted(G.items()):
        nom = "uni%04X" % ord(car)
        noms.append(nom)
        cmap[ord(car)] = nom
        g, avance = glyphe(dessin)
        glyphes[nom] = g
        avances[nom] = (avance, 0)

    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(noms)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphes)
    fb.setupHorizontalMetrics(avances)
    fb.setupHorizontalHeader(ascent=ASCENT, descent=-DESCENT)
    fb.setupNameTable({"familyName": "Nouveau Monde Pixel", "styleName": "Regular",
                       "copyright": "Police libre du projet Nouveau Monde"})
    fb.setupOS2(sTypoAscender=ASCENT, sTypoDescender=-DESCENT, sTypoLineGap=0,
                usWinAscent=ASCENT, usWinDescent=DESCENT, sxHeight=5 * PIXEL, sCapHeight=7 * PIXEL)
    fb.setupPost()
    fb.save(sortie)
    print("Police écrite :", sortie, "(%d caractères)" % len(cmap))


if __name__ == "__main__":
    ICI = os.path.dirname(os.path.abspath(__file__))
    dossier = os.path.join(ICI, "..", "assets", "police")
    os.makedirs(dossier, exist_ok=True)
    construire(os.path.join(dossier, "nouveau_monde.ttf"))
