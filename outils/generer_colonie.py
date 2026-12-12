"""Les DÉCORS de l'écran de colonie, dans l'esprit de l'original :

  assets/interface/sol_ville.png  : le sol de sable clair où sont posés les bâtiments
                                    (motif de 128 × 128 qui se répète sans couture) ;
  assets/interface/sol_ville_rues.png : le sol entier de la ville (1010 × 630), avec ses
                                    rues de terre, ses arbres et ses buissons ;
  assets/interface/paysage.png    : un ciel bleu nuageux au-dessus d'une prairie
                                    (fond du cadre « aux portes » et du récapitulatif) ;
  assets/interface/paysage_mer.png: le même ciel au-dessus de la mer (fond du port).

Lancer :  python3 outils/generer_colonie.py      (nécessite numpy et pillow)
Tout est dessiné en petits pixels (×2) pour aller avec le reste de l'interface.
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "interface")
rng = np.random.default_rng(1699)

# La matrice de Bayer 4 × 4 : un tramage régulier, comme sur les vieux écrans 256 couleurs.
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def bruit_periodique(taille, echelle, graine):
    """Un bruit doux qui se répète sans couture (somme de sinusoïdes de période « taille »)."""
    r = np.random.default_rng(graine)
    y, x = np.mgrid[0:taille, 0:taille] / taille * 2 * np.pi
    b = np.zeros((taille, taille))
    for k in range(1, echelle + 1):
        for _ in range(3):
            fx, fy = r.integers(-k, k + 1, 2)
            b += np.sin(fx * x + fy * y + r.uniform(0, 2 * np.pi)) / k
    b -= b.min()
    return b / b.max()


def tramer(valeur, couleurs):
    """valeur (0..1) → une des couleurs de la palette, avec un tramage de Bayer entre deux."""
    h, w = valeur.shape
    n = len(couleurs) - 1
    seuil = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    indice = np.clip(np.floor(valeur * n + seuil - 0.5).astype(int), 0, n)
    pal = np.array(couleurs, dtype=np.uint8)
    return pal[indice]


def doubler(a):
    return np.repeat(np.repeat(a, 2, axis=0), 2, axis=1)


def sol_ville():
    t = 64                                     # 64 × 64, doublé en 128 × 128
    b = bruit_periodique(t, 4, 7) * 0.8 + rng.random((t, t)) * 0.2
    sable = [(214, 190, 140), (226, 204, 156), (236, 218, 174), (244, 230, 192)]
    a = tramer(b, sable)
    # Quelques cailloux et touffes d'herbe sèche.
    for _ in range(10):
        x, y = rng.integers(0, t, 2)
        a[y, x] = (176, 150, 108)
        a[y, (x + 1) % t] = (200, 176, 128)
    for _ in range(6):
        x, y = rng.integers(0, t, 2)
        for dx, dy in ((0, 0), (-1, -1), (1, -1), (0, -1)):
            a[(y + dy) % t, (x + dx) % t] = (150, 152, 86)
    Image.fromarray(doubler(a), "RGB").save(f"{OUT}/sol_ville.png")


def ciel(w, h, horizon):
    """Un ciel en dégradé (plus clair vers l'horizon) avec des nuages tramés."""
    y = np.linspace(0, 1, horizon)[:, None] * np.ones((1, w))
    bleus = [(92, 132, 206), (110, 150, 218), (132, 170, 228), (156, 190, 236), (184, 210, 242)]
    a = tramer(y, bleus)
    # Des nuages : des bandes horizontales étirées de bruit, seuillées.
    yy, xx = np.mgrid[0:horizon, 0:w]
    nuages = np.zeros((horizon, w))
    for _ in range(5):
        cx, cy = rng.uniform(0, w), rng.uniform(4, horizon * 0.7)
        rx, ry = rng.uniform(40, 110), rng.uniform(4, 9)
        nuages += np.exp(-(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2))
    nuages += rng.random((horizon, w)) * 0.25
    seuil = np.tile(BAYER, (horizon // 4 + 1, w // 4 + 1))[:horizon, :w]
    a[nuages > 0.75 + seuil * 0.5] = (236, 242, 252)
    a[(nuages > 0.55 + seuil * 0.5) & (nuages <= 0.75 + seuil * 0.5)] = (206, 222, 244)
    return a


def paysage(mer):
    w, h = 300, 120                             # doublé : 600 × 240
    horizon = 78
    a = np.zeros((h, w, 3), dtype=np.uint8)
    a[:horizon] = ciel(w, h, horizon)
    bas = h - horizon
    if mer:
        y = np.linspace(0, 1, bas)[:, None] * np.ones((1, w))
        y = y * 0.85 + rng.random((bas, w)) * 0.15
        a[horizon:] = tramer(y, [(150, 186, 226), (96, 140, 200), (60, 104, 170), (40, 76, 140)])
        # Des crêtes d'écume.
        for _ in range(60):
            x, yy = rng.integers(0, w - 4), rng.integers(horizon + 2, h)
            a[yy, x:x + rng.integers(2, 5)] = (220, 234, 250)
    else:
        # Une ligne de collines boisées au loin, puis la prairie.
        xs = np.arange(w)
        crete = (horizon - 6 + 3 * np.sin(xs / 23.0) + 2 * np.sin(xs / 7.0 + 1)).astype(int)
        for x in xs:
            a[crete[x]:horizon, x] = (70, 110, 70) if x % 3 else (60, 98, 62)
        y = np.linspace(0, 1, bas)[:, None] * np.ones((1, w))
        y = y * 0.7 + bruit_periodique(max(w, bas), 3, 3)[:bas, :w] * 0.3
        a[horizon:] = tramer(y, [(132, 176, 84), (112, 160, 70), (92, 140, 58), (72, 118, 48)])
        for _ in range(140):                    # brins d'herbe
            x, yy = rng.integers(0, w), rng.integers(horizon + 2, h)
            a[yy, x] = (60, 100, 40)
            a[yy - 1, x] = (150, 196, 100)
    nom = "paysage_mer" if mer else "paysage"
    Image.fromarray(doubler(a), "RGB").save(f"{OUT}/{nom}.png")


# Les places de l'écran de colonie (en pixels de l'écran, repère du sol qui commence
# 50 pixels sous le haut) : 4 bâtiments par rangée, cases de 250 × 206.
RANGEES = 3
LARGEUR_SOL, HAUTEUR_SOL = 1010, 630


def sol_ville_rues():
    """Le sol de la ville en entier (1010 × 630), et non plus un motif répété :
    du sable, une RUE de terre battue sous chaque rangée de bâtiments (le nom du
    bâtiment s'y inscrit, comme une enseigne), avec ses ornières et ses cailloux,
    une ruelle à gauche qui les relie, et des ARBRES et buissons dans les espaces
    libres à côté des bâtiments. Dessiné à l'échelle 1/2, puis doublé."""
    w, h = LARGEUR_SOL // 2, HAUTEUR_SOL // 2
    # Le sable : on répète le motif existant (64 × 64) sur toute la surface.
    t = 64
    b = bruit_periodique(t, 4, 7) * 0.8 + np.random.default_rng(3).random((t, t)) * 0.2
    sable = tramer(b, [(214, 190, 140), (226, 204, 156), (236, 218, 174), (244, 230, 192)])
    a = np.tile(sable, (h // t + 1, w // t + 1, 1))[:h, :w].copy()
    r = np.random.default_rng(1608)
    terre = [(150, 112, 70), (164, 124, 80), (178, 138, 92), (190, 152, 104)]
    # Les rues : une bande horizontale sous chaque rangée (y = 164..200 dans la case).
    yy, xx = np.mgrid[0:h, 0:w]
    rue = np.zeros((h, w), bool)
    for rang in range(RANGEES):
        haut = (4 + rang * 206 + 166) // 2
        bord = haut + 2 * np.sin(xx / 17.0 + rang) + np.sin(xx / 5.0)       # un bord irrégulier
        bas = haut + 17 + 2 * np.sin(xx / 13.0 + 2 * rang)
        rue |= (yy >= bord) & (yy <= bas)
    # La ruelle à gauche, qui relie les rues (x = 0..6).
    rue |= (xx <= 4 + np.sin(yy / 9.0)) & (yy >= 85)
    valeur = bruit_periodique(max(w, h), 5, 11)[:h, :w] * 0.7 + r.random((h, w)) * 0.3
    a[rue] = tramer(valeur, terre)[rue]
    # Le bord de la rue, plus sombre (l'herbe piétinée et la terre qui déborde).
    contour = rue & ~(np.roll(rue, 1, 0) & np.roll(rue, -1, 0))
    a[contour] = (128, 96, 60)
    # Les ornières des charrettes, et des cailloux.
    for rang in range(RANGEES):
        haut = (4 + rang * 206 + 166) // 2
        for dy in (6, 11):
            ligne = haut + dy
            for x in range(w):
                if r.random() < 0.8 and rue[ligne, x]:
                    a[ligne, x] = (126, 92, 56)
        for _ in range(40):
            x, y = r.integers(0, w), r.integers(haut + 2, haut + 17)
            if rue[y, x]:
                a[y, x] = (210, 196, 170)
                a[y, min(x + 1, w - 1)] = (110, 84, 52)
    # Les arbres : à côté des bâtiments (bandes de 13 pixels de chaque côté de l'image).
    def arbre(cx, cy, rayon):
        # L'ombre au sol, le tronc, puis le feuillage en boules (clair en haut à gauche).
        for y in range(cy + rayon - 1, cy + rayon + 3):
            for x in range(cx - rayon, cx + rayon + 1):
                if 0 <= x < w and 0 <= y < h and ((x - cx) / rayon) ** 2 + ((y - cy - rayon - 1) / 2.0) ** 2 <= 1:
                    a[y, x] = (a[y, x] * 0.7).astype(np.uint8)
        a[cy:cy + rayon + 2, cx - 1:cx + 1] = (92, 60, 32)
        feuilles = [(40, 86, 40), (54, 108, 48), (74, 132, 58), (104, 160, 74)]
        for y in range(cy - rayon * 2, cy + 1):
            for x in range(cx - rayon, cx + rayon + 1):
                d = ((x - cx) ** 2 + ((y - cy + rayon) * 1.1) ** 2) ** 0.5
                if d <= rayon and 0 <= x < w and 0 <= y < h:
                    lum = 0.55 - ((x - cx) + (y - cy + rayon)) / (3.0 * rayon) + r.random() * 0.25
                    k = int(np.clip(lum * 4, 0, 3) + BAYER[y % 4, x % 4] * 0.9) % 4
                    a[y, x] = feuilles[min(k, 3)]
        a[max(cy - rayon * 2, 0), cx] = (40, 86, 40)

    def buisson(cx, cy):
        for y in range(cy - 5, cy + 2):
            for x in range(cx - 5, cx + 6):
                if ((x - cx) / 5.5) ** 2 + ((y - cy + 1) / 3.5) ** 2 <= 1 and 0 <= x < w and 0 <= y < h:
                    haut_gauche = (x - cx) + (y - cy) < -2
                    a[y, x] = (96, 148, 68) if haut_gauche and (x + y) % 2 else \
                        ((62, 112, 50) if (x * 3 + y) % 4 else (44, 90, 40))
        a[cy + 2, cx - 4:cx + 5] = (a[cy + 2, cx - 4:cx + 5] * 0.75).astype(np.uint8)   # l'ombre

    # Les arbres vont ENTRE les bâtiments (l'espace de 58 pixels entre deux images, à la
    # limite de deux cases), et aux deux bords ; des buissons sous les plus petits.
    for rang in range(RANGEES):
        haut = (4 + rang * 206) // 2
        for limite in range(5):                # 5 limites : bord gauche, 3 entre, bord droit
            if rang == 2 and limite >= 3:
                continue                       # là, le cadre « Autres constructions »
            x = (6 + limite * 250) // 2 - 1
            x = min(max(x, 9), w - 10)
            if (rang + limite) % 3 == 0:
                buisson(x - 4, haut + 44)
                buisson(x + 4, haut + 47)
            else:
                arbre(x, haut + 30 + (limite * 5 + rang * 3) % 8, 8 if (rang + limite) % 2 else 7)
                buisson(x + 6, haut + 72)
    Image.fromarray(doubler(a), "RGB").save(f"{OUT}/sol_ville_rues.png")


def cales_port():
    """Les deux cases de la rangée des cales, au port (32 × 32, doublées en jeu) :
    - cale_libre.png : une cale ouverte, noire, avec une flèche grise (« chargez ici ») ;
    - caisse.png     : une caisse de bois cerclée, pour les places que le navire n'a pas
      (une caravelle a 2 cales sur 6 : les 4 autres sont des caisses, comme dans l'original)."""
    t = 32
    # La cale libre : cadre de bois, fond noir, flèche grise vers la droite.
    a = np.zeros((t, t, 3), np.uint8)
    a[:, :] = (92, 62, 36)
    a[2:-2, 2:-2] = (14, 12, 12)
    a[2:-2, 2] = (60, 40, 22)
    for y in range(6, 26):
        largeur = 10 - abs(y - 16)
        if largeur > 0:
            a[y, 9:9 + largeur] = (78, 78, 82)
    a[0, :] = a[:, 0] = (130, 92, 56)
    a[-1, :] = a[:, -1] = (52, 34, 18)
    Image.fromarray(a, "RGB").resize((64, 64), Image.NEAREST).save(f"{OUT}/cale_libre.png")
    # La caisse : planches, cadre et croix de renfort.
    b = np.zeros((t, t, 3), np.uint8)
    for y in range(t):
        b[y, :] = (150, 110, 66) if (y // 6) % 2 == 0 else (140, 102, 60)
    b[0:3, :] = b[-3:, :] = (110, 78, 44)
    b[:, 0:3] = b[:, -3:] = (110, 78, 44)
    for k in range(3, t - 3):
        for e in (-1, 0, 1):
            for x in (k + e, t - 1 - k + e):
                if 3 <= x < t - 3:
                    b[k, x] = (104, 72, 40)
    b[0, :] = b[:, 0] = (176, 134, 84)
    b[-1, :] = b[:, -1] = (70, 48, 26)
    for x, y in ((1, 1), (t - 2, 1), (1, t - 2), (t - 2, t - 2)):
        b[y, x] = (60, 60, 64)                       # les clous
    Image.fromarray(b, "RGB").resize((64, 64), Image.NEAREST).save(f"{OUT}/caisse.png")


def generer():
    os.makedirs(OUT, exist_ok=True)
    sol_ville()
    paysage(False)
    paysage(True)
    sol_ville_rues()
    cales_port()


if __name__ == "__main__":
    generer()
    print("ok")
