"""Les DÉCORS de l'écran de colonie, dans l'esprit de l'original :

  assets/interface/sol_ville.png  : le sol de sable clair où sont posés les bâtiments
                                    (motif de 128 × 128 qui se répète sans couture) ;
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


def generer():
    os.makedirs(OUT, exist_ok=True)
    sol_ville()
    paysage(False)
    paysage(True)


if __name__ == "__main__":
    generer()
    print("ok")
