"""Exporte une carte générée par la version Python du jeu vers data/carte_test.json.

C'est une passerelle provisoire : la génération des cartes sera portée en GDScript plus tard.
En attendant, Godot charge ce fichier pour afficher une vraie carte.

Lancer :  python3 outils/exporter_carte.py [graine]
(utilise version-python/nouveau_monde.py ; nécessite pygame)
"""
import json
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "version-python"))
os.environ.setdefault("SDL_VIDEODRIVER", "dummy")

import pygame  # noqa: E402

pygame.init()
pygame.display.set_mode((8, 8))
import nouveau_monde as nm  # noqa: E402

NOMS = {nm.OCEAN: "ocean", nm.HIGHSEAS: "haute_mer", nm.PLAINS: "plaine", nm.GRASS: "herbage",
        nm.PRAIRIE: "prairie", nm.SAVANNAH: "savane", nm.DESERT: "desert", nm.TUNDRA: "toundra",
        nm.MARSH: "marais", nm.SWAMP: "marecage", nm.ARCTIC: "arctique"}

graine = int(sys.argv[1]) if len(sys.argv) > 1 else 42
monde = nm.generate_americas(graine, "france")
H, W = len(monde["terrain"]), len(monde["terrain"][0])
carte = {
    "largeur": W,
    "hauteur": H,
    # tableaux « à plat » : la case (x, y) est à l'indice y * largeur + x
    "terrain": [NOMS[monde["terrain"][y][x]] for y in range(H) for x in range(W)],
    "foret": [1 if monde["forest"][y][x] else 0 for y in range(H) for x in range(W)],
    "relief": [monde["relief"][y][x] for y in range(H) for x in range(W)],
    "depart": list(monde["start"]),
    # Région de départ de chaque nation rivale (case visée ; la colonie sera fondée
    # sur la côte la plus proche de ce point).
    "cibles_rivaux": {k: [round(v) for v in nm.ll_to_xy(*nm.NATION_TARGETS[k])]
                      for k in ("angleterre", "espagne", "hollande")},
    # Cœur de la région de chaque tribu amérindienne (en cases, valeurs réelles) :
    # Godot place les villages et donne à chacun la tribu de la région la plus proche.
    "regions_tribus": {k: [round(v, 1) for v in nm.ll_to_xy(*nm.TRIBE_REGIONS[k])]
                       for k in nm.TRIBE_REGIONS},
}
sortie = os.path.join(ICI, "..", "data", "carte_test.json")
with open(sortie, "w", encoding="utf-8") as f:
    json.dump(carte, f)
print("Carte écrite :", os.path.abspath(sortie), f"({W} x {H})")
