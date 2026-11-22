"""Génère assets/tuiles/marchandises.png (icônes 16 x 16 des marchandises),
en réutilisant les dessins de la version Python en mode pixel art.

Lancer :  python3 outils/generer_icones.py   (nécessite pygame)
"""
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "version-python"))
os.environ.setdefault("SDL_VIDEODRIVER", "dummy")

import pygame  # noqa: E402

pygame.init()
pygame.display.set_mode((8, 8))
import nouveau_monde as nm  # noqa: E402

nm.set_style("pixel")
# même ordre que Regles.MARCHANDISES + Regles.PRODUITS_SPECIAUX dans scripts/regles.gd
noms = nm.GOODS + ["Marteaux", "Cloches", "Croix"]
S = 16
planche = pygame.Surface((S * len(noms), S), pygame.SRCALPHA)
for i, g in enumerate(noms):
    ic = nm.art_icon(g, S)
    planche.blit(ic, (i * S + (S - ic.get_width()) // 2, (S - ic.get_height()) // 2))
sortie = os.path.join(ICI, "..", "assets", "tuiles", "marchandises.png")
pygame.image.save(planche, sortie)
print("Icônes écrites :", os.path.abspath(sortie))
