#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
NOUVEAU MONDE  —  jeu de colonisation au tour par tour
Étape 1 : exploration, débarquement et fondation des colonies.
Étape 2 : économie des colonies (habitants, bâtiments, production, entrepôt,
          croissance, constructions) et travaux des pionniers.
Étape 3 : commerce avec l'Europe (traversées, marché, impôts), cargaisons,
          immigration, recrutement, colons experts et chantier naval.
Étape 4 : les Amérindiens (tribus, villages, terres, éclaireurs, missions,
          apprentissage, commerce, humeur, cadeaux et raids), chevaux et chariots.
Étape 5 : puissances rivales (Angleterre, Espagne, Hollande) et leur IA,
          diplomatie, combats (soldats, dragons, artillerie, vétérans), captures.
Étape 6 : combats navals (corsaires, frégates) et guerre d'indépendance
          (armée royale, déclaration, armée continentale, victoire).
Étape 7 : pères fondateurs, école, routes commerciales automatiques.

Hommage aux grands jeux de stratégie coloniale des années 90.
Code et graphismes entièrement originaux (pixel art généré par le programme).

Lancer :   python3 nouveau_monde.py
Requiert : Python 3.8+ et Pygame 2  (paquet « python3-pygame » de votre distribution)
"""

import os
import sys
import math
import random
import heapq
import pickle

try:
    import pygame
except ImportError:
    print("Pygame n'est pas installé. Installez-le avec l'une de ces commandes :\n"
          "  Debian / Ubuntu / Mint : sudo apt install python3-pygame\n"
          "  Fedora                 : sudo dnf install python3-pygame\n"
          "  Arch / Manjaro         : sudo pacman -S python-pygame\n"
          "  ou                     : pip install --user pygame")
    sys.exit(1)

# ---------------------------------------------------------------------------
#  Constantes générales
# ---------------------------------------------------------------------------
VERSION = "Version complète"
SAVE_VERSION = 8
PAGE_W, PAGE_H = 1280, 800  # taille des écrans fixes (titre, colonie, Europe), centrés dans la fenêtre
SCREEN_W, SCREEN_H = PAGE_W, PAGE_H   # taille logique de la fenêtre (mise à jour au lancement / redimensionnement)
TOP_H = 30
PANEL_W = 270
VIEW_X, VIEW_Y = 0, TOP_H
VIEW_W, VIEW_H = SCREEN_W - PANEL_W, SCREEN_H - TOP_H
MOUSE_OFF = (0, 0)          # décalage de l'écran fixe en cours (pour les coordonnées de la souris)
UI_SCALE = 1                # agrandissement entier de toute l'interface (1 ou 2, voir « echelle » dans la config)


def set_screen_size(w, h):
    """Change la taille logique de l'écran ; la carte occupe tout l'espace disponible."""
    global SCREEN_W, SCREEN_H, VIEW_W, VIEW_H
    SCREEN_W, SCREEN_H = w, h
    VIEW_W, VIEW_H = SCREEN_W - PANEL_W, SCREEN_H - TOP_H


def mouse_pos():
    """Position de la souris en coordonnées logiques (tient compte de l'échelle et de l'écran fixe centré)."""
    x, y = pygame.mouse.get_pos()
    return x // UI_SCALE - MOUSE_OFF[0], y // UI_SCALE - MOUSE_OFF[1]


T = 48                     # taille d'une case en pixels (rendu de la carte)
ZOOMS = (0.5, 0.75, 1.0, 1.34)
MAP_W, MAP_H = 80, 60
FPS = 30
SAVE_PATH = os.path.join(os.path.expanduser("~"), ".nouveau_monde_sauvegarde.pkl")

DIRS8 = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]

# Nation du joueur
NATION_NAME = "France"
NATION_COL = (40, 78, 190)
NATION_DARK = (20, 40, 110)

# ---------------------------------------------------------------------------
#  Terrains
# ---------------------------------------------------------------------------
(OCEAN, HIGHSEAS, PLAINS, GRASS, PRAIRIE, SAVANNAH, DESERT,
 TUNDRA, MARSH, SWAMP, ARCTIC) = range(11)
WATER = (OCEAN, HIGHSEAS)

TERRAIN = {
    OCEAN:    dict(name="Océan",     col=(40, 92, 160),  food=4, good=("—", 0)),
    HIGHSEAS: dict(name="Haute mer", col=(32, 74, 142),  food=2, good=("—", 0)),
    PLAINS:   dict(name="Plaine",    col=(180, 170, 92), food=5, good=("Coton", 2),
                   forest="Forêt mixte", tree="decid"),
    GRASS:    dict(name="Herbage",   col=(98, 152, 64),  food=3, good=("Tabac", 3),
                   forest="Forêt de conifères", tree="conifer"),
    PRAIRIE:  dict(name="Prairie",   col=(152, 164, 74), food=3, good=("Coton", 3),
                   forest="Forêt de feuillus", tree="decid"),
    SAVANNAH: dict(name="Savane",    col=(176, 152, 64), food=4, good=("Sucre", 3),
                   forest="Forêt tropicale", tree="palm"),
    DESERT:   dict(name="Désert",    col=(216, 196, 134), food=2, good=("Minerai", 2),
                   forest="Broussailles", tree="scrub"),
    TUNDRA:   dict(name="Toundra",   col=(148, 158, 136), food=3, good=("Minerai", 2),
                   forest="Forêt boréale", tree="conifer"),
    MARSH:    dict(name="Marais",    col=(106, 126, 86), food=3, good=("Minerai", 2),
                   forest="Forêt humide", tree="decid_dark"),
    SWAMP:    dict(name="Marécage",  col=(76, 100, 68),  food=3, good=("Sucre", 2),
                   forest="Mangrove", tree="jungle"),
    ARCTIC:   dict(name="Arctique",  col=(232, 238, 244), food=0, good=("—", 0)),
}


def is_water(t):
    return t in WATER


def fmt_moves(m):
    """Affiche des points de mouvement en tiers : 1, 2/3, 1 1/3..."""
    whole, third = divmod(max(0, m), MP)
    if not third:
        return str(whole)
    return (f"{whole} " if whole else "") + f"{third}/{MP}"


# ---------------------------------------------------------------------------
#  Unités
# ---------------------------------------------------------------------------
UNIT_TYPES = {
    "colon":     dict(name="Colon libre", moves=1, domain="land", sight=1),
    "soldat":    dict(name="Soldat",      moves=1, domain="land", sight=1),
    "pionnier":  dict(name="Pionnier",    moves=1, domain="land", sight=1),
    "caravelle": dict(name="Caravelle",   moves=4, domain="sea",  sight=1, capacity=2),
    "marchand":  dict(name="Navire marchand", moves=5, domain="sea", sight=1, capacity=4),
    "galion":    dict(name="Galion",      moves=6, domain="sea",  sight=2, capacity=6),
    "eclaireur": dict(name="Éclaireur",   moves=4, domain="land", sight=2),
    "missionnaire": dict(name="Missionnaire", moves=1, domain="land", sight=1),
    "chariot":   dict(name="Chariot",     moves=1, domain="land", sight=1, capacity=2),
    "dragon":    dict(name="Dragon",      moves=4, domain="land", sight=1),
    "artillerie": dict(name="Artillerie", moves=1, domain="land", sight=1),
    "artillerie_ab": dict(name="Artillerie endommagée", moves=1, domain="land", sight=1),
    "corsaire":  dict(name="Corsaire",    moves=8, domain="sea",  sight=2, capacity=2),
    "fregate":   dict(name="Frégate",     moves=6, domain="sea",  sight=2, capacity=4),
    "regulier":  dict(name="Régulier royal", moves=1, domain="land", sight=1),
    "cavalerie": dict(name="Cavalerie royale", moves=4, domain="land", sight=1),
    "artillerie_royale": dict(name="Artillerie royale", moves=1, domain="land", sight=1),
}

COLONY_NAMES = ["Port-Royal", "Bellerive", "Saint-Laurent", "Fort-Dauphin", "Belle-Anse",
                "Sainte-Croix", "Beaupré", "Montmagny", "Pointe-Noire", "Fort-Louis",
                "Saint-Denis", "Clairefontaine", "Portneuf", "Val-d'Or", "Bonaventure",
                "Saint-Pierre", "Rochebrune", "Fort-Royal", "Mirebeau", "Trois-Rivières"]


# ---------------------------------------------------------------------------
#  Économie
# ---------------------------------------------------------------------------
GOODS = ["Nourriture", "Sucre", "Tabac", "Coton", "Fourrures", "Bois", "Minerai", "Argent",
         "Rhum", "Cigares", "Tissu", "Manteaux", "Outils", "Mousquets", "Chevaux"]
CROPS = ("Sucre", "Tabac", "Coton")
GROWTH_FOOD = 200          # nourriture nécessaire pour qu'un nouveau colon naisse
FOOD_PER_COLONIST = 2
BELLS_PER_COLONIST = 200   # cloches par habitant pour un soutien de 100 %
SLOTS = 3                  # ouvriers maximum par bâtiment
EQUIP = 50                 # mousquets ou outils pour équiper une unité

# Bâtiments où travaillent les colons (ordre d'affichage)
BUILDINGS = {
    "hotel":    dict(name="Hôtel de ville", out="Cloches",   inp=None,        rate=3, base=1,
                     job="Homme d'État"),
    "chapelle": dict(name="Chapelle",       out="Croix",     inp=None,        rate=2, base=1,
                     job="Prédicateur"),
    "charp":    dict(name="Charpenterie",   out="Marteaux",  inp="Bois",      rate=3, job="Charpentier"),
    "forge":    dict(name="Forge",          out="Outils",    inp="Minerai",   rate=3, job="Forgeron"),
    "armu":     dict(name="Armurerie",      out="Mousquets", inp="Outils",    rate=3, job="Armurier",
                     needs="armurerie"),
    "distil":   dict(name="Distillerie",    out="Rhum",      inp="Sucre",     rate=3, job="Distillateur"),
    "tabagie":  dict(name="Tabagie",        out="Cigares",   inp="Tabac",     rate=3, job="Tabagiste"),
    "tisser":   dict(name="Tisserand",      out="Tissu",     inp="Coton",     rate=3, job="Tisserand"),
    "pellet":   dict(name="Pelleterie",     out="Manteaux",  inp="Fourrures", rate=3, job="Pelletier"),
}
BUILDINGS["ecole"] = dict(name="École", out="Savoir", inp=None, rate=0, job="enseignant", needs="ecole", slots=2)
BUILD_ORDER = ["hotel", "chapelle", "charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet", "ecole"]
TEACH_TURNS = 6            # tours pour qu'un expert forme un élève

FATHER_CATS = ["Commerce", "Politique", "Militaire", "Religion", "Exploration"]
FATHERS = {
    "smith":      dict(name="Adam Smith", cat="Commerce", desc="+1 de production par ouvrier dans les ateliers."),
    "minuit":     dict(name="Peter Minuit", cat="Commerce", desc="Les Amérindiens cèdent leurs terres sans paiement."),
    "fugger":     dict(name="Jakob Fugger", cat="Commerce", desc="Les prix européens retrouvent leur niveau d'origine."),
    "jefferson":  dict(name="Thomas Jefferson", cat="Politique", desc="+20 % de cloches."),
    "paine":      dict(name="Thomas Paine", cat="Politique", desc="Les cloches augmentent du taux d'impôt royal."),
    "bolivar":    dict(name="Simón Bolívar", cat="Politique", desc="+20 % de soutien dans toutes les colonies."),
    "franklin":   dict(name="Benjamin Franklin", cat="Politique", desc="Les rivaux acceptent toujours la paix."),
    "washington": dict(name="George Washington", cat="Militaire", desc="Toute victoire fait un vétéran."),
    "revere":     dict(name="Paul Revere", cat="Militaire",
                       desc="Sans garnison, les colons prennent les mousquets de l'entrepôt."),
    "drake":      dict(name="Francis Drake", cat="Militaire", desc="Corsaires +50 % au combat."),
    "jones":      dict(name="John Paul Jones", cat="Militaire", desc="Une frégate rejoint votre flotte."),
    "penn":       dict(name="William Penn", cat="Religion", desc="+50 % de croix."),
    "brewster":   dict(name="William Brewster", cat="Religion", desc="Plus de criminels ni de serviteurs à l'immigration."),
    "pocahontas": dict(name="Pocahontas", cat="Religion", desc="Toutes les tribus oublient leur colère."),
    "desoto":     dict(name="Hernando de Soto", cat="Exploration", desc="Les ruines rapportent toujours quelque chose."),
    "hudson":     dict(name="Henry Hudson", cat="Exploration", desc="+100 % de fourrures récoltées."),
    "lasalle":    dict(name="Cavelier de La Salle", cat="Exploration",
                       desc="Toute colonie de 3 habitants reçoit une palissade."),
    "magellan":   dict(name="Fernand de Magellan", cat="Exploration",
                       desc="Traversées plus courtes d'un tour, navires +1 mouvement."),
    "coronado":   dict(name="Francisco de Coronado", cat="Exploration", desc="Les colonies rivales sont révélées."),
}
# ordre de calcul : les outils de la forge servent à l'armurerie le même tour
PROCESS_ORDER = ["charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet", "hotel", "chapelle"]

# Constructions possibles (marteaux, outils, population minimale)
PROJECTS = {
    "docks":      dict(name="Docks",      h=52, tools=0,  pop=1,
                       desc="Permet aux colons de pêcher sur les cases d'eau."),
    "entrepot":   dict(name="Entrepôt",   h=80, tools=0,  pop=1,
                       desc="Porte la capacité de stockage de 100 à 200."),
    "armurerie":  dict(name="Armurerie",  h=52, tools=0,  pop=1,
                       desc="Fabrique des mousquets à partir d'outils."),
    "palissade":  dict(name="Palissade",  h=64, tools=0,  pop=3,
                       desc="Protège la colonie (utile quand viendront les combats)."),
    "imprimerie": dict(name="Imprimerie", h=52, tools=20, pop=1,
                       desc="Augmente de 50 % les cloches de l'hôtel de ville."),
}
PROJECTS["chariot"] = dict(name="Chariot", h=40, tools=0, pop=1, unit="chariot",
                          desc="Transporte 2 cales de marchandises par voie de terre.")
PROJECTS["artillerie"] = dict(name="Artillerie", h=192, tools=40, pop=1, unit="artillerie", needs="armurerie",
                             desc="Canon redoutable en attaque, solide derrière les murs.")
PROJECTS["ecole"] = dict(name="École", h=64, tools=30, pop=4,
                         desc="Un expert y forme les colons libres de la colonie.")
PROJECT_ORDER = ["docks", "entrepot", "armurerie", "palissade", "imprimerie", "ecole", "chariot", "artillerie"]

# ---------------------------------------------------------------------------
#  Europe
# ---------------------------------------------------------------------------
EUROPE_PORT = "La Rochelle"
SAIL_TURNS = 3             # durée d'une traversée
HOLD = 100                 # contenance d'une cale
# prix de vente initial, écart avec le prix d'achat, volume qui fait bouger le prix d'un point
MARKET_BASE = {
    "Nourriture": (1, 2, 600), "Sucre": (4, 2, 400), "Tabac": (5, 2, 400), "Coton": (3, 2, 400),
    "Fourrures": (4, 2, 350), "Bois": (1, 2, 800), "Minerai": (2, 2, 600), "Argent": (18, 2, 150),
    "Rhum": (11, 1, 300), "Cigares": (11, 1, 300), "Tissu": (11, 1, 300), "Manteaux": (11, 1, 300),
    "Outils": (1, 1, 500), "Mousquets": (2, 1, 500), "Chevaux": (2, 1, 400),
}
SHORT_SHIP = {"caravelle": "Caravelle", "marchand": "Marchand", "galion": "Galion", "corsaire": "Corsaire",
              "fregate": "Frégate"}
SHIP_PRICES = [("corsaire", 2000), ("fregate", 5000), ("caravelle", 1000), ("marchand", 2000), ("galion", 3000)]

# Spécialités des colons : production doublée dans leur domaine
SKILLS = {
    "fermier":      dict(name="Fermier expert",      tile="Nourriture", where="land", coat=(176, 140, 60)),
    "pecheur":      dict(name="Pêcheur expert",      tile="Nourriture", where="water", coat=(60, 110, 150)),
    "bucheron":     dict(name="Bûcheron expert",     tile="Bois",       coat=(150, 50, 40)),
    "trappeur":     dict(name="Trappeur expert",     tile="Fourrures",  coat=(120, 100, 70)),
    "mineur":       dict(name="Mineur expert",       tile="Minerai",    coat=(90, 90, 96)),
    "argentier":    dict(name="Mineur d'argent",     tile="Argent",     coat=(170, 172, 186)),
    "sucrier":      dict(name="Planteur de canne",   tile="Sucre",      coat=(110, 160, 80)),
    "tabaculteur":  dict(name="Planteur de tabac",   tile="Tabac",      coat=(140, 110, 50)),
    "cotonnier":    dict(name="Planteur de coton",   tile="Coton",      coat=(220, 216, 200)),
    "charpentier":  dict(name="Maître charpentier",  bld="charp",       coat=(160, 110, 50)),
    "forgeron":     dict(name="Maître forgeron",     bld="forge",       coat=(70, 70, 76)),
    "armurier":     dict(name="Maître armurier",     bld="armu",        coat=(80, 90, 120)),
    "distillateur": dict(name="Maître distillateur", bld="distil",      coat=(130, 70, 40)),
    "tabagiste":    dict(name="Maître tabagiste",    bld="tabagie",     coat=(110, 80, 50)),
    "tisserand":    dict(name="Maître tisserand",    bld="tisser",      coat=(190, 80, 100)),
    "pelletier":    dict(name="Maître pelletier",    bld="pellet",      coat=(130, 90, 60)),
    "homme_etat":   dict(name="Homme d'État",        bld="hotel",       coat=(60, 50, 90)),
    "predicateur":  dict(name="Prédicateur",         bld="chapelle",    coat=(40, 36, 36)),
    "serviteur":    dict(name="Serviteur sous contrat", rate=2,         coat=(150, 140, 120)),
    "criminel":     dict(name="Petit criminel",      rate=1,            coat=(110, 100, 90)),
    "converti":     dict(name="Converti",            rate=1, convert=True, coat=(176, 120, 80)),
    "veteran":      dict(name="Soldat vétéran",      coat=(40, 78, 190)),
}
SKILL_SHORT = {'fermier': 'Fermier', 'pecheur': 'Pêcheur', 'bucheron': 'Bûcheron', 'trappeur': 'Trappeur', 'mineur': 'Mineur', 'argentier': 'Argentier', 'sucrier': 'Planteur', 'tabaculteur': 'Planteur', 'cotonnier': 'Planteur', 'charpentier': 'Charpentier', 'forgeron': 'Forgeron', 'armurier': 'Armurier', 'distillateur': 'Distillateur', 'tabagiste': 'Tabagiste', 'tisserand': 'Tisserand', 'pelletier': 'Pelletier', 'homme_etat': "Homme d'État", 'predicateur': 'Prédicateur', 'serviteur': 'Serviteur', 'criminel': 'Criminel', 'converti': 'Converti', 'veteran': 'Vétéran'}


def short_label(u):
    """Nom court d'une unité pour les vignettes."""
    if getattr(u, "is_ship", False):
        return SHORT_SHIP[u.kind]
    if getattr(u, "kind", "colon") != "colon":
        return UNIT_TYPES[u.kind]["name"]
    return SKILL_SHORT[u.skill] if u.skill else "Colon"


# probabilité relative des immigrants (« » = colon libre)
IMMIGRANT_WEIGHTS = [("", 34), ("serviteur", 14), ("criminel", 10)] + \
    [(k, 3) for k in SKILLS if k not in ("serviteur", "criminel", "converti", "veteran")]
TRAINING = [("fermier", 1100), ("pecheur", 1000), ("bucheron", 700), ("mineur", 600),
            ("charpentier", 1000), ("forgeron", 1050), ("predicateur", 1500), ("homme_etat", 1900),
            ("veteran", 2000)]

# ---------------------------------------------------------------------------
#  Amérindiens
# ---------------------------------------------------------------------------
TRIBES = {
    "iroquois": dict(name="Iroquois",  col=(150, 60, 40),  kind="village", band=0.18),
    "cherokee": dict(name="Cherokees", col=(176, 124, 40), kind="village", band=0.30),
    "sioux":    dict(name="Sioux",     col=(120, 70, 140), kind="camp",    band=0.40),
    "apache":   dict(name="Apaches",   col=(196, 92, 50),  kind="camp",    band=0.50),
    "azteque":  dict(name="Aztèques",  col=(40, 130, 110), kind="ville",   band=0.60),
    "arawak":   dict(name="Arawaks",   col=(60, 120, 180), kind="village", band=0.70),
    "inca":     dict(name="Incas",     col=(206, 166, 40), kind="ville",   band=0.80),
    "tupi":     dict(name="Tupis",     col=(80, 150, 60),  kind="camp",    band=0.90),
}
VILLAGE_KINDS = {
    "camp":    dict(name="campement", gold=(80, 300),    land=1, land_price=60),
    "village": dict(name="village",   gold=(200, 600),   land=1, land_price=120),
    "ville":   dict(name="cité",      gold=(800, 2500),  land=2, land_price=250),
}
NATIVE_WANTS = ["Rhum", "Cigares", "Tissu", "Manteaux", "Outils", "Mousquets", "Chevaux",
                "Sucre", "Tabac", "Coton"]


def mood(alarm):
    if alarm < 25:
        return "amicaux", (30, 110, 40)
    if alarm < 50:
        return "méfiants", (150, 110, 30)
    if alarm < 75:
        return "irrités", (190, 80, 30)
    return "hostiles", (180, 30, 20)


class Village:
    def __init__(self, tribe, x, y, kind):
        self.tribe, self.x, self.y, self.kind = tribe, x, y, kind
        self.skill = "fermier"
        self.product = "Fourrures"
        self.wants = []
        self.alarm = 0
        self.gold = 0
        self.max_gold = 0
        self.mission = False
        self.spoken = False     # un éclaireur a parlé au chef
        self.taught = False     # le village a déjà formé un colon
        self.visited = False    # on connaît ce que le village enseigne et désire

    @property
    def tname(self):
        return TRIBES[self.tribe]["name"]

    @property
    def title(self):
        return f"{VILLAGE_KINDS[self.kind]['name'].capitalize()} des {self.tname}"


# ---------------------------------------------------------------------------
#  Puissances rivales et combat
# ---------------------------------------------------------------------------
NATIONS = {
    "angleterre": dict(name="Angleterre", people="Anglais", adj="anglaise", col=(196, 40, 40), dark=(110, 20, 20)),
    "espagne":    dict(name="Espagne",    people="Espagnols", adj="espagnole", col=(232, 190, 40),
                       dark=(150, 110, 10)),
    "hollande":   dict(name="Hollande",   people="Hollandais", adj="hollandaise", col=(236, 120, 30),
                       dark=(150, 70, 10)),
}
RIVAL_NAMES = {
    "angleterre": ["Jamestown", "Plymouth", "Boston", "Charleston", "Salem", "Hartford", "Providence",
                   "Baltimore", "Savannah", "Richmond"],
    "espagne":    ["San Agustín", "Santa Fe", "Veracruz", "La Habana", "Cartagena", "San Juan", "Panamá",
                   "Santo Domingo", "Campeche", "Pensacola"],
    "hollande":   ["Nieuw Amsterdam", "Fort Oranje", "Breukelen", "Haarlem", "Wiltwijck", "Beverwijck",
                   "Zwaanendael", "Vlissingen", "Rensselaer", "Middelburg"],
}
# (attaque, défense)
COMBAT = {"colon": (0, 1), "pionnier": (0, 1), "eclaireur": (1, 1), "missionnaire": (0, 1),
          "chariot": (0, 1), "soldat": (2, 2), "dragon": (3, 3), "artillerie": (5, 3),
          "artillerie_ab": (3, 2), "regulier": (4, 3), "cavalerie": (5, 4), "artillerie_royale": (6, 4)}
MILITARY = ("soldat", "dragon", "artillerie", "artillerie_ab", "regulier", "cavalerie", "artillerie_royale")
# combat naval (attaque, défense)
NAVAL = {"caravelle": (0, 2), "marchand": (0, 5), "galion": (0, 8), "corsaire": (8, 8), "fregate": (16, 16)}
ROYAL = dict(name="Couronne", people="troupes royales", adj="royale", col=(238, 238, 228), dark=(50, 60, 140))
NATIONS_ALL = dict(NATIONS, roi=ROYAL)
VILLAGE_BRAVES = {"camp": 2, "village": 3, "ville": 5}
VILLAGE_TREASURE = {"camp": (50, 250), "village": (150, 600), "ville": (1500, 5000)}


MP = 3                     # points de mouvement par case (une route coûte 1 tiers)
WORK_TURNS = {"clear": 6, "plow": 4, "road": 3}
FOREST_FOOD = {PLAINS: 3, GRASS: 2, PRAIRIE: 2, SAVANNAH: 3, DESERT: 2, TUNDRA: 2, MARSH: 1, SWAMP: 2}
WORK_TOOLS = 20
PIONEER_TOOLS = 100        # un pionnier complet porte 100 outils (5 travaux)


class Unit:
    _next_id = 1

    def __init__(self, kind, x, y):
        self.id = Unit._next_id
        Unit._next_id += 1
        self.kind = kind
        self.x, self.y = x, y
        self.moves = UNIT_TYPES[kind]["moves"] * MP
        self.carrier = None     # navire qui transporte l'unité
        self.goto = None        # destination (x, y)
        self.state = ""         # "" actif, "S" sentinelle, "W" au travail
        self.tools = PIONEER_TOOLS if kind == "pionnier" else 0
        self.work = None        # [type, tours restants] pour un pionnier
        self.skill = None       # spécialité (voir SKILLS)
        self.goods = []         # cales d'un navire : [[bien, quantité], ...]
        self.passengers = []    # passagers d'un navire hors de la carte (en mer, en Europe)
        self.eta = 0            # tours de traversée restants
        self.dest = None        # "europe" ou "amerique" pendant une traversée
        self.home = None        # case d'où le navire est parti vers l'Europe
        self.owner = None       # None = le joueur, sinon clé de NATIONS
        self.ai_target = None
        self.route = None       # route commerciale (navires et chariots)

    @property
    def t(self):
        return UNIT_TYPES[self.kind]

    @property
    def name(self):
        if self.skill == "veteran" and self.kind in ("soldat", "dragon"):
            return f"{self.t['name']} vétéran"
        if self.skill and not self.is_ship:
            sk = SKILLS[self.skill]["name"]
            return sk if self.kind == "colon" else f"{self.t['name']} ({sk.lower()})"
        return self.t["name"]

    @property
    def is_ship(self):
        return self.t["domain"] == "sea"


class Worker:
    """Un habitant d'une colonie et son emploi."""

    def __init__(self, kind="colon", skill=None):
        self.kind = kind
        self.skill = skill
        self.job = None     # ("tile", dx, dy, bien) ou ("bld", clé du bâtiment)

    @property
    def name(self):
        return SKILLS[self.skill]["name"] if self.skill else "Colon libre"


class Colony:
    def __init__(self, name, x, y):
        self.name, self.x, self.y = name, x, y
        self.workers = []
        self.stock = {g: 0 for g in GOODS}
        self.built = set()
        self.project = "docks"
        self.hammers = 0
        self.bells = 0
        self.founded_turn = 1
        self.owner = None

    @property
    def pop(self):
        return len(self.workers)

    def capacity(self):
        return 200 if "entrepot" in self.built else 100

    def in_building(self, key):
        return [w for w in self.workers if w.job == ("bld", key)]

    def on_tile(self, dx, dy):
        for w in self.workers:
            if w.job and w.job[0] == "tile" and w.job[1] == dx and w.job[2] == dy:
                return w
        return None

    def sol(self):
        """Soutien à l'indépendance, en pourcentage."""
        if not self.workers:
            return 0
        return min(100, self.bells * 100 // (self.pop * BELLS_PER_COLONIST))


# ---------------------------------------------------------------------------
#  Outils de couleur et bruit
# ---------------------------------------------------------------------------
def clamp(v, a=0, b=255):
    return a if v < a else b if v > b else v


def shade(c, f):
    return (clamp(int(c[0] * f)), clamp(int(c[1] * f)), clamp(int(c[2] * f)))


def mix(a, b, t):
    return (int(a[0] + (b[0] - a[0]) * t), int(a[1] + (b[1] - a[1]) * t),
            int(a[2] + (b[2] - a[2]) * t))


class Fractal:
    """Bruit de valeur fractal simple (somme d'octaves interpolées)."""

    def __init__(self, rng, octaves):
        self.oct = []
        for cell, w in octaves:
            gw, gh = MAP_W // cell + 3, MAP_H // cell + 3
            grid = [[rng.random() for _ in range(gw)] for _ in range(gh)]
            self.oct.append((cell, w, grid))
        self.total = sum(w for _, w, _ in self.oct)

    def __call__(self, x, y):
        v = 0.0
        for cell, w, g in self.oct:
            fx, fy = x / cell, y / cell
            ix, iy = int(fx), int(fy)
            tx, ty = fx - ix, fy - iy
            tx = tx * tx * (3 - 2 * tx)
            ty = ty * ty * (3 - 2 * ty)
            a = g[iy][ix] + (g[iy][ix + 1] - g[iy][ix]) * tx
            b = g[iy + 1][ix] + (g[iy + 1][ix + 1] - g[iy + 1][ix]) * tx
            v += (a + (b - a) * ty) * w
        return v / self.total


# ---------------------------------------------------------------------------
#  Génération du monde
# ---------------------------------------------------------------------------
def generate_world(seed):
    rng = random.Random(seed)
    W, H = MAP_W, MAP_H
    n_land = Fractal(rng, [(13, 0.55), (6, 0.3), (3, 0.15)])
    n_temp = Fractal(rng, [(11, 0.7), (5, 0.3)])
    n_moist = Fractal(rng, [(8, 0.45), (4, 0.35), (2, 0.2)])
    n_forest = Fractal(rng, [(7, 0.6), (3, 0.4)])
    n_elev = Fractal(rng, [(8, 0.55), (4, 0.3), (2, 0.15)])
    ph1, ph2 = rng.uniform(0, 6.28), rng.uniform(0, 6.28)

    def centre(y):
        return 32 + 7 * math.sin(y / H * math.pi * 2 + ph1)

    def width(y):
        return 21 + 6 * math.sin(y / H * math.pi * 3 + ph2)

    land = [[False] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if y == 0 or y == H - 1:
                land[y][x] = True
                continue
            d = abs(x - centre(y)) / width(y)
            v = (1 - d) * 0.8 + n_land(x, y) * 0.65
            if x < 4 or x > W - 15:
                v -= 0.6
            if v > 0.70:
                land[y][x] = True
            elif 5 < x < W - 16 and n_land((x + 41) % W, (y + 17) % H) > 0.72 and d > 1.05:
                land[y][x] = True          # îles au large

    # Les étendues d'eau fermées deviennent terre (pas de navires piégés)
    seen = [[False] * W for _ in range(H)]
    stack = [(x, y) for y in range(1, H - 1) for x in (0, W - 1) if not land[y][x]]
    for x, y in stack:
        seen[y][x] = True
    while stack:
        x, y = stack.pop()
        for dx, dy in DIRS8:
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and not seen[ny][nx] and not land[ny][nx]:
                seen[ny][nx] = True
                stack.append((nx, ny))
    for y in range(H):
        for x in range(W):
            if not land[y][x] and not seen[y][x]:
                land[y][x] = True

    terrain = [[OCEAN] * W for _ in range(H)]
    forest = [[False] * W for _ in range(H)]
    relief = [[0] * W for _ in range(H)]          # 1 collines, 2 montagnes
    for y in range(H):
        lat = abs(y - (H - 1) / 2) / ((H - 1) / 2)
        for x in range(W):
            if not land[y][x]:
                continue
            if y == 0 or y == H - 1:
                terrain[y][x] = ARCTIC
                continue
            temp = 1 - lat + (n_temp(x, y) - 0.5) * 0.35
            m = clamp((n_moist(x, y) - 0.5) * 1.9 + 0.5, 0.0, 1.0)
            if temp < 0.07:
                t = ARCTIC
            elif temp < 0.19:
                t = TUNDRA
            elif temp < 0.50:
                t = PLAINS if m < 0.40 else PRAIRIE if m < 0.55 else GRASS if m < 0.72 else MARSH
            elif temp < 0.76:
                t = DESERT if m < 0.28 else PLAINS if m < 0.38 else GRASS if m < 0.50 else \
                    PRAIRIE if m < 0.72 else MARSH
            else:
                t = DESERT if m < 0.30 else SAVANNAH if m < 0.60 else SWAMP
            terrain[y][x] = t
            # relief : chaîne de montagnes à l'ouest du continent
            ridge = max(0.0, 1 - abs(x - (centre(y) - width(y) * 0.55)) / 4) * 0.18
            e = n_elev(x, y) + ridge
            if t != ARCTIC:
                if e > 0.76:
                    relief[y][x] = 2
                elif e > 0.675:
                    relief[y][x] = 1
            f = n_forest(x, y)
            if relief[y][x] < 2 and t != ARCTIC:
                if t == DESERT:
                    forest[y][x] = f > 0.62
                else:
                    forest[y][x] = f > 0.44

    # Haute mer : eau à plus de 2 cases d'une terre
    dist = [[99] * W for _ in range(H)]
    q = []
    for y in range(H):
        for x in range(W):
            if land[y][x]:
                dist[y][x] = 0
                q.append((x, y))
    i = 0
    while i < len(q):
        x, y = q[i]
        i += 1
        for dx, dy in DIRS8:
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and dist[ny][nx] > dist[y][x] + 1:
                dist[ny][nx] = dist[y][x] + 1
                q.append((nx, ny))
    for y in range(H):
        for x in range(W):
            if not land[y][x] and dist[y][x] >= 3:
                terrain[y][x] = HIGHSEAS

    # Rumeurs (ruines, vestiges d'expéditions)
    rumours = set()
    cands = [(x, y) for y in range(2, H - 2) for x in range(W)
             if land[y][x] and terrain[y][x] != ARCTIC and relief[y][x] < 2]
    rng.shuffle(cands)
    for c in cands:
        if all(max(abs(c[0] - r[0]), abs(c[1] - r[1])) >= 4 for r in rumours):
            rumours.add(c)
        if len(rumours) >= 30:
            break

    # Point de départ : en mer, à l'est du continent
    start = None
    for attempt in range(200):
        y0 = H // 2 + rng.randint(-10, 10)
        ex = max((x for x in range(W) for yy in (y0 - 1, y0, y0 + 1) if land[yy][x] and yy not in (0, H - 1)),
                 default=W // 2)
        sx = min(W - 3, ex + 5)
        if not land[y0][sx]:
            start = (sx, y0)
            break
    if start is None:
        start = (W - 4, H // 2)

    return dict(terrain=terrain, forest=forest, relief=relief, rumours=rumours, start=start)


# ---------------------------------------------------------------------------
#  Carte des Amériques (géographie réelle, simplifiée)
# ---------------------------------------------------------------------------
LON0, LON1 = -130.0, -20.0          # longitudes des bords gauche et droit
LAT0, LAT1 = 72.0, -58.0            # latitudes des bords haut et bas


def ll_to_xy(lon, lat):
    """Longitude/latitude → coordonnées de carte (en cases, valeurs réelles)."""
    return ((lon - LON0) / (LON1 - LON0) * MAP_W, (LAT0 - lat) / (LAT0 - LAT1) * MAP_H)


def xy_to_ll(x, y):
    return (LON0 + (x + 0.5) / MAP_W * (LON1 - LON0), LAT0 - (y + 0.5) / MAP_H * (LAT0 - LAT1))


AMERICA_SHAPES = {
    "nord": [(-130, 72), (-130, 56), (-127, 51), (-124.5, 48.5), (-124, 43), (-122.5, 38), (-120.5, 34.6),
             (-117.3, 33), (-115.8, 30.5), (-114, 28), (-112, 25.5), (-109.8, 22.8), (-110.5, 24.8),
             (-112.8, 28.5), (-114.6, 31.6), (-112.5, 29.5), (-110.5, 27.5), (-108.5, 25.2), (-106, 22.8),
             (-105.3, 20.4), (-102.5, 17.9), (-99, 16.6), (-95.5, 15.8), (-92.3, 14.5), (-89.5, 13.4),
             (-87.4, 12.9), (-86, 11.2), (-85.7, 9.9), (-84, 8.9), (-82, 8.2), (-80.3, 7.4), (-78.5, 7.8),
             (-77.3, 8.4), (-77.6, 8.9), (-79.5, 9.6), (-81.5, 8.9), (-83.4, 10.6), (-83.5, 13), (-83.3, 15),
             (-85.5, 16), (-88.2, 15.8), (-88.3, 17.5), (-87.4, 19.8), (-87, 21.5), (-88.8, 21.5),
             (-90.4, 21), (-90.6, 19.4), (-92.5, 18.6), (-94.6, 18.1), (-96.2, 19.2), (-97.3, 21.4),
             (-97.6, 24.5), (-97.3, 27.5), (-95.3, 28.8), (-93.5, 29.7), (-91, 29.3), (-89.3, 29.1),
             (-88.8, 30.4), (-86.5, 30.4), (-84.5, 29.8), (-83.2, 29), (-82.6, 27.4), (-81.6, 25.8),
             (-80.4, 25.1), (-80, 26.5), (-80.6, 28.6), (-81.4, 30.5), (-80.9, 32.1), (-79.2, 33.3),
             (-77.8, 34), (-75.6, 35.3), (-75.9, 36.9), (-75.2, 38.6), (-74, 40.4), (-71.9, 41.1),
             (-70, 41.6), (-70.6, 42.7), (-70.2, 43.7), (-67.8, 44.5), (-66.4, 45), (-64.5, 45.4),
             (-66, 44), (-65.5, 43.5), (-63.5, 44.6), (-61, 45.3), (-60.2, 46.2), (-61.5, 47), (-64.4, 46.4),
             (-64.8, 47.8), (-65.4, 48.9), (-68.5, 49), (-66.5, 50.1), (-62, 50.2), (-59, 50.6),
             (-57, 51.6), (-56, 52.7), (-56.6, 54.2), (-59.5, 55.4), (-61.5, 56.6), (-62.5, 58),
             (-64.4, 60.2), (-63, 62), (-62, 66), (-64, 68.5), (-66, 72)],
    "sud": [(-77.6, 8.9), (-76.8, 8.2), (-76, 9.5), (-75.5, 10.8), (-74.2, 11.2), (-72.3, 12.3),
            (-71.5, 11.4), (-71.3, 10.3), (-70.2, 11.6), (-68.3, 10.6), (-66, 10.6), (-63, 10.7),
            (-61.6, 10.3), (-60.5, 8.6), (-58.5, 7), (-57, 6), (-55, 5.9), (-53, 5.5), (-51.5, 4.4),
            (-50.5, 2.2), (-50, 0.5), (-48.5, -0.8), (-46, -1), (-44.4, -2.6), (-41.5, -2.9), (-39,
                                                                                               -3.7),
            (-37.2, -4.9), (-35.2, -5.6), (-34.8, -7.6), (-35.3, -9.4), (-37.3, -11.6), (-38.6, -13.5),
            (-39, -16.4), (-39.7, -19.3), (-40.9, -21.8), (-43, -23), (-45.5, -23.9), (-48.4, -26),
            (-48.6, -28.5), (-50.3, -30.8), (-52.5, -33.5), (-54, -34.7), (-56.3, -34.9),
            (-57.4, -35.4), (-57.3, -36.7), (-57.8, -38.2), (-62, -38.9), (-62.3, -40.9), (-64.9, -41.2),
            (-64.4, -42.8), (-65.3, -44.9), (-67.6, -46.4), (-65.9, -47.8), (-67.9, -49.9),
            (-68.6, -51.4), (-68.4, -52.3), (-69.8, -52.6), (-68.6, -53.4), (-66.5, -54.9), (-68.6, -55.3),
            (-71, -55), (-73.6, -53.2), (-75, -51.5), (-75.4, -48.6), (-74.3, -46), (-74.3, -43.5),
            (-73.6, -41.5), (-73.6, -38.5), (-73.3, -36.8), (-71.9, -33.5), (-71.5, -30.5),
            (-71.4, -27.5), (-70.6, -24.6), (-70.2, -21), (-70.3, -18.4), (-72.4, -16.9),
            (-75.9, -14.6), (-76.9, -12.5), (-78.2, -10), (-79.6, -7.7), (-81.2, -5.9), (-81.1, -4.2),
            (-80.2, -3.3), (-80.6, -2), (-80.9, -1), (-80, 0.6), (-79.6, 1.4), (-78.6, 2.6), (-77.4, 3.9),
            (-77.4, 6.2), (-78.1, 7.3)],
    "groenland": [(-56, 72), (-54.5, 69), (-53, 66.5), (-50.5, 63.5), (-48.6, 61), (-45, 59.8),
                  (-42.5, 60.5), (-41, 63.3), (-38, 65.5), (-31.5, 68.2), (-24.5, 70.5), (-22, 72)],
    "terre_neuve": [(-59.4, 47.6), (-57.5, 51.5), (-55.6, 51.6), (-55.6, 49.6), (-53.4, 48.5), (-52.6, 47.4),
                    (-53.7, 46.6), (-56, 47.2), (-58.4, 47.6)],
}
AMERICA_ISLANDS = {
    "cuba": [(-85, 22), (-83, 23.3), (-80.5, 23.6), (-77.6, 22.2), (-74.1, 20.3), (-75.4, 19.7),
             (-77.7, 19.8), (-78.5, 21.1), (-81.5, 22.1), (-84, 21.7)],
    "hispaniola": [(-74.5, 20), (-72.5, 20.1), (-70, 19.8), (-68.3, 18.7), (-68.6, 18.1), (-71.5, 17.6),
                   (-74.5, 18.2)],
    "jamaique": [(-78.4, 18.5), (-76.2, 18.4), (-76.3, 17.8), (-78.3, 17.9)],
    "porto_rico": [(-67.3, 18.6), (-65.6, 18.6), (-65.6, 17.9), (-67.3, 17.9)],
    "bahamas": [(-78.2, 26.8), (-77, 26.6), (-77.4, 24.2), (-78.3, 24.6)],
    "trinite": [(-61.9, 10.9), (-60.9, 10.9), (-61, 10), (-61.9, 10.1)],
    "malouines": [(-61.4, -51.2), (-58, -51.3), (-58.2, -52.2), (-61.2, -52.1)],
}
AMERICA_WATER = {
    "baie_hudson": [(-95, 58.8), (-92.4, 57), (-88, 56.3), (-82.5, 55.1), (-80, 51.3), (-78.8, 52.6),
                    (-77, 55.6), (-76.8, 58.5), (-77.6, 60.9), (-79, 62.6), (-82.5, 64.2), (-86.5, 64.4),
                    (-90.5, 63.8), (-93.5, 61.6), (-94.9, 60)],
    "detroit_hudson": [(-79, 61.3), (-64.6, 60.6), (-63.8, 62), (-65.5, 63.6), (-79.5, 63.4)],
    "saint_laurent": [(-71.5, 46.8), (-69, 48.2), (-66, 49.4), (-64.7, 48.7), (-68.5, 47.6), (-71, 46.3)],
}
# (polyligne, force) : 2 = montagnes, 1 = collines
AMERICA_RIDGES = [
    ([(-129, 64), (-124, 58), (-118, 52), (-114, 47), (-110, 43), (-107, 38), (-105.5, 34)], 2),
    ([(-121.5, 49), (-122, 44), (-120, 38.5), (-118.2, 35.5)], 2),
    ([(-108.5, 30), (-105.5, 25), (-102, 20.5), (-98, 18), (-94, 17)], 2),
    ([(-91.5, 15.4), (-87.5, 14), (-84.5, 11), (-82.8, 9)], 1),
    ([(-73.5, 9.5), (-75.6, 5.5), (-77.6, 1), (-78.4, -3), (-77, -8.5), (-73.5, -13), (-70.5, -17),
      (-68.8, -22), (-69.6, -28), (-70.2, -33), (-71, -38), (-71.8, -43), (-72.8, -48), (-73.2, -52)], 2),
    ([(-84.5, 34), (-81.6, 36.6), (-78.6, 39.4), (-75.5, 42), (-72, 44.2), (-69.5, 46)], 1),
    ([(-47, -14), (-44.5, -18.5), (-42.5, -21)], 1),
    ([(-104, 18.8), (-99, 19.2), (-97, 19.6)], 2),
]
# régions climatiques : (lon0, lon1, lat0, lat1, effet humidité, désert forcé)
AMERICA_CLIMATE = [
    (-118, -103, 23, 38, -0.6, True),       # Sonora, Mojave, Grand Bassin
    (-122, -106, 38, 46, -0.35, False),     # Grand Bassin
    (-105, -95, 30, 50, -0.25, False),      # Grandes Plaines
    (-72.5, -68.5, -30, -16, -0.7, True),   # Atacama
    (-72, -63, -52, -38, -0.45, False),     # Patagonie
    (-45, -36, -12, -4, -0.3, False),       # Sertão
    (-76, -48, -14, 5, 0.2, False),         # Amazonie
    (-75, -52, 0, 12, 0.25, False),         # Llanos, Guyanes
    (-66, -50, -36, -18, 0.3, False),       # Chaco, Pampa
    (-128, -120, 44, 60, 0.3, False),       # côte pacifique humide
    (-92, -78, 6, 20, 0.2, False),          # Amérique centrale
]
NATION_TARGETS = {"france": (-62, 48.5), "angleterre": (-76.5, 36.5), "espagne": (-71, 18.8),
                  "hollande": (-55, 5.8)}
TRIBE_REGIONS = {"iroquois": (-75, 45), "cherokee": (-85, 34), "sioux": (-99, 45), "apache": (-108, 31),
                 "azteque": (-98, 19), "arawak": (-66, 8), "inca": (-73, -14), "tupi": (-47, -12)}


def _seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = 0.0 if dx == dy == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def generate_americas(seed, nation="france", target=None):
    rng = random.Random(seed)
    W, H = MAP_W, MAP_H
    S = 6                                   # suréchantillonnage du tracé des côtes

    def raster(shapes, surf, col):
        for pts in shapes.values():
            pygame.draw.polygon(surf, col, [(ll_to_xy(lo, la)[0] * S, ll_to_xy(lo, la)[1] * S) for lo, la in pts])

    big = pygame.Surface((W * S, H * S))
    big.fill((0, 0, 0))
    raster(AMERICA_SHAPES, big, (255, 255, 255))
    raster(AMERICA_WATER, big, (0, 0, 0))
    isl = pygame.Surface((W * S, H * S))
    isl.fill((0, 0, 0))
    raster(AMERICA_ISLANDS, isl, (255, 255, 255))
    cov = pygame.transform.smoothscale(big, (W, H))
    icov = pygame.transform.smoothscale(isl, (W, H))
    n_coast = Fractal(rng, [(5, 0.6), (2, 0.4)])
    n_moist = Fractal(rng, [(8, 0.45), (4, 0.35), (2, 0.2)])
    n_temp = Fractal(rng, [(11, 0.7), (5, 0.3)])
    n_forest = Fractal(rng, [(7, 0.6), (3, 0.4)])
    n_elev = Fractal(rng, [(6, 0.6), (3, 0.4)])
    land = [[False] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            c = cov.get_at((x, y))[0] / 255
            v = c + (n_coast(x, y) - 0.5) * 0.45
            land[y][x] = v > 0.5 or icov.get_at((x, y))[0] > 60
            if y == 0 or y == H - 1:
                land[y][x] = True
    # mers fermées (hors baie d'Hudson, reliée par son détroit) → terre
    seen = [[False] * W for _ in range(H)]
    stack = [(x, y) for y in range(1, H - 1) for x in (0, W - 1) if not land[y][x]]
    for x, y in stack:
        seen[y][x] = True
    while stack:
        x, y = stack.pop()
        for dx, dy in DIRS8:
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and not seen[ny][nx] and not land[ny][nx]:
                seen[ny][nx] = True
                stack.append((nx, ny))
    for y in range(H):
        for x in range(W):
            if not land[y][x] and not seen[y][x]:
                land[y][x] = True
    ridges = [([ll_to_xy(*p) for p in line], k) for line, k in AMERICA_RIDGES]
    terrain = [[OCEAN] * W for _ in range(H)]
    forest = [[False] * W for _ in range(H)]
    relief = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if not land[y][x]:
                continue
            lon, lat = xy_to_ll(x, y)
            if y == 0 or y == H - 1:
                terrain[y][x] = ARCTIC
                continue
            temp = 1 - abs(lat) / 72 + (n_temp(x, y) - 0.5) * 0.18
            m = max(0.0, min(1.0, (n_moist(x, y) - 0.5) * 1.9 + 0.5))
            desert = False
            for lo0, lo1, la0, la1, dm, forced in AMERICA_CLIMATE:
                if lo0 <= lon <= lo1 and la0 <= lat <= la1:
                    m = max(0.0, min(1.0, m + dm))
                    desert = desert or forced
            if temp < 0.07:
                t = ARCTIC
            elif temp < 0.21:
                t = TUNDRA
            elif desert:
                t = DESERT if m < 0.55 else PLAINS
            elif temp < 0.5:
                t = PLAINS if m < 0.38 else PRAIRIE if m < 0.55 else GRASS if m < 0.75 else MARSH
            elif temp < 0.76:
                t = DESERT if m < 0.18 else PLAINS if m < 0.36 else GRASS if m < 0.52 else \
                    PRAIRIE if m < 0.74 else MARSH
            else:
                t = DESERT if m < 0.16 else SAVANNAH if m < 0.64 else SWAMP
            terrain[y][x] = t
            # relief
            px, py = x + 0.5, y + 0.5
            for pts, k in ridges:
                d = min(_seg_dist(px, py, *pts[i], *pts[i + 1]) for i in range(len(pts) - 1))
                e = n_elev(x, y)
                if k == 2 and d < 0.55 + e * 0.8 and t != ARCTIC:
                    relief[y][x] = 2
                elif d < (0.8 if k == 1 else 1.5) + e * 0.7 and t != ARCTIC:
                    relief[y][x] = max(relief[y][x], 1)
            if relief[y][x] == 0 and n_elev((x * 1.3) % MAP_W, y) > 0.84 and t not in (MARSH, SWAMP, ARCTIC):
                relief[y][x] = 1
            f = n_forest(x, y) + (0.15 if m > 0.6 else 0) - (0.2 if desert else 0) \
                + (0.25 if -76 <= lon <= -48 and -14 <= lat <= 5 else 0)
            if relief[y][x] < 2 and t not in (ARCTIC, DESERT):
                forest[y][x] = f > 0.46
            elif t == DESERT:
                forest[y][x] = f > 0.75
    return _finish_world(rng, land, terrain, forest, relief, americas_start(land, nation, target))


def americas_coast(land, lon, lat, avoid=()):
    """Case de terre côtière la plus proche d'un point géographique."""
    tx, ty = ll_to_xy(lon, lat)
    best = None
    for y in range(2, MAP_H - 2):
        for x in range(MAP_W):
            if not land[y][x] or (x, y) in avoid:
                continue
            if not any(0 <= x + dx < MAP_W and 0 <= y + dy < MAP_H and not land[y + dy][x + dx]
                       for dx, dy in DIRS8):
                continue
            d = math.hypot(x + 0.5 - tx, y + 0.5 - ty)
            if best is None or d < best[0]:
                best = (d, x, y)
    return (best[1], best[2]) if best else (MAP_W // 2, MAP_H // 2)


START_REGIONS = [
    ("historique", "Selon votre nation", None),
    ("saint_laurent", "Saint-Laurent", (-62, 48.5)),
    ("nouvelle_angleterre", "Nouvelle-Angleterre", (-69.5, 42.5)),
    ("virginie", "Virginie", (-76.5, 36.5)),
    ("floride", "Floride", (-80.2, 27.5)),
    ("golfe", "Golfe du Mexique", (-91, 28.5)),
    ("yucatan", "Yucatán", (-88, 20)),
    ("caraibes", "Caraïbes", (-71, 18.8)),
    ("guyanes", "Guyanes", (-55, 5.8)),
    ("bresil", "Brésil", (-37, -10)),
    ("plata", "Rio de la Plata", (-56, -35)),
    ("hasard", "Au hasard", None),
]


def start_target(choice, nation, seed):
    """Point géographique (longitude, latitude) visé pour l'arrivée du joueur."""
    if isinstance(choice, tuple) and choice and choice[0] == "custom":
        return choice[1]
    if choice == "hasard":
        regions = [r for r in START_REGIONS if r[2]]
        return random.Random(seed ^ 0xA11).choice(regions)[2]
    for key, _, target in START_REGIONS:
        if key == choice and target:
            return target
    return NATION_TARGETS.get(nation, (-62, 48.5))


def americas_start(land, nation, target=None):
    """Le navire du joueur arrive par la mer, au large du point choisi (ou de sa région historique)."""
    cx, cy = americas_coast(land, *(target or NATION_TARGETS.get(nation, (-62, 48.5))))
    best = None
    for y in range(max(1, cy - 9), min(MAP_H - 1, cy + 10)):
        for x in range(max(0, cx - 9), min(MAP_W, cx + 10)):
            if land[y][x]:
                continue
            near = min((max(abs(x - a), abs(y - b)) for b in range(y - 4, y + 5) for a in range(x - 4, x + 5)
                        if 0 <= a < MAP_W and 0 <= b < MAP_H and land[b][a]), default=9)
            if near < 2:
                continue
            score = abs(near - 3) * 2 + math.hypot(x - cx, y - cy) * 0.6 + (0.5 if x < cx else 0)
            if best is None or score < best[0]:
                best = (score, x, y)
    return (best[1], best[2]) if best else (min(MAP_W - 2, cx + 4), cy)


def _finish_world(rng, land, terrain, forest, relief, start):
    """Haute mer et rumeurs, communs aux deux générateurs."""
    W, H = MAP_W, MAP_H
    dist = [[99] * W for _ in range(H)]
    q = [(x, y) for y in range(H) for x in range(W) if land[y][x]]
    for x, y in q:
        dist[y][x] = 0
    i = 0
    while i < len(q):
        x, y = q[i]
        i += 1
        for dx, dy in DIRS8:
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and dist[ny][nx] > dist[y][x] + 1:
                dist[ny][nx] = dist[y][x] + 1
                q.append((nx, ny))
    for y in range(H):
        for x in range(W):
            if not land[y][x] and dist[y][x] >= 3:
                terrain[y][x] = HIGHSEAS
    rumours = set()
    cands = [(x, y) for y in range(2, H - 2) for x in range(W)
             if land[y][x] and terrain[y][x] != ARCTIC and relief[y][x] < 2]
    rng.shuffle(cands)
    for c in cands:
        if all(max(abs(c[0] - r[0]), abs(c[1] - r[1])) >= 4 for r in rumours):
            rumours.add(c)
        if len(rumours) >= 34:
            break
    return dict(terrain=terrain, forest=forest, relief=relief, rumours=rumours, start=start)


# ---------------------------------------------------------------------------
#  Pixel art : sprites
# ---------------------------------------------------------------------------
PAL = {
    'k': (34, 26, 20), 's': (232, 184, 142), 'S': (196, 146, 108), 'h': (72, 46, 26),
    'b': (130, 86, 48), 'B': (88, 58, 32), 'w': (244, 240, 228), 'W': (200, 196, 184),
    'g': (160, 160, 156), 'G': (92, 92, 96), 'y': (226, 186, 64), 'r': (180, 46, 40),
    'l': (182, 150, 100), 'L': (140, 112, 72), 'm': (200, 202, 210), 'o': (146, 98, 54),
    'O': (98, 64, 34), 'c': (60, 40, 24),
}

SPR_COLON = [
    "......kkkk......",
    ".....khhhhk.....",
    "....kkkkkkkk....",
    ".....kssssk.....",
    ".....ksSssk.....",
    "......kssk......",
    "....kbbbbbbk....",
    "...kbbbwwbbbk...",
    "...ksbbbbbbsk...",
    "...ksbbbbbbsk...",
    "....kbbbbbbk....",
    "....kBBBBBBk....",
    ".....kll.llk....",
    ".....kll.llk....",
    ".....kBB.BBk....",
    ".....kkk.kkk....",
]

SPR_SOLDAT = [
    "......kkkk...m..",
    ".....kNNNNk..m..",
    "....kkkkkkkk.G..",
    ".....kssssk..G..",
    ".....ksSssk..G..",
    "......kssk...G..",
    "....knnnnnnk.G..",
    "...knnwnnwnnkG..",
    "...ksnnwwnnssk..",
    "...ksnnnnnnk.o..",
    "....knnnnnnk.o..",
    "....kwwwwwwk.O..",
    ".....kww.wwk....",
    ".....kww.wwk....",
    ".....kBB.BBk....",
    ".....kkk.kkk....",
]

SPR_PIONNIER = [
    "......kkkk......",
    ".....khhhhk.....",
    "....kkkkkkkk....",
    ".....kssssk..o..",
    ".....ksSssk..o..",
    "......kssk...o..",
    "....kllllllk.o..",
    "...kllrrrrllko..",
    "...ksllllllsso..",
    "...ksllllllk.o..",
    "....kllllllk.o..",
    "....kBBBBBBkmmm.",
    ".....kbb.bbkmmm.",
    ".....kbb.bbk.m..",
    ".....kBB.BBk....",
    ".....kkk.kkk....",
]

SPR_CARAVELLE = [
    ".........k..........",
    ".........knnn.......",
    ".........knnn.......",
    ".........k..........",
    "....WwwwwkwwwwW.....",
    "...WwwwwwkwwwwwW....",
    "...WwwwwwkwwwwwW....",
    "...WwwwwwkwwwwwW....",
    "....WwwwwkwwwwW.....",
    "..k......k.......k..",
    ".OOk.....k......kOO.",
    ".OOOOOOOOOOOOOOOOOO.",
    "..OooyooooooooooyO..",
    "...OooooooooooooO...",
    "....OOOOOOOOOOOO....",
]

SPR_MARCHAND = [
    ".....k......k.......",
    ".....knn....knn.....",
    ".....knn....knn.....",
    "..WwwkwwW.WwwkwwwW..",
    ".WwwwkwwwWwwwkwwwwW.",
    ".WwwwkwwwWwwwkwwwwW.",
    ".WwwwkwwwWwwwkwwwwW.",
    "..WwwkwwW.WwwkwwwW..",
    ".....k......k.......",
    "k....k......k.....kk",
    "OOk..k......k...kOOO",
    "OOOOOOOOOOOOOOOOOOOO",
    ".OooyoooooyooooyooO.",
    "..OoooooooooooooooO.",
    "...OOOOOOOOOOOOOOO..",
]

SPR_GALION = [
    "...k.......k......k...",
    "...knn.....knn....knn.",
    "...knn.....knn....knn.",
    ".WwkwW...WwwkwwW.WwkwW",
    "WwwkwwW.WwwwkwwwWwwkwW",
    "WwwkwwW.WwwwkwwwWwwkwW",
    "WwwkwwW.WwwwkwwwWwwkwW",
    ".WwkwW...WwwkwwW.WwkwW",
    "...k.......k......k...",
    "OO.k.......k......k.OO",
    "OOOOk......k.....kOOOO",
    "OOOOOOOOOOOOOOOOOOOOOO",
    "OyoyoyoyoyoyoyoyoyoyoO",
    ".OooooooooooooooooooO.",
    "..OOOOOOOOOOOOOOOOOO..",
]

UNIT_SPRITE_ROWS = {"colon": SPR_COLON, "soldat": SPR_SOLDAT,
                    "pionnier": SPR_PIONNIER, "caravelle": SPR_CARAVELLE,
                    "marchand": SPR_MARCHAND, "galion": SPR_GALION,
                    "eclaireur": None, "missionnaire": None, "chariot": None}


def sprite_from(rows, coat=None, ncol=None, ndark=None):
    w = max(len(r) for r in rows)
    s = pygame.Surface((w, len(rows)), pygame.SRCALPHA)
    ncol, ndark = ncol or NATION_COL, ndark or NATION_DARK
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == '.':
                continue
            c = ncol if ch == 'n' else ndark if ch == 'N' else PAL[ch]
            if coat and ch == 'b':
                c = coat
            elif coat and ch == 'B':
                c = shade(coat, 0.7)
            s.set_at((x, y), c)
    return s


SPR_ECLAIREUR = [
    "....kkkk..........",
    "...khhhhk.........",
    "..kkkkkkkk........",
    "...kssssk.........",
    "....kssk......kk..",
    "..kbbbbbbk...kOOk.",
    "..ksbbbbsk..kOOOOk",
    "..kOOOOOOOOOOOOk.k",
    ".kOOOOOOOOOOOOOk..",
    "kOkOOOOOOOOOOOk...",
    "k.kOOOOOOOOOOk....",
    "...kOk.....kOk....",
    "...kOk.....kOk....",
    "...kOk.....kOk....",
    "...kkk.....kkk....",
]

SPR_MISSION = [
    "......kkkk......",
    ".....kccccck....",
    "....kcccccck....",
    "....kcsssck.....",
    "....kcsSsck.....",
    ".....kcssck.....",
    "....kccccccck...",
    "...kccccwcccck..",
    "...kscwwwwwcsk..",
    "...kscccwccck...",
    "....kccccccck...",
    "....kccccccck...",
    "....kcccccccck..",
    "...kccccccccck..",
    "...kkkkkkkkkkk..",
]

SPR_CHARIOT = [
    "....kkkkkkkkkk......",
    "...kwwwwwwwwwwk.....",
    "..kwwwwwwwwwwwwk....",
    "..kwwWwwwWwwwWwk....",
    "..kWWWWWWWWWWWWk....",
    ".kOOOOOOOOOOOOOOk.kk",
    ".kooooooooooooook.kO",
    ".kOOOOOOOOOOOOOOkkO.",
    "..kk..........kk....",
    ".kOOk........kOOk...",
    "kOooOk......kOooOk..",
    ".kOOk........kOOk...",
    "..kk..........kk....",
]

SPR_BRAVE = [
    "......r.........",
    "......kr........",
    ".....kkkk.......",
    "....kSSSSk......",
    "....kSssSk......",
    ".....kSSk.......",
    "...kSttttSk.....",
    "..kSSttttSSk....",
    "..kS.tttt.Sk....",
    "....kllllk......",
    "....kl..lk......",
    "....kS..Sk......",
    "....kS..Sk......",
    "....kk..kk......",
]


SPR_DRAGON = [
    "....kkkk.....m....",
    "...kNNNNk....G....",
    "..kkkkkkkk...G....",
    "...kssssk....G.kk.",
    "....kssk.....GkOOk",
    "..knnnnnnk..kOOOOk",
    "..ksnwwnsk.kOOOk.k",
    "..kOOOOOOOOOOOk...",
    ".kOOOOOOOOOOOOOk..",
    "kOkOOOOOOOOOOOk...",
    "k.kOOOOOOOOOOk....",
    "...kOk.....kOk....",
    "...kOk.....kOk....",
    "...kOk.....kOk....",
    "...kkk.....kkk....",
]

SPR_CANON = [
    "..................",
    "..................",
    "..................",
    "......kkkkkkkkk...",
    "....kkGGGGGGGGGkk.",
    "...kGGgggggggGGGGk",
    "...kGGGGGGGGGGGGkk",
    "....kkGGGGGGGkkk..",
    "....kOOkkkkkOk....",
    "...kOooOk.kOooOk..",
    "..kOoOOoOkOoOOoOk.",
    "..kOooooOkOooooOk.",
    "...kOooOk.kOooOk..",
    "....kkkk...kkkk...",
]

SPR_CORSAIRE = [
    ".........k..........",
    ".........kkkk.......",
    ".........kkkk.......",
    ".........k..........",
    "....GgggggkgggggG...",
    "...GgggggGkGgggggG..",
    "...GgggggGkGgggggG..",
    "...GgggggGkGgggggG..",
    "....GgggggkgggggG...",
    "..k......k.......k..",
    ".OOk.....k......kOO.",
    ".OOOOOOOOOOOOOOOOOO.",
    "..OokokokokokokokO..",
    "...OooooooooooooO...",
    "....OOOOOOOOOOOO....",
]

SPR_FREGATE = [
    "...k.......k......k...",
    "...knn.....knn....knn.",
    "...knn.....knn....knn.",
    ".WwkwW...WwwkwwW.WwkwW",
    "WwwkwwW.WwwwkwwwWwwkwW",
    "WwwkwwW.WwwwkwwwWwwkwW",
    ".WwkwW...WwwkwwW.WwkwW",
    "...k.......k......k...",
    "OO.k.......k......k.OO",
    "OOOOOOOOOOOOOOOOOOOOOO",
    "OkOkOkOkOkOkOkOkOkOkOO",
    "OyOyOyOyOyOyOyOyOyOyOO",
    ".OooooooooooooooooooO.",
    "..OOOOOOOOOOOOOOOOOO..",
]

UNIT_SPRITE_ROWS.update(eclaireur=SPR_ECLAIREUR, missionnaire=SPR_MISSION, chariot=SPR_CHARIOT,
                        dragon=SPR_DRAGON, artillerie=SPR_CANON, artillerie_ab=SPR_CANON,
                        corsaire=SPR_CORSAIRE, fregate=SPR_FREGATE, regulier=SPR_SOLDAT,
                        cavalerie=SPR_DRAGON, artillerie_royale=SPR_CANON)


def sprite_tribe(rows, col):
    """Sprite dont la couleur « t » est celle de la tribu."""
    w = max(len(r) for r in rows)
    s = pygame.Surface((w, len(rows)), pygame.SRCALPHA)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == '.':
                continue
            s.set_at((x, y), col if ch == 't' else (166, 100, 64) if ch == 'S' else PAL[ch])
    return s


def make_village_sprite(tribe):
    info = TRIBES[tribe]
    col, kind = info["col"], info["kind"]
    s = pygame.Surface((T, T), pygame.SRCALPHA)
    D = (48, 32, 18)
    pygame.draw.ellipse(s, (120, 96, 60, 150), (1, 12, 22, 11))
    if kind == "camp":
        for x0, y0, h in ((3, 19, 10), (12, 21, 12), (13, 13, 8)):
            pts = [(x0, y0), (x0 + 4, y0 - h), (x0 + 8, y0)]
            pygame.draw.polygon(s, D, [(x0 - 1, y0 + 1), (x0 + 4, y0 - h - 1), (x0 + 9, y0 + 1)])
            pygame.draw.polygon(s, (226, 206, 160), pts)
            pygame.draw.polygon(s, (190, 166, 120), [(x0 + 4, y0 - h), (x0 + 8, y0), (x0 + 4, y0)])
            pygame.draw.line(s, col, (x0 + 2, y0 - h // 3), (x0 + 6, y0 - h // 3), 2)
            pygame.draw.line(s, D, (x0 + 3, y0 - h - 2), (x0 + 4, y0 - h))
            pygame.draw.line(s, D, (x0 + 5, y0 - h - 2), (x0 + 4, y0 - h))
            pygame.draw.rect(s, D, (x0 + 3, y0 - 3, 2, 3))
        pygame.draw.circle(s, (240, 140, 40), (10, 21), 1)
    elif kind == "village":
        for x0, y0, w in ((2, 10, 11), (11, 15, 12), (3, 17, 8)):
            r = pygame.Rect(x0, y0, w, 6)
            pygame.draw.rect(s, D, r.inflate(2, 2), border_radius=3)
            pygame.draw.rect(s, (150, 112, 70), r, border_radius=3)
            pygame.draw.line(s, (186, 146, 96), (x0 + 2, y0 + 1), (x0 + w - 3, y0 + 1))
            for xx in range(x0 + 2, x0 + w - 1, 3):
                pygame.draw.line(s, (112, 80, 46), (xx, y0 + 2), (xx, y0 + 5))
            pygame.draw.rect(s, D, (x0 + w // 2, y0 + 3, 2, 3))
        pygame.draw.line(s, D, (20, 2), (20, 12))
        pygame.draw.rect(s, col, (21, 2, 3, 4))
    else:
        stone, dark, light = (176, 164, 140), (120, 110, 92), (210, 200, 176)
        for i, (w, h) in enumerate(((18, 4), (14, 4), (10, 4), (6, 3))):
            r = pygame.Rect(12 - w // 2, 20 - 4 * (i + 1), w, h)
            pygame.draw.rect(s, D, r.inflate(2, 2))
            pygame.draw.rect(s, stone, r)
            pygame.draw.line(s, light, r.topleft, (r.right - 1, r.top))
            pygame.draw.line(s, dark, (r.left, r.bottom - 1), (r.right - 1, r.bottom - 1))
        pygame.draw.line(s, (90, 80, 66), (12, 20), (12, 6), 2)
        pygame.draw.rect(s, col, (9, 2, 7, 3))
        pygame.draw.rect(s, D, (9, 2, 7, 3), 1)
        for hx in (1, 19):
            pygame.draw.rect(s, D, (hx, 16, 5, 5))
            pygame.draw.rect(s, (200, 180, 140), (hx + 1, 17, 3, 3))
    return s


def make_colony_sprite(flag=None):
    s = pygame.Surface((T, T), pygame.SRCALPHA)
    pygame.draw.ellipse(s, (128, 104, 66, 210), (0, 9, 24, 14))
    pygame.draw.ellipse(s, (152, 126, 82, 230), (2, 10, 20, 11))

    def house(x, y, roof):
        pygame.draw.rect(s, (60, 40, 24), (x - 1, y + 2, 9, 7))
        pygame.draw.rect(s, (218, 196, 148), (x, y + 3, 7, 5))
        pygame.draw.rect(s, (186, 162, 116), (x + 4, y + 3, 3, 5))
        pygame.draw.polygon(s, (60, 40, 24), [(x - 2, y + 3), (x + 3, y - 2), (x + 8, y + 3)])
        pygame.draw.polygon(s, roof, [(x - 1, y + 3), (x + 3, y - 1), (x + 7, y + 3)])
        pygame.draw.line(s, shade(roof, 1.3), (x, y + 2), (x + 3, y - 1))
        s.set_at((x + 2, y + 6), (60, 40, 24))
        s.set_at((x + 2, y + 7), (60, 40, 24))
        s.set_at((x + 5, y + 5), (70, 90, 120))

    house(4, 7, (158, 62, 42))
    house(12, 5, (130, 70, 40))
    house(9, 11, (166, 74, 46))
    # palissade
    for x in range(1, 23, 2):
        top = 15 if x in (1, 21) else 17
        pygame.draw.rect(s, (60, 40, 24), (x - 1, top - 1, 3, 23 - top))
        pygame.draw.rect(s, (148, 104, 58), (x, top, 1, 21 - top))
        pygame.draw.rect(s, (112, 76, 40), (x + 1, top, 1, 21 - top))
    # drapeau
    pygame.draw.line(s, (50, 34, 20), (20, 0), (20, 11))
    pygame.draw.rect(s, flag or NATION_COL, (21, 0, 3, 3))
    pygame.draw.rect(s, (240, 240, 230), (21, 3, 3, 1))
    return s


def make_rumour_sprite():
    s = pygame.Surface((T, T), pygame.SRCALPHA)
    stone, dark, light = (168, 164, 150), (88, 84, 76), (210, 206, 192)
    pygame.draw.ellipse(s, (60, 50, 30, 90), (3, 16, 18, 6))
    for cx, h in ((7, 9), (16, 6)):
        pygame.draw.rect(s, dark, (cx - 2, 19 - h, 5, h + 1))
        pygame.draw.rect(s, stone, (cx - 1, 19 - h, 3, h))
        pygame.draw.line(s, light, (cx - 1, 19 - h), (cx - 1, 18))
    pygame.draw.rect(s, dark, (4, 8, 8, 3))
    pygame.draw.rect(s, stone, (5, 9, 6, 1))
    for (x, y) in ((11, 18), (13, 19), (19, 18)):
        pygame.draw.rect(s, dark, (x, y, 3, 2))
        s.set_at((x, y), light)
    s.set_at((12, 15), (250, 220, 90))
    return s


def make_good_icon(g):
    """Petites icônes 16x16 des marchandises."""
    s = pygame.Surface((16, 16), pygame.SRCALPHA)
    D = (40, 28, 18)
    dr, rect, circ, line, poly = (pygame.draw, pygame.draw.rect, pygame.draw.circle,
                                  pygame.draw.line, pygame.draw.polygon)
    if g == "Nourriture":
        poly(s, (60, 120, 44), [(3, 15), (2, 6), (7, 12)])
        poly(s, (60, 120, 44), [(13, 15), (14, 6), (9, 12)])
        dr.ellipse(s, D, (4, 1, 8, 14))
        dr.ellipse(s, (236, 196, 60), (5, 2, 6, 12))
        for y in range(4, 13, 2):
            line(s, (196, 148, 30), (6, y), (9, y))
        poly(s, (84, 150, 56), [(5, 15), (7, 9), (8, 15)])
    elif g == "Sucre":
        for x in (3, 7, 11):
            rect(s, D, (x - 1, 1, 4, 15))
            rect(s, (126, 182, 74), (x, 2, 2, 14))
            for y in (5, 9, 13):
                line(s, (78, 120, 46), (x, y), (x + 1, y))
        line(s, (84, 150, 56), (5, 4), (1, 1))
        line(s, (84, 150, 56), (10, 6), (15, 2))
    elif g == "Tabac":
        poly(s, D, [(8, 0), (14, 6), (12, 13), (8, 15), (4, 13), (2, 6)])
        poly(s, (150, 120, 50), [(8, 1), (13, 6), (11, 12), (8, 14), (5, 12), (3, 6)])
        line(s, (98, 74, 30), (8, 2), (8, 14))
        for y in (5, 8, 11):
            line(s, (98, 74, 30), (8, y), (5, y - 2))
            line(s, (98, 74, 30), (8, y), (11, y - 2))
    elif g == "Coton":
        line(s, (110, 74, 40), (8, 15), (8, 9), 2)
        for c in ((5, 7), (11, 7), (8, 4), (8, 9)):
            circ(s, D, c, 4)
        for c in ((5, 7), (11, 7), (8, 4), (8, 9)):
            circ(s, (246, 244, 236), c, 3)
        s.set_at((6, 5), (255, 255, 255))
    elif g == "Fourrures":
        poly(s, D, [(3, 1), (13, 1), (15, 6), (13, 15), (3, 15), (1, 6)])
        poly(s, (140, 92, 52), [(4, 2), (12, 2), (14, 6), (12, 14), (4, 14), (2, 6)])
        for y in (5, 8, 11):
            line(s, (100, 62, 32), (5, y), (11, y))
        line(s, (176, 128, 80), (5, 3), (10, 3))
    elif g == "Bois":
        for y in (3, 9):
            rect(s, D, (1, y - 1, 13, 7))
            rect(s, (136, 90, 48), (2, y, 11, 5))
            line(s, (166, 116, 66), (2, y), (12, y))
            circ(s, D, (13, y + 2), 3)
            circ(s, (214, 178, 120), (13, y + 2), 2)
    elif g == "Minerai":
        poly(s, D, [(1, 14), (3, 6), (8, 3), (13, 5), (15, 14)])
        poly(s, (128, 124, 120), [(2, 13), (4, 7), (8, 4), (12, 6), (14, 13)])
        for c in ((6, 9), (10, 11), (9, 7)):
            rect(s, (176, 110, 70), (c[0], c[1], 2, 2))
        line(s, (170, 166, 160), (4, 7), (8, 4))
    elif g == "Argent":
        poly(s, D, [(1, 13), (4, 5), (12, 5), (15, 13)])
        poly(s, (196, 200, 210), [(2, 12), (5, 6), (11, 6), (14, 12)])
        line(s, (248, 250, 255), (5, 7), (10, 7))
        line(s, (150, 154, 166), (3, 12), (14, 12))
    elif g == "Rhum":
        dr.ellipse(s, D, (2, 1, 12, 15))
        dr.ellipse(s, (146, 96, 50), (3, 2, 10, 13))
        for y in (4, 12):
            line(s, (60, 56, 52), (3, y), (12, y), 2)
        line(s, (186, 132, 76), (6, 3), (6, 13))
    elif g == "Cigares":
        for i, y in enumerate((4, 8, 12)):
            rect(s, D, (1 + i, y - 2, 13, 4))
            rect(s, (126, 80, 40), (2 + i, y - 1, 11, 2))
            rect(s, (200, 60, 50), (8 + i, y - 1, 2, 2))
            s.set_at((2 + i, y - 1), (240, 160, 80))
    elif g == "Tissu":
        rect(s, D, (1, 3, 14, 11))
        rect(s, (196, 80, 96), (2, 4, 12, 9))
        for x in (5, 9, 13):
            line(s, (150, 50, 70), (x, 4), (x, 12))
        dr.ellipse(s, D, (0, 2, 5, 13))
        dr.ellipse(s, (226, 130, 140), (1, 3, 3, 11))
    elif g == "Manteaux":
        poly(s, D, [(4, 1), (12, 1), (15, 6), (13, 15), (3, 15), (1, 6)])
        poly(s, (110, 70, 40), [(5, 2), (11, 2), (14, 6), (12, 14), (4, 14), (2, 6)])
        line(s, (230, 220, 200), (8, 2), (8, 14))
        poly(s, (230, 220, 200), [(5, 2), (8, 6), (11, 2)])
    elif g == "Outils":
        line(s, D, (3, 14), (11, 4), 3)
        line(s, (160, 112, 60), (3, 14), (11, 4), 1)
        rect(s, D, (8, 0, 8, 6))
        rect(s, (150, 152, 160), (9, 1, 6, 4))
        line(s, (220, 222, 230), (9, 1), (14, 1))
    elif g == "Mousquets":
        line(s, D, (1, 15), (15, 1), 3)
        line(s, (120, 122, 130), (5, 11), (15, 1), 1)
        line(s, (140, 92, 46), (1, 15), (6, 10), 2)
        s.set_at((15, 0), (230, 230, 240))
    elif g == "Savoir":
        rect(s, D, (1, 3, 14, 11))
        rect(s, (150, 40, 40), (2, 4, 12, 9))
        rect(s, (240, 230, 200), (3, 5, 10, 6))
        line(s, D, (8, 4), (8, 12))
        for y in (7, 9):
            line(s, (140, 120, 90), (4, y), (7, y))
            line(s, (140, 120, 90), (9, y), (12, y))
    elif g == "Chevaux":
        poly(s, D, [(3, 15), (4, 6), (8, 1), (12, 2), (15, 7), (13, 9), (9, 7), (10, 15)])
        poly(s, (150, 100, 56), [(4, 14), (5, 6), (8, 2), (12, 3), (14, 7), (13, 8), (9, 6), (9, 14)])
        line(s, (70, 44, 24), (5, 6), (8, 2), 2)
        s.set_at((11, 4), D)
    elif g == "Marteaux":
        line(s, D, (2, 15), (10, 6), 3)
        line(s, (176, 124, 66), (2, 15), (10, 6), 1)
        poly(s, D, [(6, 2), (11, 0), (15, 5), (12, 8)])
        poly(s, (130, 132, 140), [(7, 2), (11, 1), (14, 5), (12, 7)])
    elif g == "Cloches":
        poly(s, D, [(8, 0), (12, 4), (13, 12), (3, 12), (4, 4)])
        poly(s, (232, 186, 60), [(8, 1), (11, 4), (12, 11), (4, 11), (5, 4)])
        rect(s, D, (2, 11, 12, 3))
        rect(s, (200, 150, 40), (3, 12, 10, 1))
        circ(s, D, (8, 14), 2)
        line(s, (255, 230, 140), (6, 4), (6, 10))
    elif g == "Croix":
        rect(s, D, (6, 0, 5, 16))
        rect(s, D, (2, 4, 13, 5))
        rect(s, (240, 230, 200), (7, 1, 3, 14))
        rect(s, (240, 230, 200), (3, 5, 11, 3))
        line(s, (200, 170, 90), (9, 1), (9, 14))
    return s


# ---------------------------------------------------------------------------
#  Pixel art : terrains
# ---------------------------------------------------------------------------
def make_texture(tid, rng):
    base = TERRAIN[tid]["col"]
    s = pygame.Surface((T, T))
    pa = pygame.PixelArray(s)
    for y in range(T):
        for x in range(T):
            pa[x, y] = shade(base, 1 + rng.uniform(-0.055, 0.055))
    del pa
    if tid in WATER:
        light = shade(base, 1.22)
        dark = shade(base, 0.86)
        for _ in range(6):
            x, y = rng.randrange(T - 5), rng.randrange(1, T - 1)
            pygame.draw.line(s, light, (x, y), (x + 3, y))
            pygame.draw.line(s, dark, (x + 1, y + 1), (x + 4, y + 1))
    elif tid in (GRASS, PRAIRIE, PLAINS, SAVANNAH):
        light, dark = shade(base, 1.18), shade(base, 0.8)
        for _ in range(14):
            x, y = rng.randrange(T), rng.randrange(1, T)
            s.set_at((x, y), dark)
            s.set_at((x, y - 1), light)
        if tid == PLAINS:
            for _ in range(5):
                x, y = rng.randrange(1, T - 1), rng.randrange(2, T)
                pygame.draw.line(s, (214, 196, 110), (x, y), (x, y - 2))
        if tid == PRAIRIE:
            for _ in range(3):
                s.set_at((rng.randrange(T), rng.randrange(T)), (236, 220, 120))
    elif tid == DESERT:
        light, dark = shade(base, 1.08), shade(base, 0.88)
        for _ in range(4):
            x, y = rng.randrange(T - 7), rng.randrange(2, T - 1)
            pygame.draw.line(s, dark, (x, y), (x + 5, y))
            pygame.draw.line(s, light, (x + 1, y - 1), (x + 4, y - 1))
    elif tid in (MARSH, SWAMP):
        water = (64, 104, 112) if tid == MARSH else (48, 78, 80)
        for _ in range(5 if tid == MARSH else 8):
            x, y = rng.randrange(T - 4), rng.randrange(T - 2)
            pygame.draw.rect(s, water, (x, y, rng.randint(2, 4), 1 + (tid == SWAMP)))
        reed = shade(base, 0.62)
        for _ in range(10):
            x, y = rng.randrange(T), rng.randrange(2, T)
            pygame.draw.line(s, reed, (x, y), (x, y - 2))
    elif tid == TUNDRA:
        for _ in range(6):
            x, y = rng.randrange(T - 2), rng.randrange(T - 1)
            pygame.draw.rect(s, (122, 120, 114), (x, y, 2, 1))
            s.set_at((x, y), (176, 174, 166))
        for _ in range(8):
            s.set_at((rng.randrange(T), rng.randrange(T)), (172, 168, 120))
    elif tid == ARCTIC:
        for _ in range(5):
            x, y = rng.randrange(T - 6), rng.randrange(T)
            pygame.draw.line(s, (200, 212, 228), (x, y), (x + 5, y))
    return s


def make_edge(color, alphas, side):
    """Bandeau en dégradé collé à un bord (N, S, E, W) ou dans un coin (NE...)."""
    s = pygame.Surface((T, T), pygame.SRCALPHA)
    n = len(alphas)
    if len(side) == 1:
        for d, a in enumerate(alphas):
            c = color + (a,)
            if side == 'N':
                pygame.draw.line(s, c, (0, d), (T - 1, d))
            elif side == 'S':
                pygame.draw.line(s, c, (0, T - 1 - d), (T - 1, T - 1 - d))
            elif side == 'W':
                pygame.draw.line(s, c, (d, 0), (d, T - 1))
            else:
                pygame.draw.line(s, c, (T - 1 - d, 0), (T - 1 - d, T - 1))
    else:
        cx = 0 if 'W' in side else T - 1
        cy = 0 if 'N' in side else T - 1
        for y in range(T):
            for x in range(T):
                d = int(math.hypot(x - cx, y - cy))
                if d < n:
                    s.set_at((x, y), color + (alphas[d],))
    return s


SIDES = {'N': (0, -1), 'S': (0, 1), 'W': (-1, 0), 'E': (1, 0)}
CORNERS = {'NW': (-1, -1), 'NE': (1, -1), 'SW': (-1, 1), 'SE': (1, 1)}


def draw_tree(s, x, y, style, rng):
    trunk = (86, 58, 32)
    if style == "conifer":
        dark, mid, light = (26, 66, 42), (38, 88, 54), (66, 120, 74)
        pygame.draw.line(s, trunk, (x, y), (x, y - 1))
        pygame.draw.polygon(s, (18, 44, 28), [(x - 4, y - 1), (x, y - 10), (x + 4, y - 1)])
        pygame.draw.polygon(s, mid, [(x - 3, y - 2), (x, y - 9), (x + 3, y - 2)])
        pygame.draw.line(s, dark, (x + 1, y - 3), (x + 2, y - 2))
        pygame.draw.line(s, light, (x - 1, y - 4), (x, y - 8))
    elif style in ("decid", "decid_dark"):
        if style == "decid":
            dark, mid, light = (34, 78, 30), (56, 116, 44), (98, 152, 66)
        else:
            dark, mid, light = (28, 62, 34), (44, 90, 48), (74, 120, 66)
        pygame.draw.line(s, trunk, (x, y), (x, y - 2))
        pygame.draw.circle(s, (20, 42, 20), (x, y - 5), 4)
        pygame.draw.circle(s, mid, (x, y - 5), 3)
        pygame.draw.line(s, dark, (x - 2, y - 3), (x + 2, y - 3))
        s.set_at((x - 1, y - 7), light)
        s.set_at((x - 2, y - 6), light)
        s.set_at((x, y - 7), light)
    elif style == "palm":
        pygame.draw.line(s, (110, 78, 42), (x, y), (x + 1, y - 6))
        top = (x + 1, y - 7)
        green, dark = (64, 132, 50), (36, 86, 34)
        for dx, dy in ((-4, 1), (4, 1), (-3, -2), (3, -2), (0, -3)):
            pygame.draw.line(s, dark, (top[0], top[1] + 1), (top[0] + dx, top[1] + dy + 1))
            pygame.draw.line(s, green, top, (top[0] + dx, top[1] + dy))
    elif style == "jungle":
        pygame.draw.circle(s, (18, 44, 26), (x, y - 4), 5)
        pygame.draw.circle(s, (40, 100, 52), (x, y - 4), 4)
        pygame.draw.circle(s, (56, 124, 62), (x - 1, y - 5), 2)
        pygame.draw.line(s, (60, 46, 30), (x - 3, y), (x - 1, y - 2))
        pygame.draw.line(s, (60, 46, 30), (x + 3, y), (x + 1, y - 2))
    elif style == "scrub":
        pygame.draw.ellipse(s, (88, 92, 48), (x - 3, y - 3, 6, 4))
        s.set_at((x - 1, y - 3), (132, 136, 72))


def draw_hills(s, ox, oy, base, rng):
    body = mix(base, (136, 108, 68), 0.55)
    light = shade(body, 1.2)
    dark = shade(body, 0.74)
    outline = shade(body, 0.48)
    mounds = [(ox + 7 + rng.randint(-2, 2), oy + 13 + rng.randint(-2, 1), rng.randint(5, 7), rng.randint(4, 6)),
              (ox + 16 + rng.randint(-2, 2), oy + 18 + rng.randint(-1, 2), rng.randint(6, 8), rng.randint(5, 7))]
    if rng.random() < 0.5:
        mounds.insert(0, (ox + 17 + rng.randint(-1, 2), oy + 9, rng.randint(4, 5), rng.randint(3, 4)))
    for cx, cy, w, h in mounds:
        pts = [(cx + w * math.cos(a), cy - h * math.sin(a)) for a in
               [i * math.pi / 12 for i in range(13)]]
        pygame.draw.polygon(s, body, pts)
        pygame.draw.polygon(s, light, [p for p in pts if p[0] <= cx] + [(cx - 1, cy)])
        pygame.draw.polygon(s, dark, [(cx + 2, cy)] + [p for p in pts if p[0] >= cx + 2])
        pygame.draw.lines(s, outline, False, pts)
        s.set_at((int(cx - w / 3), int(cy - h * 0.6)), shade(light, 1.15))


def draw_mountains(s, ox, oy, rng):
    rock, dark, light, snow = (138, 132, 124), (88, 84, 80), (178, 172, 162), (244, 246, 250)
    outline = (52, 48, 46)
    peaks = [(ox + 6 + rng.randint(-1, 2), oy + 17 + rng.randint(-1, 1), rng.randint(5, 7), rng.randint(9, 13)),
             (ox + 16 + rng.randint(-2, 1), oy + 20 + rng.randint(-1, 1), rng.randint(6, 8), rng.randint(12, 16))]
    if rng.random() < 0.6:
        peaks.append((ox + 9 + rng.randint(-1, 3), oy + 23, rng.randint(5, 6), rng.randint(6, 9)))
    for cx, cy, w, h in peaks:
        top = (cx, cy - h)
        pygame.draw.polygon(s, outline, [(cx - w - 1, cy + 1), top, (cx + w + 1, cy + 1)])
        pygame.draw.polygon(s, rock, [(cx - w, cy), top, (cx + w, cy)])
        pygame.draw.polygon(s, dark, [top, (cx + w, cy), (cx + 1, cy)])
        pygame.draw.line(s, light, (cx - w + 2, cy - 1), (cx - 1, cy - h + 2))
        if h >= 10:
            sn = rng.randint(3, 5)
            pygame.draw.polygon(s, snow, [top, (cx - sn + 1, cy - h + sn), (cx - 1, cy - h + sn - 1),
                                          (cx + 1, cy - h + sn + 1), (cx + sn - 1, cy - h + sn)])
            pygame.draw.line(s, (200, 206, 216), top, (cx + sn - 1, cy - h + sn))


# ---------------------------------------------------------------------------
#  Le jeu
# ---------------------------------------------------------------------------
# ===========================================================================
#  ILLUSTRATIONS — rendu « illustré moderne »
#  Tout est dessiné par le programme : formes vectorielles suréchantillonnées
#  puis lissées (anticrénelage), dégradés et masques adoucis pour la carte.
# ===========================================================================
SSAA = 3                   # facteur de suréchantillonnage des dessins

PALETTE = {
    OCEAN: (40, 104, 166), HIGHSEAS: (24, 62, 118), PLAINS: (198, 184, 104), GRASS: (112, 166, 70),
    PRAIRIE: (162, 176, 84), SAVANNAH: (196, 168, 86), DESERT: (230, 208, 150), TUNDRA: (160, 168, 146),
    MARSH: (112, 142, 98), SWAMP: (82, 112, 78), ARCTIC: (238, 243, 250),
}
WATER_DEPTH = [(84, 166, 204), (58, 136, 190), (44, 112, 172), (34, 92, 156), (28, 78, 142)]
SAND = (226, 210, 156)


def h32(*vals):
    """Petit hachage déterministe (pour des détails stables d'un rendu à l'autre)."""
    h = 2166136261
    for v in vals:
        h = ((h ^ (v & 0xffffffff)) * 16777619) & 0xffffffff
    return h


class Pen:
    """Dessine en coordonnées logiques (largeur = box), suréchantillonné, puis lissé."""

    def __init__(self, w, h, box=100, outline=True):
        self.outline = outline
        self.w, self.h = max(1, int(w)), max(1, int(h))
        self.k = SSAA * w / box
        self.s = pygame.Surface((self.w * SSAA, self.h * SSAA), pygame.SRCALPHA)

    def p(self, pt):
        return (int(pt[0] * self.k), int(pt[1] * self.k))

    def _w(self, width):
        return 0 if not width else max(1, int(width * self.k))

    def poly(self, col, pts, width=0):
        if len(pts) >= 3:
            pygame.draw.polygon(self.s, col, [self.p(q) for q in pts], self._w(width))

    def circle(self, col, c, r, width=0):
        pygame.draw.circle(self.s, col, self.p(c), max(1, int(r * self.k)), self._w(width))

    def ellipse(self, col, x, y, w, h, width=0):
        r = pygame.Rect(int(x * self.k), int(y * self.k), max(1, int(w * self.k)), max(1, int(h * self.k)))
        pygame.draw.ellipse(self.s, col, r, self._w(width))

    def line(self, col, a, b, width=1):
        pygame.draw.line(self.s, col, self.p(a), self.p(b), max(1, int(width * self.k)))

    def lines(self, col, pts, width=1):
        pygame.draw.lines(self.s, col, False, [self.p(q) for q in pts], max(1, int(width * self.k)))

    def rect(self, col, x, y, w, h, radius=0, width=0):
        r = pygame.Rect(int(x * self.k), int(y * self.k), max(1, int(w * self.k)), max(1, int(h * self.k)))
        pygame.draw.rect(self.s, col, r, self._w(width), border_radius=int(radius * self.k))

    @staticmethod
    def arc(cx, cy, rx, ry, a0, a1, n=18):
        return [(cx + rx * math.cos(a0 + (a1 - a0) * i / n), cy - ry * math.sin(a0 + (a1 - a0) * i / n))
                for i in range(n + 1)]

    def done(self):
        img = pygame.transform.smoothscale(self.s, (self.w, self.h))
        if STYLE == "pixel":
            return pixelize(img, self.outline)
        return img


SHADOW = (0, 0, 0, 70)


# --------------------------------------------------------------- végétation
TREE_PAL = {
    "decid":      ((38, 86, 34), (64, 128, 48), (110, 170, 74)),
    "decid_dark": ((30, 66, 38), (48, 98, 54), (84, 136, 76)),
    "jungle":     ((24, 78, 40), (40, 116, 56), (86, 162, 82)),
    "conifer":    ((22, 60, 44), (36, 92, 62), (72, 132, 92)),
    "palm":       ((40, 98, 44), (70, 142, 58), (124, 184, 84)),
    "scrub":      ((86, 92, 50), (122, 128, 70), (168, 170, 104)),
}


def art_tree(style, size, rng):
    p = Pen(size, size * 1.25, outline=False)
    dark, mid, light = TREE_PAL.get(style, TREE_PAL["decid"])
    trunk, trunk_d = (110, 76, 44), (78, 52, 30)
    p.ellipse(SHADOW, 18, 108, 66, 14)
    if style == "conifer":
        p.rect(trunk_d, 45, 92, 10, 24)
        layers = [(50, 22, 18, 40), (50, 40, 26, 64), (50, 60, 34, 92)]
        for cx, top, half, base in layers:
            p.poly(dark, [(cx - half - 3, base + 2), (cx, top - 3), (cx + half + 3, base + 2)])
        for cx, top, half, base in layers:
            p.poly(mid, [(cx - half, base), (cx, top), (cx + half, base)])
            p.poly(light, [(cx - half + 4, base - 3), (cx, top + 4), (cx - 2, base - 6)])
    elif style == "palm":
        trunk_pts = [(52, 112), (50, 90), (47, 70), (46, 52), (48, 38)]
        p.lines(trunk_d, trunk_pts, 9)
        p.lines(trunk, trunk_pts, 6)
        top = (48, 36)
        for ang in (200, 160, 235, 125, 270, 95, 305):
            a = math.radians(ang + rng.uniform(-8, 8))
            tip = (top[0] + math.cos(a) * 42, top[1] - math.sin(a) * 26 + 12)
            mid_pt = (top[0] + math.cos(a) * 22, top[1] - math.sin(a) * 18)
            p.poly(dark, [top, (mid_pt[0], mid_pt[1] - 5), tip, (mid_pt[0], mid_pt[1] + 5)])
            p.poly(mid, [top, (mid_pt[0], mid_pt[1] - 3), tip, mid_pt])
        p.circle((96, 70, 40), (46, 42), 5)
        p.circle((120, 88, 50), (54, 41), 4)
    elif style == "scrub":
        for cx, cy, r in ((36, 96, 16), (60, 92, 19), (48, 82, 15)):
            p.circle(dark, (cx, cy + 3), r)
        for cx, cy, r in ((36, 96, 16), (60, 92, 19), (48, 82, 15)):
            p.circle(mid, (cx, cy), r * 0.88)
            p.circle(light, (cx - r * 0.3, cy - r * 0.4), r * 0.38)
    else:
        p.rect(trunk_d, 44, 72, 12, 44, radius=3)
        p.rect(trunk, 46, 72, 6, 44, radius=2)
        blobs = [(50, 44, 28), (30, 60, 22), (70, 60, 22), (50, 70, 24)]
        if style == "jungle":
            blobs += [(28, 40, 18), (72, 40, 18)]
        blobs = [(x + rng.uniform(-4, 4), y + rng.uniform(-4, 4), r * rng.uniform(0.9, 1.08)) for x, y, r in blobs]
        for x, y, r in blobs:
            p.circle(dark, (x, y + 4), r + 2)
        for x, y, r in blobs:
            p.circle(mid, (x, y), r)
        for x, y, r in blobs:
            p.circle(light, (x - r * 0.32, y - r * 0.38), r * 0.42)
        if style == "decid_dark":
            for dx in (-14, 0, 14):
                p.line(trunk_d, (50, 104), (50 + dx, 116), 3)
    return p.done()


def art_hill(base, w, rng):
    """Colline arrondie, éclairée par le haut à gauche."""
    p = Pen(w, w * 0.62, outline=False)
    body = mix(base, (128, 118, 72), 0.45)
    light, dark = shade(body, 1.22), shade(body, 0.7)
    p.ellipse(SHADOW, 2, 46, 96, 16)
    pts = Pen.arc(50, 56, 47, 40 + rng.uniform(-4, 4), 0, math.pi)
    p.poly(shade(body, 0.55), [(pt[0], pt[1] + 2) for pt in pts])
    p.poly(body, pts)
    p.poly(dark, [pt for pt in pts if pt[0] >= 52] + [(52, 56)])
    p.poly(light, Pen.arc(40, 52, 30, 28, math.pi * 0.35, math.pi * 0.95) + [(40, 52)])
    for _ in range(5):
        x = rng.uniform(18, 82)
        y = 56 - 34 * math.sqrt(max(0, 1 - ((x - 50) / 47) ** 2)) + rng.uniform(6, 22)
        p.line(shade(body, 0.8), (x, y), (x + 2, y - 4), 1.4)
    return p.done()


def art_mountain(w, rng, snowy=True):
    p = Pen(w, w * 0.95, outline=False)
    rock, light, dark = (150, 140, 126), (204, 196, 180), (96, 90, 84)
    px = 50 + rng.uniform(-8, 8)
    top = 8 + rng.uniform(0, 8)
    base = 88
    p.ellipse(SHADOW, 4, 80, 92, 16)
    left = [(2, base), (18, 62), (28, 58), (px - 10, top + 18), (px, top)]
    right = [(px, top), (px + 10, top + 20), (72, 50), (82, 64), (98, base)]
    p.poly(shade(rock, 0.5), [(2, base + 1)] + left[1:] + right + [(98, base + 1)])
    p.poly(rock, left + right)
    p.poly(dark, [(px, top)] + right[1:] + [(px + 4, base)])
    p.poly(light, [(px, top), (px - 10, top + 18), (28, 58), (30, 70), (px - 2, top + 26)])
    for _ in range(4):
        x = rng.uniform(20, 80)
        p.line(shade(rock, 0.75), (x, rng.uniform(48, 70)), (x + rng.uniform(-8, 8), base - 4), 1.2)
    if snowy:
        sn = top + 22
        p.poly((246, 248, 252), [(px, top), (px - 9, top + 17), (px - 5, sn - 2), (px - 1, sn + 3),
                                 (px + 3, sn - 1), (px + 8, sn + 2), (px + 10, top + 20)])
        p.poly((206, 214, 228), [(px, top), (px + 10, top + 20), (px + 8, sn + 2), (px + 3, sn - 1)])
    return p.done()


def art_deco(kind, size, rng):
    p = Pen(size, size, outline=False)
    if kind == "flowers":
        for _ in range(6):
            c = rng.choice([(236, 220, 110), (236, 236, 236), (220, 120, 140), (190, 140, 220)])
            x, y = rng.uniform(15, 85), rng.uniform(25, 85)
            p.line((70, 120, 50), (x, y + 8), (x, y), 2)
            p.circle(c, (x, y), 4)
    elif kind == "grass":
        for _ in range(9):
            x, y = rng.uniform(10, 90), rng.uniform(30, 90)
            col = rng.choice([(80, 128, 52), (104, 150, 60), (130, 170, 70)])
            for dx in (-5, 0, 5):
                p.line(col, (x, y), (x + dx, y - 12), 2)
    elif kind == "wheat":
        for _ in range(8):
            x, y = rng.uniform(10, 90), rng.uniform(30, 92)
            p.line((170, 150, 70), (x, y), (x + 2, y - 16), 2)
            p.ellipse((222, 196, 104), x - 1, y - 22, 6, 9)
    elif kind == "rocks":
        for _ in range(4):
            x, y, r = rng.uniform(15, 85), rng.uniform(40, 88), rng.uniform(5, 9)
            p.ellipse((96, 92, 86), x - r, y - r * 0.6 + 2, r * 2, r * 1.3)
            p.ellipse((158, 154, 146), x - r, y - r * 0.6, r * 2, r * 1.2)
            p.ellipse((196, 192, 184), x - r * 0.6, y - r * 0.5, r, r * 0.5)
    elif kind == "reeds":
        for _ in range(3):
            x, y = rng.uniform(15, 75), rng.uniform(40, 85)
            p.ellipse((70, 120, 140, 200), x - 10, y - 4, 26, 9)
            p.ellipse((130, 180, 200, 160), x - 6, y - 3, 12, 3)
        for _ in range(10):
            x, y = rng.uniform(10, 90), rng.uniform(30, 92)
            p.line((60, 90, 50), (x, y), (x + rng.uniform(-3, 3), y - 18), 2)
            if rng.random() < 0.4:
                p.ellipse((110, 76, 44), x - 2, y - 22, 5, 9)
    elif kind == "dunes":
        for _ in range(3):
            x, y = rng.uniform(10, 60), rng.uniform(35, 85)
            pts = Pen.arc(x + 18, y + 8, 22, 9, 0.2, math.pi - 0.2)
            p.lines((200, 176, 116), pts, 2.5)
            p.lines((246, 232, 190), [(a, b - 2) for a, b in pts], 1.5)
    elif kind == "cactus":
        x, y = rng.uniform(30, 70), rng.uniform(60, 80)
        p.ellipse(SHADOW, x - 10, y + 14, 22, 6)
        p.rect((60, 120, 60), x - 4, y - 18, 9, 34, radius=4)
        p.rect((60, 120, 60), x - 13, y - 8, 7, 14, radius=3)
        p.rect((60, 120, 60), x + 6, y - 12, 7, 12, radius=3)
        p.line((110, 170, 100), (x - 2, y - 15), (x - 2, y + 12), 1.5)
    elif kind == "ice":
        for _ in range(4):
            x, y = rng.uniform(10, 80), rng.uniform(20, 85)
            p.line((196, 210, 230), (x, y), (x + rng.uniform(8, 20), y + rng.uniform(-4, 4)), 2)
    return p.done()


def make_grain(size, rng):
    """Texture de grain multiplicative (valeurs proches de blanc)."""
    s = pygame.Surface((size, size))
    s.fill((255, 255, 255))
    pa = pygame.PixelArray(s)
    for y in range(size):
        for x in range(size):
            v = 236 + int(19 * rng.random())
            pa[x, y] = (v, v, v)
    del pa
    soft = pygame.transform.smoothscale(pygame.transform.smoothscale(s, (size // 2, size // 2)), (size, size))
    soft.blit(s, (0, 0), special_flags=pygame.BLEND_MULT)
    return soft


def make_waves(size, rng):
    s = pygame.Surface((size, size), pygame.SRCALPHA)
    if STYLE == "pixel":
        for _ in range(14):
            x, y = rng.randrange(size), rng.randrange(size)
            w = rng.randint(2, 4)
            pygame.draw.line(s, (170, 210, 236, 150), (x, y), (x + w, y))
            pygame.draw.line(s, (20, 50, 100, 90), (x + 1, y + 1), (x + w + 1, y + 1))
        return s
    for _ in range(28):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        w = rng.uniform(10, 26)
        pts = [(x + i * w / 6, y + math.sin(i * 0.9) * 1.6) for i in range(7)]
        pygame.draw.aalines(s, (210, 232, 246, 70), False, pts)
    return s


# --------------------------------------------------------------- personnages
SKIN = (226, 178, 136)
SKIN_D = (186, 136, 96)


def draw_person(p, coat, ox=0.0, oy=0.0, sc=1.0, hat="tricorne", legs=(70, 60, 50), robe=False,
                belts=False, gun=False, tool=None, feather=None, sash=None, skin=SKIN):
    def P(x, y):
        return (ox + x * sc, oy + y * sc)

    dark = shade(coat, 0.62)
    if not robe:
        p.poly(shade(legs, 0.7), [P(40, 66), P(48, 66), P(47, 93), P(39, 93)])
        p.poly(legs, [P(52, 66), P(60, 66), P(61, 93), P(53, 93)])
        p.ellipse((40, 30, 24), *P(36, 91), 13 * sc, 6 * sc)
        p.ellipse((40, 30, 24), *P(51, 91), 13 * sc, 6 * sc)
        body = [P(36, 40), P(64, 40), P(68, 72), P(32, 72)]
    else:
        body = [P(37, 40), P(63, 40), P(70, 94), P(30, 94)]
    p.poly(dark, [(x - 1.2 * sc, y + 1.2 * sc) for x, y in body])
    p.poly(coat, body)
    p.poly(shade(coat, 1.18), [body[0], P(46, 40), P(43, 72 if not robe else 94), body[3]])
    if sash:
        p.poly(sash, [P(36, 60), P(64, 60), P(65, 66), P(35, 66)])
    if belts:
        p.line((240, 236, 226), P(37, 42), P(63, 70), 2.6)
        p.line((240, 236, 226), P(63, 42), P(37, 70), 2.6)
    # bras
    p.line(dark, P(36, 44), P(30, 66), 7 * sc)
    p.line(coat, P(36, 44), P(30, 66), 5 * sc)
    p.circle(skin, P(30, 67), 3.5 * sc)
    p.line(dark, P(64, 44), P(70, 64), 7 * sc)
    p.line(coat, P(64, 44), P(70, 64), 5 * sc)
    p.circle(skin, P(70, 65), 3.5 * sc)
    # tête
    p.rect(SKIN_D if skin == SKIN else shade(skin, 0.8), *P(46, 32), 8 * sc, 8 * sc)
    p.circle(shade(skin, 0.82), P(50.5, 27), 10 * sc)
    p.circle(skin, P(50, 26), 9.5 * sc)
    p.circle((40, 30, 24), P(53, 25), 1.2 * sc)
    if hat == "tricorne":
        p.poly((30, 26, 24), [P(36, 20), P(50, 12), P(64, 20), P(58, 18), P(50, 15), P(42, 18)])
        p.poly((44, 38, 34), [P(41, 18), P(50, 9), P(59, 18)])
    elif hat == "round":
        p.ellipse((70, 50, 30), *P(36, 15), 28 * sc, 8 * sc)
        p.rect((90, 66, 40), *P(42, 6), 16 * sc, 12 * sc, radius=3)
    elif hat == "bandana":
        p.poly((190, 50, 40), [P(40, 20), P(60, 20), P(58, 13), P(42, 13)])
        p.line((190, 50, 40), P(40, 20), P(35, 26), 2)
    elif hat == "hood":
        p.poly(coat, [P(39, 30), P(41, 14), P(50, 10), P(59, 14), P(61, 30), P(57, 20), P(43, 20)])
    elif hat == "helmet":
        p.ellipse((150, 152, 160), *P(39, 12), 22 * sc, 14 * sc)
        p.rect((118, 120, 128), *P(38, 19), 24 * sc, 3 * sc)
        p.line((200, 40, 40), P(50, 12), P(50, 4), 3)
    elif hat == "hair":
        p.ellipse((30, 24, 20), *P(40, 14), 20 * sc, 10 * sc)
    if feather:
        p.poly(feather, [P(47, 16), P(42, 0), P(50, 14)])
    if gun:
        p.line((80, 60, 40), P(72, 70), P(76, 22), 3.2)
        p.line((120, 122, 130), P(75, 34), P(77, 8), 2)
    if tool == "pick":
        p.line((120, 84, 50), P(68, 64), P(82, 18), 3.4)
        p.poly((150, 152, 160), [P(70, 16), P(90, 14), P(92, 20), P(78, 22)])
    elif tool == "cross":
        p.line((240, 228, 190), P(50, 46), P(50, 62), 3)
        p.line((240, 228, 190), P(44, 51), P(56, 51), 3)
    elif tool == "bow":
        p.lines((120, 80, 40), Pen.arc(70, 50, 8, 22, -math.pi / 2, math.pi / 2), 2.5)
        p.line((230, 220, 200), P(70, 28), P(70, 72), 1)


def draw_horse(p, col=(124, 82, 46), ox=0.0, oy=0.0):
    dark = shade(col, 0.65)
    for x0 in (22, 34, 64, 74):
        p.line(dark, (ox + x0, oy + 70), (ox + x0 + 2, oy + 94), 5)
        p.ellipse((40, 30, 24), ox + x0 - 3, oy + 92, 9, 4)
    p.ellipse(dark, ox + 13, oy + 50, 74, 30)
    p.ellipse(col, ox + 14, oy + 48, 72, 28)
    p.ellipse(shade(col, 1.2), ox + 20, oy + 50, 40, 12)
    p.poly(col, [(ox + 72, oy + 56), (ox + 80, oy + 30), (ox + 88, oy + 26), (ox + 98, oy + 36),
                 (ox + 94, oy + 42), (ox + 86, oy + 40), (ox + 84, oy + 60)])
    p.poly((50, 34, 24), [(ox + 78, oy + 32), (ox + 82, oy + 26), (ox + 76, oy + 48), (ox + 72, oy + 52)])
    p.circle((30, 20, 14), (ox + 91, oy + 33), 1.6)
    p.lines((50, 34, 24), [(ox + 16, oy + 56), (ox + 6, oy + 66), (ox + 8, oy + 80)], 4)


def art_unit(kind, size, coat=None, ncol=NATION_COL, ndark=NATION_DARK, tribe_col=None):
    """Illustration d'une unité, vue de côté, dans un carré de « size » pixels."""
    p = Pen(size, size)
    ship = UNIT_TYPES.get(kind, {}).get("domain") == "sea"
    if not ship and kind not in ("chariot",):
        p.ellipse(SHADOW, 22, 88, 58, 12)
    if kind == "colon":
        draw_person(p, coat or (128, 84, 48), hat="round")
    elif kind == "soldat":
        draw_person(p, ncol, hat="tricorne", legs=(230, 226, 214), belts=True, gun=True)
    elif kind == "regulier":
        draw_person(p, ncol, hat="tricorne", legs=ndark, belts=True, gun=True)
    elif kind == "pionnier":
        draw_person(p, coat or (176, 150, 104), hat="bandana", tool="pick")
    elif kind == "missionnaire":
        draw_person(p, (34, 30, 30), hat="hood", robe=True, tool="cross")
    elif kind == "brave":
        draw_person(p, SKIN_D, hat="hair", legs=SKIN_D, feather=(200, 40, 40), sash=tribe_col, tool="bow",
                    skin=(196, 132, 92))
    elif kind in ("eclaireur", "dragon", "cavalerie"):
        draw_horse(p, (124, 82, 46) if kind != "cavalerie" else (70, 50, 36), 0, 2)
        rider = coat or (128, 84, 48)
        if kind != "eclaireur":
            rider = ncol
        draw_person(p, rider, ox=22, oy=-6, sc=0.62, hat="round" if kind == "eclaireur" else "helmet",
                    legs=(70, 60, 50), gun=kind != "eclaireur", belts=kind != "eclaireur")
    elif kind in ("artillerie", "artillerie_ab", "artillerie_royale"):
        metal = (92, 96, 104) if kind != "artillerie_royale" else (150, 120, 60)
        p.poly((100, 70, 40), [(18, 74), (62, 60), (66, 70), (24, 82)])
        p.poly(shade(metal, 0.6), [(30, 58), (88, 44), (92, 52), (34, 70)])
        p.poly(metal, [(30, 56), (88, 42), (90, 48), (32, 64)])
        p.circle(shade(metal, 0.6), (89, 46), 4)
        for cx in (34, 62):
            p.circle((60, 40, 24), (cx, 80), 13)
            p.circle((140, 100, 60), (cx, 80), 10.5)
            for a in range(0, 180, 45):
                r = math.radians(a)
                p.line((90, 60, 34), (cx - math.cos(r) * 10, 80 - math.sin(r) * 10),
                       (cx + math.cos(r) * 10, 80 + math.sin(r) * 10), 1.6)
            p.circle((60, 40, 24), (cx, 80), 3)
        if kind == "artillerie_ab":
            p.line((40, 30, 24), (40, 60), (54, 72), 2)
            p.line((40, 30, 24), (70, 50), (64, 58), 2)
    elif kind == "chariot":
        p.ellipse(SHADOW, 14, 86, 74, 12)
        p.rect((116, 78, 44), 14, 56, 70, 18, radius=3)
        p.rect((150, 106, 62), 14, 56, 70, 6, radius=3)
        p.poly((238, 230, 210), Pen.arc(49, 58, 33, 32, 0, math.pi))
        p.poly((206, 196, 172), Pen.arc(49, 58, 33, 32, 0, math.pi * 0.35) + [(49, 58)])
        for xx in (30, 49, 68):
            p.line((180, 168, 146), (xx, 58), (xx, 30), 1.5)
        for cx in (28, 70):
            p.circle((60, 40, 24), (cx, 80), 11)
            p.circle((150, 110, 66), (cx, 80), 8.5)
            p.circle((60, 40, 24), (cx, 80), 2.5)
        p.line((116, 78, 44), (84, 70), (98, 66), 3)
    elif ship:
        draw_ship(p, kind, ncol, ndark)
    else:
        draw_person(p, coat or (128, 84, 48))
    return p.done()


def draw_ship(p, kind, ncol, ndark):
    big = kind in ("galion", "fregate")
    hull, hull_d, hull_l = (120, 78, 42), (78, 50, 28), (168, 118, 70)
    if kind == "corsaire":
        hull, hull_d, hull_l = (70, 52, 40), (40, 30, 24), (110, 86, 64)
    sail = (244, 240, 228) if kind != "corsaire" else (90, 88, 92)
    sail_d = shade(sail, 0.82)
    p.ellipse((255, 255, 255, 60), 6, 80, 88, 10)
    # coque
    stern = 50 if big else 56
    pts = [(4, 62), (16, stern), (24, 62), (86, 62), (98, 54), (88, 78), (18, 80)]
    p.poly(hull_d, [(x, y + 2) for x, y in pts])
    p.poly(hull, pts)
    p.poly(hull_l, [(16, 64), (88, 64), (86, 68), (18, 68)])
    if kind == "fregate":
        for x in range(26, 84, 8):
            p.rect((30, 22, 18), x, 69, 4, 4)
    if kind == "galion":
        p.rect((200, 160, 60), 20, 70, 64, 2)
    masts = {"caravelle": [36, 64], "marchand": [34, 66], "corsaire": [38, 66],
             "galion": [24, 50, 76], "fregate": [24, 50, 76]}.get(kind, [50])
    h = 52 if big else 46
    for i, mx in enumerate(masts):
        top = 62 - h - (6 if i == len(masts) // 2 else 0)
        p.line(hull_d, (mx, 62), (mx, top), 2.6)
        if kind == "caravelle":
            p.poly(sail_d, [(mx, top + 4), (mx + 1, 58), (mx - 20, 58)])
            p.poly(sail, [(mx, top + 4), (mx, 56), (mx - 18, 56)])
        else:
            w = 15 if big else 17
            for (y0, y1, ww) in ((top + 6, top + 24, w), (top + 26, 56, w + 2)):
                p.poly(sail_d, [(mx - ww, y0), (mx + ww, y0), (mx + ww + 2, y1), (mx - ww - 2, y1)])
                p.poly(sail, [(mx - ww + 1, y0 + 1), (mx + ww - 1, y0 + 1), (mx + ww - 2, y1 - 2),
                              (mx - ww + 2, y1 - 2)])
                p.line(shade(sail, 0.7), (mx - ww, y0), (mx + ww, y0), 1.4)
        flag = (20, 20, 20) if kind == "corsaire" else ncol
        p.poly(flag, [(mx, top), (mx + 12, top + 3), (mx, top + 7)])


def art_colony(size, flag, pop=1, palisade=False):
    p = Pen(size, size)
    p.ellipse((110, 92, 60, 150), 4, 50, 92, 44)
    p.ellipse((150, 128, 82, 170), 10, 54, 80, 34)

    def house(x, y, roof, w=20):
        p.ellipse(SHADOW, x - 2, y + 18, w + 8, 6)
        p.rect((226, 208, 170), x, y + 4, w, 16)
        p.rect((196, 176, 136), x + w * 0.55, y + 4, w * 0.45, 16)
        p.poly(shade(roof, 0.7), [(x - 3, y + 6), (x + w / 2, y - 8), (x + w + 3, y + 6)])
        p.poly(roof, [(x - 2, y + 5), (x + w / 2, y - 7), (x + w * 0.5, y + 5)])
        p.rect((80, 60, 40), x + 4, y + 11, 5, 9)
        p.rect((120, 150, 180), x + w - 8, y + 8, 5, 5)

    houses = [(20, 36, (176, 70, 50)), (52, 30, (150, 80, 50)), (38, 52, (188, 86, 56))]
    if pop >= 4:
        houses += [(64, 50, (170, 66, 48)), (10, 56, (160, 92, 60))]
    for x, y, roof in sorted(houses, key=lambda h: h[1]):
        house(x, y, roof)
    if pop >= 4:
        # église
        p.rect((236, 230, 214), 70, 18, 14, 26)
        p.poly((90, 80, 90), [(68, 20), (77, 2), (86, 20)])
        p.line((240, 220, 140), (77, 2), (77, -4), 1.5)
    if palisade:
        for x in range(4, 98, 6):
            y = 78 + abs(x - 50) * -0.12
            p.rect((96, 66, 36), x, y, 5, 16, radius=1)
            p.poly((96, 66, 36), [(x, y), (x + 2.5, y - 4), (x + 5, y)])
            p.line((150, 110, 66), (x + 1.5, y), (x + 1.5, y + 14), 1.2)
    # mât et drapeau
    p.line((60, 44, 30), (88, 46), (88, 6), 2)
    p.poly(flag, [(88, 6), (100, 9), (88, 14)])
    return p.done()


def art_village(size, kind, col):
    p = Pen(size, size)
    p.ellipse((116, 98, 62, 140), 4, 52, 92, 40)
    if kind == "camp":
        for x0, y0, h in ((10, 76, 40), (54, 82, 46), (40, 56, 32)):
            p.ellipse(SHADOW, x0 - 2, y0 - 3, 40, 8)
            p.poly((176, 150, 110), [(x0, y0), (x0 + 18, y0 - h), (x0 + 36, y0)])
            p.poly((220, 200, 160), [(x0 + 2, y0), (x0 + 18, y0 - h), (x0 + 18, y0)])
            p.poly(col, [(x0 + 18 - h * 0.18, y0 - h * 0.45), (x0 + 18 + h * 0.18, y0 - h * 0.45),
                         (x0 + 18 + h * 0.25, y0 - h * 0.3), (x0 + 18 - h * 0.25, y0 - h * 0.3)])
            p.line((90, 60, 34), (x0 + 15, y0 - h - 6), (x0 + 18, y0 - h + 2), 1.5)
            p.line((90, 60, 34), (x0 + 22, y0 - h - 6), (x0 + 18, y0 - h + 2), 1.5)
            p.poly((70, 46, 26), [(x0 + 14, y0), (x0 + 18, y0 - 12), (x0 + 22, y0)])
        p.circle((240, 140, 40), (48, 88), 3)
        p.circle((250, 210, 90), (48, 88), 1.5)
    elif kind == "village":
        for x0, y0, w in ((8, 44, 44), (48, 56, 46), (16, 70, 36)):
            p.ellipse(SHADOW, x0, y0 + 16, w + 4, 8)
            p.rect((112, 80, 46), x0, y0, w, 20, radius=10)
            p.rect((164, 124, 76), x0 + 2, y0 + 1, w - 4, 8, radius=8)
            for xx in range(int(x0 + 6), int(x0 + w - 3), 7):
                p.line((96, 66, 38), (xx, y0 + 4), (xx, y0 + 18), 1.4)
            p.rect((60, 40, 24), x0 + w / 2 - 3, y0 + 10, 6, 10, radius=2)
        p.line((70, 46, 26), (86, 18), (86, 52), 2)
        p.poly(col, [(86, 18), (98, 22), (86, 26)])
    else:
        stone, dark, light = (190, 178, 150), (130, 120, 98), (224, 214, 190)
        p.ellipse(SHADOW, 10, 76, 80, 12)
        for i, (w, h) in enumerate(((76, 14), (60, 13), (44, 12), (28, 11))):
            y = 80 - 14 * (i + 1)
            p.rect(dark, 50 - w / 2, y + 2, w, h)
            p.rect(stone, 50 - w / 2, y, w, h)
            p.line(light, (50 - w / 2, y), (50 + w / 2, y), 1.5)
        p.rect((120, 110, 90), 46, 26, 8, 54)
        p.rect(col, 40, 12, 20, 12, radius=2)
        p.poly(shade(col, 0.7), [(38, 12), (50, 4), (62, 12)])
        for hx in (2, 82):
            p.rect((150, 130, 100), hx, 70, 16, 14)
            p.rect((200, 186, 150), hx + 2, 72, 12, 6)
    return p.done()


def art_ruins(size):
    p = Pen(size, size)
    stone, dark, light = (176, 170, 156), (110, 104, 94), (216, 212, 200)
    p.ellipse(SHADOW, 16, 74, 70, 14)
    for cx, h in ((34, 40), (66, 28)):
        p.rect(dark, cx - 7, 80 - h, 14, h + 2)
        p.rect(stone, cx - 6, 80 - h, 11, h)
        p.line(light, (cx - 5, 80 - h), (cx - 5, 78), 1.5)
        p.rect(light, cx - 9, 78 - h, 18, 5, radius=1)
    p.rect(dark, 24, 34, 30, 7, radius=1)
    p.rect(stone, 25, 35, 28, 4, radius=1)
    for x, y in ((48, 80), (56, 84), (76, 80)):
        p.ellipse(dark, x - 5, y - 3, 12, 7)
        p.ellipse(stone, x - 5, y - 4, 11, 6)
    p.circle((250, 214, 90), (52, 74), 2.4)
    p.circle((255, 246, 200), (52, 74), 1)
    return p.done()


# --------------------------------------------------------------- icônes
def art_icon(g, size):
    p = Pen(size, size)
    D = (60, 42, 26)
    if g == "Nourriture":
        for a in (-1, 1):
            p.poly((80, 140, 56), [(50, 92), (50 + 30 * a, 40), (50 + 10 * a, 70)])
        p.ellipse(shade((236, 190, 60), 0.75), 32, 8, 38, 82)
        p.ellipse((240, 200, 70), 33, 8, 34, 78)
        for yy in range(16, 80, 9):
            for xx in (40, 49, 58):
                p.circle((252, 226, 120), (xx, yy), 3)
        p.poly((98, 160, 64), [(50, 96), (36, 60), (48, 74)])
    elif g == "Sucre":
        for x in (28, 50, 72):
            p.rect((90, 140, 60), x - 6, 10, 12, 84, radius=4)
            p.rect((150, 196, 100), x - 3, 12, 4, 80)
            for y in (32, 56, 78):
                p.rect((70, 110, 50), x - 7, y, 14, 4, radius=2)
        p.poly((100, 170, 70), [(50, 20), (88, 4), (60, 26)])
    elif g == "Tabac":
        p.poly((112, 92, 40), [(50, 4), (86, 40), (78, 80), (50, 96), (22, 80), (14, 40)])
        p.poly((168, 140, 60), [(50, 8), (82, 40), (74, 78), (50, 90), (26, 78), (18, 40)])
        p.line((112, 92, 40), (50, 10), (50, 92), 2.5)
        for y in (30, 50, 70):
            p.line((112, 92, 40), (50, y + 8), (30, y - 6), 2)
            p.line((112, 92, 40), (50, y + 8), (70, y - 6), 2)
    elif g == "Coton":
        p.line((120, 82, 46), (50, 96), (50, 60), 5)
        for c in ((32, 46), (68, 46), (50, 28), (50, 56)):
            p.circle((196, 190, 180), (c[0] + 2, c[1] + 3), 19)
        for c in ((32, 46), (68, 46), (50, 28), (50, 56)):
            p.circle((250, 248, 244), c, 18)
        p.circle((255, 255, 255), (42, 22), 6)
    elif g == "Fourrures":
        pts = [(24, 10), (76, 10), (92, 36), (80, 94), (20, 94), (8, 36)]
        p.poly((96, 60, 30), pts)
        p.poly((150, 100, 56), [(26, 14), (74, 14), (86, 38), (76, 88), (24, 88), (14, 38)])
        for y in (34, 52, 70):
            p.line((110, 72, 38), (28, y), (72, y), 3)
        p.line((200, 150, 100), (30, 22), (66, 22), 3)
    elif g == "Bois":
        for y in (20, 54):
            p.rect((110, 72, 38), 6, y, 74, 30, radius=8)
            p.rect((156, 108, 60), 8, y + 2, 70, 12, radius=6)
            p.circle((96, 62, 32), (80, y + 15), 15)
            p.circle((222, 186, 128), (80, y + 15), 12)
            p.circle((180, 140, 90), (80, y + 15), 6, 1.5)
    elif g == "Minerai":
        p.poly((84, 80, 76), [(4, 90), (18, 40), (48, 14), (82, 30), (96, 90)])
        p.poly((140, 134, 128), [(10, 86), (22, 44), (48, 20), (78, 34), (90, 86)])
        for c in ((40, 50), (62, 66), (54, 40), (30, 70)):
            p.circle((210, 130, 70), c, 5)
        p.line((190, 186, 180), (22, 44), (48, 20), 3)
    elif g == "Argent":
        p.poly((110, 114, 126), [(6, 84), (24, 34), (76, 34), (94, 84)])
        p.poly((206, 210, 222), [(10, 80), (27, 38), (73, 38), (90, 80)])
        p.poly((246, 248, 255), [(30, 42), (60, 42), (54, 56), (26, 56)])
    elif g == "Rhum":
        p.ellipse((96, 60, 30), 14, 6, 72, 90)
        p.ellipse((150, 98, 52), 18, 8, 64, 86)
        for y in (24, 72):
            p.rect((70, 66, 62), 16, y, 68, 7, radius=3)
        p.rect((200, 150, 90), 34, 10, 8, 80, radius=3)
    elif g == "Cigares":
        for i, y in enumerate((28, 50, 72)):
            p.rect((90, 56, 30), 6 + i * 4, y - 9, 80, 18, radius=9)
            p.rect((140, 90, 48), 8 + i * 4, y - 7, 76, 8, radius=4)
            p.rect((200, 60, 50), 50 + i * 4, y - 9, 10, 18)
            p.circle((250, 170, 90), (10 + i * 4, y), 4)
    elif g == "Tissu":
        p.rect((150, 50, 70), 10, 20, 82, 64, radius=6)
        p.rect((210, 100, 120), 14, 24, 74, 26, radius=4)
        for x in (36, 56, 76):
            p.line((170, 70, 90), (x, 22), (x, 82), 2)
        p.ellipse((110, 36, 56), 2, 16, 26, 72)
        p.ellipse((236, 150, 166), 6, 20, 18, 64)
    elif g == "Manteaux":
        p.poly((70, 44, 24), [(26, 6), (74, 6), (96, 34), (82, 96), (18, 96), (4, 34)])
        p.poly((126, 82, 46), [(28, 10), (72, 10), (90, 34), (78, 90), (22, 90), (10, 34)])
        p.poly((240, 232, 214), [(30, 10), (50, 34), (70, 10)])
        p.line((240, 232, 214), (50, 34), (50, 90), 4)
    elif g == "Outils":
        p.line((120, 84, 48), (14, 92), (66, 30), 8)
        p.poly((120, 124, 134), [(52, 8), (90, 22), (82, 40), (58, 30)])
        p.poly((180, 184, 194), [(56, 12), (86, 24), (82, 32), (58, 24)])
        p.line((150, 154, 164), (30, 14), (86, 86), 6)
        for i in range(8):
            t = 0.2 + i * 0.09
            x, y = 30 + 56 * t, 14 + 72 * t
            p.line((110, 114, 124), (x, y), (x + 5, y - 5), 2)
    elif g == "Mousquets":
        p.line((70, 48, 28), (8, 92), (94, 6), 9)
        p.line((130, 134, 144), (40, 60), (94, 6), 5)
        p.poly((150, 100, 56), [(4, 96), (8, 78), (30, 70), (22, 92)])
    elif g == "Chevaux":
        p.poly((84, 56, 32), [(20, 96), (24, 50), (46, 14), (70, 10), (92, 36), (84, 46), (60, 38), (64, 96)])
        p.poly((150, 100, 56), [(26, 92), (30, 50), (48, 18), (68, 14), (86, 36), (80, 42), (58, 34), (60, 92)])
        p.lines((60, 40, 24), [(32, 46), (44, 18), (56, 12)], 6)
        p.circle((30, 20, 14), (68, 24), 3)
    elif g == "Marteaux":
        p.line((130, 90, 50), (14, 92), (64, 38), 9)
        p.poly((100, 104, 114), [(40, 22), (64, 6), (94, 36), (72, 50)])
        p.poly((170, 174, 184), [(46, 22), (64, 10), (86, 32), (70, 42)])
    elif g == "Cloches":
        p.poly((170, 120, 30), [(50, 4), (74, 22), (80, 74), (20, 74), (26, 22)])
        p.poly((240, 192, 64), [(50, 8), (70, 24), (76, 70), (24, 70), (30, 24)])
        p.rect((170, 120, 30), 12, 70, 76, 12, radius=5)
        p.circle((140, 96, 20), (50, 88), 7)
        p.line((255, 236, 160), (36, 24), (34, 64), 4)
    elif g == "Croix":
        p.rect((120, 96, 50), 40, 2, 20, 96, radius=3)
        p.rect((120, 96, 50), 18, 22, 64, 18, radius=3)
        p.rect((246, 236, 206), 43, 5, 14, 90, radius=2)
        p.rect((246, 236, 206), 21, 25, 58, 12, radius=2)
    elif g == "Savoir":
        p.rect((110, 30, 30), 6, 14, 88, 74, radius=6)
        p.poly((246, 238, 214), [(12, 20), (48, 24), (48, 82), (12, 78)])
        p.poly((236, 226, 200), [(52, 24), (88, 20), (88, 78), (52, 82)])
        for y in (34, 46, 58, 70):
            p.line((150, 130, 100), (18, y), (42, y + 2), 2)
            p.line((150, 130, 100), (58, y + 2), (82, y), 2)
    else:
        p.circle(D, (50, 50), 30)
    return p.done()


# ---------------------------------------------------------------------------
#  Style graphique : « illustré » (lissé) ou « pixel » (pixel art)
# ---------------------------------------------------------------------------
STYLE = "illustre"
CONFIG_PATH = os.path.join(os.path.expanduser("~"), ".nouveau_monde.cfg")
KEY_COLOR = (255, 0, 255)


def read_config():
    cfg = {}
    try:
        with open(CONFIG_PATH, encoding="utf-8") as f:
            for line in f:
                if "=" in line:
                    k, v = line.strip().split("=", 1)
                    cfg[k] = v
    except OSError:
        pass
    return cfg


def write_config(cfg):
    try:
        with open(CONFIG_PATH, "w", encoding="utf-8") as f:
            for k, v in cfg.items():
                f.write(f"{k}={v}\n")
    except OSError:
        pass


def set_style(style):
    global STYLE, T, ZOOMS
    STYLE = "pixel" if style == "pixel" else "illustre"
    # pixel art : cases de 32 pixels (deux fois plus de détails qu'avant), zooms entiers pour des pixels nets
    T = 32 if STYLE == "pixel" else 48
    ZOOMS = (1, 2, 3, 4) if STYLE == "pixel" else (0.5, 0.75, 1.0, 1.34)


def U(v):
    """Convertit une longueur pensée pour des cases de 48 pixels à la taille de case actuelle."""
    return v * T / 48


def build_pixel_palette():
    bases = list(PALETTE.values()) + WATER_DEPTH + [(22, 60, 116), SAND, (104, 92, 58)]
    for trio in TREE_PAL.values():
        bases += list(trio)
    bases += [(34, 26, 20), (120, 78, 42), (168, 118, 70), (226, 178, 136), (186, 136, 96), (196, 132, 92),
              (150, 140, 126), (204, 196, 180), (96, 90, 84), (200, 30, 40), (236, 196, 70), (40, 78, 190),
              (196, 40, 40), (232, 190, 40), (236, 120, 30), (238, 238, 228), (50, 60, 140), (240, 140, 40),
              (226, 206, 160), (176, 140, 84), (60, 38, 20), (128, 84, 48), (176, 150, 104), (70, 60, 50),
              (230, 226, 214), (150, 152, 160), (92, 96, 104), (90, 140, 200), (250, 214, 130), (110, 60, 120),
              (180, 80, 100), (40, 130, 110), (60, 120, 180), (206, 166, 40), (80, 150, 60), (150, 60, 40),
              (176, 124, 40), (120, 70, 140), (196, 92, 50), (255, 236, 186), (176, 94, 104), (64, 58, 118)]
    pal, seen = [KEY_COLOR], {KEY_COLOR}
    for b in bases:
        for f in (0.55, 0.78, 1.0, 1.22):
            c = tuple(min(255, int(v * f)) // 6 * 6 for v in b)
            if c not in seen:
                seen.add(c)
                pal.append(c)
    for v in (0, 255):
        pal.append((v, v, v))
    return (pal + [(0, 0, 0)] * 256)[:256]


_PAL8 = {}


def quantize(surf):
    """Ramène une image à la palette commune (rendu « pixel art »)."""
    if "pal" not in _PAL8:
        _PAL8["pal"] = build_pixel_palette()
    w, h = surf.get_size()
    key = (w, h)
    s8 = _PAL8.get(key)
    if s8 is None:
        s8 = pygame.Surface((w, h), 0, 8)
        s8.set_palette(_PAL8["pal"])
        if len(_PAL8) > 40:
            _PAL8.clear()
            _PAL8["pal"] = build_pixel_palette()
        _PAL8[key] = s8
    s8.blit(surf, (0, 0))
    out = pygame.Surface((w, h))
    out.blit(s8, (0, 0))
    return out


def pixelize(src, outline=True):
    """Image lissée → sprite pixel art : contours nets, palette commune, liseré sombre."""
    w, h = src.get_size()
    flat = pygame.Surface((w, h))
    flat.fill(KEY_COLOR)
    mask = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            c = src.get_at((x, y))
            if c[3] >= 120:
                mask[y][x] = True
                flat.set_at((x, y), (c[0], c[1], c[2]))
    q = quantize(flat)
    out = pygame.Surface((w, h), pygame.SRCALPHA)
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                c = q.get_at((x, y))
                if c[:3] == KEY_COLOR:
                    c = src.get_at((x, y))
                out.set_at((x, y), (c[0], c[1], c[2], 255))
            elif outline:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and mask[ny][nx]:
                        out.set_at((x, y), (28, 20, 16, 255))
                        break
    return out


# ---------------------------------------------------------------------------
#  Nations jouables et niveaux de difficulté
# ---------------------------------------------------------------------------
ALL_NATIONS = dict(france=dict(name="France", people="Français", adj="française", col=(40, 78, 190),
                               dark=(20, 40, 110)), **NATIONS)
PORTS = {"france": "La Rochelle", "angleterre": "Bristol", "espagne": "Séville", "hollande": "Amsterdam"}
NATION_BONUS = {
    "france":     "Coopération : les Amérindiens s'irritent deux fois moins vite de votre présence.",
    "angleterre": "Liberté religieuse : les immigrants arrivent plus vite et coûtent moins cher à recruter.",
    "espagne":    "Conquête : +50 % en attaque contre les villages ; votre soldat de départ est un vétéran.",
    "hollande":   "Commerce : les prix européens baissent moins vite ; vous partez avec un navire marchand.",
}
RIVAL_NAMES["france"] = COLONY_NAMES
LEVELS = [
    dict(name="Découvreur", gold=1000, tax=0.5, ref=0.6, ai=0.6, natives=0.7, cross=0.8,
         desc="Pour découvrir le jeu : or abondant, roi et rivaux conciliants."),
    dict(name="Explorateur", gold=600, tax=0.75, ref=0.8, ai=0.8, natives=0.85, cross=0.9,
         desc="Un peu de défi, encore beaucoup d'indulgence."),
    dict(name="Conquistador", gold=300, tax=1.0, ref=1.0, ai=1.0, natives=1.0, cross=1.0,
         desc="L'équilibre du jeu d'origine."),
    dict(name="Gouverneur", gold=100, tax=1.25, ref=1.3, ai=1.2, natives=1.15, cross=1.15,
         desc="Rivaux ambitieux, roi plus exigeant, armée royale renforcée."),
    dict(name="Vice-roi", gold=0, tax=1.5, ref=1.6, ai=1.4, natives=1.3, cross=1.3,
         desc="Pour les vétérans : pas un sou, un roi avide et des rivaux agressifs."),
]


def set_player_nation(key):
    """Change la nation du joueur : couleurs, port européen et liste des rivaux."""
    global NATION_NAME, NATION_COL, NATION_DARK, EUROPE_PORT
    n = ALL_NATIONS[key]
    NATION_NAME, NATION_COL, NATION_DARK = n["name"], n["col"], n["dark"]
    EUROPE_PORT = PORTS[key]
    NATIONS.clear()
    NATIONS.update({k: v for k, v in ALL_NATIONS.items() if k != key})
    NATIONS_ALL.clear()
    NATIONS_ALL.update(NATIONS)
    NATIONS_ALL["roi"] = ROYAL


def make_flag(k, w, h):
    p = Pen(w, h, box=100)
    H = 100 * h / w
    if k == "france":
        p.rect((30, 60, 160), 0, 0, 100, H)
        for cx, cy in ((30, H * 0.3), (70, H * 0.3), (50, H * 0.68)):
            p.circle((236, 196, 70), (cx, cy), 7)
            p.poly((236, 196, 70), [(cx - 3, cy + 4), (cx, cy + 14), (cx + 3, cy + 4)])
            p.circle((236, 196, 70), (cx - 8, cy + 2), 4)
            p.circle((236, 196, 70), (cx + 8, cy + 2), 4)
    elif k == "angleterre":
        p.rect((246, 244, 238), 0, 0, 100, H)
        p.rect((200, 30, 40), 42, 0, 16, H)
        p.rect((200, 30, 40), 0, H / 2 - 8, 100, 16)
    elif k == "espagne":
        p.rect((246, 240, 226), 0, 0, 100, H)
        p.line((190, 30, 30), (8, 6), (92, H - 6), 10)
        p.line((190, 30, 30), (92, 6), (8, H - 6), 10)
        for t in (0.25, 0.5, 0.75):
            for a, b in (((8, 6), (92, H - 6)), ((92, 6), (8, H - 6))):
                x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                p.circle((190, 30, 30), (x, y), 7)
    elif k == "hollande":
        p.rect((232, 120, 30), 0, 0, 100, H / 3)
        p.rect((246, 244, 238), 0, H / 3, 100, H / 3)
        p.rect((30, 60, 140), 0, 2 * H / 3, 100, H / 3 + 1)
    surf = p.done()
    out = pygame.Surface((w + 4, h + 4), pygame.SRCALPHA)
    pygame.draw.rect(out, (40, 30, 20), out.get_rect(), border_radius=4)
    out.blit(surf, (2, 2))
    return out


def preview_surface(w, k=4):
    """Petite image de la carte générée, pour l'écran de nouvelle partie."""
    W, H = MAP_W, MAP_H
    s = pygame.Surface((W, H))
    for y in range(H):
        for x in range(W):
            t = w["terrain"][y][x]
            if t in WATER:
                c = (22, 60, 116) if t == HIGHSEAS else (52, 124, 182)
            else:
                c = PALETTE[t]
                if w["relief"][y][x] == 2:
                    c = (170, 160, 146)
                elif w["relief"][y][x] == 1:
                    c = mix(c, (140, 120, 80), 0.35)
                if w["forest"][y][x]:
                    c = mix(c, (40, 96, 44), 0.45)
            s.set_at((x, y), c)
    big = pygame.transform.scale(s, (W * k, H * k))
    return pygame.transform.smoothscale(pygame.transform.smoothscale(big, (W * 2, H * 2)), (W * k, H * k))


def make_title_art(W, H):
    """Illustration de l'écran titre : un galion au soleil couchant devant le Nouveau Monde."""
    s = pygame.Surface((W, H))
    hz = int(H * 0.56)
    sky = [(22, 30, 70), (64, 58, 118), (176, 94, 104), (246, 162, 92), (252, 210, 140)]
    for y in range(hz):
        t = y / hz * (len(sky) - 1)
        i = min(len(sky) - 2, int(t))
        pygame.draw.line(s, mix(sky[i], sky[i + 1], t - i), (0, y), (W, y))
    # soleil et halo
    sun = (int(W * 0.68), hz - 24)
    glow = pygame.Surface((W, H), pygame.SRCALPHA)
    for r in range(260, 40, -12):
        pygame.draw.circle(glow, (255, 214, 140, 7), sun, r)
    s.blit(glow, (0, 0))
    pygame.draw.circle(s, (255, 236, 186), sun, 46)
    pygame.draw.circle(s, (255, 248, 222), sun, 38)
    # nuages
    rng = random.Random(42)
    clouds = pygame.Surface((W, H), pygame.SRCALPHA)
    for _ in range(26):
        cx, cy = rng.randint(-100, W), rng.randint(40, hz - 120)
        for _ in range(5):
            pygame.draw.ellipse(clouds, (255, 214, 190, 26),
                                (cx + rng.randint(-60, 60), cy + rng.randint(-10, 10), rng.randint(120, 260), 26))
    s.blit(clouds, (0, 0))
    # côte lointaine boisée à gauche
    pts = [(0, hz)]
    for x in range(0, int(W * 0.46), 16):
        pts.append((x, hz - 40 - 30 * math.sin(x / 90) - 14 * math.sin(x / 23) - max(0, 120 - x * 0.25)))
    pts.append((int(W * 0.46), hz))
    pygame.draw.polygon(s, (38, 52, 54), pts)
    trees = [art_tree("conifer", 26, rng) for _ in range(3)]
    for x, y in pts[1:-1]:
        for k in range(2):
            t = rng.choice(trees).copy()
            t.fill((30, 40, 44, 255), special_flags=pygame.BLEND_RGBA_MIN)
            s.blit(t, (x + rng.randint(-6, 10), y - 28 + rng.randint(0, 8)))
    # mer
    for y in range(hz, H):
        t = (y - hz) / (H - hz)
        pygame.draw.line(s, mix((62, 74, 120), (10, 22, 46), t ** 0.8), (0, y), (W, y))
    for _ in range(900):
        y = hz + int((rng.random() ** 1.6) * (H - hz))
        near = abs(rng.gauss(0, 1)) < 0.6
        x = int(sun[0] + rng.gauss(0, 30 + (y - hz) * 0.5)) if near else rng.randint(0, W)
        ln = int(4 + (y - hz) * 0.08 + rng.random() * 10)
        col = (255, 214, 150) if near else (120, 140, 190)
        a = max(30, 200 - int((y - hz) * 0.4)) if near else 60
        line = pygame.Surface((ln, 2), pygame.SRCALPHA)
        line.fill(col + (a,))
        s.blit(line, (x, y))
    # galions
    far = art_unit("caravelle", 120)
    far.fill((40, 34, 40, 255), special_flags=pygame.BLEND_RGBA_MIN)
    s.blit(far, (int(W * 0.8), hz - 74))
    ship = art_unit("galion", 400, ncol=(40, 78, 190))
    shadow = pygame.transform.flip(ship, False, True)
    shadow.fill((0, 0, 0, 70), special_flags=pygame.BLEND_RGBA_MIN)
    s.blit(shadow, (int(W * 0.05), hz + 150))
    s.blit(ship, (int(W * 0.05), hz - 200))
    # vignette
    vig = pygame.Surface((W, H), pygame.SRCALPHA)
    for i in range(60):
        pygame.draw.rect(vig, (0, 0, 0, 5), (i * 2, i * 2, W - i * 4, H - i * 4), 3)
    s.blit(vig, (0, 0))
    return s


class Game:
    def __init__(self, seed=None, headless=False, menu=False, nation="france", map_kind="aleatoire", level=0):
        pygame.init()
        pygame.display.set_caption("Nouveau Monde — " + VERSION)
        # Rendu à la résolution réelle de la fenêtre (plus d'étirement flou) :
        # la carte s'agrandit avec la fenêtre, les écrans fixes (colonie, Europe…) sont centrés.
        self.fullscreen = False
        self.page = pygame.Surface((PAGE_W, PAGE_H))
        self.open_window(self.initial_window_size())
        self.clock = pygame.time.Clock()
        self.fonts = {
            "title": pygame.font.SysFont("dejavuserif,liberationserif,notoserif,serif", 22, bold=True),
            "head": pygame.font.SysFont("dejavuserif,liberationserif,notoserif,serif", 17, bold=True),
            "text": pygame.font.SysFont("dejavusans,liberationsans,notosans,sans", 15),
            "small": pygame.font.SysFont("dejavusans,liberationsans,notosans,sans", 13),
            "label": pygame.font.SysFont("dejavuserif,liberationserif,notoserif,serif", 14, bold=True),
            "tiny": pygame.font.SysFont("dejavusans,liberationsans,notosans,sans", 10, bold=True),
            "huge": pygame.font.SysFont("dejavuserif,liberationserif,notoserif,serif", 84, bold=True),
            "title2": pygame.font.SysFont("dejavuserif,liberationserif,notoserif,serif", 36, bold=True),
            "big": pygame.font.SysFont("dejavuserif,liberationserif,notoserif,serif", 22, bold=True),
            "italic": pygame.font.SysFont("dejavuserif,liberationserif,notoserif,serif", 21, italic=True),
        }
        self._tcache = {}
        self.ticks = 0
        set_style(read_config().get("style", "illustre"))
        self.zoom_i = 1 if STYLE == "pixel" else 2
        self.zoom = ZOOMS[self.zoom_i]
        self._card_cache = {}
        self.cam_x = self.cam_y = 0
        self.hover = None
        self.drag = None
        self.dialog = None
        self.colony_view = None
        self.running = True
        self.drag_minimap = False
        self.europe_btn = pygame.Rect(0, 0, 0, 0)
        self.cv_sel, self.cv_menu, self.cv_drag = None, False, None
        self.europe_view, self.eu_ship, self.eu_unit = False, None, None
        self.cv_drags, self.cv_drops, self.cv_buttons = [], [], []
        self.goto_mode = None
        self.waiting = set()
        self.probe = Unit("colon", 0, 0)        # unité fictive pour calculer des coûts
        self.messages = []
        self.pending_seed = seed
        self.setup = dict(nation="france", map="ameriques", level=2, start="historique")
        self.setup_seed = random.randrange(1 << 30)
        self.nation, self.map_kind, self.level, self.D = "france", "aleatoire", 0, LEVELS[0]
        set_player_nation("france")
        self.make_static_art()
        if menu:
            self.mode = "title"
        else:
            self.start_new_game(nation, map_kind, level, seed)

    # ------------------------------------------------------------------ état
    def new_game(self, seed):
        self.seed = seed
        if self.map_kind == "ameriques":
            w = generate_americas(seed, self.nation,
                                  start_target(getattr(self, "start_choice", "historique"), self.nation, seed))
        else:
            w = generate_world(seed)
        self.terrain, self.forest, self.relief = w["terrain"], w["forest"], w["relief"]
        self.rumours = w["rumours"]
        self.explored = [[False] * MAP_W for _ in range(MAP_H)]
        self.units, self.colonies = [], []
        self.turn, self.gold = 1, self.D["gold"]
        self.messages = []
        self.rng = random.Random(seed ^ 0x5EED)
        self.names_used = 0
        self.plowed = set()
        self.roads = set()
        self.crosses = 0
        self.turn_events = []
        # Europe
        self.voyages = []          # navires en mer (hors carte)
        self.europe_ships = []     # navires au port européen
        self.docks = []            # unités qui attendent sur les quais
        self.market = {g: [b[0], b[1], b[2], 0] for g, b in MARKET_BASE.items()}
        self.tax = 0
        self.cross_need = int(48 * self.D["cross"] * (0.67 if self.nation == "angleterre" else 1))
        self.immigrants = 0
        self.pool = [self.random_immigrant() for _ in range(3)]
        self.art_price = 500
        sx, sy = w["start"]
        ship = Unit("marchand" if self.nation == "hollande" else "caravelle", sx, sy)
        self.units.append(ship)
        for kind in ("soldat", "pionnier"):
            u = Unit(kind, sx, sy)
            u.carrier, u.state = ship, "S"
            if kind == "soldat" and self.nation == "espagne":
                u.skill = "veteran"
            self.units.append(u)
        self.met, self.pending_contacts, self.braves = set(), [], []
        self.native_land = None
        self.generate_natives((sx, sy))
        self.pending_rivals, self.peace_offer = [], None
        self.setup_rivals((sx, sy))
        self.indep, self.ref_timer = None, 0
        self.fathers, self.father_bells, self.father_choice = set(), 0, None
        f = self.D["ref"]
        self.ref = {"regulier": round(8 * f), "cavalerie": round(3 * f), "artillerie_royale": round(3 * f)}
        self.build_map_surface()
        self.reveal(sx, sy, 1)
        self.selected = ship
        self.center_on(sx, sy)
        sname = ship.name.lower()
        self.msg(f"1492 : votre {sname} aperçoit les côtes du Nouveau Monde.", (120, 60, 20))
        self.dialog = dict(
            title="L'an de grâce 1492",
            lines=self.wrap("text", f"Parti de {EUROPE_PORT} sous les couleurs de la couronne ({NATION_NAME}), "
                                    f"votre {sname} touche enfin au but : la vigie crie « Terre ! ». À bord, un "
                                    "soldat et un pionnier chargé d'outils attendent de fouler ce Nouveau Monde.",
                            500) + [
                   "",
                   "Dirigez le navire vers la côte pour débarquer, puis fondez",
                   "votre première colonie avec la touche B. Le pionnier pourra",
                   "défricher et labourer les terres autour (touche L)."],
            buttons=[("En avant !", None)])

    def msg(self, text, col=(60, 40, 24)):
        self.messages.append((text, col))
        self.messages = self.messages[-40:]
        if getattr(self, "colony_view", None) or getattr(self, "europe_view", False):
            self.toast = (text, col, pygame.time.get_ticks() + 3500)

    def drop_target(self, pos):
        """La zone de dépôt la plus petite (donc la plus précise) sous la souris."""
        hits = [(r.width * r.height, k, o) for r, k, o in self.cv_drops if r.collidepoint(pos)]
        if not hits:
            return None
        _, k, o = min(hits, key=lambda h: h[0])
        return k, o

    # ------------------------------------------------- fenêtre et résolution
    def initial_window_size(self):
        """Taille de fenêtre au lancement : « fenetre=LxH » dans la config, sinon ~90 % du bureau."""
        cfg = read_config().get("fenetre", "")
        try:
            w, h = (int(v) for v in cfg.lower().split("x"))
            return max(640, w), max(400, h)
        except ValueError:
            pass
        try:
            dw, dh = pygame.display.get_desktop_sizes()[0]
        except (AttributeError, IndexError, pygame.error):
            dw, dh = 1600, 1000
        return max(PAGE_W, int(dw * 0.92)), max(PAGE_H, int(dh * 0.88))

    def open_window(self, size):
        if self.fullscreen:
            self.display = pygame.display.set_mode((0, 0), pygame.FULLSCREEN)
        else:
            try:
                self.display = pygame.display.set_mode(size, pygame.RESIZABLE)
            except pygame.error:
                self.display = pygame.display.set_mode(size)
        self.on_resize()

    def toggle_fullscreen(self):
        if not self.fullscreen:
            self.window_size = self.display.get_size()
        self.fullscreen = not self.fullscreen
        self.open_window(getattr(self, "window_size", self.initial_window_size()))

    def on_resize(self):
        """Recalcule la taille logique de l'écran après un changement de taille de fenêtre."""
        global UI_SCALE
        w, h = self.display.get_size()
        opt = read_config().get("echelle", "auto")
        if opt in ("1", "2", "3"):
            k = int(opt)
        else:
            k = 2 if (w // 2 >= PAGE_W and h // 2 >= PAGE_H) else 1
        while k > 1 and (w // k < PAGE_W or h // k < PAGE_H):
            k -= 1
        if w < PAGE_W or h < PAGE_H:
            # fenêtre plus petite que les écrans fixes : on réduit l'ensemble (rare)
            k = min(w / PAGE_W, h / PAGE_H)
            lw, lh = PAGE_W, PAGE_H
        else:
            lw, lh = w // k, h // k
        UI_SCALE = k
        set_screen_size(lw, lh)
        if k == 1 and (lw, lh) == (w, h):
            self.screen = self.display
        else:
            self.screen = pygame.Surface((lw, lh))
        self._view_size = None
        if hasattr(self, "grain"):
            self.make_ui_backgrounds()
        if hasattr(self, "map_surf"):
            self.clamp_cam()

    def present(self):
        """Affiche l'image logique dans la fenêtre (agrandissement entier, pixels nets)."""
        if self.screen is not self.display:
            w, h = self.display.get_size()
            lw, lh = self.screen.get_size()
            if isinstance(UI_SCALE, int):
                if UI_SCALE == 1:
                    self.display.fill((0, 0, 0))
                    self.display.blit(self.screen, (0, 0))
                else:
                    self.display.fill((0, 0, 0))
                    self.display.blit(pygame.transform.scale(self.screen, (lw * UI_SCALE, lh * UI_SCALE)), (0, 0))
            else:
                self.display.fill((0, 0, 0))
                self.display.blit(pygame.transform.smoothscale(
                    self.screen, (int(lw * UI_SCALE), int(lh * UI_SCALE))), (0, 0))
        pygame.display.flip()

    def page_offset(self):
        return (SCREEN_W - PAGE_W) // 2, (SCREEN_H - PAGE_H) // 2

    def draw_page(self, fn):
        """Dessine un écran fixe (1280 × 800) et le centre dans la fenêtre."""
        global MOUSE_OFF
        real, sw, sh = self.screen, SCREEN_W, SCREEN_H
        ox, oy = self.page_offset()
        MOUSE_OFF = (ox, oy)
        set_screen_size(PAGE_W, PAGE_H)
        self.screen = self.page
        try:
            fn()
        finally:
            set_screen_size(sw, sh)
            self.screen = real
        if (ox, oy) != (0, 0):
            self.screen.fill((14, 9, 5))
            pygame.draw.rect(self.screen, (120, 90, 48), (ox - 3, oy - 3, PAGE_W + 6, PAGE_H + 6), 2)
        self.screen.blit(self.page, (ox, oy))

    @staticmethod
    def page_event(ev):
        """Ramène la position d'un événement souris dans les coordonnées de l'écran fixe."""
        if hasattr(ev, "pos") and MOUSE_OFF != (0, 0):
            return pygame.event.Event(ev.type, dict(ev.dict, pos=(ev.pos[0] - MOUSE_OFF[0],
                                                                  ev.pos[1] - MOUSE_OFF[1])))
        return ev

    def draw_toast(self):
        t = getattr(self, "toast", None)
        if not t or pygame.time.get_ticks() > t[2]:
            return
        text, col, _ = t
        bad = col[0] > 120 and col[1] < 90
        s = self.text("head", text, (255, 236, 200) if bad else (240, 250, 230))
        r = s.get_rect(midbottom=(SCREEN_W // 2, SCREEN_H - 200)).inflate(30, 14)
        pygame.draw.rect(self.screen, (120, 30, 20) if bad else (40, 80, 40), r, border_radius=8)
        pygame.draw.rect(self.screen, (240, 200, 130), r, 2, border_radius=8)
        self.screen.blit(s, s.get_rect(center=r.center))

    # ------------------------------------------------------- art statique
    def make_static_art(self):
        rng = random.Random(1234)
        px = STYLE == "pixel"
        self.grain = make_grain(128, rng)
        self.waves = make_waves(128 if px else 192, rng)
        tf = 0.62 if px else 0.5
        self.tree_art = {st: [art_tree(st, int(T * (tf if st != "scrub" else tf * 0.84)), rng) for _ in range(5)]
                         for st in TREE_PAL}
        self.hill_art = {tid: [art_hill(PALETTE[tid], int(T * 0.62), rng) for _ in range(3)]
                         for tid in TERRAIN if tid not in WATER}
        self.mtn_art = [art_mountain(int(T * 0.78), rng) for _ in range(4)] + \
                       [art_mountain(int(T * 0.56), rng, snowy=False) for _ in range(3)]
        self.deco_art = {k: [art_deco(k, int(T * 0.5), rng) for _ in range(4)]
                         for k in ("flowers", "grass", "wheat", "rocks", "reeds", "dunes", "cactus", "ice")}
        self.rumour_sprite = art_ruins(T)
        self.village_sprites = {k: art_village(int(T * 1.15), TRIBES[k]["kind"], TRIBES[k]["col"]) for k in TRIBES}
        self.brave_sprites = {k: art_unit("brave", int(T * 0.8), tribe_col=TRIBES[k]["col"]) for k in TRIBES}
        self._colony_art = {}
        # ancien nom conservé pour l'écran de colonie
        self.colony_sprite = self.colony_art(None, 3, True)
        self.rival_colony_sprites = {k: self.colony_art(k, 3, False) for k in NATIONS_ALL}
        if px:
            self.icons = {g: art_icon(g, 16) for g in GOODS + ["Marteaux", "Cloches", "Croix", "Savoir"]}
            self.icons2 = {g: pygame.transform.scale(i, (32, 32)) for g, i in self.icons.items()}
        else:
            self.icons = {g: art_icon(g, 18) for g in GOODS + ["Marteaux", "Cloches", "Croix", "Savoir"]}
            self.icons2 = {g: art_icon(g, 34) for g in self.icons}
        self.wood_full = self.make_panel_bg(PAGE_W, PAGE_H, wide=True)
        self.make_ui_backgrounds()
        # anciennes ressources encore utilisées par quelques écrans
        self.unit_sprites = {k: sprite_from(rows) for k, rows in UNIT_SPRITE_ROWS.items()}

    def make_ui_backgrounds(self):
        """Fonds du panneau latéral et de la barre du haut (dépendent de la taille de la fenêtre)."""
        px = STYLE == "pixel"
        self.panel_bg = self.make_panel_bg(PANEL_W, SCREEN_H)
        self.wood = self.panel_bg
        self.topbar = pygame.Surface((SCREEN_W, TOP_H))
        if px:
            self.topbar.blit(self.make_panel_bg(SCREEN_W, TOP_H, wide=True), (0, 0))
            pygame.draw.rect(self.topbar, (30, 18, 8), (0, TOP_H - 3, SCREEN_W, 3))
            pygame.draw.line(self.topbar, (210, 168, 92), (0, TOP_H - 3), (SCREEN_W, TOP_H - 3))
        else:
            for y in range(TOP_H):
                pygame.draw.line(self.topbar, mix((44, 48, 60), (24, 26, 34), y / TOP_H), (0, y), (SCREEN_W, y))
            pygame.draw.line(self.topbar, (200, 162, 84), (0, TOP_H - 2), (SCREEN_W, TOP_H - 2))
            pygame.draw.line(self.topbar, (110, 86, 44), (0, TOP_H - 1), (SCREEN_W, TOP_H - 1))

    def make_panel_bg(self, w, h, wide=False):
        if STYLE == "pixel":
            return self.make_wood_bg(w, h)
        s = pygame.Surface((w, h))
        top, bot = ((38, 42, 54), (22, 24, 32)) if not wide else ((52, 56, 70), (26, 28, 38))
        for y in range(h):
            pygame.draw.line(s, mix(top, bot, y / h), (0, y), (w, y))
        g = pygame.transform.smoothscale(self.grain, (min(w, 512), min(h, 512)))
        for y in range(0, h, g.get_height()):
            for x in range(0, w, g.get_width()):
                s.blit(g, (x, y), special_flags=pygame.BLEND_MULT)
        if wide:
            vign = pygame.Surface((w, h), pygame.SRCALPHA)
            for i in range(40):
                pygame.draw.rect(vign, (0, 0, 0, 4), (i, i, w - 2 * i, h - 2 * i), 1)
            s.blit(vign, (0, 0))
        return s

    def make_wood_bg(self, w, h):
        """Planches de bois en pixel art (blocs de 2 × 2 pixels)."""
        lw, lh = max(1, w // 2), max(1, h // 2)
        s = pygame.Surface((lw, lh))
        r = random.Random(7)
        ph = 12
        for y in range(lh):
            plank = y // ph
            base = (86 + (plank % 3) * 6, 56 + (plank % 2) * 5, 32)
            for x in range(lw):
                f = 1 + 0.08 * math.sin(x * 0.21 + plank * 3 + math.sin(y * 0.4) * 1.5) + r.uniform(-0.04, 0.04)
                s.set_at((x, y), shade(base, f))
            if y % ph == 0:
                pygame.draw.line(s, (40, 24, 12), (0, y), (lw, y))
            elif y % ph == 1:
                pygame.draw.line(s, shade(base, 1.2), (0, y), (lw, y))
        for plank in range(0, lh // ph + 1):
            off = (plank * 53) % 90
            for x in range(off, lw, 90):
                yy = plank * ph + ph // 2
                if yy < lh:
                    s.set_at((x, yy), (40, 30, 20))
        return pygame.transform.scale(s, (w, h))

    def colony_art(self, owner, pop, palisade):
        size = 1 if pop < 4 else 2
        key = (owner, size, palisade)
        if key not in self._colony_art:
            flag = NATIONS_ALL[owner]["col"] if owner else NATION_COL
            self._colony_art[key] = art_colony(int(T * 1.25), flag, 1 if size == 1 else 5, palisade)
        return self._colony_art[key]

    # ----------------------------------------------------- surface carte
    def is_land(self, x, y):
        return not is_water(self.terrain[y][x])

    def build_map_surface(self):
        self.map_surf = pygame.Surface((MAP_W * T, MAP_H * T))
        # distance à la côte (profondeur de l'eau)
        self.wdist = [[0] * MAP_W for _ in range(MAP_H)]
        q = []
        for y in range(MAP_H):
            for x in range(MAP_W):
                if self.is_land(x, y):
                    q.append((x, y))
                else:
                    self.wdist[y][x] = 99
        i = 0
        while i < len(q):
            x, y = q[i]
            i += 1
            for dx, dy in DIRS8:
                nx, ny = x + dx, y + dy
                if 0 <= nx < MAP_W and 0 <= ny < MAP_H and self.wdist[ny][nx] > self.wdist[y][x] + 1:
                    self.wdist[ny][nx] = self.wdist[y][x] + 1
                    q.append((nx, ny))
        self.base_surf = self.render_base()
        self.map_surf = self.base_surf.copy()
        self.redraw_objects(0, 0, MAP_W - 1, MAP_H - 1)
        # mini-carte
        self.minimap_terrain = pygame.Surface((MAP_W * 3, MAP_H * 3))
        for y in range(MAP_H):
            for x in range(MAP_W):
                self.minimap_terrain.fill(self.mini_color(x, y), (x * 3, y * 3, 3, 3))
        self.minimap = pygame.Surface((MAP_W * 3, MAP_H * 3))
        self.minimap.fill((10, 12, 18))
        # brouillard en basse résolution (lissé à l'affichage)
        self.fog_lo = pygame.Surface((MAP_W * 4, MAP_H * 4), pygame.SRCALPHA)
        self.fog_lo.fill((8, 10, 16, 255))
        for y in range(MAP_H):
            for x in range(MAP_W):
                if self.explored[y][x]:
                    self.minimap.blit(self.minimap_terrain, (x * 3, y * 3), (x * 3, y * 3, 3, 3))
                    self.fog_lo.fill((0, 0, 0, 0), (x * 4, y * 4, 4, 4))

    @staticmethod
    def _soft(m):
        """Adoucit un masque binaire (anticrénelage des côtes)."""
        w, h = m.get_size()
        return pygame.transform.smoothscale(pygame.transform.smoothscale(m, (w // 2, h // 2)), (w, h))

    @staticmethod
    def _composite(dst, top, mask):
        """dst = dst × (1 − mask) + top × mask, avec un masque en niveaux de gris."""
        top.blit(mask, (0, 0), special_flags=pygame.BLEND_MULT)
        inv = pygame.Surface(mask.get_size())
        inv.fill((255, 255, 255))
        inv.blit(mask, (0, 0), special_flags=pygame.BLEND_SUB)
        dst.blit(inv, (0, 0), special_flags=pygame.BLEND_MULT)
        dst.blit(top, (0, 0), special_flags=pygame.BLEND_ADD)

    @staticmethod
    def _thresh(src, level):
        out = pygame.Surface(src.get_size())
        out.fill((0, 0, 0))
        t = 256 - level
        pygame.transform.threshold(out, src, (255, 255, 255), (t, t, t), (255, 255, 255), 1, None, True)
        return out

    def _land_color(self, x, y):
        """Couleur de terrain d'une case ; pour l'eau, celle de la terre voisine (évite les franges)."""
        if self.is_land(x, y):
            c = PALETTE[self.terrain[y][x]]
            if self.relief[y][x] == 2:
                c = mix(c, (150, 140, 120), 0.5)
            elif self.relief[y][x] == 1:
                c = mix(c, (150, 136, 90), 0.25)
            return c
        acc = [0, 0, 0]
        n = 0
        for dx, dy in DIRS8:
            nx, ny = x + dx, y + dy
            if 0 <= nx < MAP_W and 0 <= ny < MAP_H and self.is_land(nx, ny):
                c = PALETTE[self.terrain[ny][nx]]
                acc = [acc[i] + c[i] for i in range(3)]
                n += 1
        return tuple(a // n for a in acc) if n else SAND

    def render_base(self):
        """Fond de carte (eau, côtes, couleurs des terrains) pour toute la carte, d'un seul tenant."""
        R = 4
        nw, nh = MAP_W, MAP_H
        W, H = nw * T, nh * T
        seed = self.seed & 0xffff
        lo = pygame.Surface((nw * R, nh * R))
        col_lo = pygame.Surface((nw * R, nh * R))
        dep_lo = pygame.Surface((nw, nh))
        pm, pc = pygame.PixelArray(lo), pygame.PixelArray(col_lo)
        for y in range(nh):
            for x in range(nw):
                land = self.is_land(x, y)
                base = self._land_color(x, y)
                for b in range(R):
                    for a in range(R):
                        v = 255 if land else 0
                        edge_x = (a == 0 and x > 0 and self.is_land(x - 1, y) != land) or \
                                 (a == R - 1 and x < MAP_W - 1 and self.is_land(x + 1, y) != land)
                        edge_y = (b == 0 and y > 0 and self.is_land(x, y - 1) != land) or \
                                 (b == R - 1 and y < MAP_H - 1 and self.is_land(x, y + 1) != land)
                        hh = h32(x * R + a, y * R + b, seed)
                        if (edge_x or edge_y) and hh % 100 < 38:
                            v = 255 - v
                        pm[x * R + a, y * R + b] = (v, v, v)
                        pc[x * R + a, y * R + b] = shade(base, 0.94 + (hh >> 8) % 13 / 100)
                if land:
                    wc = WATER_DEPTH[0]
                elif self.terrain[y][x] == HIGHSEAS:
                    wc = (22, 60, 116)
                else:
                    wc = WATER_DEPTH[min(self.wdist[y][x], 4)]
                dep_lo.set_at((x, y), wc)
        del pm, pc
        mask = pygame.transform.smoothscale(pygame.transform.smoothscale(lo, (nw * 2, nh * 2)), (W, H))
        del lo
        surf = pygame.transform.smoothscale(dep_lo, (W, H))
        # haut-fonds
        m = self._thresh(mask, 22)
        layer = pygame.Surface((W, H))
        layer.fill((112, 190, 214))
        layer.blit(m, (0, 0), special_flags=pygame.BLEND_MULT)
        layer.set_colorkey((0, 0, 0))
        layer.set_alpha(110)
        surf.blit(layer, (0, 0))
        del m
        for yy in range(0, H, self.waves.get_height()):
            for xx in range(0, W, self.waves.get_width()):
                surf.blit(self.waves, (xx, yy))
        del layer
        # plage et liseré (bords adoucis)
        for col, level in ((SAND, 78), ((104, 92, 58), 108)):
            m = self._soft(self._thresh(mask, level))
            layer = pygame.Surface((W, H))
            layer.fill(col)
            self._composite(surf, layer, m)
            del m, layer
        # terres
        land_m = self._soft(self._thresh(mask, 128))
        del mask
        layer = pygame.transform.smoothscale(pygame.transform.smoothscale(col_lo, (nw * 2, nh * 2)), (W, H))
        gw = self.grain.get_width()
        for yy in range(0, H, gw):
            for xx in range(0, W, gw):
                layer.blit(self.grain, (xx, yy), special_flags=pygame.BLEND_MULT)
        self._composite(surf, layer, land_m)
        return surf

    def redraw_objects(self, tx0, ty0, tx1, ty1):
        """Redessine sols et objets (forêts, reliefs, routes…) des cases indiquées, à partir du fond."""
        M = 1
        ax0, ay0 = max(0, tx0 - M), max(0, ty0 - M)
        ax1, ay1 = min(MAP_W - 1, tx1 + M), min(MAP_H - 1, ty1 + M)
        area = pygame.Rect(ax0 * T, ay0 * T, (ax1 - ax0 + 1) * T, (ay1 - ay0 + 1) * T)
        surf = self.base_surf.subsurface(area).copy()
        for y in range(ay0, ay1 + 1):
            for x in range(ax0, ax1 + 1):
                if self.is_land(x, y):
                    self.draw_tile_ground(surf, x, y, (x - ax0) * T, (y - ay0) * T)
        for y in range(ay0, ay1 + 1):
            for x in range(ax0, ax1 + 1):
                if self.is_land(x, y):
                    self.draw_tile_objects(surf, x, y, (x - ax0) * T, (y - ay0) * T)
        if STYLE == "pixel":
            surf = quantize(surf)       # palette commune, une seule fois (plus à chaque image)
        inner = pygame.Rect((tx0 - ax0) * T, (ty0 - ay0) * T, (tx1 - tx0 + 1) * T, (ty1 - ty0 + 1) * T)
        self.map_surf.blit(surf, (tx0 * T, ty0 * T), inner)

    def draw_tile_ground(self, s, x, y, ox, oy):
        """Ce qui est « au sol » : labours, routes, petites décorations."""
        t = self.terrain[y][x]
        rng = random.Random(h32(x, y, self.seed))
        if (x, y) in self.plowed and not self.forest[y][x]:
            base = PALETTE[t]
            furrow = shade(mix(base, (126, 92, 50), 0.6), 0.82)
            ridge = shade(mix(base, (160, 124, 76), 0.4), 1.08)
            step = max(3, int(U(6)))
            for k in range(step, T - 2, step):
                pygame.draw.line(s, furrow, (ox + int(U(5)), oy + k + 1), (ox + T - int(U(6)), oy + k - int(U(2))),
                                 max(1, int(U(2))))
                pygame.draw.line(s, ridge, (ox + int(U(5)), oy + k - 1), (ox + T - int(U(6)), oy + k - int(U(4))), 1)
        elif not self.forest[y][x] and not self.relief[y][x]:
            deco = {PLAINS: "wheat", GRASS: "grass", PRAIRIE: "flowers", SAVANNAH: "grass", DESERT: "dunes",
                    TUNDRA: "rocks", MARSH: "reeds", SWAMP: "reeds", ARCTIC: "ice"}.get(t)
            if deco and rng.random() < 0.75:
                spr = rng.choice(self.deco_art[deco])
                s.blit(spr, (ox + rng.randint(0, T // 2), oy + rng.randint(0, T // 2)))
            if t == DESERT and rng.random() < 0.3:
                spr = rng.choice(self.deco_art["cactus"])
                s.blit(spr, (ox + rng.randint(0, T // 2), oy + rng.randint(0, T // 3)))
        if (x, y) in getattr(self, "roads", ()):
            self.draw_road(s, x, y, ox, oy)

    def draw_tile_objects(self, s, x, y, ox, oy):
        """Reliefs et forêts, qui débordent un peu sur les cases voisines."""
        t = self.terrain[y][x]
        rng = random.Random(h32(x, y, self.seed, 7))
        if self.relief[y][x] == 2:
            items = [(rng.choice(self.mtn_art[:4]), ox + T * 0.5 + U(rng.uniform(-5, 5)), oy + T * 0.72)]
            items.append((rng.choice(self.mtn_art[4:]), ox + T * 0.22, oy + T * 0.92))
            items.append((rng.choice(self.mtn_art[4:]), ox + T * 0.8, oy + T * 0.95))
            items.sort(key=lambda it: it[2])
            for spr, cx, by in items:
                s.blit(spr, (int(cx - spr.get_width() / 2), int(by - spr.get_height())))
            return
        if self.relief[y][x] == 1:
            arts = self.hill_art[t]
            for cx, by in ((0.32, 0.62), (0.7, 0.78), (0.4, 0.98)):
                spr = rng.choice(arts)
                s.blit(spr, (int(ox + T * cx - spr.get_width() / 2 + U(rng.uniform(-3, 3))),
                             int(oy + T * by - spr.get_height())))
        if self.forest[y][x]:
            style = TERRAIN[t].get("tree", "decid")
            n = 4 if self.relief[y][x] else 7
            pts = []
            for k in range(n):
                px = ox + T * ((k % 3) / 3 + 0.17) + U(rng.uniform(-6, 6))
                py = oy + T * ((k // 3) / 2.6 + 0.38) + U(rng.uniform(-4, 5))
                pts.append((px, py))
            pts.sort(key=lambda p: p[1])
            for px, py in pts:
                st = style
                if t == PLAINS and rng.random() < 0.4:
                    st = "conifer"
                spr = rng.choice(self.tree_art[st])
                s.blit(spr, (int(px - spr.get_width() / 2), int(py - spr.get_height() * 0.9)))

    def draw_road(self, s, x, y, ox, oy):
        cx, cy = ox + T // 2, oy + T // 2
        links = [(dx, dy) for dx, dy in DIRS8
                 if 0 <= x + dx < MAP_W and 0 <= y + dy < MAP_H
                 and ((x + dx, y + dy) in self.roads or any(c.x == x + dx and c.y == y + dy
                                                              for c in getattr(self, "colonies", [])))]
        for col, w in (((96, 70, 40), max(3, int(U(9)))), ((168, 132, 84), max(1, int(U(6))))):
            for dx, dy in links:
                pygame.draw.line(s, col, (cx, cy), (cx + dx * T // 2, cy + dy * T // 2), w)
            pygame.draw.circle(s, col, (cx, cy), w // 2 + 1)
        if STYLE != "pixel":
            for dx, dy in links:
                pygame.draw.aaline(s, (196, 166, 116), (cx - 1, cy - 1),
                                   (cx + dx * T // 2 - 1, cy + dy * T // 2 - 1))

    def mini_color(self, x, y):
        if not self.is_land(x, y):
            return WATER_DEPTH[min(4, self.wdist[y][x])] if self.terrain[y][x] != HIGHSEAS else (22, 60, 116)
        return self._land_color(x, y)

    def refresh_tile(self, x, y):
        """Redessine une case (et ses voisines) après un changement : défrichage, labour, route…"""
        self.redraw_objects(max(0, x - 1), max(0, y - 1), min(MAP_W - 1, x + 1), min(MAP_H - 1, y + 1))
        for yy in range(max(0, y - 1), min(MAP_H, y + 2)):
            for xx in range(max(0, x - 1), min(MAP_W, x + 2)):
                self.minimap_terrain.fill(self.mini_color(xx, yy), (xx * 3, yy * 3, 3, 3))
                if self.explored[yy][xx]:
                    self.minimap.blit(self.minimap_terrain, (xx * 3, yy * 3), (xx * 3, yy * 3, 3, 3))

    # ------------------------------------------------------------- unités
    def sprite_for(self, kind, skill=None, scale=1, owner=None):
        """Illustration d'une unité ; « scale » × 16 pixels (comme les anciennes vignettes)."""
        key = (kind, skill, scale, owner)
        cache = self.__dict__.setdefault("_scache", {})
        if key not in cache:
            coat = SKILLS[skill]["coat"] if skill and skill in SKILLS and kind in ("colon", "pionnier") else None
            n = NATIONS_ALL[owner] if owner else dict(col=NATION_COL, dark=NATION_DARK)
            f = 1.25 if UNIT_TYPES.get(kind, {}).get("domain") == "sea" else 1.15
            if STYLE == "pixel" and scale >= 2 and abs(scale - round(scale)) < 0.01:
                base = self.sprite_for(kind, skill, 1, owner)
                k = max(1, int(round(scale)))
                cache[key] = pygame.transform.scale(base, (base.get_width() * k, base.get_height() * k))
            else:
                size = int(16 * scale * f)
                cache[key] = art_unit(kind, size, coat, n["col"], n["dark"])
        return cache[key]

    def map_sprite(self, u):
        # en pixel art : sprite dessiné directement à la taille voulue (fin, détaillé), arrondi à 1/16
        sc = T / 16 * (0.92 if u.is_ship else 0.82)
        if STYLE == "pixel":
            sc = round(sc * 16) / 16 + 0.001
        return self.sprite_for(u.kind, u.skill, sc, u.owner)

    def draw_unit(self, surf, u, ox, oy, stacked=False):
        spr = self.map_sprite(u)
        sx = ox + (T - spr.get_width()) // 2
        sy = oy + T - spr.get_height() - (2 if not u.is_ship else -2)
        if stacked:
            surf.blit(spr, (sx + 5, sy - 4))
        surf.blit(spr, (sx, sy))
        # écusson
        if u.owner:
            bc = NATIONS_ALL[u.owner]["col"]
        else:
            bc = NATION_COL if u.moves > 0 else shade(NATION_COL, 0.55)
        if STYLE == "pixel":
            # petit fanion façon années 90 : liseré noir, reflet clair, lettre d'état
            q = max(1, T // 16)
            r = pygame.Rect(ox + q, oy + q, 5 * q, 7 * q)
            pygame.draw.rect(surf, (20, 16, 12), r.inflate(2, 2))
            pygame.draw.rect(surf, bc, r)
            surf.fill(shade(bc, 1.35), (r.x, r.y, r.width, q))
            mark = "G" if u.goto else {"S": "S", "F": "F", "W": "T", "R": "R"}.get(u.state, "")
            if mark:
                self.blit_on(surf, "tiny", mark, (255, 255, 255), r.center)
            return
        r = pygame.Rect(ox + 2, oy + 2, 12, 15)
        pygame.draw.rect(surf, (20, 18, 16), r.inflate(2, 2), border_radius=3)
        pygame.draw.rect(surf, bc, r, border_radius=3)
        pygame.draw.rect(surf, (250, 246, 236), r, 1, border_radius=3)
        mark = {"S": "S", "F": "F", "W": "T", "R": "R"}.get(u.state, "")
        if u.goto:
            mark = "→"
        if mark:
            self.blit_on(surf, "tiny", mark, (255, 255, 255), r.center)

    def blit_on(self, surf, font, s, col, center):
        t = self.text(font, s, col)
        surf.blit(t, t.get_rect(center=center))

    # -------------------------------------------------------------- carte
    def draw_map(self):
        vw, vh = self.view_size()
        if getattr(self, "_view_size", None) != (vw, vh):
            self.view = pygame.Surface((vw, vh))
            self._view_size = (vw, vh)
        view = self.view
        cx, cy = int(self.cam_x), int(self.cam_y)
        view.fill((8, 10, 16))
        view.blit(self.map_surf, (0, 0), (cx, cy, vw, vh))
        tx0, ty0 = max(0, cx // T), max(0, cy // T)
        tx1, ty1 = min(MAP_W - 1, (cx + vw) // T), min(MAP_H - 1, (cy + vh) // T)
        now = pygame.time.get_ticks()
        sel = self.selected
        colony_labels = []
        rival_pos = {}
        for o in self.rival_units:
            rival_pos.setdefault((o.x, o.y), []).append(o)
        rival_cols = {(c.x, c.y): c for c in self.rival_colonies}
        # reflets animés sur l'eau
        for ty in range(ty0, ty1 + 1):
            for tx in range(tx0, tx1 + 1):
                if self.explored[ty][tx] and self.terrain[ty][tx] in WATER:
                    hh = h32(tx, ty)
                    ph = (now / 900.0 + (hh % 100) / 17.0)
                    a = (math.sin(ph) + 1) / 2
                    if a > 0.7:
                        px = tx * T - cx + int(U(6)) + hh % max(1, T - int(U(18)))
                        py = ty * T - cy + int(U(8)) + (hh >> 8) % max(1, T - int(U(16)))
                        w = int(U(6 + 6 * a))
                        if STYLE == "pixel":
                            pygame.draw.line(view, (200, 228, 244), (px, py), (px + max(1, w), py))
                        else:
                            pygame.draw.aaline(view, (200, 228, 244), (px, py), (px + w, py - 1))
        # sélection : anneau lumineux sous l'unité
        if sel:
            sx, sy = sel.x * T - cx, sel.y * T - cy
            pulse = (math.sin(now / 220.0) + 1) / 2
            ring = pygame.Surface((T, T // 2), pygame.SRCALPHA)
            pygame.draw.ellipse(ring, (255, 226, 110, int(120 + 100 * pulse)), ring.get_rect(), max(1, int(U(3))))
            view.blit(ring, (sx, sy + T - T // 2 + 2))
        for ty in range(ty0, ty1 + 1):
            for tx in range(tx0, tx1 + 1):
                if not self.explored[ty][tx]:
                    continue
                ox, oy = tx * T - cx, ty * T - cy
                if (tx, ty) in self.rumours:
                    view.blit(self.rumour_sprite, (ox, oy))
                vil = self.village_map.get((tx, ty))
                if vil:
                    spr = self.village_sprites[vil.tribe]
                    view.blit(spr, (ox + (T - spr.get_width()) // 2, oy + T - spr.get_height() + 2))
                    if vil.mission:
                        a, b = int(U(12)), int(U(8))
                        pygame.draw.rect(view, (40, 30, 20), (ox + T - a, oy + 1, int(U(9)) + 1, int(U(14)) + 1))
                        pygame.draw.line(view, (250, 240, 210), (ox + T - b, oy + 2), (ox + T - b, oy + int(U(13))),
                                         max(1, int(U(2))))
                        pygame.draw.line(view, (250, 240, 210), (ox + T - int(U(11)), oy + int(U(7))),
                                         (ox + T - int(U(5)), oy + int(U(7))), max(1, int(U(2))))
                rcol = rival_cols.get((tx, ty))
                if rcol:
                    spr = self.colony_art(rcol.owner, rcol.pop, "palissade" in rcol.built)
                    view.blit(spr, (ox + (T - spr.get_width()) // 2, oy + T - spr.get_height() + 4))
                    colony_labels.append(rcol)
                elif (tx, ty) in rival_pos:
                    grp = rival_pos[(tx, ty)]
                    top = max(grp, key=lambda o: COMBAT.get(o.kind, (0, 0))[1])
                    self.draw_unit(view, top, ox, oy, stacked=len(grp) > 1)
                col = self.colony_at(tx, ty)
                if col:
                    spr = self.colony_art(None, col.pop, "palissade" in col.built)
                    view.blit(spr, (ox + (T - spr.get_width()) // 2, oy + T - spr.get_height() + 4))
                    colony_labels.append(col)
                stack = [u for u in self.units if u.x == tx and u.y == ty and not u.carrier]
                if stack:
                    top = None
                    if sel and sel.x == tx and sel.y == ty:
                        top = sel.carrier or sel
                    elif not col:
                        ships = [s for s in stack if s.is_ship]
                        top = ships[0] if ships else stack[0]
                    if top is not None:
                        self.draw_unit(view, top, ox, oy, stacked=len(stack) > 1 and not col)
        # braves amérindiens
        occupied = {(u.x, u.y) for u in self.units}
        for v, bx, by in self.braves:
            if tx0 <= bx <= tx1 and ty0 <= by <= ty1 and self.explored[by][bx] \
                    and (bx, by) not in occupied and not self.colony_at(bx, by):
                spr = self.brave_sprites[v.tribe]
                view.blit(spr, (bx * T - cx + (T - spr.get_width()) // 2, by * T - cy + T - spr.get_height()))
        # brouillard adouci
        fx0, fy0 = max(0, tx0 - 1), max(0, ty0 - 1)
        fx1, fy1 = min(MAP_W - 1, tx1 + 1), min(MAP_H - 1, ty1 + 1)
        sub = self.fog_lo.subsurface((fx0 * 4, fy0 * 4, (fx1 - fx0 + 1) * 4, (fy1 - fy0 + 1) * 4))
        fog = pygame.transform.smoothscale(sub, ((fx1 - fx0 + 1) * T, (fy1 - fy0 + 1) * T))
        view.blit(fog, (fx0 * T - cx, fy0 * T - cy))
        # destination et survol
        if sel and sel.goto:
            gx, gy = sel.goto[0] * T - cx, sel.goto[1] * T - cy
            a = int(U(8))
            pygame.draw.line(view, (60, 40, 20), (gx + T // 2, gy + a), (gx + T // 2, gy + T - a), max(1, int(U(2))))
            pygame.draw.polygon(view, (220, 50, 40), [(gx + T // 2, gy + a), (gx + T // 2 + int(U(14)), gy + int(U(13))),
                                                      (gx + T // 2, gy + int(U(18)))])
        if self.hover and not self.dialog and not self.colony_view:
            hx, hy = self.hover[0] * T - cx, self.hover[1] * T - cy
            hl = pygame.Surface((T, T), pygame.SRCALPHA)
            rad = 0 if STYLE == "pixel" else 6
            pygame.draw.rect(hl, (255, 255, 255, 36), hl.get_rect(), border_radius=rad)
            pygame.draw.rect(hl, (255, 255, 255, 140), hl.get_rect(), 1, border_radius=rad)
            view.blit(hl, (hx, hy))
        # mise à l'échelle lissée
        self.screen.set_clip(pygame.Rect(VIEW_X, VIEW_Y, VIEW_W, VIEW_H))
        z = self.zoom
        if STYLE == "pixel":
            if z == 1:
                self.screen.blit(view, (VIEW_X, VIEW_Y))
            else:
                self.screen.blit(pygame.transform.scale(view, (int(vw * z), int(vh * z))), (VIEW_X, VIEW_Y))
        elif abs(z - 1.0) < 1e-6:
            self.screen.blit(view, (VIEW_X, VIEW_Y))
        else:
            self.screen.blit(pygame.transform.smoothscale(view, (int(vw * z), int(vh * z))), (VIEW_X, VIEW_Y))
        # noms des colonies
        for col in colony_labels:
            px = int(VIEW_X + (col.x * T - cx + T / 2) * z)
            py = int(VIEW_Y + (col.y * T + T - cy) * z) - 2
            surf = self.text("label", col.name, (255, 248, 230))
            w = surf.get_width() + 34
            r = pygame.Rect(px - w // 2, py, w, surf.get_height() + 4)
            sh = pygame.Surface((r.width, r.height), pygame.SRCALPHA)
            pygame.draw.rect(sh, (0, 0, 0, 90), sh.get_rect(), border_radius=9)
            self.screen.blit(sh, (r.x + 2, r.y + 2))
            pygame.draw.rect(self.screen, (34, 36, 46), r, border_radius=9)
            pygame.draw.rect(self.screen, (200, 162, 84), r, 1, border_radius=9)
            pc = pygame.Rect(r.x + 3, r.y + 3, 22, r.height - 6)
            pygame.draw.rect(self.screen, NATIONS_ALL[col.owner]["col"] if col.owner else NATION_COL, pc,
                             border_radius=7)
            bgc = NATIONS_ALL[col.owner]["col"] if col.owner else NATION_COL
            light = bgc[0] * 0.3 + bgc[1] * 0.59 + bgc[2] * 0.11 > 150
            self.blit_text("small", str(col.pop), (40, 30, 10) if light else (255, 255, 255),
                           (pc.centerx, pc.y + 1), center=True)
            self.screen.blit(surf, (r.x + 29, r.y + 2))
        if self.goto_mode and not self.dialog:
            self.banner(f"Aller à : cliquez sur la destination de {self.goto_mode.name.lower()} — Échap pour annuler",
                        (VIEW_X + VIEW_W // 2, VIEW_Y + 14), top=True)
        if self.selected is None and not self.dialog and not self.colony_view:
            a = int(170 + 85 * math.sin(now / 300.0))
            self.banner("Fin du tour — appuyez sur Entrée", (VIEW_X + VIEW_W // 2, VIEW_Y + VIEW_H - 16),
                        alpha=a)
        self.screen.set_clip(None)

    def banner(self, msg, pos, top=False, alpha=255):
        s = self.text("head", msg, (255, 240, 200))
        r = s.get_rect(midtop=pos) if top else s.get_rect(midbottom=pos)
        r = r.inflate(32, 14)
        b = pygame.Surface(r.size, pygame.SRCALPHA)
        pygame.draw.rect(b, (24, 26, 34, 225), b.get_rect(), border_radius=12)
        pygame.draw.rect(b, (200, 162, 84, 255), b.get_rect(), 2, border_radius=12)
        b.blit(s, s.get_rect(center=b.get_rect().center))
        b.set_alpha(alpha)
        self.screen.blit(b, r)

    def draw_topbar(self):
        self.screen.blit(self.topbar, (0, 0))
        gold_c = (236, 198, 104)
        x = 14
        x += self.blit_text("head", "NOUVEAU MONDE", gold_c, (x, 5), shadow=(0, 0, 0)) + 26
        for icon, txt in (("Croix", None), ):
            pass
        x += self.blit_text("text", f"{self.year_label()}", (236, 230, 214), (x, 6), shadow=(0, 0, 0)) + 22
        self.screen.blit(self.icons["Argent"], (x, 6))
        x += 22
        x += self.blit_text("text", f"{self.gold} pièces d'or", (236, 230, 214), (x, 6), shadow=(0, 0, 0)) + 22
        x += self.blit_text("text", f"Colonies : {len(self.colonies)}", (236, 230, 214), (x, 6),
                            shadow=(0, 0, 0)) + 22
        if self.indep == "guerre":
            self.blit_text("text", "GUERRE D'INDÉPENDANCE", (255, 120, 100), (x, 6), shadow=(0, 0, 0))
        sea = len(self.voyages)
        label = f"Europe (E){' · ' + str(len(self.europe_ships)) + ' au port' if self.europe_ships else ''}" \
                f"{' · ' + str(sea) + ' en mer' if sea else ''}"
        w = self.fonts["small"].size(label)[0] + 24
        self.europe_btn = pygame.Rect(SCREEN_W - PANEL_W - w - 10, 4, w, 22)
        hover = self.europe_btn.collidepoint(mouse_pos())
        pygame.draw.rect(self.screen, (150, 70, 46) if hover else (118, 54, 36), self.europe_btn, border_radius=11)
        pygame.draw.rect(self.screen, (220, 180, 110), self.europe_btn, 1, border_radius=11)
        self.blit_text("small", label, (255, 244, 224), (self.europe_btn.centerx, 7), center=True)
        self.blit_text("small", f"{NATION_NAME}   ·   {'Pixel art' if STYLE == 'pixel' else 'Illustré'} (F10)",
                       (190, 182, 166), (SCREEN_W - PANEL_W + 14, 8), shadow=(0, 0, 0))

    def parchment(self, r):
        if STYLE == "pixel":
            pygame.draw.rect(self.screen, (20, 12, 6), r.move(3, 3))
            pygame.draw.rect(self.screen, (54, 34, 18), r.inflate(4, 4))
            pygame.draw.rect(self.screen, (224, 202, 154), r)
            pygame.draw.rect(self.screen, (244, 230, 196), (r.x, r.y, r.width, 2))
            pygame.draw.rect(self.screen, (244, 230, 196), (r.x, r.y, 2, r.height))
            pygame.draw.rect(self.screen, (172, 142, 96), (r.x, r.bottom - 2, r.width, 2))
            pygame.draw.rect(self.screen, (172, 142, 96), (r.right - 2, r.y, 2, r.height))
            return
        sh = pygame.Surface((r.width + 8, r.height + 8), pygame.SRCALPHA)
        pygame.draw.rect(sh, (0, 0, 0, 80), sh.get_rect(), border_radius=12)
        self.screen.blit(sh, (r.x - 1, r.y + 3))
        card = self._card_cache.get(r.size)
        if card is None:
            card = pygame.Surface(r.size, pygame.SRCALPHA)
            for y in range(r.height):
                pygame.draw.line(card, mix((246, 236, 212), (228, 212, 180), y / max(1, r.height)), (0, y),
                                 (r.width, y))
            g = pygame.transform.smoothscale(self.grain, (min(r.width, 256), min(r.height, 256)))
            for yy in range(0, r.height, g.get_height()):
                for xx in range(0, r.width, g.get_width()):
                    card.blit(g, (xx, yy), special_flags=pygame.BLEND_MULT)
            mask = pygame.Surface(r.size, pygame.SRCALPHA)
            pygame.draw.rect(mask, (255, 255, 255, 255), mask.get_rect(), border_radius=10)
            card.blit(mask, (0, 0), special_flags=pygame.BLEND_RGBA_MIN)
            pygame.draw.rect(card, (176, 140, 84), card.get_rect(), 1, border_radius=10)
            if len(self._card_cache) > 200:
                self._card_cache.clear()
            self._card_cache[r.size] = card
        self.screen.blit(card, r.topleft)

    # ----------------------------------------------------------- caméra
    def view_size(self):
        return math.ceil(VIEW_W / self.zoom), math.ceil(VIEW_H / self.zoom)

    def set_zoom(self, step, anchor=None):
        i = clamp(self.zoom_i + step, 0, len(ZOOMS) - 1)
        if i == self.zoom_i:
            return
        if anchor is None:
            anchor = (VIEW_X + VIEW_W // 2, VIEW_Y + VIEW_H // 2)
        bx = self.cam_x + (anchor[0] - VIEW_X) / self.zoom
        by = self.cam_y + (anchor[1] - VIEW_Y) / self.zoom
        self.zoom_i = i
        self.zoom = ZOOMS[i]
        self.cam_x = bx - (anchor[0] - VIEW_X) / self.zoom
        self.cam_y = by - (anchor[1] - VIEW_Y) / self.zoom
        self.clamp_cam()

    # ----------------------------------------------------------- outils
    def text(self, font, s, col):
        key = (font, s, col)
        surf = self._tcache.get(key)
        if surf is None:
            if len(self._tcache) > 1500:
                self._tcache.clear()
            surf = self.fonts[font].render(s, True, col)
            self._tcache[key] = surf
        return surf

    def blit_text(self, font, s, col, pos, shadow=None, center=False):
        surf = self.text(font, s, col)
        x, y = pos
        if center:
            x -= surf.get_width() // 2
        if shadow:
            self.screen.blit(self.text(font, s, shadow), (x + 1, y + 1))
        self.screen.blit(surf, (x, y))
        return surf.get_width()

    def wrap(self, font, s, width):
        words, lines, cur = s.split(), [], ""
        for w in words:
            test = (cur + " " + w).strip()
            if self.fonts[font].size(test)[0] <= width:
                cur = test
            else:
                if cur:
                    lines.append(cur)
                cur = w
        if cur:
            lines.append(cur)
        return lines

    def year_label(self, turn=None):
        turn = self.turn if turn is None else turn
        y = 1492 + turn - 1
        if y < 1600:
            return str(y)
        k = turn - (1600 - 1492 + 1)
        return ("Printemps " if k % 2 == 0 else "Automne ") + str(1600 + k // 2)

    def units_at(self, x, y):
        return [u for u in self.units if u.x == x and u.y == y]

    def colony_at(self, x, y):
        for c in self.colonies:
            if c.x == x and c.y == y:
                return c
        return None

    def cargo(self, ship):
        if ship.passengers:
            return list(ship.passengers)
        return [u for u in self.units if u.carrier is ship]

    def used_holds(self, ship):
        return len(self.cargo(ship)) + len(ship.goods)

    def free_holds(self, ship):
        return ship.t["capacity"] - self.used_holds(ship)

    def reveal(self, x, y, r):
        for yy in range(y - r, y + r + 1):
            for xx in range(x - r, x + r + 1):
                if 0 <= xx < MAP_W and 0 <= yy < MAP_H and not self.explored[yy][xx]:
                    self.explored[yy][xx] = True
                    self.check_contacts(xx, yy)
                    if hasattr(self, "minimap"):
                        self.minimap.blit(self.minimap_terrain, (xx * 3, yy * 3), (xx * 3, yy * 3, 3, 3))
                        self.fog_lo.fill((0, 0, 0, 0), (xx * 4, yy * 4, 4, 4))

    # ----------------------------------------------------------- caméra
    def clamp_cam(self):
        vw, vh = self.view_size()
        self.cam_x = clamp(int(self.cam_x), 0, max(0, MAP_W * T - vw))
        self.cam_y = clamp(int(self.cam_y), 0, max(0, MAP_H * T - vh))

    def center_on(self, x, y):
        vw, vh = self.view_size()
        self.cam_x = x * T + T // 2 - vw // 2
        self.cam_y = y * T + T // 2 - vh // 2
        self.clamp_cam()

    def ensure_visible(self, x, y):
        vw, vh = self.view_size()
        px, py = x * T, y * T
        if px < self.cam_x + T or px > self.cam_x + vw - 2 * T or py < self.cam_y + T or py > self.cam_y + vh - 2 * T:
            self.center_on(x, y)

    def screen_to_tile(self, mx, my):
        if not (VIEW_X <= mx < VIEW_X + VIEW_W and VIEW_Y <= my < VIEW_Y + VIEW_H):
            return None
        bx = self.cam_x + (mx - VIEW_X) / self.zoom
        by = self.cam_y + (my - VIEW_Y) / self.zoom
        tx, ty = int(bx // T), int(by // T)
        if 0 <= tx < MAP_W and 0 <= ty < MAP_H:
            return tx, ty
        return None

    # --------------------------------------------------------- mouvement
    def has_road(self, x, y):
        return (x, y) in self.roads or self.colony_at(x, y) is not None

    def move_cost(self, u, x, y, fx=None, fy=None):
        """Coût en tiers de point de mouvement pour entrer sur (x, y) depuis (fx, fy)."""
        if u.is_ship:
            return MP
        if fx is not None and self.has_road(fx, fy) and self.has_road(x, y):
            return 1
        if self.colony_at(x, y):
            return MP
        if self.relief[y][x] == 2:
            return 3 * MP
        if self.relief[y][x] == 1 or self.forest[y][x]:
            return 2 * MP
        if self.terrain[y][x] in (MARSH, SWAMP):
            return 2 * MP
        return MP

    def passable(self, u, x, y):
        if u.is_ship:
            return is_water(self.terrain[y][x]) or self.colony_at(x, y) is not None
        if self.rival_colony_at(x, y) or any(o.x == x and o.y == y for o in self.rival_units):
            return False
        return self.is_land(x, y) and (x, y) not in self.village_map

    def try_move(self, u, dx, dy, quiet=False):
        if u.moves <= 0:
            return False
        nx, ny = u.x + dx, u.y + dy
        if not (0 <= nx < MAP_W and 0 <= ny < MAP_H):
            return False
        water = is_water(self.terrain[ny][nx])
        col = self.colony_at(nx, ny)
        enemy_ship = next((o for o in self.rival_units if o.x == nx and o.y == ny and o.is_ship), None) \
            if water else None
        if enemy_ship:
            if quiet or not u.is_ship:
                return False
            return self.player_naval_attack(u, enemy_ship)
        if self.rival_colony_at(nx, ny) or (not water and any(o.x == nx and o.y == ny for o in self.rival_units)):
            if quiet or u.is_ship:
                if not quiet:
                    self.msg("Ce port appartient à une puissance rivale.", (150, 40, 30))
                return False
            if u.carrier:
                self.msg("Débarquez d'abord.", (150, 40, 30))
                return False
            return self.player_attack(u, nx, ny)
        vil = self.village_map.get((nx, ny))
        if vil:
            if quiet:
                return False
            if u.is_ship and not u.goods:
                self.msg("Chargez des marchandises pour commercer avec ce village.", (150, 40, 30))
                return False
            if u.is_ship:
                self.trade_dialog(u, vil)
                vil.visited = True
            else:
                if u.carrier:
                    self.msg("Débarquez d'abord.", (150, 40, 30))
                    return False
                self.visit_village(u, vil)
            return True
        if u.is_ship:
            if water or col:
                u.x, u.y = nx, ny
                u.moves -= MP
                for c in self.cargo(u):
                    c.x, c.y = nx, ny
                self.reveal(nx, ny, u.t["sight"])
                if col and not quiet:
                    self.msg(f"{u.name} entre dans le port de {col.name}.")
                if self.terrain[ny][nx] != HIGHSEAS:
                    u.sail_asked = False          # hors de la haute mer : la question pourra revenir
                elif not quiet and not getattr(u, "sail_asked", False):
                    u.sail_asked = True
                    self.ask_sail(u)
                return True
            cargo = self.cargo(u)
            if cargo:
                for c in cargo:
                    c.carrier, c.state, c.goto = None, "", None
                    c.x, c.y, c.moves = nx, ny, 0
                    self.reveal(nx, ny, c.t["sight"])
                self.msg("Vos hommes débarquent sur le rivage !", (30, 90, 30))
                for c in cargo:
                    self.check_rumour(c)
                self.selected = cargo[0]
                return True
            if not quiet:
                self.msg("Un navire ne peut pas aller sur la terre ferme.", (150, 40, 30))
            return False
        # unité terrestre
        if water and not col and u.kind == "chariot":
            if not quiet:
                self.msg("Un chariot ne peut pas embarquer.", (150, 40, 30))
            return False
        if water and not col:
            ship = next((s for s in self.units_at(nx, ny)
                         if s.is_ship and self.free_holds(s) > 0), None)
            if ship:
                u.carrier, u.state, u.goto = ship, "S", None
                u.x, u.y, u.moves = nx, ny, 0
                self.msg(f"{u.name} embarque à bord : {ship.name.lower()}.")
                return True
            if not quiet:
                self.msg("Vos hommes ne savent pas marcher sur l'eau !", (150, 40, 30))
            return False
        if u.carrier:
            u.carrier, u.state = None, ""
            u.moves = 0
        else:
            u.moves = max(0, u.moves - self.move_cost(u, nx, ny, u.x, u.y))
        u.x, u.y = nx, ny
        self.reveal(nx, ny, u.t["sight"])
        self.check_rumour(u)
        return True

    def check_rumour(self, u):
        pos = (u.x, u.y)
        if pos not in self.rumours:
            return
        self.rumours.discard(pos)
        r = self.rng.random()
        if u.kind == "eclaireur":
            r = 0.2 + r * 0.8                    # les éclaireurs trouvent plus souvent quelque chose
        if self.has("desoto"):
            r = 0.32 + r * 0.68
        near = [v for v in self.villages if max(abs(v.x - u.x), abs(v.y - u.y)) <= 4]
        special = self.rng.random()
        if special < 0.04:
            for _ in range(4):
                self.add_immigrant(self.random_immigrant())
            text = (f"Vous découvrez la Fontaine de Jouvence ! La nouvelle se répand en Europe : quatre "
                    f"immigrants attendent sur les quais de {EUROPE_PORT}.")
        elif special < 0.08 and near and not self.has("desoto"):
            v = near[0]
            self.add_alarm(v, 40, 15)
            text = f"Vos hommes ont profané une sépulture des {v.tname} ! Leur colère est terrible."
        elif r < 0.32:
            text = "Ces ruines ne renferment que des vestiges sans valeur."
        elif r < 0.62:
            g = self.rng.randint(5, 25) * 10
            self.gold += g
            text = f"Vous découvrez un petit trésor : {g} pièces d'or !"
        elif r < 0.78:
            nu = Unit("colon", u.x, u.y)
            nu.moves = 0
            self.units.append(nu)
            text = "Les survivants d'une expédition perdue se joignent à vous : un nouveau colon !"
        elif r < 0.88:
            g = self.rng.randint(30, 80) * 10
            self.gold += g
            text = f"Les ruines d'une cité oubliée cachaient {g} pièces d'or !"
        else:
            self.reveal(u.x, u.y, 5)
            text = "Une vieille carte trouvée dans les ruines révèle les terres alentour."
        self.msg(text, (30, 90, 30))
        self.dialog = dict(title="Rumeurs de trésors", lines=self.wrap("text", text, 440),
                           buttons=[("Bien", None)])

    def find_path(self, u, tx, ty):
        start, goal = (u.x, u.y), (tx, ty)
        if start == goal or not self.explored[ty][tx] or not self.passable(u, tx, ty):
            return None
        openh = [(0, 0, start)]
        came = {}
        g = {start: 0}
        steps = 0
        while openh and steps < 8000:
            steps += 1
            _, gc, cur = heapq.heappop(openh)
            if cur == goal:
                path = []
                while cur != start:
                    path.append(cur)
                    cur = came[cur]
                return path[::-1]
            if gc > g.get(cur, 1e9):
                continue
            for dx, dy in DIRS8:
                nx, ny = cur[0] + dx, cur[1] + dy
                if not (0 <= nx < MAP_W and 0 <= ny < MAP_H) or not self.explored[ny][nx]:
                    continue
                if not self.passable(u, nx, ny):
                    continue
                ng = gc + self.move_cost(u, nx, ny, cur[0], cur[1])
                if ng < g.get((nx, ny), 1e9):
                    g[(nx, ny)] = ng
                    came[(nx, ny)] = cur
                    h = max(abs(goal[0] - nx), abs(goal[1] - ny))
                    heapq.heappush(openh, (ng + h, ng, (nx, ny)))
        return None

    def run_goto(self, u):
        guard = 0
        while u.goto and u.moves > 0 and guard < 20:
            guard += 1
            path = self.find_path(u, *u.goto)
            if not path:
                self.msg(f"{u.name} ne trouve pas de chemin.", (150, 40, 30))
                u.goto = None
                break
            nx, ny = path[0]
            if not self.try_move(u, nx - u.x, ny - u.y, quiet=True):
                u.goto = None
                break
            if (u.x, u.y) == u.goto:
                u.goto = None
                if getattr(u, "to_europe", False):
                    u.to_europe = False
                    if u.is_ship and self.terrain[u.y][u.x] == HIGHSEAS:
                        self.sail_to_europe(u)
                        return

    # --------------------------------------------------------- colonies
    def can_found(self, u):
        if u is None or u.is_ship or u.carrier or u.kind in ("chariot", "artillerie", "artillerie_ab"):
            return False, ""
        if self.terrain[u.y][u.x] == ARCTIC:
            return False, "Impossible de fonder une colonie sur la banquise."
        if self.relief[u.y][u.x] == 2:
            return False, "Impossible de fonder une colonie dans les montagnes."
        for c in self.rival_colonies:
            if max(abs(c.x - u.x), abs(c.y - u.y)) < 2:
                return False, f"Trop près de la colonie {NATIONS_ALL[c.owner]['adj']} de {c.name}."
        for c in self.colonies:
            if max(abs(c.x - u.x), abs(c.y - u.y)) < 2:
                if c.x == u.x and c.y == u.y:
                    return True, "join"
                return False, f"Trop près de {c.name} : éloignez-vous d'au moins une case."
        return True, ""

    def found_colony(self, u, force=False):
        ok, why = self.can_found(u)
        if not ok:
            if why:
                self.msg(why, (150, 40, 30))
            return
        if why == "join":
            c = self.colony_at(u.x, u.y)
            self.join_colony(c, u)
            self.selected = None
            self.select_next()
            return
        if not force and (u.x, u.y) in self.native_land:
            self.claim_land(u.x, u.y, then=lambda: self.found_colony(u, force=True))
            return
        if u not in self.units:
            return
        names = RIVAL_NAMES.get(self.nation, COLONY_NAMES)
        name = names[self.names_used % len(names)]
        if self.names_used >= len(names):
            name += f" {self.names_used // len(names) + 1}"
        self.names_used += 1
        c = Colony(name, u.x, u.y)
        c.founded_turn = self.turn
        self.colonies.append(c)
        if self.forest[u.y][u.x]:
            self.forest[u.y][u.x] = False
            self.refresh_tile(u.x, u.y)
        for dx, dy in DIRS8:
            if (u.x + dx, u.y + dy) in self.roads:
                self.refresh_tile(u.x + dx, u.y + dy)
        self.rumours.discard((u.x, u.y))
        self.reveal(u.x, u.y, 2)
        self.join_colony(c, u, quiet=True)
        self.msg(f"Fondation de {name} en {self.year_label()} !", (30, 90, 30))
        self.selected = None
        first = len(self.colonies) == 1
        self.dialog = dict(
            title=f"Fondation de {name}",
            lines=(["Les colons dressent une palissade et bâtissent leurs premières",
                    f"maisons. {name} est née !", ""] +
                   (["Cliquez sur la colonie pour la gérer : glissez les colons vers",
                     "les terres ou les ateliers, choisissez les constructions."] if first else [])),
            buttons=[("Vive la colonie !", None), ("Ouvrir la colonie", lambda: self.open_colony(c))])
        self.select_next()

    def join_colony(self, c, u, quiet=False):
        """Une unité devient habitant : son équipement va à l'entrepôt."""
        if u.kind == "soldat":
            c.stock["Mousquets"] += EQUIP
            extra = f" (+{EQUIP} mousquets à l'entrepôt)"
        elif u.kind == "pionnier":
            c.stock["Outils"] += u.tools
            extra = f" (+{u.tools} outils à l'entrepôt)" if u.tools else ""
        elif u.kind == "eclaireur":
            c.stock["Chevaux"] += EQUIP
            extra = f" (+{EQUIP} chevaux à l'entrepôt)"
        elif u.kind == "dragon":
            c.stock["Chevaux"] += EQUIP
            c.stock["Mousquets"] += EQUIP
            extra = f" (+{EQUIP} chevaux et {EQUIP} mousquets à l'entrepôt)"
        else:
            extra = ""
        if u in self.units:
            self.units.remove(u)
        if self.selected is u:
            self.selected = None
        w = Worker("colon", u.skill)
        c.workers.append(w)
        self.auto_assign(c, w)
        if not quiet:
            self.msg(f"{u.name} rejoint les habitants de {c.name}{extra}.", (30, 90, 30))
        elif extra:
            self.msg(f"Équipement déposé à l'entrepôt{extra}.")
        return w

    def leave_colony(self, c, w):
        if c.pop <= 1:
            self.msg("Une colonie a besoin d'au moins un habitant.", (150, 40, 30))
            return None
        c.workers.remove(w)
        u = Unit("colon", c.x, c.y)
        u.skill = w.skill
        self.units.append(u)
        return u

    def open_colony(self, c):
        self.colony_view = c
        self.cv_sel = None
        self.cv_menu = False
        self.cv_drag = None
        self.cv_drags, self.cv_drops, self.cv_buttons = [], [], []

    # -- production
    def tile_yields(self, x, y):
        """Ce qu'un colon peut produire sur une case : {bien: quantité}."""
        t = self.terrain[y][x]
        if is_water(t):
            return {"Nourriture": TERRAIN[t]["food"]}
        if t == ARCTIC:
            return {}
        if self.relief[y][x] == 2:
            return {"Minerai": 4, "Argent": 1}
        info = TERRAIN[t]
        plowed = (x, y) in self.plowed and not self.forest[y][x]
        res = {}
        if self.relief[y][x] == 1:
            res["Nourriture"] = 2 if self.forest[y][x] else 4
            res["Minerai"] = 4
            if self.forest[y][x]:
                res["Bois"] = 4
                res["Fourrures"] = 2
        elif self.forest[y][x]:
            res["Nourriture"] = FOREST_FOOD.get(t, 2)
            res["Bois"] = 2 if t in (DESERT,) else 4 if t in (TUNDRA, SWAMP) else 6
            res["Fourrures"] = 2 if t in (DESERT, SAVANNAH) else 4 if t == TUNDRA else 3
        else:
            res["Nourriture"] = info["food"]
            g, n = info["good"]
            if n:
                res[g] = n
        if plowed:
            if res.get("Nourriture"):
                res["Nourriture"] += 1
            for g in CROPS:
                if g in res:
                    res[g] += 1
        return {g: n for g, n in res.items() if n > 0}

    def center_yield(self, c):
        """La case de la colonie produit seule : nourriture + un second bien."""
        f = self.forest[c.y][c.x]
        self.forest[c.y][c.x] = False      # le site de la colonie est toujours dégagé
        y = self.tile_yields(c.x, c.y)
        self.forest[c.y][c.x] = f
        res = {"Nourriture": max(2, y.get("Nourriture", 0))}
        others = [(n, g) for g, n in y.items() if g != "Nourriture"]
        if others:
            n, g = max(others)
            res[g] = n
        return res

    def sol_bonus(self, c):
        sol = c.sol()
        return 2 if sol >= 100 else 1 if sol >= 50 else 0

    def colony_report(self, c):
        """Calcule la production d'un tour : production, consommation, solde, détail."""
        prod = {g: 0 for g in GOODS + ["Marteaux", "Cloches", "Croix"]}
        cons = dict(prod)
        bonus = self.sol_bonus(c)
        tiles = {}
        for g, n in self.center_yield(c).items():
            prod[g] += n
        for w in c.workers:
            if w.job and w.job[0] == "tile":
                _, dx, dy, g = w.job
                n = self.tile_yields(c.x + dx, c.y + dy).get(g, 0)
                sk = SKILLS.get(w.skill or "", {})
                if n and g == "Fourrures" and self.has("hudson"):
                    n *= 2
                if n and sk.get("convert") and g != "Nourriture":
                    n += 1
                if n and sk.get("tile") == g:
                    water = is_water(self.terrain[c.y + dy][c.x + dx])
                    if sk.get("where") is None or sk["where"] == ("water" if water else "land"):
                        n *= 2
                if n:
                    n += bonus
                prod[g] += n
                tiles[(dx, dy)] = (g, n)
        cons["Nourriture"] += FOOD_PER_COLONIST * c.pop
        bld = {"ecole": (0, 0)}
        for key in PROCESS_ORDER:
            b = BUILDINGS[key]
            if b.get("needs") and b["needs"] not in c.built:
                bld[key] = (0, 0)
                continue
            pot = b.get("base", 0)
            for w in c.in_building(key):
                sk = SKILLS.get(w.skill or "", {})
                rate = b["rate"] * 2 if sk.get("bld") == key else sk.get("rate", b["rate"])
                pot += rate + bonus + (1 if self.has("smith") and b["inp"] else 0)
            if key == "hotel":
                mult = 1.0 + (0.5 if "imprimerie" in c.built else 0) + (0.2 if self.has("jefferson") else 0) \
                    + (self.tax / 100 if self.has("paine") else 0)
                pot = int(pot * mult)
            if key == "chapelle" and self.has("penn"):
                pot = pot * 3 // 2
            if b["inp"]:
                avail = c.stock[b["inp"]] + prod[b["inp"]] - cons[b["inp"]]
                out = max(0, min(pot, avail))
                cons[b["inp"]] += out
            else:
                out = pot
            prod[b["out"]] += out
            bld[key] = (out, pot)
        net = {g: prod[g] - cons[g] for g in prod}
        return dict(prod=prod, cons=cons, net=net, bld=bld, tiles=tiles, bonus=bonus)

    # -- emplois
    def tiles_taken(self, c):
        """Cases déjà exploitées par les autres colonies (et leurs centres)."""
        taken = {}
        for o in self.colonies + getattr(self, "rival_colonies", []):
            if o is c:
                continue
            taken[(o.x, o.y)] = o
            for w in o.workers:
                if w.job and w.job[0] == "tile":
                    taken[(o.x + w.job[1], o.y + w.job[2])] = o
        return taken

    def tile_status(self, c, dx, dy, taken=None):
        """None si la case est exploitable, sinon la raison."""
        x, y = c.x + dx, c.y + dy
        if not (0 <= x < MAP_W and 0 <= y < MAP_H):
            return "hors carte"
        if not self.explored[y][x]:
            return "inconnue"
        if taken is None:
            taken = self.tiles_taken(c)
        if (x, y) in taken:
            return f"exploitée par {taken[(x, y)].name}"
        if (x, y) in self.village_map:
            return f"village des {self.village_map[(x, y)].tname}"
        if (x, y) in self.native_land:
            return f"terre des {self.native_land[(x, y)].tname} (cliquer pour négocier)"
        if is_water(self.terrain[y][x]) and "docks" not in c.built:
            return "docks nécessaires"
        if not self.tile_yields(x, y):
            return "improductive"
        return None

    @staticmethod
    def best_good(yields):
        food = yields.get("Nourriture", 0)
        others = [(n, g) for g, n in yields.items() if g != "Nourriture"]
        if not others:
            return "Nourriture"
        n, g = max(others)
        return "Nourriture" if food >= n else g

    def assign_tile(self, c, w, dx, dy, quiet=False):
        if (dx, dy) == (0, 0):
            return False
        why = self.tile_status(c, dx, dy)
        if why:
            if not quiet:
                self.msg(f"Case indisponible : {why}.", (150, 40, 30))
            return False
        other = c.on_tile(dx, dy)
        if other and other is not w:
            if not quiet:
                self.msg("Un colon travaille déjà sur cette case.", (150, 40, 30))
            return False
        y = self.tile_yields(c.x + dx, c.y + dy)
        if w.job and w.job[0] == "tile" and w.job[1:3] == (dx, dy):
            return True
        w.job = ("tile", dx, dy, self.best_good(y))
        return True

    def assign_building(self, c, w, key, quiet=False):
        b = BUILDINGS[key]
        if key == "ecole" and (not w.skill or w.skill in ("serviteur", "criminel", "converti")):
            if not quiet:
                self.msg("Seul un expert peut enseigner à l'école.", (150, 40, 30))
            return False
        if key == "ecole" and len(c.in_building(key)) >= b.get("slots", SLOTS) and w.job != ("bld", key):
            if not quiet:
                self.msg("L'école est complète.", (150, 40, 30))
            return False
        if b.get("needs") and b["needs"] not in c.built:
            if not quiet:
                self.msg(f"Il faut d'abord construire : {PROJECTS[b['needs']]['name']}.", (150, 40, 30))
            return False
        if w.job == ("bld", key):
            return True
        if len(c.in_building(key)) >= SLOTS:
            if not quiet:
                self.msg(f"{b['name']} : déjà {SLOTS} ouvriers.", (150, 40, 30))
            return False
        w.job = ("bld", key)
        return True

    def auto_assign(self, c, w):
        """Place un nouvel habitant sur la meilleure case libre (nourriture d'abord)."""
        sk = SKILLS.get(w.skill or "", {})
        if sk.get("bld") and self.assign_building(c, w, sk["bld"], quiet=True):
            return
        if sk.get("tile"):
            g = sk["tile"]
            best = None
            for dx, dy in DIRS8:
                if c.on_tile(dx, dy) or self.tile_status(c, dx, dy):
                    continue
                water = is_water(self.terrain[c.y + dy][c.x + dx])
                if sk.get("where") and sk["where"] != ("water" if water else "land"):
                    continue
                n = self.tile_yields(c.x + dx, c.y + dy).get(g, 0)
                if n and (best is None or n > best[0]):
                    best = (n, dx, dy)
            if best and self.assign_tile(c, w, best[1], best[2], quiet=True):
                w.job = ("tile", best[1], best[2], g)
                return
        taken = self.tiles_taken(c)
        rep = self.colony_report(c)
        need_food = rep["net"]["Nourriture"] < 2
        best = None
        for dx, dy in DIRS8:
            if c.on_tile(dx, dy) or self.tile_status(c, dx, dy, taken):
                continue
            y = self.tile_yields(c.x + dx, c.y + dy)
            food = y.get("Nourriture", 0)
            other = max([n for g, n in y.items() if g != "Nourriture"], default=0)
            score = food * 3 + other if need_food else max(food, other) * 2 + food
            if best is None or score > best[0]:
                best = (score, dx, dy)
        if best and self.assign_tile(c, w, best[1], best[2], quiet=True):
            y = self.tile_yields(c.x + best[1], c.y + best[2])
            if need_food and y.get("Nourriture"):
                w.job = ("tile", best[1], best[2], "Nourriture")
            return
        for key in ("charp", "hotel", "chapelle"):
            if self.assign_building(c, w, key, quiet=True):
                return

    def cycle_tile_good(self, c, w):
        _, dx, dy, g = w.job
        opts = sorted(self.tile_yields(c.x + dx, c.y + dy), key=GOODS.index)
        if len(opts) > 1:
            w.job = ("tile", dx, dy, opts[(opts.index(g) + 1) % len(opts)] if g in opts else opts[0])

    # -- tour d'une colonie
    def colony_turn(self, c):
        c.bought = False
        ev = self.turn_events
        r = self.colony_report(c)
        for g in GOODS:
            c.stock[g] += r["net"][g]
        c.hammers += r["prod"]["Marteaux"]
        c.bells += r["prod"]["Cloches"]
        self.turn_bells += r["prod"]["Cloches"]
        self.school_turn(c)
        self.crosses += r["prod"]["Croix"]
        # famine
        if c.stock["Nourriture"] < 0:
            c.stock["Nourriture"] = 0
            if c.pop > 1:
                victim = min(c.workers, key=lambda w: (w.job or ("z",))[0] == "bld")
                c.workers.remove(victim)
                ev.append((f"Famine à {c.name} : un colon est mort de faim !", (170, 30, 20)))
            else:
                ev.append((f"{c.name} manque de nourriture : la famine menace !", (170, 30, 20)))
        elif r["net"]["Nourriture"] < 0 and c.stock["Nourriture"] + 2 * r["net"]["Nourriture"] < 0:
            ev.append((f"{c.name} : les réserves de nourriture s'épuisent.", (170, 80, 20)))
        # croissance
        if c.stock["Nourriture"] >= GROWTH_FOOD:
            c.stock["Nourriture"] -= GROWTH_FOOD
            self.units.append(Unit("colon", c.x, c.y))
            ev.append((f"{c.name} prospère : un nouveau colon est né !", (30, 100, 30)))
        # chevaux : ils se reproduisent quand il y a de la nourriture en surplus
        h = c.stock["Chevaux"]
        if h >= 2 and r["net"]["Nourriture"] > 0:
            c.stock["Chevaux"] += min(max(1, h // 20), r["net"]["Nourriture"] // 2 + 1)
        # construction
        if c.project:
            p = PROJECTS[c.project]
            if c.hammers >= p["h"]:
                if p.get("needs") and p["needs"] not in c.built:
                    c.hammers = p["h"]
                    ev.append((f"{c.name} : il faut d'abord une armurerie pour : {p['name']}.", (170, 80, 20)))
                elif p.get("unit") and c.stock["Outils"] < p["tools"]:
                    c.hammers = p["h"]
                    ev.append((f"{c.name} : {p['name']} attend {p['tools'] - c.stock['Outils']} outils.",
                               (170, 80, 20)))
                elif c.pop < p["pop"]:
                    c.hammers = p["h"]
                    ev.append((f"{c.name} : il faut {p['pop']} habitants pour bâtir : {p['name']}.",
                               (170, 80, 20)))
                elif p.get("unit"):
                    c.stock["Outils"] -= min(c.stock["Outils"], p["tools"])
                    c.hammers -= p["h"]
                    self.units.append(Unit(p["unit"], c.x, c.y))
                    ev.append((f"{c.name} a construit : {p['name']} !", (30, 100, 30)))
                elif c.stock["Outils"] >= p["tools"]:
                    c.stock["Outils"] -= p["tools"]
                    c.hammers -= p["h"]
                    c.built.add(c.project)
                    ev.append((f"{c.name} a terminé : {p['name']} !", (30, 100, 30)))
                    nxt = [k for k in PROJECT_ORDER if k not in c.built and not PROJECTS[k].get("unit")]
                    c.project = nxt[0] if nxt else None
                    c.hammers = min(c.hammers, PROJECTS[c.project]["h"]) if c.project else 0
                else:
                    c.hammers = p["h"]
                    ev.append((f"{c.name} : {p['name']} attend {p['tools'] - c.stock['Outils']} outils.",
                               (170, 80, 20)))
        # entrepôt plein
        cap = c.capacity()
        lost = []
        full = c.__dict__.setdefault("full", set())
        for g in GOODS[1:]:
            if c.stock[g] > cap:
                if g not in full:
                    lost.append(f"{c.stock[g] - cap} {g.lower()}")
                    full.add(g)
                c.stock[g] = cap
            elif c.stock[g] < cap:
                full.discard(g)
        if lost:
            ev.append((f"Entrepôt de {c.name} plein ({', '.join(g for g in lost)} perdus) : "
                       "le surplus sera perdu tant que le stock ne baisse pas.", (170, 80, 20), False))

    def tile_name(self, x, y):
        t = self.terrain[y][x]
        info = TERRAIN[t]
        if self.relief[y][x] == 2:
            return "Montagnes"
        name = info["forest"] if self.forest[y][x] and "forest" in info else info["name"]
        if self.relief[y][x] == 1:
            name = "Collines" + (" boisées" if self.forest[y][x] else "")
        return name

    # -- pionniers
    def start_work(self, u, road=False):
        if u.kind != "pionnier" or u.carrier:
            self.msg("Seul un pionnier débarqué peut aménager le terrain.", (150, 40, 30))
            return
        if u.tools < WORK_TOOLS:
            self.msg(f"Il ne reste que {u.tools} outils : il en faut {WORK_TOOLS} par travail. "
                     "Ramenez le pionnier dans une colonie pour compléter ses outils.", (150, 40, 30))
            return
        x, y = u.x, u.y
        if road:
            if self.has_road(x, y):
                self.msg("Il y a déjà une route ici.", (150, 40, 30))
                return
            if self.terrain[y][x] == ARCTIC:
                self.msg("Impossible de tracer une route sur la banquise.", (150, 40, 30))
                return
            turns = WORK_TURNS["road"] + (2 if self.forest[y][x] or self.relief[y][x] == 1 else 0) \
                + (3 if self.relief[y][x] == 2 else 0)
            u.work = ["road", turns]
            u.state, u.moves, u.goto = "W", 0, None
            self.msg(f"Le pionnier trace une route ({turns} tours).")
            self.select_next()
            return
        if self.forest[y][x]:
            kind = "clear"
        elif self.terrain[y][x] == ARCTIC or self.relief[y][x] == 2:
            self.msg("Ce terrain ne peut pas être labouré.", (150, 40, 30))
            return
        elif (x, y) in self.plowed:
            self.msg("Cette terre est déjà labourée.", (150, 40, 30))
            return
        else:
            kind = "plow"
        u.work = [kind, WORK_TURNS[kind]]
        u.state, u.moves, u.goto = "W", 0, None
        what = "défriche la forêt" if kind == "clear" else "laboure la terre"
        self.msg(f"Le pionnier {what} ({WORK_TURNS[kind]} tours).")
        self.select_next()

    def work_turn(self, u):
        u.moves = 0
        u.work[1] -= 1
        if u.work[1] > 0:
            return
        kind = u.work[0]
        x, y = u.x, u.y
        u.work, u.state = None, ""
        u.tools -= WORK_TOOLS
        if kind == "road":
            self.roads.add((x, y))
            self.turn_events.append(("Une route a été tracée.", (30, 100, 30)))
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if 0 <= x + dx < MAP_W and 0 <= y + dy < MAP_H and self.has_road(x + dx, y + dy):
                        self.refresh_tile(x + dx, y + dy)
        elif kind == "clear":
            self.forest[y][x] = False
            near = [c for c in self.colonies if max(abs(c.x - x), abs(c.y - y)) <= 1]
            bonus = ""
            if near:
                near[0].stock["Bois"] += 20
                bonus = f" ({near[0].name} reçoit 20 bois)"
            self.turn_events.append((f"Forêt défrichée{bonus}.", (30, 100, 30)))
        else:
            self.plowed.add((x, y))
            self.turn_events.append(("Une terre a été labourée.", (30, 100, 30)))
        self.refresh_tile(x, y)
        if u.tools <= 0:
            u.tools = 0
            u.kind = "colon"
            self.turn_events.append(("Le pionnier n'a plus d'outils : il redevient colon.", (170, 80, 20)))

    # ------------------------------------------------------------- tours
    def ready_units(self):
        return [u for u in self.units if u.moves > 0 and not u.carrier and u.state == "" and not u.goto
                and not u.route]

    def select_next(self, skip_current=False):
        cands = self.ready_units()
        fresh = [u for u in cands if u.id not in self.waiting]
        if fresh and not skip_current:
            cands = fresh
        elif not fresh:
            self.waiting.clear()
        if skip_current and self.selected in cands and len(cands) > 1:
            i = cands.index(self.selected)
            cands = cands[i + 1:] + cands[:i]
        if not cands:
            self.selected = None
            return
        ref = self.selected or cands[0]
        if not skip_current:
            cands.sort(key=lambda u: max(abs(u.x - ref.x), abs(u.y - ref.y)))
        self.selected = cands[0]
        self.ensure_visible(self.selected.x, self.selected.y)

    def end_turn(self):
        self.turn_events = []
        self.turn_bells = 0
        for c in list(self.colonies):
            self.colony_turn(c)
        self.fathers_turn(self.turn_bells)
        self.voyages_turn()
        self.immigration_turn()
        self.natives_turn()
        self.rivals_turn()
        self.repairs_turn()
        self.ref_turn()
        self.turn += 1
        self.waiting.clear()
        self.goto_mode = None
        for u in self.units:
            u.moves = (u.t["moves"] + (1 if u.is_ship and self.has("magellan") else 0)) * MP
        for u in list(self.units):
            if u.work:
                self.work_turn(u)
        for u in list(self.units):
            if u.route:
                self.route_step(u)
        for u in list(self.units):
            if u.goto:
                self.run_goto(u)
        if self.messages and self.messages[-1][0].startswith("— "):
            self.messages.pop()
        self.msg(f"— {self.year_label()} —", (110, 80, 40))
        for e in self.turn_events:
            self.msg(e[0], e[1])
        important = [e for e in self.turn_events if len(e) < 3 or e[2]]
        if important:
            lines = []
            for e in important:
                text = e[0]
                lines += self.wrap("text", "• " + text, 500)
            buttons = [("Continuer", None)]
            if any(len(e) > 3 and e[3] == "europe" for e in important):
                buttons.append(("Aller en Europe", self.open_europe))
            self.dialog = dict(title=f"Rapport — {self.year_label()}", lines=lines[:12], buttons=buttons)
        self.selected = None
        self.select_next()

    def after_action(self):
        if self.selected and (self.selected not in self.units or self.selected.moves <= 0
                              or self.selected.carrier):
            if self.selected in self.units and self.selected.carrier and self.selected.carrier.moves > 0:
                self.selected = self.selected.carrier
            else:
                self.select_next()
        elif self.selected is None:
            self.select_next()
        if self.selected:
            self.ensure_visible(self.selected.x, self.selected.y)

    # ------------------------------------------------------------ sauvegarde
    def save(self):
        data = dict(version=SAVE_VERSION, seed=self.seed, terrain=self.terrain, forest=self.forest,
                    relief=self.relief, rumours=self.rumours, explored=self.explored, units=self.units,
                    colonies=self.colonies, turn=self.turn, gold=self.gold, messages=self.messages,
                    names_used=self.names_used, selected=self.selected, next_id=Unit._next_id,
                    plowed=self.plowed, roads=self.roads, crosses=self.crosses, voyages=self.voyages,
                    nation=self.nation, map_kind=self.map_kind, level=self.level,
                    europe_ships=self.europe_ships, docks=self.docks, market=self.market, tax=self.tax,
                    cross_need=self.cross_need, immigrants=self.immigrants, pool=self.pool,
                    villages=self.villages, native_land=self.native_land, met=self.met, braves=self.braves,
                    pending_contacts=self.pending_contacts, rivals=self.rivals,
                    rival_colonies=self.rival_colonies, rival_units=self.rival_units,
                    pending_rivals=self.pending_rivals, art_price=self.art_price,
                    indep=self.indep, ref=self.ref, ref_timer=self.ref_timer, fathers=self.fathers,
                    father_bells=self.father_bells, father_choice=self.father_choice)
        try:
            with open(SAVE_PATH, "wb") as f:
                pickle.dump(data, f)
            self.msg("Partie sauvegardée.", (30, 90, 30))
        except OSError as e:
            self.msg(f"Échec de la sauvegarde : {e}", (150, 40, 30))

    def load(self):
        try:
            with open(SAVE_PATH, "rb") as f:
                d = pickle.load(f)
        except (OSError, pickle.UnpicklingError, EOFError, AttributeError, ImportError) as e:
            self.msg(f"Aucune sauvegarde lisible ({e.__class__.__name__}).", (150, 40, 30))
            return False
        if not isinstance(d, dict) or d.get("version") != SAVE_VERSION:
            self.msg("Cette sauvegarde vient d'une version précédente et n'est plus compatible.",
                     (150, 40, 30))
            return False
        self.nation, self.map_kind, self.level = d["nation"], d["map_kind"], d["level"]
        self.D = LEVELS[self.level]
        set_player_nation(self.nation)
        self.refresh_nation_art()
        self.seed = d["seed"]
        self.terrain, self.forest, self.relief = d["terrain"], d["forest"], d["relief"]
        self.rumours, self.explored = d["rumours"], d["explored"]
        self.units, self.colonies = d["units"], d["colonies"]
        self.turn, self.gold, self.messages = d["turn"], d["gold"], d["messages"]
        self.names_used, self.selected = d["names_used"], d["selected"]
        self.plowed, self.crosses = d["plowed"], d["crosses"]
        self.roads = d.get("roads", set())
        for u in d["units"] + d["europe_ships"] + d["voyages"] + d["docks"]:
            if u.moves and u.moves <= u.t["moves"] and not hasattr(u, "_mp"):
                u.moves = min(u.moves * MP, u.t["moves"] * MP)   # ancienne sauvegarde (points entiers)
            u._mp = True
        self.voyages, self.europe_ships, self.docks = d["voyages"], d["europe_ships"], d["docks"]
        self.market, self.tax = d["market"], d["tax"]
        self.cross_need, self.immigrants, self.pool = d["cross_need"], d["immigrants"], d["pool"]
        self.villages, self.native_land, self.met = d["villages"], d["native_land"], d["met"]
        self.braves, self.pending_contacts = d["braves"], d["pending_contacts"]
        self.rivals, self.rival_colonies, self.rival_units = d["rivals"], d["rival_colonies"], d["rival_units"]
        self.pending_rivals, self.art_price, self.peace_offer = d["pending_rivals"], d["art_price"], None
        self.indep, self.ref, self.ref_timer = d["indep"], d["ref"], d["ref_timer"]
        self.fathers, self.father_bells, self.father_choice = d["fathers"], d["father_bells"], d["father_choice"]
        self.rebuild_native_maps()
        self.europe_view, self.eu_ship, self.eu_unit = False, None, None
        Unit._next_id = d["next_id"]
        self.rng = random.Random(self.seed ^ self.turn)
        self.build_map_surface()
        self.dialog = self.colony_view = None
        self.europe_view, self.goto_mode, self.waiting = False, None, set()
        if self.selected:
            self.center_on(self.selected.x, self.selected.y)
        elif self.colonies:
            self.center_on(self.colonies[0].x, self.colonies[0].y)
        self.msg("Partie chargée.", (30, 90, 30))
        self.mode = "game"
        return True

    # --------------------------------------------------------- entrées
    KEY_DIRS = {
        pygame.K_UP: (0, -1), pygame.K_DOWN: (0, 1), pygame.K_LEFT: (-1, 0), pygame.K_RIGHT: (1, 0),
        pygame.K_KP8: (0, -1), pygame.K_KP2: (0, 1), pygame.K_KP4: (-1, 0), pygame.K_KP6: (1, 0),
        pygame.K_KP7: (-1, -1), pygame.K_KP9: (1, -1), pygame.K_KP1: (-1, 1), pygame.K_KP3: (1, 1),
        pygame.K_HOME: (-1, -1), pygame.K_PAGEUP: (1, -1), pygame.K_END: (-1, 1), pygame.K_PAGEDOWN: (1, 1),
    }

    def handle_key(self, ev):
        k = ev.key
        if k == pygame.K_F11:
            self.toggle_fullscreen()
            return
        if k == pygame.K_F10:
            self.toggle_style()
            return
        if self.dialog:
            if k in (pygame.K_RETURN, pygame.K_KP_ENTER, pygame.K_SPACE):
                self.close_dialog(0)
            elif k == pygame.K_ESCAPE:
                self.close_dialog(len(self.dialog["buttons"]) - 1)
            return
        if self.europe_view:
            if k in (pygame.K_ESCAPE, pygame.K_F2, pygame.K_e):
                self.europe_view = False
            return
        if self.colony_view:
            if k == pygame.K_ESCAPE and self.cv_menu:
                self.cv_menu = False
            elif k in (pygame.K_ESCAPE, pygame.K_RETURN, pygame.K_KP_ENTER):
                self.colony_view = None
            return
        u = self.selected
        if k in self.KEY_DIRS and u:
            dx, dy = self.KEY_DIRS[k]
            u.goto = None
            if u.route:
                self.stop_route(u)
            moved = self.try_move(u, dx, dy)
            if moved:
                self.after_action()
            return
        if self.goto_mode and k == pygame.K_ESCAPE:
            self.goto_mode = None
            self.msg("Ordre annulé.")
            return
        if k in (pygame.K_RETURN, pygame.K_KP_ENTER):
            self.end_turn()
        elif k == pygame.K_SPACE and u:
            u.moves = 0
            self.select_next()
        elif k == pygame.K_TAB:
            self.select_next(skip_current=True)
        elif k == pygame.K_b and u:
            self.found_colony(u)
        elif k in (pygame.K_l, pygame.K_p) and u:
            self.start_work(u)
        elif k == pygame.K_r and u:
            self.start_work(u, road=True)
        elif k == pygame.K_f and u:
            if u.is_ship:
                self.msg("Un navire ne peut pas se fortifier.", (150, 40, 30))
            elif u.carrier:
                self.msg("Débarquez d'abord.", (150, 40, 30))
            else:
                u.state, u.goto, u.moves = "F", None, 0
                if u.work:
                    u.work = None
                self.msg(f"{u.name} se fortifie.")
                self.select_next()
        elif k == pygame.K_g and u:
            self.goto_menu(u)
        elif k == pygame.K_w and u:
            self.waiting.add(u.id)
            self.select_next(skip_current=True)
        elif k == pygame.K_v and u:
            if u.is_ship and self.terrain[u.y][u.x] == HIGHSEAS:
                self.sail_to_europe(u)
            else:
                self.msg("Il faut un navire en haute mer pour rejoindre l'Europe.", (150, 40, 30))
        elif k == pygame.K_F2:
            self.open_europe()
        elif k == pygame.K_s and u:
            u.state = "S" if u.state == "" else ""
            self.msg(f"{u.name} : {'en sentinelle' if u.state else 'actif'}.")
            if u.state:
                self.select_next()
        elif k == pygame.K_e:
            self.open_europe()
        elif k == pygame.K_i:
            self.tribes_report()
        elif k == pygame.K_d:
            self.diplomacy_report()
        elif k == pygame.K_t and u:
            self.route_menu(u)
        elif k == pygame.K_c and u:
            self.center_on(u.x, u.y)
        elif k in (pygame.K_PLUS, pygame.K_KP_PLUS, pygame.K_EQUALS):
            self.set_zoom(1)
        elif k in (pygame.K_MINUS, pygame.K_KP_MINUS):
            self.set_zoom(-1)
        elif k == pygame.K_F5:
            self.save()
        elif k == pygame.K_F9:
            self.load()
        elif k == pygame.K_ESCAPE:
            self.dialog = dict(title="Quitter ?", lines=["Voulez-vous vraiment quitter la partie ?",
                                                        "(F5 pour sauvegarder avant de partir)"],
                               buttons=[("Quitter le jeu", self.quit), ("Menu principal", self.go_menu),
                                        ("Continuer", None)])

    def goto_menu(self, u):
        """Comme dans l'original : choisir une colonie (ou l'Europe) comme destination."""
        mover = u.carrier if u.carrier else u
        opts = []
        for c in sorted(self.colonies, key=lambda c: max(abs(c.x - mover.x), abs(c.y - mover.y))):
            if (c.x, c.y) == (mover.x, mover.y):
                continue
            path = self.find_path(mover, c.x, c.y)
            if path:
                turns = math.ceil(sum(self.move_cost(mover, *p) for p in path) / (mover.t["moves"] * MP))
                opts.append((f"{c.name} ({turns} tour{'s' if turns > 1 else ''})",
                             (lambda cc=c: self.order_goto(mover, (cc.x, cc.y)))))
            if len(opts) >= 7:
                break
        buttons = opts
        if mover.is_ship:
            buttons.append((f"Europe — {EUROPE_PORT}", lambda: self.goto_europe(mover)))
        buttons.append(("Choisir sur la carte…", lambda: self.start_goto_click(u)))
        buttons.append(("Annuler", None))
        self.dialog = dict(title=f"Destination : {mover.name}",
                           lines=["Où voulez-vous aller ?"] if len(buttons) > 2 else
                                 ["Aucune colonie accessible : choisissez sur la carte."],
                           buttons=buttons)

    def start_goto_click(self, u):
        self.goto_mode = u
        self.msg("Aller à : cliquez sur la destination (Échap pour annuler).", (40, 70, 140))

    def goto_europe(self, ship):
        if self.terrain[ship.y][ship.x] == HIGHSEAS:
            self.sail_to_europe(ship)
            return
        best = None
        for y in range(MAP_H):
            for x in range(MAP_W):
                if self.terrain[y][x] == HIGHSEAS and self.explored[y][x]:
                    d = max(abs(x - ship.x), abs(y - ship.y))
                    if best is None or d < best[0]:
                        best = (d, x, y)
        if not best:
            self.msg("Aucune haute mer connue : explorez vers le large.", (150, 40, 30))
            return
        ship.to_europe = True
        self.order_goto(ship, (best[1], best[2]))

    def order_goto(self, u, tile):
        if u not in self.units or tile == (u.x, u.y):
            return
        mover = u.carrier if u.carrier and not self.passable(u, *tile) else u
        if self.find_path(mover, *tile):
            mover.goto = tile
            if mover.state in ("S", "F") and not mover.carrier:
                mover.state = ""
            self.run_goto(mover)
            self.after_action()
        else:
            self.msg("Destination inaccessible.", (150, 40, 30))

    def quit(self):
        self.running = False

    def close_dialog(self, idx):
        d = self.dialog
        self.dialog = None
        cb = d["buttons"][idx][1] if 0 <= idx < len(d["buttons"]) else None
        if cb:
            cb()

    def click_tile(self, tx, ty):
        col = self.colony_at(tx, ty)
        stack = [u for u in self.units_at(tx, ty)]
        if col:
            self.open_colony(col)
            return
        rc = self.rival_colony_at(tx, ty)
        if rc:
            n = NATIONS_ALL[rc.owner]
            mil = sum(1 for o in self.rival_units_at(tx, ty) if o.kind in MILITARY)
            self.dialog = dict(title=f"{rc.name} ({n['adj']})",
                               lines=[f"Colonie {n['adj']} de {rc.pop} habitants.",
                                      f"Garnison : {mil} unité(s) militaire(s)"
                                      + (", palissade." if "palissade" in rc.built else "."),
                                      f"Relations : {'GUERRE' if self.rivals[rc.owner]['stance'] == 'guerre' else 'paix'}."],
                               buttons=[("Fermer", None)])
            return
        vil = self.village_map.get((tx, ty))
        if vil:
            lines = [f"Ils sont {mood(vil.alarm)[0]}." + ("  Une mission y est établie." if vil.mission else "")]
            if vil.visited or vil.spoken:
                lines += [f"Ils enseignent : {SKILLS[vil.skill]['name'].lower()}"
                          + (" (déjà transmis)." if vil.taught else "."),
                          f"Ils désirent : {', '.join(g.lower() for g in vil.wants)}.",
                          f"Ils vendent : {vil.product.lower()}."]
            else:
                lines += ["", "Envoyez un éclaireur ou un colon pour en savoir plus."]
            self.dialog = dict(title=vil.title, lines=lines, buttons=[("Fermer", None)])
            return
        if stack:
            if self.selected in stack:
                i = stack.index(self.selected)
                nxt = stack[(i + 1) % len(stack)]
            else:
                ships = [s for s in stack if s.is_ship]
                nxt = ships[0] if ships else stack[0]
            if nxt.state in ("S", "F") and not nxt.carrier:
                nxt.state = ""
            self.selected = nxt

    def handle_mouse(self, ev):
        if self.europe_view and not self.dialog:
            if ev.type in (pygame.MOUSEMOTION, pygame.MOUSEBUTTONUP, pygame.MOUSEBUTTONDOWN):
                self.europe_mouse(self.page_event(ev))
            return
        if self.colony_view and not self.dialog and ev.type in (pygame.MOUSEMOTION, pygame.MOUSEBUTTONUP):
            self.colony_mouse(self.page_event(ev))
            return
        if ev.type == pygame.MOUSEMOTION:
            self.hover = self.screen_to_tile(*ev.pos)
            if self.drag:
                dx, dy = ev.pos[0] - self.drag[0], ev.pos[1] - self.drag[1]
                if self.drag[4] or abs(dx) + abs(dy) > 6:
                    self.drag = (self.drag[0], self.drag[1], self.drag[2], self.drag[3], True)
                    self.cam_x = self.drag[2] - dx / self.zoom
                    self.cam_y = self.drag[3] - dy / self.zoom
                    self.clamp_cam()
            return
        if ev.type == pygame.MOUSEWHEEL:
            if not self.dialog and not self.colony_view:
                self.set_zoom(1 if ev.y > 0 else -1, mouse_pos())
            return
        if ev.type == pygame.MOUSEBUTTONDOWN:
            if self.dialog:
                for i, r in enumerate(self.dialog.get("_rects", [])):
                    if r.collidepoint(ev.pos):
                        self.close_dialog(i)
                        return
                return
            if self.colony_view:
                self.colony_mouse(self.page_event(ev))
                return
            if self.europe_btn.collidepoint(ev.pos) and ev.button == 1:
                self.open_europe()
                return
            mm = self.minimap_rect()
            if mm.collidepoint(ev.pos) and ev.button == 1:
                self.center_on((ev.pos[0] - mm.x) // 3, (ev.pos[1] - mm.y) // 3)
                self.drag_minimap = True
                return
            tile = self.screen_to_tile(*ev.pos)
            if ev.button == 1 and tile:
                self.drag = (ev.pos[0], ev.pos[1], self.cam_x, self.cam_y, False)
            elif ev.button == 2 and tile:
                self.drag = (ev.pos[0], ev.pos[1], self.cam_x, self.cam_y, True)
            elif ev.button == 3 and tile and self.selected:
                self.goto_mode = None
                self.order_goto(self.selected, tile)
            return
        if ev.type == pygame.MOUSEBUTTONUP:
            self.drag_minimap = False
            if self.drag and ev.button in (1, 2):
                was_drag = self.drag[4]
                self.drag = None
                if not was_drag and ev.button == 1:
                    tile = self.screen_to_tile(*ev.pos)
                    if tile and self.goto_mode:
                        self.order_goto(self.goto_mode, tile)
                        self.goto_mode = None
                    elif tile and self.explored[tile[1]][tile[0]]:
                        self.click_tile(*tile)

    # --------------------------------------------------------------- rendu
    def minimap_rect(self):
        return pygame.Rect(SCREEN_W - PANEL_W + 15, TOP_H + 12, MAP_W * 3, MAP_H * 3)

    def draw(self):
        global MOUSE_OFF
        if self.mode == "title":
            self.draw_page(self.draw_title)
            self.present()
            return
        if self.mode == "setup":
            self.draw_page(self.draw_setup)
            self.present()
            return
        if not self.dialog and getattr(self, "final_dialog", None):
            self.dialog, self.final_dialog = self.final_dialog, None
        if not self.dialog and not self.colony_view and not self.europe_view:
            if self.pending_contacts:
                self.show_contact()
            elif self.pending_rivals:
                self.show_rival_contact()
            elif self.father_choice is None and self.colonies:
                self.ask_father()
            elif self.peace_offer:
                k, self.peace_offer = self.peace_offer, None
                if self.rivals[k]["stance"] == "guerre":
                    self.dialog = dict(title="Proposition de paix",
                                       lines=[f"Les {NATIONS_ALL[k]['people']} proposent de signer la paix."],
                                       buttons=[("Accepter", lambda: self.make_peace(k)), ("Refuser", None)])
        self.screen.fill((0, 0, 0))
        if self.europe_view:
            self.draw_page(lambda: (self.draw_europe_screen(), self.draw_toast()))
        elif self.colony_view:
            self.draw_page(lambda: (self.draw_colony_screen(), self.draw_toast()))
        else:
            MOUSE_OFF = (0, 0)
            self.draw_map()
            self.draw_topbar()
            self.draw_panel()
        if self.dialog:
            page_off, MOUSE_OFF = MOUSE_OFF, (0, 0)
            self.draw_dialog()
            MOUSE_OFF = page_off
        self.present()

    def draw_panel(self):
        px = SCREEN_W - PANEL_W
        self.screen.blit(self.wood, (px, TOP_H), (0, 0, PANEL_W, SCREEN_H - TOP_H))
        pygame.draw.line(self.screen, (30, 18, 8), (px, TOP_H), (px, SCREEN_H), 3)
        # mini-carte
        mm = self.minimap_rect()
        pygame.draw.rect(self.screen, (30, 18, 8), mm.inflate(6, 6))
        pygame.draw.rect(self.screen, (190, 150, 80), mm.inflate(6, 6), 1)
        self.screen.blit(self.minimap, mm.topleft)
        for c in self.colonies:
            pygame.draw.rect(self.screen, (255, 255, 255), (mm.x + c.x * 3 - 1, mm.y + c.y * 3 - 1, 5, 5))
            pygame.draw.rect(self.screen, NATION_COL, (mm.x + c.x * 3, mm.y + c.y * 3, 3, 3))
        for c in self.rival_colonies:
            if self.explored[c.y][c.x]:
                pygame.draw.rect(self.screen, (20, 20, 20), (mm.x + c.x * 3 - 1, mm.y + c.y * 3 - 1, 5, 5))
                pygame.draw.rect(self.screen, NATIONS_ALL[c.owner]["col"], (mm.x + c.x * 3, mm.y + c.y * 3, 3, 3))
        for u in self.units:
            if not u.carrier:
                pygame.draw.rect(self.screen, (250, 220, 60) if u is self.selected else NATION_COL,
                                 (mm.x + u.x * 3, mm.y + u.y * 3, 3, 3))
        vw, vh = self.view_size()
        pygame.draw.rect(self.screen, (255, 255, 255),
                         (mm.x + self.cam_x * 3 // T, mm.y + self.cam_y * 3 // T, vw * 3 // T, vh * 3 // T), 1)
        y = mm.bottom + 12
        dark = (60, 38, 20)
        # unité active
        r = pygame.Rect(px + 12, y, PANEL_W - 24, 112)
        self.parchment(r)
        u = self.selected
        if u:
            big = self.sprite_for(u.kind, u.skill, 3)
            box = pygame.Rect(r.x + 8, r.y + 8, 64, 64)
            pygame.draw.rect(self.screen, (196, 176, 132), box, border_radius=3)
            self.screen.blit(big, big.get_rect(center=box.center))
            tx = r.x + 82
            self.blit_text("head", u.name, dark, (tx, r.y + 8))
            self.blit_text("small", f"Mouvements : {fmt_moves(u.moves)}/{u.t['moves']}", dark, (tx, r.y + 32))
            if u.work:
                state = f"{ {'clear': 'défrichage', 'plow': 'labour', 'road': 'route'}[u.work[0]] } ({u.work[1]} t.)"
            else:
                state = ("à bord" if u.carrier else "route commerciale" if u.route else "en route" if u.goto
                         else "fortifiée" if u.state == "F"
                         else f"réparations ({u.repair} t.)" if u.state == "R" else "sentinelle" if u.state
                         else "prêt")
            self.blit_text("small", f"État : {state}", dark, (tx, r.y + 50))
            if u.kind == "pionnier":
                self.blit_text("small", f"Outils : {u.tools}", dark, (tx + 100, r.y + 32))
            if u.is_ship:
                cargo = self.cargo(u)
                items = [c.name for c in cargo] + [f"{n} {g.lower()}" for g, n in u.goods]
                txt = ", ".join(items) if items else "vide"
                lines = self.wrap("small", f"Cales ({self.used_holds(u)}/{u.t['capacity']}) : {txt}", r.width - 16)
                if self.terrain[u.y][u.x] == HIGHSEAS:
                    lines = lines[:1] + ["V : faire voile vers l'Europe"]
                for i, line in enumerate(lines[:2]):
                    self.blit_text("small", line, dark, (r.x + 8, r.y + 76 + i * 16))
            else:
                ok, why = self.can_found(u)
                hint = ("B : rejoindre la colonie" if why == "join" else "B : fonder une colonie ici") if ok else \
                       ("Débarquez d'abord" if u.carrier else "Pas de colonie possible ici")
                self.blit_text("small", hint, (30, 90, 30) if ok else (140, 50, 30), (r.x + 8, r.y + 78))
                if u.kind == "pionnier" and not u.carrier and not u.work:
                    act = ("L : défricher" if self.forest[u.y][u.x] else
                           "Terre déjà labourée" if (u.x, u.y) in self.plowed else "L : labourer")
                    if act.startswith("L"):
                        act += f" ({WORK_TURNS['clear' if self.forest[u.y][u.x] else 'plow']} tours, {WORK_TOOLS} outils)"
                    if not self.has_road(u.x, u.y):
                        act += " · R : route"
                    self.blit_text("small", act, (30, 90, 30), (r.x + 8, r.y + 94))
        else:
            self.blit_text("head", "Aucune unité active", dark, (r.x + 10, r.y + 10))
            for i, line in enumerate(["Toutes vos unités ont joué.", "Entrée : tour suivant"]):
                self.blit_text("small", line, dark, (r.x + 10, r.y + 40 + i * 18))
        y = r.bottom + 10
        # case survolée
        r = pygame.Rect(px + 12, y, PANEL_W - 24, 66)
        self.parchment(r)
        tile = self.hover
        shown_v = False
        if tile and self.explored[tile[1]][tile[0]]:
            x0, y0 = tile
            name = self.tile_name(x0, y0)
            col = self.colony_at(x0, y0)
            vil = self.village_map.get((x0, y0))
            shown_v = vil is not None
            rc = self.rival_colony_at(x0, y0)
            ru = self.rival_units_at(x0, y0)
            if (rc or ru) and not vil:
                o = rc.owner if rc else ru[0].owner
                n = NATIONS_ALL[o]
                st = self.rivals[o]["stance"]
                self.blit_text("head", rc.name if rc else ru[0].name, dark, (r.x + 8, r.y + 6))
                self.blit_text("small", f"{'Colonie' if rc else 'Unité'} {n['adj']} · "
                                        f"{'EN GUERRE' if st == 'guerre' else 'en paix'}",
                               (180, 30, 20) if st == "guerre" else (30, 90, 30), (r.x + 8, r.y + 28))
                mil = sum(1 for x in ru if x.kind in MILITARY)
                self.blit_text("small", (f"{rc.pop} habitants · " if rc else "") + f"{mil} militaire(s) visibles",
                               (110, 70, 30), (r.x + 8, r.y + 45))
                shown_v, tile = True, None
            if vil:
                self.blit_text("head", vil.title, dark, (r.x + 8, r.y + 6))
                md, mc = mood(vil.alarm)
                self.blit_text("small", f"Ils sont {md}" + (" · mission" if vil.mission else ""), mc,
                               (r.x + 8, r.y + 28))
                info = (f"Enseignent : {SKILL_SHORT[vil.skill].lower()} · vendent : {vil.product.lower()}"
                        if vil.visited or vil.spoken else "Village encore inconnu")
                self.blit_text("small", info, (110, 70, 30), (r.x + 8, r.y + 45))
                tile = None
        if tile and self.explored[tile[1]][tile[0]]:
            x0, y0 = tile
            name = self.tile_name(x0, y0)
            col = self.colony_at(x0, y0)
            self.blit_text("head", col.name if col else name, dark, (r.x + 8, r.y + 6))
            yields = self.tile_yields(x0, y0)
            xx = r.x + 8
            for g, n in sorted(yields.items(), key=lambda it: GOODS.index(it[0])):
                self.screen.blit(self.icons[g], (xx, r.y + 28))
                xx += 18
                xx += self.blit_text("small", str(n), dark, (xx, r.y + 29)) + 10
            if not yields:
                self.blit_text("small", "Rien à exploiter", dark, (r.x + 8, r.y + 28))
            if (x0, y0) in self.plowed and not self.forest[y0][x0]:
                self.blit_text("small", "labourée", (30, 90, 30), (r.right - 64, r.y + 8))
            owner = self.native_land.get((x0, y0))
            extra = "Rumeurs de ruines…" if (x0, y0) in self.rumours else \
                    (f"Terre des {owner.tname}" if owner and not col else None) or \
                    (f"Colonie · {col.pop} hab. · {name}" if col else f"Coût de mouvement : "
                     f"{fmt_moves(self.move_cost(self.probe, x0, y0)) if self.is_land(x0, y0) else 1}")
            self.blit_text("small", extra, (110, 70, 30), (r.x + 8, r.y + 45))
        elif not shown_v:
            self.blit_text("small", "Survolez une case pour l'examiner.", dark, (r.x + 8, r.y + 24))
        y = r.bottom + 10
        # journal
        r = pygame.Rect(px + 12, y, PANEL_W - 24, SCREEN_H - y - 164)
        self.parchment(r)
        self.blit_text("head", "Journal de bord", dark, (r.x + 8, r.y + 5))
        lines = []
        for text, c in reversed(self.messages):
            wl = self.wrap("small", text, r.width - 16)
            for line in reversed(wl):
                lines.append((line, c))
            if len(lines) * 16 > r.height - 30:
                break
        maxl = (r.height - 30) // 16
        lines = lines[:maxl][::-1]
        for i, (line, c) in enumerate(lines):
            self.blit_text("small", line, c, (r.x + 8, r.y + 28 + i * 16))
        # aide
        y = r.bottom + 8
        help_lines = ["Flèches / pavé num. : déplacer", "Clic : choisir · Clic droit : aller à",
                      "G : aller à · F : fortifier · S : sentinelle", "B : colonie · P : labourer · R : route",
                      "E : Europe · V : partir · T : commerce", "I : tribus · D : diplomatie · W : attendre",
                      "Entrée : fin du tour · Espace : passer", "F5/F9 sauver/charger · F10 style · F11 écran"]
        for i, line in enumerate(help_lines):
            self.blit_text("small", line, (226, 206, 160), (px + 14, y + i * 18), shadow=(20, 12, 6))

    # =================================================== Amérindiens : monde
    def generate_natives(self, start):
        rng = random.Random(self.seed ^ 0xBEEF)
        cands = [(x, y) for y in range(2, MAP_H - 2) for x in range(MAP_W)
                 if self.is_land(x, y) and self.terrain[y][x] != ARCTIC and self.relief[y][x] < 2
                 and max(abs(x - start[0]), abs(y - start[1])) > 7]
        rng.shuffle(cands)
        self.villages = []
        for x, y in cands:
            if (x, y) in self.rumours:
                continue
            if any(max(abs(v.x - x), abs(v.y - y)) < 4 for v in self.villages):
                continue
            self.villages.append(Village("sioux", x, y, "camp"))
            if len(self.villages) >= (54 if self.map_kind == "ameriques" else 46):
                break
        # répartition nord-sud : chaque tribe occupe une bande de latitude, avec à peu près
        # le même nombre de villages (comme sur la carte des Amériques)
        order = sorted(self.villages, key=lambda v: v.y + rng.uniform(-2, 2))
        cap = len(order) // len(TRIBES) + 2
        count = {k: 0 for k in TRIBES}
        tribes = sorted(TRIBES, key=lambda k: TRIBES[k]["band"])
        for i, v in enumerate(order):
            if self.map_kind == "ameriques":
                lon, lat = xy_to_ll(v.x, v.y)
                near = sorted(TRIBE_REGIONS, key=lambda k: math.hypot((TRIBE_REGIONS[k][0] - lon) * 0.8,
                                                                      TRIBE_REGIONS[k][1] - lat))
                v.tribe = next((k for k in near[:3] if count[k] < cap), near[0])
                count[v.tribe] += 1
            else:
                v.tribe = tribes[min(len(tribes) - 1, i * len(tribes) // len(order))]
            v.kind = TRIBES[v.tribe]["kind"]
            self.setup_village(v, rng)
        self.rebuild_native_maps()

    def setup_village(self, v, rng):
        x, y = v.x, v.y
        skills, crops = [], []
        for dx, dy in DIRS8:
            nx, ny = x + dx, y + dy
            if not (0 <= nx < MAP_W and 0 <= ny < MAP_H):
                continue
            t = self.terrain[ny][nx]
            if is_water(t):
                skills.append("pecheur")
            elif self.relief[ny][nx] == 2:
                skills.append("argentier" if v.kind == "ville" else "mineur")
            elif self.relief[ny][nx] == 1:
                skills.append("mineur")
            elif self.forest[ny][nx]:
                skills += ["trappeur", "bucheron"]
            else:
                g = TERRAIN[t]["good"][0]
                crop = {"Sucre": "sucrier", "Tabac": "tabaculteur", "Coton": "cotonnier"}.get(g)
                skills.append(crop or "fermier")
                if g in CROPS:
                    crops.append(g)
                if t == PLAINS:
                    skills.append("fermier")
        v.skill = rng.choice(skills or ["fermier"])
        if v.kind == "ville":
            v.product = "Argent" if rng.random() < 0.5 else (rng.choice(crops) if crops else "Coton")
        elif v.kind == "camp":
            v.product = "Fourrures"
        else:
            v.product = rng.choice(crops) if crops and rng.random() < 0.6 else "Fourrures"
        v.wants = rng.sample(NATIVE_WANTS, 3)
        lo, hi = VILLAGE_KINDS[v.kind]["gold"]
        v.gold = v.max_gold = rng.randint(lo, hi)
        v.alarm = rng.randint(0, 8)

    def rebuild_native_maps(self):
        self.village_map = {(v.x, v.y): v for v in self.villages}
        old = getattr(self, "native_land", None)
        if old is None:
            self.native_land = {}
            for v in sorted(self.villages, key=lambda v: VILLAGE_KINDS[v.kind]["land"]):
                r = VILLAGE_KINDS[v.kind]["land"]
                for dy in range(-r, r + 1):
                    for dx in range(-r, r + 1):
                        x, y = v.x + dx, v.y + dy
                        if 0 <= x < MAP_W and 0 <= y < MAP_H and self.is_land(x, y) \
                                and (x, y) not in self.village_map:
                            self.native_land.setdefault((x, y), v)

    def village_at(self, x, y):
        return self.village_map.get((x, y))

    def check_contacts(self, xx, yy):
        for c in getattr(self, "rival_colonies", ()):
            if c.x == xx and c.y == yy:
                self.meet_rival(c.owner)
        v = self.village_map.get((xx, yy)) if hasattr(self, "village_map") else None
        if v and v.tribe not in self.met and v.tribe not in self.pending_contacts:
            self.pending_contacts.append(v.tribe)

    def show_contact(self):
        tribe = self.pending_contacts.pop(0)
        if tribe in self.met:
            return
        self.met.add(tribe)
        info = TRIBES[tribe]
        n = sum(1 for v in self.villages if v.tribe == tribe)
        kind = VILLAGE_KINDS[info["kind"]]["name"]
        lines = self.wrap("text", f"Vos hommes rencontrent les {info['name']}. Leurs chefs, curieux de ces "
                                  f"étrangers venus de la mer, acceptent de fumer le calumet de la paix.", 500)
        lines += ["", f"Les {info['name']} vivent dans {n} {kind}{'s' if n > 1 else ''}."]
        lines += self.wrap("text", "Envoyez un éclaireur parler aux chefs, un colon apprendre leurs savoirs, "
                                   "un chariot ou un navire commercer.", 500)
        self.dialog = dict(title=f"Premier contact : les {info['name']}", lines=lines,
                           buttons=[("Paix et amitié", None)])

    def add_alarm(self, v, n, tribe_wide=0):
        if n > 0:
            n *= self.native_factor()
        if tribe_wide > 0:
            tribe_wide *= self.native_factor()
        v.alarm = max(0, min(100, v.alarm + n))
        if tribe_wide:
            for o in self.villages:
                if o.tribe == v.tribe and o is not v:
                    o.alarm = max(0, min(100, o.alarm + tribe_wide))

    def land_price(self, v):
        return VILLAGE_KINDS[v.kind]["land_price"] + 10 * (int(v.alarm) // 10)

    def claim_land(self, x, y, then=None):
        v = self.native_land.get((x, y))
        if v is None:
            if then:
                then()
            return
        price = self.land_price(v)
        if self.has("minuit"):
            self.native_land.pop((x, y), None)
            self.msg(f"Grâce à Peter Minuit, les {v.tname} vous cèdent ces terres.", (30, 90, 30))
            if then:
                then()
            return

        def pay():
            if self.gold < price:
                self.msg("Pas assez d'or pour acheter ces terres.", (150, 40, 30))
                return
            self.gold -= price
            v.gold += price
            self.native_land.pop((x, y), None)
            self.msg(f"Terres achetées aux {v.tname} pour {price} pièces d'or.", (30, 90, 30))
            if then:
                then()

        def take():
            self.native_land.pop((x, y), None)
            self.add_alarm(v, 20, 6)
            self.msg(f"Vous prenez des terres aux {v.tname} : leur colère monte.", (170, 60, 20))
            if then:
                then()

        self.dialog = dict(
            title=f"Terres des {v.tname}",
            lines=self.wrap("text", f"Ces terres appartiennent au {v.title.lower()} voisin "
                                    f"(ils sont {mood(v.alarm)[0]}). Vous pouvez les acheter ou les prendre "
                                    "de force, au risque de les fâcher.", 500),
            buttons=[(f"Payer {price} or", pay), ("Prendre", take), ("Renoncer", None)])

    # =================================================== Amérindiens : visites
    def visit_village(self, u, v):
        v.visited = True
        u.moves = 0
        u.goto = None
        sk = SKILLS[v.skill]["name"]
        lead = [f"{v.title} — ils sont {mood(v.alarm)[0]}.",
                f"Ils enseignent : {sk.lower()}.  Ils désirent : {', '.join(g.lower() for g in v.wants)}."]
        if u.kind == "eclaireur":
            if v.spoken:
                self.msg(f"Le chef du {v.title.lower()} vous a déjà reçu.")
                return
            self.dialog = dict(title=v.title, lines=lead + ["", "Votre éclaireur demande à parler au chef."],
                               buttons=[("Parler au chef", lambda: self.speak_chief(u, v)), ("Partir", None)])
        elif u.kind == "missionnaire":
            if v.mission:
                self.msg("Une mission existe déjà dans ce village.")
                return
            self.dialog = dict(title=v.title, lines=lead + ["", "Établir une mission dans ce village ?",
                                                            "(le missionnaire y restera)"],
                               buttons=[("Fonder la mission", lambda: self.found_mission(u, v)), ("Partir", None)])
        elif u.kind in MILITARY:
            buttons = [("Attaquer le village", lambda: self.attack_village(u, v)), ("Partir", None)]
            if u.kind in ("soldat", "dragon"):
                buttons.insert(0, ("Exiger un tribut", lambda: self.demand_tribute(u, v)))
            self.dialog = dict(title=v.title, lines=lead + ["", "Vos troupes se présentent en armes."],
                               buttons=buttons)
        elif u.kind == "chariot":
            self.trade_dialog(u, v)
        elif u.kind == "colon":
            if u.skill in ("serviteur", "criminel"):
                self.dialog = dict(title=v.title, lines=lead + ["", f"Les {v.tname} refusent d'instruire un "
                                                                f"{SKILLS[u.skill]['name'].lower()}."],
                                   buttons=[("Partir", None)])
            elif u.skill:
                self.dialog = dict(title=v.title, lines=lead + ["", f"Votre {u.name.lower()} n'a rien à "
                                                                "apprendre ici."], buttons=[("Partir", None)])
            elif v.taught:
                self.dialog = dict(title=v.title, lines=lead + ["", "Ce village a déjà transmis son savoir."],
                                   buttons=[("Partir", None)])
            else:
                self.dialog = dict(title=v.title, lines=lead + ["", f"Le colon peut vivre parmi eux et devenir "
                                                                f"{sk.lower()}."],
                                   buttons=[("Apprendre", lambda: self.learn(u, v)), ("Partir", None)])
        else:
            self.dialog = dict(title=v.title, lines=lead, buttons=[("Partir", None)])

    def learn(self, u, v):
        u.skill = v.skill
        v.taught = True
        self.add_alarm(v, -5)
        self.msg(f"Le colon devient {SKILLS[v.skill]['name'].lower()} auprès des {v.tname} !", (30, 90, 30))

    def speak_chief(self, u, v):
        v.spoken = True
        r = self.rng.random()
        if v.alarm >= 70 and r < 0.3:
            if u in self.units:
                self.units.remove(u)
            if self.selected is u:
                self.selected = None
                self.select_next()
            text = f"Les {v.tname}, hostiles, ont tué votre éclaireur !"
        elif r < 0.35:
            self.reveal(v.x, v.y, 7)
            text = "Le chef vous raconte les légendes de ses ancêtres : les terres alentour vous sont révélées."
        elif r < 0.7:
            g = self.rng.randint(5, 30) * (10 if v.kind != "ville" else 25)
            self.gold += g
            text = f"Le chef vous offre un présent de {g} pièces d'or."
        else:
            text = "Le chef vous écoute poliment, sans plus."
        self.add_alarm(v, -3)
        self.msg(text, (30, 90, 30))
        self.dialog = dict(title=v.title, lines=self.wrap("text", text, 500), buttons=[("Bien", None)])

    def found_mission(self, u, v):
        v.mission = True
        self.add_alarm(v, -15)
        if u in self.units:
            self.units.remove(u)
        if self.selected is u:
            self.selected = None
            self.select_next()
        self.msg(f"Une mission est fondée chez les {v.tname}.", (30, 90, 30))

    def demand_tribute(self, u, v):
        if v.alarm < 50 and self.rng.random() < 0.55:
            g = max(20, v.gold // 4)
            v.gold -= min(v.gold, g)
            self.gold += g
            self.add_alarm(v, 15, 3)
            text = f"Intimidés, les {v.tname} vous remettent {g} pièces d'or."
        else:
            self.add_alarm(v, 25, 5)
            text = f"Les {v.tname} refusent avec mépris. Leur colère grandit."
        self.msg(text, (170, 60, 20))
        self.dialog = dict(title=v.title, lines=self.wrap("text", text, 500), buttons=[("Bien", None)])

    def native_offer(self, v, g, n):
        base = max(1, self.sell_price(g))
        mult = 2.5 if g == v.wants[0] else 2.0 if g in v.wants else 0.3 if g == v.product else 1.0
        return max(0, min(v.gold, int(n * base * mult * (1 - v.alarm / 200))))

    def trade_dialog(self, u, v):
        lines = [f"{v.title} — ils sont {mood(v.alarm)[0]}.",
                 f"Ils désirent : {', '.join(g.lower() for g in v.wants)}.",
                 f"Ils vendent : {v.product.lower()}.   Or du village : {v.gold}."]
        buttons = []
        for i, (g, n) in enumerate(u.goods[:4]):
            offer = self.native_offer(v, g, n)
            buttons.append((f"Vendre {n} {g.lower()} — {offer} or", (lambda k=i: self.native_sell(u, v, k))))
        price = HOLD * max(1, self.sell_price(v.product)) * 6 // 10
        if self.free_holds(u) > 0:
            buttons.append((f"Acheter 100 {v.product.lower()} — {price} or",
                            lambda: self.native_buy(u, v, price)))
        if u.goods:
            g, n = u.goods[0]
            buttons.append((f"Offrir {n} {g.lower()} en cadeau", lambda: self.native_gift(u, v, 0)))
        buttons.append(("Partir", None))
        if len(buttons) == 1:
            lines.append("")
            lines.append("Vous n'avez rien à échanger.")
        self.dialog = dict(title=f"Commerce — {v.title}", lines=lines, buttons=buttons)

    def native_sell(self, u, v, i):
        if i >= len(u.goods):
            return
        g, n = u.goods[i]
        offer = self.native_offer(v, g, n)
        if offer <= 0:
            self.msg("Ils n'ont plus d'or à vous offrir.", (150, 40, 30))
            return
        u.goods.pop(i)
        v.gold -= offer
        self.gold += offer
        self.add_alarm(v, -4)
        if g in v.wants and self.rng.random() < 0.5:
            v.wants.remove(g)
            v.wants.append(self.rng.choice([w for w in NATIVE_WANTS if w not in v.wants]))
        self.msg(f"Vente aux {v.tname} : {n} {g.lower()} pour {offer} pièces d'or.", (30, 90, 30))
        u.moves = 0

    def native_buy(self, u, v, price):
        if self.gold < price:
            self.msg("Pas assez d'or.", (150, 40, 30))
            return
        if self.load_hold(u, v.product, HOLD) <= 0:
            return
        self.gold -= price
        v.gold += price
        self.add_alarm(v, -2)
        self.msg(f"Achat de 100 {v.product.lower()} aux {v.tname} pour {price} pièces d'or.", (30, 90, 30))
        u.moves = 0

    def native_gift(self, u, v, i):
        if i >= len(u.goods):
            return
        g, n = u.goods.pop(i)
        gain = max(5, n * max(1, self.sell_price(g)) // 15)
        self.add_alarm(v, -gain, -gain // 3)
        self.msg(f"Les {v.tname} apprécient votre cadeau ({n} {g.lower()}).", (30, 90, 30))
        u.moves = 0

    # =================================================== Amérindiens : tour
    def nearest_colony(self, x, y, maxd):
        best = None
        for c in self.colonies:
            d = max(abs(c.x - x), abs(c.y - y))
            if d <= maxd and (best is None or d < best[0]):
                best = (d, c)
        return best[1] if best else None

    def natives_turn(self):
        ev = self.turn_events
        rng = self.rng
        for v in self.villages:
            near = sum(1 for c in self.colonies if max(abs(c.x - v.x), abs(c.y - v.y)) <= 3)
            delta = min(near, 3) * 0.6 * self.native_factor() - (1.5 if v.mission else 1.0)
            v.alarm = max(0.0, min(100.0, v.alarm + delta))
            v.gold = min(v.max_gold, v.gold + max(1, v.max_gold // 60))
            if v.tribe not in self.met:
                continue
            if v.alarm < 20 and rng.random() < 0.015:
                c = self.nearest_colony(v.x, v.y, 6)
                if c:
                    g = rng.choice(["Nourriture", "Nourriture", v.product])
                    n = rng.randint(2, 6) * 10
                    c.stock[g] += n
                    ev.append((f"Les {v.tname} offrent {n} {g.lower()} à {c.name} en signe d'amitié.",
                               (30, 100, 30), True))
            if v.alarm >= 75 and rng.random() < 0.08:
                c = self.nearest_colony(v.x, v.y, 8)
                if c:
                    self.raid(v, c)
            if v.mission and rng.random() < 0.025:
                c = self.nearest_colony(v.x, v.y, 10)
                if c:
                    u = Unit("colon", c.x, c.y)
                    u.skill = "converti"
                    self.units.append(u)
                    ev.append((f"Un converti de la mission des {v.tname} rejoint {c.name}.", (30, 100, 30), True))
        self.braves_turn()

    def raid(self, v, c):
        ev = self.turn_events
        rng = self.rng
        soldiers = sum(1 for u in self.units if u.x == c.x and u.y == c.y and u.kind == "soldat" and not u.carrier)
        chance = min(0.9, 0.25 + 0.25 * soldiers + (0.25 if "palissade" in c.built else 0))
        if rng.random() < chance:
            self.add_alarm(v, -10)
            ev.append((f"Des guerriers {v.tname} attaquent {c.name}, mais sont repoussés !", (170, 80, 20), True))
            return
        self.add_alarm(v, -20)
        r = rng.random()
        goods = [g for g in GOODS if c.stock[g] > 0]
        if r < 0.4 and goods:
            g = rng.choice(goods)
            n = max(1, c.stock[g] * rng.randint(30, 60) // 100)
            c.stock[g] -= n
            text = f"Des guerriers {v.tname} pillent {c.name} et emportent {n} {g.lower()} !"
        elif r < 0.65 and self.gold > 0:
            n = min(400, max(1, self.gold // 10))
            self.gold -= n
            text = f"Des guerriers {v.tname} pillent {c.name} et volent {n} pièces d'or !"
        elif r < 0.85 and c.hammers:
            c.hammers = 0
            text = f"Des guerriers {v.tname} incendient le chantier de {c.name} !"
        elif c.pop > 1:
            c.workers.pop(rng.randrange(c.pop))
            text = f"Un raid des {v.tname} sur {c.name} fait une victime parmi les colons !"
        else:
            text = f"Des guerriers {v.tname} sèment la panique à {c.name}."
        ev.append((text, (180, 30, 20), True))

    def braves_turn(self):
        rng = self.rng
        met_villages = self.villages
        if len(self.braves) < len(met_villages) // 2 and met_villages and rng.random() < 0.3:
            v = rng.choice(met_villages)
            self.braves.append([v, v.x, v.y])
        for b in list(self.braves):
            v, x, y = b
            if v not in self.villages:
                self.braves.remove(b)
                continue
            opts = [(x + dx, y + dy) for dx, dy in DIRS8
                    if 0 <= x + dx < MAP_W and 0 <= y + dy < MAP_H and self.is_land(x + dx, y + dy)
                    and max(abs(x + dx - v.x), abs(y + dy - v.y)) <= 5
                    and (x + dx, y + dy) not in self.village_map]
            if opts:
                b[1], b[2] = rng.choice(opts)
            c = self.colony_at(b[1], b[2])
            if c and v.alarm < 25 and rng.random() < 0.3:
                g = rng.choice(["Nourriture", v.product])
                n = rng.randint(1, 4) * 10
                c.stock[g] += n
                self.turn_events.append((f"Un brave {v.tname} apporte {n} {g.lower()} à {c.name}.",
                                         (30, 100, 30), False))
            if rng.random() < 0.05:
                self.braves.remove(b)

    def tribes_report(self):
        if not self.met:
            self.dialog = dict(title="Affaires indiennes", lines=["Vous n'avez encore rencontré aucune tribu."],
                               buttons=[("Fermer", None)])
            return
        lines = []
        for k in TRIBES:
            if k not in self.met:
                continue
            vs = [v for v in self.villages if v.tribe == k]
            avg = sum(v.alarm for v in vs) / max(1, len(vs))
            missions = sum(1 for v in vs if v.mission)
            lines.append(f"{TRIBES[k]['name']} : {len(vs)} {VILLAGE_KINDS[TRIBES[k]['kind']]['name']}s, "
                         f"{mood(avg)[0]}" + (f", {missions} mission{'s' if missions > 1 else ''}" if missions else ""))
        self.dialog = dict(title="Affaires indiennes", lines=lines, buttons=[("Fermer", None)])

    # =================================================== Rivaux : mise en place
    def setup_rivals(self, start):
        rng = random.Random(self.seed ^ 0xC0FFEE)
        self.rivals = {k: dict(stance="paix", met=False, tension=10.0, war_turns=0, names=0, imm=0,
                               dead=False, art_price=500) for k in NATIONS}
        self.rival_colonies, self.rival_units = [], []
        coast = [(x, y) for y in range(4, MAP_H - 4) for x in range(MAP_W)
                 if self.is_land(x, y) and self.terrain[y][x] != ARCTIC and self.relief[y][x] < 2
                 and (x, y) not in self.village_map
                 and any(0 <= x + dx < MAP_W and 0 <= y + dy < MAP_H and is_water(self.terrain[y + dy][x + dx])
                         for dx, dy in DIRS8)
                 and not any(max(abs(v.x - x), abs(v.y - y)) < 2 for v in self.villages)]
        rng.shuffle(coast)
        spots = [start]
        for k in NATIONS:
            best = None
            if self.map_kind == "ameriques":
                tx, ty = ll_to_xy(*NATION_TARGETS[k])
                ok = [c for c in coast if min(max(abs(c[0] - a), abs(c[1] - b)) for a, b in spots) >= 6]
                if ok:
                    x, y = min(ok, key=lambda c: (c[0] + 0.5 - tx) ** 2 + (c[1] + 0.5 - ty) ** 2)
                    best = (0, x, y)
            for x, y in ([] if best else coast[:600]):
                d = min(max(abs(x - a), abs(y - b)) for a, b in spots)
                if d >= 14 and (best is None or d < best[0] + rng.randint(-3, 3)):
                    best = (d, x, y)
            if best is None:
                self.rivals[k]["dead"] = True
                continue
            _, x, y = best
            spots.append((x, y))
            c = self.rival_found(k, x, y)
            self.rival_join(c)
            for kind in ("soldat", "colon"):
                u = Unit(kind, x, y)
                u.owner = k
                u.state = "F" if kind == "soldat" else ""
                self.rival_units.append(u)

    def rival_found(self, k, x, y):
        R = self.rivals[k]
        names = RIVAL_NAMES[k]
        name = names[R["names"] % len(names)]
        R["names"] += 1
        c = Colony(name, x, y)
        c.owner = k
        c.founded_turn = self.turn
        c.timer = 0
        self.rival_colonies.append(c)
        self.forest[y][x] = False
        if hasattr(self, "map_surf"):
            self.refresh_tile(x, y)
        v = self.native_land.pop((x, y), None)
        if v:
            self.add_alarm(v, 8)
        return c

    def rival_join(self, c):
        w = Worker("colon")
        c.workers.append(w)
        self.auto_assign(c, w)

    def rival_colony_at(self, x, y):
        for c in self.rival_colonies:
            if c.x == x and c.y == y:
                return c
        return None

    def rival_units_at(self, x, y):
        return [u for u in self.rival_units if u.x == x and u.y == y]

    def any_colony_at(self, x, y):
        return self.colony_at(x, y) or self.rival_colony_at(x, y)

    def meet_rival(self, k):
        R = self.rivals[k]
        if R["met"]:
            return
        R["met"] = True
        n = NATIONS_ALL[k]
        self.pending_rivals.append(k)

    def show_rival_contact(self):
        k = self.pending_rivals.pop(0)
        n = NATIONS_ALL[k]
        cols = [c.name for c in self.rival_colonies if c.owner == k]
        lines = self.wrap("text", f"Vos hommes rencontrent des colons {n['people'].lower()}. "
                                  f"Pour l'instant, nos deux couronnes sont en paix.", 500)
        if cols:
            lines += [f"Leurs colonies connues : {', '.join(cols[:4])}{'…' if len(cols) > 4 else ''}."]
        lines += self.wrap("text", "La touche D ouvre le rapport diplomatique.", 500)
        self.dialog = dict(title=f"Les {n['people']}", lines=lines, buttons=[("Saluer", None)])

    # =================================================== Combat
    def unit_power(self, u, attacking, x, y):
        base = COMBAT.get(u.kind, (0, 1))[0 if attacking else 1]
        if base == 0:
            return 0.0
        p = float(base)
        if u.skill == "veteran" and u.kind in MILITARY:
            p *= 1.5
        if attacking:
            return p * 1.5          # avantage de l'attaquant
        if u.state == "F":
            p *= 1.5
        col = self.any_colony_at(x, y)
        if col:
            if "palissade" in col.built and u.kind in MILITARY:
                p *= 2.0
            if u.kind in ("artillerie", "artillerie_ab"):
                p *= 1.75
        else:
            if self.relief[y][x] == 2:
                p *= 2.0
            elif self.relief[y][x] == 1 or self.forest[y][x]:
                p *= 1.5
        return p

    def side_units(self, owner, x, y):
        if owner is None:
            return [u for u in self.units if u.x == x and u.y == y and not u.carrier and not u.is_ship]
        return [u for u in self.rival_units if u.x == x and u.y == y and u.owner == owner]

    def best_defender(self, owner, x, y):
        units = self.side_units(owner, x, y)
        if not units:
            return None
        return max(units, key=lambda u: self.unit_power(u, False, x, y))

    def demote(self, u):
        """Le perdant d'un combat perd son équipement (ou est détruit)."""
        lst = self.units if u.owner is None else self.rival_units
        if u.owner == "roi" and u in lst:
            lst.remove(u)
            return "est anéantie" if u.kind != "regulier" else "est anéanti"
        if u.kind == "dragon":
            u.kind = "soldat"
            return "perd ses chevaux"
        if u.kind == "soldat":
            u.kind = "colon"
            u.state = ""
            return "perd ses mousquets"
        if u.kind == "artillerie":
            u.kind = "artillerie_ab"
            return "est endommagée"
        if u in lst:
            lst.remove(u)
        if self.selected is u:
            self.selected = None
        return "est détruite" if u.kind == "artillerie_ab" else "est tuée"

    def transfer_unit(self, u, new_owner):
        if u.owner is None:
            if u in self.units:
                self.units.remove(u)
            if self.selected is u:
                self.selected = None
        elif u in self.rival_units:
            self.rival_units.remove(u)
        u.owner = new_owner
        u.goto, u.work, u.state, u.moves = None, None, "", 0
        if u.kind in MILITARY:
            u.kind = "colon"
        (self.units if new_owner is None else self.rival_units).append(u)

    def owner_name(self, owner):
        return "vos troupes" if owner is None else f"les {NATIONS_ALL[owner]['people']}"

    def fight(self, att, tx, ty):
        """Combat entre l'unité att et ce qui occupe (tx, ty). Renvoie un texte de compte rendu."""
        atk_owner = att.owner
        def_owner = None
        col = self.colony_at(tx, ty)
        rcol = self.rival_colony_at(tx, ty)
        if atk_owner is None:
            if rcol:
                def_owner = rcol.owner
            else:
                ru = self.rival_units_at(tx, ty)
                def_owner = ru[0].owner if ru else None
            colony = rcol
        else:
            colony = col
        defender = self.best_defender(def_owner, tx, ty)
        a = self.unit_power(att, True, att.x, att.y)
        if defender and (defender.kind in MILITARY or not colony):
            d = self.unit_power(defender, False, tx, ty)
            dname = defender.name
        elif colony:
            d = 1.0 * (2.0 if "palissade" in colony.built else 1.0) * (1.5 if colony.pop >= 6 else 1.0)
            dname = f"les habitants de {colony.name}"
            defender = None
            if colony.owner is None and self.has("revere") and colony.stock["Mousquets"] >= EQUIP:
                d *= 2.0
                dname = f"les miliciens de {colony.name}"
                if self.rng.random() >= a / (a + d):
                    att.moves, att.state = 0, ""
                    return f"{att.name} ({a:.1f}) attaque {dname} ({d:.1f}) : défaite ! {att.name} {self.demote(att)}."
                colony.stock["Mousquets"] -= EQUIP
                att.moves, att.state = 0, ""
                return f"{att.name} ({a:.1f}) attaque {dname} ({d:.1f}) : les miliciens perdent {EQUIP} mousquets."
        else:
            return "Il n'y a rien à attaquer ici."
        if self.indep == "guerre":
            rough = self.relief[ty][tx] or self.forest[ty][tx]
            if atk_owner is None and def_owner == "roi" and rough:
                a *= 1.5                                    # embuscade de l'armée continentale
            if atk_owner == "roi" and col and col.sol() >= 50:
                d *= 1.5                                    # colonie acquise à la révolution
        win = self.rng.random() < a / (a + d)
        att.moves = 0
        att.state = ""
        head = f"{att.name} ({a:.1f}) attaque {dname} ({d:.1f}) : "
        if not win:
            return head + f"défaite ! {att.name} {self.demote(att)}."
        # victoire
        promote = 1.0 if att.owner is None and self.has("washington") else 0.2
        if att.kind in ("soldat", "dragon") and att.skill is None and self.rng.random() < promote:
            att.skill = "veteran"
            extra = f" {att.t['name']} gagne ses galons de vétéran !"
        else:
            extra = ""
        if defender is not None and defender.kind in MILITARY:
            what = defender.name
            return head + f"victoire ! {what} {self.demote(defender)}." + extra
        # plus de défenseur armé : capture
        captured = [u for u in self.side_units(def_owner, tx, ty) if u.kind not in MILITARY]
        for u in captured:
            self.transfer_unit(u, atk_owner)
        if colony:
            self.capture_colony(colony, atk_owner, att)
            return head + f"victoire ! {colony.name} est prise !" + extra
        return head + f"victoire ! {len(captured)} unité(s) capturée(s)." + extra

    def capture_colony(self, c, new_owner, att):
        old = c.owner
        if old is None:
            self.colonies.remove(c)
            if self.colony_view is c:
                self.colony_view = None
            # les navires au port s'enfuient vers une case d'eau voisine
            for s in [u for u in self.units if u.is_ship and u.x == c.x and u.y == c.y]:
                water = [(c.x + dx, c.y + dy) for dx, dy in DIRS8
                         if 0 <= c.x + dx < MAP_W and 0 <= c.y + dy < MAP_H
                         and is_water(self.terrain[c.y + dy][c.x + dx])]
                for u in self.cargo(s):
                    if water:
                        u.x, u.y = water[0]
                    else:
                        self.units.remove(u)
                if water:
                    s.x, s.y = water[0]
                else:
                    self.units.remove(s)
            self.rival_colonies.append(c)
        else:
            self.rival_colonies.remove(c)
            self.colonies.append(c)
            self.reveal(c.x, c.y, 2)
        c.owner = new_owner
        c.timer = 0
        c.project = c.project if new_owner is None else None
        att.x, att.y = c.x, c.y
        att.state = "F"

    def attack_village(self, att, v):
        a = self.unit_power(att, True, att.x, att.y) * (1.5 if self.nation == "espagne" else 1)
        d = {"camp": 1.0, "village": 1.5, "ville": 2.0}[v.kind] * (1.25 if v.alarm >= 50 else 1.0)
        att.moves, att.state = 0, ""
        self.add_alarm(v, 40, 15)
        if self.rng.random() >= a / (a + d):
            text = f"{att.name} ({a:.1f}) attaque le {v.title.lower()} ({d:.1f}) : défaite ! " \
                   f"{att.name} {self.demote(att)}."
        else:
            v.braves = getattr(v, "braves", VILLAGE_BRAVES[v.kind]) - 1
            if v.braves > 0:
                text = f"{att.name} ({a:.1f}) attaque le {v.title.lower()} ({d:.1f}) : victoire ! " \
                       f"Les braves reculent ; il en reste {v.braves}."
            else:
                lo, hi = VILLAGE_TREASURE[v.kind]
                gold = self.rng.randint(lo, hi)
                self.gold += gold
                self.villages.remove(v)
                self.village_map.pop((v.x, v.y), None)
                for p in [p for p, o in self.native_land.items() if o is v]:
                    del self.native_land[p]
                self.braves = [b for b in self.braves if b[0] is not v]
                for o in self.villages:
                    if o.tribe == v.tribe:
                        self.add_alarm(o, 30)
                text = f"Le {v.title.lower()} est détruit. Vous trouvez {gold} pièces d'or dans les ruines. " \
                       f"Toute la tribu des {v.tname} crie vengeance."
        self.msg(text, (170, 60, 20))
        self.dialog = dict(title="Combat", lines=self.wrap("text", text, 500), buttons=[("Bien", None)])

    def player_attack(self, u, tx, ty):
        """Le joueur dirige une unité vers une case ennemie."""
        rcol = self.rival_colony_at(tx, ty)
        runits = self.rival_units_at(tx, ty)
        owner = rcol.owner if rcol else runits[0].owner
        R = self.rivals[owner]
        R["met"] = True
        n = NATIONS_ALL[owner]
        if u.kind not in MILITARY:
            self.msg(f"Cette case est occupée par les {n['people']}.", (150, 40, 30))
            return False
        if R["stance"] != "guerre":
            self.dialog = dict(title="Déclarer la guerre ?",
                               lines=self.wrap("text", f"Nous sommes en paix avec l'{n['name']}"
                                               if n["name"][0] in "AEIOUH" else
                                               f"Nous sommes en paix avec la {n['name']}.", 500)
                               + ["Attaquer maintenant revient à leur déclarer la guerre."],
                               buttons=[("Déclarer la guerre et attaquer",
                                         lambda: (self.declare_war(owner, by_player=True),
                                                  self.player_attack(u, tx, ty))),
                                        ("Renoncer", None)])
            return False
        text = self.fight(u, tx, ty)
        self.msg(text, (170, 60, 20))
        self.dialog = dict(title="Combat", lines=self.wrap("text", text, 500), buttons=[("Bien", None)])
        if u not in self.units or u.moves <= 0:
            self.after_action()
        return True

    # =================================================== Diplomatie
    def declare_war(self, k, by_player=False):
        R = self.rivals[k]
        if R["stance"] == "guerre":
            return
        R["stance"], R["war_turns"] = "guerre", 0
        n = NATIONS_ALL[k]
        text = (f"Vous déclarez la guerre aux {n['people']} !" if by_player
                else f"Les {n['people']} vous déclarent la guerre !")
        self.msg(text, (170, 30, 20))
        if not by_player:
            self.turn_events.append((text, (170, 30, 20), True))

    def make_peace(self, k):
        R = self.rivals[k]
        R["stance"], R["tension"], R["war_turns"] = "paix", 25.0, 0
        for u in self.rival_units:
            if u.owner == k:
                u.ai_target = None
        self.msg(f"La paix est signée avec les {NATIONS_ALL[k]['people']}.", (30, 90, 30))

    def propose_peace(self, k):
        R = self.rivals[k]
        mine = sum(1 for u in self.units if u.kind in MILITARY)
        theirs = sum(1 for u in self.rival_units if u.owner == k and u.kind in MILITARY)
        chance = min(0.85, 0.15 + 0.02 * R["war_turns"] + (0.25 if mine > theirs else 0))
        if self.has("franklin"):
            chance = 1.0
        if self.rng.random() < chance:
            self.make_peace(k)
            self.dialog = dict(title="Paix", lines=[f"Les {NATIONS_ALL[k]['people']} acceptent la paix."],
                               buttons=[("Bien", None)])
        else:
            R["war_turns"] = max(0, R["war_turns"] - 3)
            self.dialog = dict(title="Refus", lines=[f"Les {NATIONS_ALL[k]['people']} rejettent votre proposition."],
                               buttons=[("Tant pis", None)])

    def diplomacy_report(self):
        met = [k for k in NATIONS if self.rivals[k]["met"] and not self.rivals[k]["dead"]]
        lines, buttons = [], []
        sol = self.overall_sol()
        if self.indep is None:
            lines.append(f"Soutien à l'indépendance : {sol} % (50 % requis pour la déclarer)")
            lines.append(f"Armée royale : {self.ref['regulier']} réguliers, {self.ref['cavalerie']} cavaliers, "
                         f"{self.ref['artillerie_royale']} canons")
            if sol >= 50:
                buttons.append(("Déclarer l'indépendance !", self.confirm_independence))
        elif self.indep == "guerre":
            landed = sum(1 for u in self.rival_units if u.owner == "roi" and u.kind in MILITARY)
            lines.append(f"GUERRE D'INDÉPENDANCE — troupes royales : {landed} débarquées, "
                         f"{self.ref_size()} encore en mer")
        else:
            lines.append("Indépendance " + ("acquise !" if self.indep == "gagnée" else "perdue."))
        fc = self.father_choice
        if fc and fc != "aucun":
            lines.append(f"Congrès : {FATHERS[fc]['name']} — {self.father_bells}/{self.father_cost()} cloches")
        if self.fathers:
            lines += self.wrap("small", "Pères fondateurs : " + ", ".join(FATHERS[k]["name"] for k in FATHERS
                                                                        if k in self.fathers), 500)
        lines.append("")
        if not met:
            lines.append("Vous n'avez encore rencontré aucune puissance rivale.")
        for k in met:
            R, n = self.rivals[k], NATIONS_ALL[k]
            cols = [c for c in self.rival_colonies if c.owner == k]
            pop = sum(c.pop for c in cols)
            mil = sum(1 for u in self.rival_units if u.owner == k and u.kind in MILITARY)
            lines.append(f"{n['name']} : {'GUERRE' if R['stance'] == 'guerre' else 'paix'} — "
                         f"{len(cols)} colonie{'s' if len(cols) > 1 else ''}, {pop} habitants, ~{mil} soldats")
            if R["stance"] == "guerre":
                buttons.append((f"Proposer la paix aux {n['people']}", (lambda kk=k: self.propose_peace(kk))))
            else:
                buttons.append((f"Déclarer la guerre aux {n['people']}",
                                (lambda kk=k: self.declare_war(kk, by_player=True))))
        buttons.append(("Fermer", None))
        self.dialog = dict(title="Diplomatie", lines=lines, buttons=buttons)

    # =================================================== IA des rivaux
    def ai_passable(self, u, x, y):
        if not (0 <= x < MAP_W and 0 <= y < MAP_H) or not self.is_land(x, y):
            return False
        if (x, y) in self.village_map or self.colony_at(x, y):
            return False
        rc = self.rival_colony_at(x, y)
        if rc and rc.owner != u.owner:
            return False
        if any(p.x == x and p.y == y and not p.carrier for p in self.units if not p.is_ship):
            return False
        if any(o.x == x and o.y == y and o.owner != u.owner for o in self.rival_units):
            return False
        return True

    def ai_step_toward(self, u, tx, ty):
        """Avance d'une case vers la cible (glouton). Renvoie False si bloqué."""
        best = None
        d0 = max(abs(tx - u.x), abs(ty - u.y))
        for dx, dy in DIRS8:
            nx, ny = u.x + dx, u.y + dy
            if not self.ai_passable(u, nx, ny):
                continue
            d = max(abs(tx - nx), abs(ty - ny)) + self.move_cost(u, nx, ny, u.x, u.y) / (10 * MP) \
                + self.rng.random() * 0.01
            if d < d0 + 0.5 and (best is None or d < best[0]):
                best = (d, nx, ny)
        if not best:
            return False
        _, nx, ny = best
        u.moves = max(0, u.moves - self.move_cost(u, nx, ny, u.x, u.y))
        u.x, u.y = nx, ny
        return True

    def ai_site(self, k):
        own = [c for c in self.rival_colonies if c.owner == k]
        if not own:
            return None
        best = None
        for c in own:
            for _ in range(25):
                x, y = c.x + self.rng.randint(-6, 6), c.y + self.rng.randint(-6, 6)
                if not (2 <= y < MAP_H - 2 and 0 <= x < MAP_W) or not self.is_land(x, y):
                    continue
                if self.terrain[y][x] == ARCTIC or self.relief[y][x] == 2 or (x, y) in self.village_map:
                    continue
                if any(max(abs(o.x - x), abs(o.y - y)) < 2 for o in self.rival_colonies):
                    continue
                if any(max(abs(o.x - x), abs(o.y - y)) < 3 for o in self.colonies):
                    continue
                if any(max(abs(v.x - x), abs(v.y - y)) < 2 for v in self.villages):
                    continue
                food = sum(self.tile_yields(x + dx, y + dy).get("Nourriture", 0) for dx, dy in DIRS8
                           if 0 <= x + dx < MAP_W and 0 <= y + dy < MAP_H)
                coast = any(0 <= x + dx < MAP_W and 0 <= y + dy < MAP_H and is_water(self.terrain[y + dy][x + dx])
                            for dx, dy in DIRS8)
                score = food + (6 if coast else 0) - max(abs(c.x - x), abs(c.y - y)) + self.rng.random() * 3
                if best is None or score > best[0]:
                    best = (score, x, y)
        return (best[1], best[2]) if best else None

    def rivals_turn(self):
        ev = self.turn_events
        rng = self.rng
        for k, R in self.rivals.items():
            if k == "roi" or R["dead"]:
                continue
            cols = [c for c in self.rival_colonies if c.owner == k]
            self.ai_ships_turn(k, R, cols)
            units = [u for u in self.rival_units if u.owner == k]
            if not cols and not units:
                R["dead"] = True
                if R["met"]:
                    ev.append((f"Les {NATIONS_ALL[k]['people']} ont été chassés du Nouveau Monde !", (30, 100, 30), True))
                continue
            war = R["stance"] == "guerre"
            if war:
                R["war_turns"] += 1
            # croissance des colonies
            for c in cols:
                c.timer = getattr(c, "timer", 0) + 1
                if c.timer >= 14 + 3 * c.pop and c.pop < 9:
                    c.timer = 0
                    self.rival_join(c)
                if c.pop >= 3 and "palissade" not in c.built and rng.random() < 0.04:
                    c.built.add("palissade")
            # immigration
            R["imm"] += 1
            if cols and R["imm"] >= int(12 / self.D["ai"]):
                R["imm"] = 0
                c = cols[0]
                u = Unit("colon", c.x, c.y)
                u.owner = k
                self.rival_units.append(u)
            # recrutement militaire
            units = [u for u in units if not u.is_ship]
            mil = [u for u in units if u.kind in MILITARY]
            target = (2 * len(cols) + 1) if war else len(cols)
            if cols and len(mil) < target and rng.random() < (0.25 if war else 0.06) * self.D["ai"]:
                c = rng.choice(cols)
                kind = rng.choice(["soldat", "soldat", "dragon", "artillerie"]) if war else "soldat"
                u = Unit(kind, c.x, c.y)
                u.owner = k
                u.state = "F"
                self.rival_units.append(u)
            # comportement des unités
            for u in list(units):
                if u not in self.rival_units or u.is_ship:
                    continue
                u.moves = u.t["moves"] * MP
                if u.kind in MILITARY:
                    self.ai_military(u, k, war, cols)
                elif u.kind == "colon":
                    self.ai_colonist(u, k, cols)
            # diplomatie
            if R["met"]:
                near = sum(1 for c in self.colonies for o in cols if max(abs(c.x - o.x), abs(c.y - o.y)) <= 8)
                R["tension"] = max(0.0, min(100.0, R["tension"] + (min(near, 3) * 0.5 + 0.15) * self.D["ai"] - 0.3))
                if not war and R["tension"] >= 55 and rng.random() < 0.03:
                    self.declare_war(k)
                elif war and R["war_turns"] > 12 and rng.random() < 0.03 and not self.dialog:
                    self.peace_offer = k
            # contact
            if not R["met"]:
                for o in cols + units:
                    if any(max(abs(o.x - p.x), abs(o.y - p.y)) <= 2 for p in self.units + self.colonies) or \
                            self.explored[o.y][o.x] and isinstance(o, Colony):
                        self.meet_rival(k)
                        break

    def ai_military(self, u, k, war, cols):
        here = self.rival_colony_at(u.x, u.y)
        garrison = [o for o in self.rival_units if o.x == u.x and o.y == u.y and o.kind in MILITARY]
        if war:
            targets = [(max(abs(p.x - u.x), abs(p.y - u.y)), p.x, p.y) for p in self.units
                       if not p.is_ship and not p.carrier] + \
                      [(max(abs(c.x - u.x), abs(c.y - u.y)), c.x, c.y) for c in self.colonies]
            targets = [t for t in targets if t[0] <= 9]
            keep = here and len(garrison) <= 1
            if targets and not (keep and min(targets)[0] > 1):
                _, tx, ty = min(targets)
                guard = 0
                while u.moves > 0 and guard < 6 and u in self.rival_units:
                    guard += 1
                    if max(abs(tx - u.x), abs(ty - u.y)) == 1:
                        text = self.fight(u, tx, ty)
                        if "habitants" in text or "victoire" in text or "défaite" in text:
                            self.turn_events.append((f"{NATIONS_ALL[k]['people']} : {text}", (180, 30, 20), True))
                        return
                    if not self.ai_step_toward(u, tx, ty):
                        break
                return
        if here:
            u.state = "F"
            return
        if cols:
            c = min(cols, key=lambda c: max(abs(c.x - u.x), abs(c.y - u.y)))
            guard = 0
            while u.moves > 0 and guard < 6 and (u.x, u.y) != (c.x, c.y):
                guard += 1
                if not self.ai_step_toward(u, c.x, c.y):
                    break

    def ai_colonist(self, u, k, cols):
        own = [c for c in self.rival_colonies if c.owner == k]
        tgt = getattr(u, "ai_target", None)
        if tgt is None:
            site = self.ai_site(k) if len(own) < 8 else None
            if site:
                u.ai_target = ("found", site)
            elif own:
                c = min(own, key=lambda c: (c.pop >= 9, max(abs(c.x - u.x), abs(c.y - u.y))))
                u.ai_target = ("join", (c.x, c.y))
            else:
                return
        kind, (tx, ty) = u.ai_target
        guard = 0
        while u.moves > 0 and guard < 6 and (u.x, u.y) != (tx, ty):
            guard += 1
            if not self.ai_step_toward(u, tx, ty):
                if self.rng.random() < 0.3:
                    u.ai_target = None
                break
        if (u.x, u.y) == (tx, ty):
            c = self.rival_colony_at(tx, ty)
            if kind == "join" and c and c.owner == k:
                self.rival_units.remove(u)
                self.rival_join(c)
            elif kind == "found":
                ok = not self.any_colony_at(tx, ty) and (tx, ty) not in self.village_map and \
                     not any(max(abs(o.x - tx), abs(o.y - ty)) < 2 for o in self.colonies + self.rival_colonies)
                if ok:
                    self.rival_units.remove(u)
                    c = self.rival_found(k, tx, ty)
                    self.rival_join(c)
                else:
                    u.ai_target = None

    # =================================================== Combat naval
    def naval_power(self, u, attacking):
        a, d = NAVAL.get(u.kind, (0, 1))
        p = float(a if attacking else d)
        if u.owner is None and u.kind == "corsaire" and self.has("drake"):
            p *= 1.5
        return p * 1.5 if attacking and p else p

    def nearest_dock(self, x, y):
        best = None
        for c in self.colonies:
            if "docks" in c.built or any(is_water(self.terrain[c.y + dy][c.x + dx])
                                         for dx, dy in DIRS8 if 0 <= c.x + dx < MAP_W and 0 <= c.y + dy < MAP_H):
                d = max(abs(c.x - x), abs(c.y - y))
                if best is None or d < best[0]:
                    best = (d, c)
        return best[1] if best else None

    def ship_loses(self, s):
        """Navire vaincu : coulé, ou envoyé en réparation (pour le joueur). Renvoie le compte rendu."""
        s.goods = []
        if s.owner is None:
            for p in self.cargo(s):
                if p in self.units:
                    self.units.remove(p)
            port = self.nearest_dock(s.x, s.y)
            if port and self.rng.random() < 0.6:
                s.x, s.y = port.x, port.y
                s.repair, s.state, s.moves, s.goto = 6, "R", 0, None
                return f"{s.name} subit de graves avaries et rentre à {port.name} pour 6 tours de réparations"
            if s in self.units:
                self.units.remove(s)
            if self.selected is s:
                self.selected = None
            return f"{s.name} sombre corps et biens"
        if s in self.rival_units:
            self.rival_units.remove(s)
        who = f"{s.name} ({NATIONS_ALL[s.owner]['people']})"
        return f"{who} sombre corps et biens" if self.rng.random() < 0.6 else f"{who} s'enfuit, couvert d'avaries"

    def naval_fight(self, att, dfd):
        a, d = self.naval_power(att, True), self.naval_power(dfd, False)
        att.moves = 0
        head = f"{att.name} ({a:.0f}) attaque {dfd.name} ({d:.0f}) : "
        if a <= 0:
            return "Ce navire n'est pas armé."
        if self.rng.random() < a / (a + d):
            loot = [h for h in dfd.goods]
            taken = []
            for g, n in loot:
                if self.free_holds(att) > 0 or any(h[0] == g and h[1] < HOLD for h in att.goods):
                    k = self.load_hold(att, g, n)
                    if k:
                        taken.append(f"{k} {g.lower()}")
            res = self.ship_loses(dfd)
            return head + "victoire ! " + res + (f". Butin : {', '.join(taken)}." if taken else ".")
        return head + "défaite ! " + self.ship_loses(att) + "."

    def player_naval_attack(self, u, target):
        k = target.owner
        R = self.rivals[k]
        R["met"] = True
        if NAVAL.get(u.kind, (0, 0))[0] == 0:
            self.msg("Ce navire n'est pas armé : il ne peut pas attaquer.", (150, 40, 30))
            return False
        if R["stance"] != "guerre" and u.kind != "corsaire":
            n = NATIONS_ALL[k]
            self.dialog = dict(title="Déclarer la guerre ?",
                               lines=[f"Nous sommes en paix avec les {n['people']}.",
                                      "Une frégate qui attaque déclare la guerre.",
                                      "(Un corsaire, lui, peut attaquer sans déclarer la guerre.)"],
                               buttons=[("Déclarer la guerre et attaquer",
                                         lambda: (self.declare_war(k, by_player=True),
                                                  self.player_naval_attack(u, target))),
                                        ("Renoncer", None)])
            return False
        if R["stance"] != "guerre":
            R["tension"] = min(100.0, R["tension"] + 15)
        text = self.naval_fight(u, target)
        self.msg(text, (170, 60, 20))
        self.dialog = dict(title="Combat naval", lines=self.wrap("text", text, 500), buttons=[("Bien", None)])
        self.after_action()
        return True

    def repairs_turn(self):
        for s in self.units:
            if getattr(s, "repair", 0) > 0:
                s.repair -= 1
                s.moves = 0
                if s.repair == 0:
                    s.state = ""
                    self.turn_events.append((f"{s.name} est réparé et prêt à reprendre la mer.", (30, 100, 30)))

    # -- navires des rivaux
    def ai_ship_step(self, s, tx, ty, attack_ok=False):
        best = None
        d0 = max(abs(tx - s.x), abs(ty - s.y))
        for dx, dy in DIRS8:
            nx, ny = s.x + dx, s.y + dy
            if not (0 <= nx < MAP_W and 0 <= ny < MAP_H):
                continue
            own = self.rival_colony_at(nx, ny)
            if not (is_water(self.terrain[ny][nx]) or (own and own.owner == s.owner)):
                continue
            if self.colony_at(nx, ny) or any(o.x == nx and o.y == ny for o in self.rival_units if o is not s):
                continue
            if any(p.x == nx and p.y == ny for p in self.units if p.is_ship):
                continue
            d = max(abs(tx - nx), abs(ty - ny)) + self.rng.random() * 0.01
            if d < d0 + 0.5 and (best is None or d < best[0]):
                best = (d, nx, ny)
        if not best:
            return False
        s.x, s.y = best[1], best[2]
        s.moves -= MP
        return True

    def nearest_highseas(self, x, y):
        best = None
        for yy in range(0, MAP_H, 2):
            for xx in range(0, MAP_W, 2):
                if self.terrain[yy][xx] == HIGHSEAS:
                    d = max(abs(xx - x), abs(yy - y))
                    if best is None or d < best[0]:
                        best = (d, xx, yy)
        return (best[1], best[2]) if best else None

    def ai_ships_turn(self, k, R, cols):
        rng = self.rng
        war = R["stance"] == "guerre"
        coastal = [c for c in cols if any(0 <= c.x + dx < MAP_W and 0 <= c.y + dy < MAP_H
                                          and is_water(self.terrain[c.y + dy][c.x + dx]) for dx, dy in DIRS8)]
        ships = [u for u in self.rival_units if u.owner == k and u.is_ship]
        # un navire marchand fait la navette avec l'Europe
        R["away"] = max(0, R.get("away", 0) - 1)
        if coastal and not any(s.kind != "corsaire" and s.kind != "fregate" for s in ships) and R["away"] == 0:
            hs = self.nearest_highseas(coastal[0].x, coastal[0].y)
            if hs:
                s = Unit(rng.choice(["marchand", "galion"]), *hs)
                s.owner = k
                s.goods = [[rng.choice(["Outils", "Mousquets", "Tissu", "Rhum", "Chevaux"]), rng.randint(5, 10) * 10]
                           for _ in range(rng.randint(1, 3))]
                s.ai_target = ("port", (coastal[0].x, coastal[0].y))
                self.rival_units.append(s)
        # navires de guerre en temps de guerre (et quelques corsaires en temps de paix)
        warships = [s for s in ships if s.kind in ("corsaire", "fregate")]
        if coastal and len(warships) < (2 if war else 1) and rng.random() < (0.04 if war else 0.006):
            hs = self.nearest_highseas(coastal[0].x, coastal[0].y)
            if hs:
                s = Unit("fregate" if war and rng.random() < 0.5 else "corsaire", *hs)
                s.owner = k
                self.rival_units.append(s)
        for s in [u for u in self.rival_units if u.owner == k and u.is_ship]:
            s.moves = s.t["moves"] * MP
            if s.kind in ("corsaire", "fregate"):
                prey = [p for p in self.units if p.is_ship and not self.colony_at(p.x, p.y)
                        and getattr(p, "repair", 0) == 0 and max(abs(p.x - s.x), abs(p.y - s.y)) <= 10]
                if s.kind == "fregate" and not war:
                    prey = []
                if prey:
                    p = min(prey, key=lambda p: max(abs(p.x - s.x), abs(p.y - s.y)))
                    guard = 0
                    while s.moves > 0 and guard < 10 and s in self.rival_units:
                        guard += 1
                        if max(abs(p.x - s.x), abs(p.y - s.y)) <= 1:
                            text = self.naval_fight(s, p)
                            self.turn_events.append((f"{NATIONS_ALL[k]['people']} : {text}", (180, 30, 20), True))
                            break
                        if not self.ai_ship_step(s, p.x, p.y):
                            break
                elif rng.random() < 0.02:
                    self.rival_units.remove(s)       # retourne en Europe
                continue
            tgt = s.ai_target
            if not tgt:
                hs = self.nearest_highseas(s.x, s.y)
                s.ai_target = tgt = ("europe", hs) if hs else None
            if not tgt:
                continue
            kind, (tx, ty) = tgt
            guard = 0
            while s.moves > 0 and guard < 10 and (s.x, s.y) != (tx, ty):
                guard += 1
                if max(abs(tx - s.x), abs(ty - s.y)) <= 1 and kind == "port":
                    s.goods = []
                    s.ai_target = None
                    break
                if not self.ai_ship_step(s, tx, ty):
                    break
            if kind == "europe" and max(abs(tx - s.x), abs(ty - s.y)) <= 1:
                self.rival_units.remove(s)
                R["away"] = 8

    # =================================================== Indépendance
    def overall_sol(self):
        pop = sum(c.pop for c in self.colonies)
        if not pop:
            return 0
        rebels = sum(min(c.bells, c.pop * BELLS_PER_COLONIST) for c in self.colonies)
        return rebels * 100 // (pop * BELLS_PER_COLONIST)

    def ref_size(self):
        return sum(self.ref.values())

    def ref_turn(self):
        ev = self.turn_events
        rng = self.rng
        if self.indep is None:
            sol = self.overall_sol()
            if sol >= 25 and rng.random() < (0.02 + sol / 2000) * self.D["ref"]:
                kind = rng.choice(["regulier", "regulier", "cavalerie", "artillerie_royale"])
                self.ref[kind] += 1
                ev.append(("Inquiet de l'esprit rebelle des colons, le roi renforce son armée.", (150, 90, 30), False))
            return
        if self.indep != "guerre":
            return
        royal = [u for u in self.rival_units if u.owner == "roi"]
        cols = [c for c in self.rival_colonies if c.owner == "roi"]
        # débarquements
        self.ref_timer += 1
        if self.ref_size() > 0 and self.ref_timer >= 3 and self.colonies:
            self.ref_timer = 0
            coastal = [c for c in self.colonies if any(0 <= c.x + dx < MAP_W and 0 <= c.y + dy < MAP_H
                                                       and is_water(self.terrain[c.y + dy][c.x + dx])
                                                       for dx, dy in DIRS8)]
            target = max(coastal or self.colonies, key=lambda c: c.pop)
            spots = [(target.x + dx, target.y + dy) for dx, dy in DIRS8
                     if 0 <= target.x + dx < MAP_W and 0 <= target.y + dy < MAP_H
                     and self.is_land(target.x + dx, target.y + dy)
                     and not self.any_colony_at(target.x + dx, target.y + dy)
                     and (target.x + dx, target.y + dy) not in self.village_map
                     and not any(p.x == target.x + dx and p.y == target.y + dy for p in self.units)]
            if spots:
                landed = []
                for _ in range(min(4, self.ref_size())):
                    kind = rng.choice([k for k, n in self.ref.items() if n > 0])
                    self.ref[kind] -= 1
                    x, y = rng.choice(spots)
                    u = Unit(kind, x, y)
                    u.owner = "roi"
                    u.moves = 0
                    self.rival_units.append(u)
                    landed.append(u.name.lower())
                self.reveal(target.x, target.y, 2)
                ev.append((f"L'armée royale débarque près de {target.name} : {', '.join(landed)} !",
                           (180, 30, 20), True))
        for u in royal:
            if u in self.rival_units:
                u.moves = u.t["moves"] * MP
                self.ai_military(u, "roi", True, cols)
        # fin de la guerre ?
        royal = [u for u in self.rival_units if u.owner == "roi" and u.kind in MILITARY]
        if self.ref_size() == 0 and not royal:
            self.indep = "gagnée"
            for c in [c for c in self.rival_colonies if c.owner == "roi"]:
                self.rival_colonies.remove(c)
                c.owner = None
                self.colonies.append(c)
            self.rival_units = [u for u in self.rival_units if u.owner != "roi"]
            self.victory_dialog()
        elif not self.colonies:
            self.indep = "perdue"
            self.final_dialog = dict(title="La révolution est écrasée",
                               lines=self.wrap("text", "Les troupes royales ont repris toutes vos colonies. "
                                                       "Les chefs de la rébellion sont jugés pour trahison. "
                                                       "Le rêve d'indépendance s'éteint… pour cette fois.", 500)
                               + ["", f"Score : {self.score()}"],
                               buttons=[("Continuer à regarder", None), ("Quitter", self.quit)])

    def score(self):
        pop = sum(c.pop for c in self.colonies)
        return pop * 10 + len(self.colonies) * 50 + self.gold // 100 + sum(c.bells for c in self.colonies) // 50 \
            + (500 if self.indep == "gagnée" else 0) + max(0, 1800 - (1492 + self.turn)) * 2

    def victory_dialog(self):
        lines = self.wrap("text", f"{self.year_label()} : la dernière armée du roi capitule. Les colonies "
                                  "du Nouveau Monde sont désormais une nation libre et souveraine !", 500)
        lines += ["", f"Colonies : {len(self.colonies)}   ·   Habitants : {sum(c.pop for c in self.colonies)}",
                  f"Trésor : {self.gold} pièces d'or", "", f"Score final : {self.score()}"]
        self.final_dialog = dict(title="Vive l'indépendance !", lines=lines,
                           buttons=[("Continuer à jouer", None), ("Quitter", self.quit)])

    def declare_independence(self):
        sol = self.overall_sol()
        if self.indep is not None:
            return
        if sol < 50:
            self.dialog = dict(title="Trop tôt", lines=[f"Seuls {sol} % des colons soutiennent la rébellion.",
                                                        "Il en faut au moins 50 %. Produisez des cloches !"],
                               buttons=[("Bien", None)])
            return
        self.indep = "guerre"
        self.ref_timer = 2
        self.rivals["roi"] = dict(stance="guerre", met=True, tension=100.0, war_turns=0, names=0, imm=0,
                                  dead=False, art_price=0)
        lost = len(self.europe_ships) + len([v for v in self.voyages if v.dest == "europe" or v.passengers])
        self.europe_ships, self.docks = [], []
        self.voyages = [v for v in self.voyages if False]
        vets = 0
        for c in self.colonies:
            if c.sol() >= 50:
                for u in self.units:
                    if (u.x, u.y) == (c.x, c.y) and u.kind in ("soldat", "dragon") and u.skill != "veteran":
                        u.skill = "veteran"
                        vets += 1
        lines = self.wrap("text", f"{self.year_label()} : les représentants des colonies proclament leur "
                                  "indépendance ! Le roi ferme ses ports et envoie son armée mater la rébellion.", 500)
        lines += ["", f"Armée royale : {self.ref['regulier']} réguliers, {self.ref['cavalerie']} cavaliers, "
                      f"{self.ref['artillerie_royale']} canons."]
        if vets:
            lines.append(f"{vets} soldat(s) rejoignent l'armée continentale (vétérans).")
        if lost:
            lines.append(f"{lost} navire(s) bloqué(s) en Europe ou en mer sont confisqués.")
        lines += self.wrap("text", "Défendez vos colonies (palissades, soldats fortifiés) : vos troupes "
                                   "combattent mieux dans les colonies acquises à la cause et en forêt.", 500)
        self.dialog = dict(title="Déclaration d'indépendance", lines=lines, buttons=[("Aux armes !", None)])

    def confirm_independence(self):
        self.dialog = dict(title="Déclarer l'indépendance ?",
                           lines=self.wrap("text", "C'est la décision la plus grave de la partie : le commerce "
                                                   "avec l'Europe cessera et l'armée du roi débarquera. "
                                                   "Il faudra la vaincre entièrement pour gagner.", 500),
                           buttons=[("Proclamer l'indépendance", self.declare_independence), ("Pas encore", None)])

    # =================================================== Menus : titre et nouvelle partie
    def start_new_game(self, nation="france", map_kind="aleatoire", level=0, seed=None, start="historique"):
        set_player_nation(nation)
        self.nation, self.map_kind, self.level = nation, map_kind, level
        self.start_choice = start
        self.D = LEVELS[level]
        self.refresh_nation_art()
        self.colony_view, self.europe_view, self.dialog = None, False, None
        self.goto_mode, self.waiting = None, set()
        self.new_game(seed if seed is not None else random.randrange(1 << 30))
        self.mode = "game"

    def refresh_nation_art(self):
        self._scache = {}
        self._colony_art = {}
        self.colony_sprite = self.colony_art(None, 3, True)
        self.rival_colony_sprites = {k: self.colony_art(k, 3, False) for k in NATIONS_ALL}
        self.unit_sprites = {k: sprite_from(rows) for k, rows in UNIT_SPRITE_ROWS.items()}

    def toggle_style(self):
        self.apply_style("illustre" if STYLE == "pixel" else "pixel")
        cfg = read_config()
        cfg["style"] = STYLE
        write_config(cfg)

    def apply_style(self, style):
        """Change le style graphique, y compris en cours de partie."""
        center = None
        if getattr(self, "mode", "") == "game" and hasattr(self, "map_surf"):
            vw, vh = self.view_size()
            center = ((self.cam_x + vw / 2) / T, (self.cam_y + vh / 2) / T)
        set_style(style)
        self._scache, self._colony_art, self._card_cache, self._tcache = {}, {}, {}, {}
        self.__dict__.pop("_flags", None)
        self._title_art = None
        self._view_size = None
        self.make_static_art()
        self.refresh_nation_art()
        self.zoom = ZOOMS[self.zoom_i]
        if center is not None:
            self.build_map_surface()
            self.center_on(int(center[0]), int(center[1]))
            self.msg("Style graphique : " + ("pixel art." if STYLE == "pixel" else "illustré."), (40, 70, 140))

    def native_factor(self):
        return getattr(self, "D", LEVELS[0])["natives"] * (0.5 if getattr(self, "nation", "") == "france" else 1)

    def go_menu(self):
        self.mode = "title"
        self.dialog = None
        self.colony_view, self.europe_view = None, False

    def menu_event(self, ev):
        if ev.type == pygame.KEYDOWN:
            if ev.key == pygame.K_F11:
                self.toggle_fullscreen()
            elif ev.key == pygame.K_F10:
                self.toggle_style()
            elif self.mode == "title":
                if ev.key == pygame.K_n:
                    self.mode = "setup"
                elif ev.key == pygame.K_c and os.path.exists(SAVE_PATH):
                    self.menu_load()
                elif ev.key == pygame.K_ESCAPE:
                    self.running = False
            elif self.mode == "setup":
                if ev.key in (pygame.K_RETURN, pygame.K_KP_ENTER):
                    self.menu_start()
                elif ev.key == pygame.K_ESCAPE:
                    self.mode = "title"
                elif ev.key in (pygame.K_LEFT, pygame.K_RIGHT) and self.setup["map"] == "ameriques":
                    self.cycle_start(-1 if ev.key == pygame.K_LEFT else 1)
        elif ev.type == pygame.MOUSEBUTTONDOWN and ev.button == 1:
            for rect, cb in reversed(self.cv_buttons):
                if rect.collidepoint(ev.pos):
                    cb()
                    return

    def menu_load(self):
        if self.load():
            self.mode = "game"
        else:
            self.menu_msg = "Impossible de charger la sauvegarde."

    def game_seed(self):
        return self.pending_seed if self.pending_seed is not None else self.setup_seed

    def menu_start(self):
        st = self.setup
        self.start_new_game(st["nation"], st["map"], st["level"], self.game_seed(), st["start"])
        self.setup_seed = random.randrange(1 << 30)
        self._preview_key = None

    def cycle_start(self, step):
        keys = [r[0] for r in START_REGIONS]
        cur = self.setup["start"]
        i = keys.index(cur) if cur in keys else 0
        self.setup["start"] = keys[(i + step) % len(keys)]

    def pick_start(self, pos, rect):
        """Clic sur l'aperçu : le navire arrivera près de la côte la plus proche du point cliqué."""
        mx = (pos[0] - rect.x) / rect.width * MAP_W
        my = (pos[1] - rect.y) / rect.height * MAP_H
        lon, lat = xy_to_ll(int(mx), int(my))
        self.setup["start"] = ("custom", (round(lon, 1), round(lat, 1)))

    def start_label(self):
        cur = self.setup["start"]
        if isinstance(cur, tuple):
            lon, lat = cur[1]
            return f"Point choisi ({abs(lat):.0f}° {'N' if lat >= 0 else 'S'}, {abs(lon):.0f}° O)"
        for key, name, _ in START_REGIONS:
            if key == cur:
                return name
        return "Selon votre nation"

    def title_background(self):
        if getattr(self, "_title_art", None) is None:
            if STYLE == "pixel":
                set_style("illustre")
                art = make_title_art(SCREEN_W, SCREEN_H)
                set_style("pixel")
                small = quantize(pygame.transform.smoothscale(art, (SCREEN_W // 4, SCREEN_H // 4)))
                self._title_art = pygame.transform.scale(small, (SCREEN_W, SCREEN_H))
            else:
                self._title_art = make_title_art(SCREEN_W, SCREEN_H)
            dim = self._title_art.copy()
            veil = pygame.Surface((SCREEN_W, SCREEN_H), pygame.SRCALPHA)
            veil.fill((10, 12, 20, 170))
            dim.blit(veil, (0, 0))
            self._title_dim = dim
        return self._title_art

    def big_text(self, font, text, col, center, shadow=True):
        surf = self.text(font, text, col)
        r = surf.get_rect(center=center)
        if shadow:
            sh = self.text(font, text, (0, 0, 0))
            for dx, dy in ((3, 3), (2, 2), (-1, -1), (1, -1), (-1, 1)):
                self.screen.blit(sh, r.move(dx, dy))
        self.screen.blit(surf, r)

    def draw_title(self):
        self.cv_buttons = []
        self.screen.blit(self.title_background(), (0, 0))
        self.big_text("huge", "NOUVEAU MONDE", (246, 214, 130), (SCREEN_W // 2, 96))
        self.big_text("italic", "1492 — Explorez, colonisez, commercez… et gagnez votre indépendance",
                      (236, 226, 204), (SCREEN_W // 2, 160))
        self.menu_button(pygame.Rect(30, SCREEN_H - 84, 330, 50),
                         "Graphismes : " + ("Pixel art" if STYLE == "pixel" else "Illustré"), self.toggle_style)
        has_save = os.path.exists(SAVE_PATH)
        items = [("Nouvelle partie", lambda: setattr(self, "mode", "setup"), True),
                 ("Charger la partie", self.menu_load, has_save),
                 ("Quitter", self.quit, True)]
        for i, (label, cb, ok) in enumerate(items):
            r = pygame.Rect(0, 0, 340, 52)
            r.center = (SCREEN_W - 290, 560 + i * 66)
            self.menu_button(r, label, cb, ok)
        msg = getattr(self, "menu_msg", None)
        if msg:
            self.big_text("text", msg, (255, 170, 150), (SCREEN_W // 2, 520))
        self.blit_text("small", "N : nouvelle partie  ·  C : charger  ·  F10 : style graphique  ·  Échap : quitter",
                       (220, 210, 190), (SCREEN_W // 2, SCREEN_H - 30), shadow=(0, 0, 0), center=True)

    def menu_button(self, r, label, cb, enabled=True, primary=False):
        hover = enabled and r.collidepoint(mouse_pos())
        sh = pygame.Surface((r.width + 8, r.height + 8), pygame.SRCALPHA)
        pygame.draw.rect(sh, (0, 0, 0, 110), sh.get_rect(), border_radius=14)
        self.screen.blit(sh, (r.x - 2, r.y + 4))
        if not enabled:
            bg, fg, edge = (70, 66, 62), (150, 144, 136), (110, 100, 90)
        elif primary:
            bg, fg, edge = ((176, 76, 46) if hover else (148, 60, 36)), (255, 244, 224), (240, 200, 130)
        else:
            bg, fg, edge = ((58, 64, 84) if hover else (36, 40, 54)), (246, 232, 204), (200, 162, 84)
        rad = 0 if STYLE == "pixel" else 12
        pygame.draw.rect(self.screen, bg, r, border_radius=rad)
        pygame.draw.rect(self.screen, edge, r, 2, border_radius=rad)
        if STYLE == "pixel":
            pygame.draw.rect(self.screen, shade(bg, 1.3), (r.x + 2, r.y + 2, r.width - 4, 2))
            pygame.draw.rect(self.screen, shade(bg, 0.6), (r.x + 2, r.bottom - 4, r.width - 4, 2))
        s = self.text("big", label, fg)
        self.screen.blit(s, s.get_rect(center=r.center))
        if enabled:
            self.cv_buttons.append((r, cb))

    def choice_card(self, r, selected, cb):
        hover = r.collidepoint(mouse_pos())
        self.parchment(r)
        if selected:
            pygame.draw.rect(self.screen, (176, 76, 46), r.inflate(6, 6), 3, border_radius=12)
        elif hover:
            pygame.draw.rect(self.screen, (220, 190, 130), r.inflate(4, 4), 2, border_radius=12)
        self.cv_buttons.append((r, cb))

    def reroll_world(self):
        self.pending_seed = None
        self.setup_seed = random.randrange(1 << 30)

    def set_setup(self, key, value):
        self.setup[key] = value

    def map_preview(self):
        st = self.setup
        seed = self.game_seed()
        key = (st["map"], st["nation"], seed, str(st["start"]))
        if getattr(self, "_preview_key", None) != key:
            if st["map"] == "ameriques":
                w = generate_americas(seed, st["nation"], start_target(st["start"], st["nation"], seed))
            else:
                w = generate_world(seed)
            self._preview = preview_surface(w, 4)
            self._preview_start = w["start"]
            self._preview_key = key
        return self._preview

    def draw_setup(self):
        self.cv_buttons = []
        self.title_background()
        self.screen.blit(self._title_dim, (0, 0))
        st = self.setup
        dark, mid = (60, 38, 20), (110, 70, 30)
        self.big_text("title2", "Nouvelle partie", (246, 214, 130), (SCREEN_W // 2, 44))
        # --- nations
        x0 = 30
        self.blit_text("big", "Votre nation", (240, 226, 196), (x0, 84), shadow=(0, 0, 0))
        for i, k in enumerate(["france", "angleterre", "espagne", "hollande"]):
            n = ALL_NATIONS[k]
            r = pygame.Rect(x0, 124 + i * 140, 390, 128)
            self.choice_card(r, st["nation"] == k, (lambda kk=k: self.set_setup("nation", kk)))
            self.screen.blit(self.flag_art(k), (r.x + 14, r.y + 16))
            self.blit_text("title", n["name"], dark, (r.x + 118, r.y + 12))
            self.blit_text("small", f"Port d'attache : {PORTS[k]}", mid, (r.x + 118, r.y + 42))
            for j, line in enumerate(self.wrap("small", NATION_BONUS[k], 250)[:3]):
                self.blit_text("small", line, dark, (r.x + 118, r.y + 64 + j * 17))
        # --- carte
        x1 = 450
        self.blit_text("big", "Le monde", (240, 226, 196), (x1, 84), shadow=(0, 0, 0))
        maps = [("ameriques", "Les Amériques", "La vraie géographie : Rocheuses, Andes, Caraïbes, Amazonie…"),
                ("aleatoire", "Nouveau monde inconnu", "Un continent généré au hasard, différent à chaque partie.")]
        for i, (k, name, desc) in enumerate(maps):
            r = pygame.Rect(x1, 124 + i * 92, 380, 80)
            self.choice_card(r, st["map"] == k, (lambda kk=k: self.set_setup("map", kk)))
            self.blit_text("title", name, dark, (r.x + 14, r.y + 10))
            for j, line in enumerate(self.wrap("small", desc, 350)[:2]):
                self.blit_text("small", line, mid, (r.x + 14, r.y + 40 + j * 17))
        prev = self.map_preview()
        pr = pygame.Rect(x1, 316, 380, 285)
        self.parchment(pr)
        img = pygame.transform.smoothscale(prev, (pr.width - 20, pr.height - 20))
        self.screen.blit(img, (pr.x + 10, pr.y + 10))
        sx, sy = self._preview_start
        px = pr.x + 10 + (sx + 0.5) * (pr.width - 20) / MAP_W
        py = pr.y + 10 + (sy + 0.5) * (pr.height - 20) / MAP_H
        pulse = 5 + 3 * math.sin(pygame.time.get_ticks() / 200)
        pygame.draw.circle(self.screen, (255, 240, 200), (int(px), int(py)), int(pulse) + 3, 2)
        pygame.draw.circle(self.screen, ALL_NATIONS[st["nation"]]["col"], (int(px), int(py)), 5)
        if st["map"] == "ameriques":
            img_rect = pygame.Rect(pr.x + 10, pr.y + 10, pr.width - 20, pr.height - 20)
            self.cv_buttons.append((img_rect, lambda r=img_rect: self.pick_start(mouse_pos(), r)))
            self.blit_text("small", "Lieu d'arrivée — ou cliquez sur la carte :", (240, 226, 196),
                           (x1, pr.bottom + 8), shadow=(0, 0, 0))
            sel = pygame.Rect(x1, pr.bottom + 30, 380, 40)
            self.parchment(sel)
            self.blit_text("big", self.start_label(), (60, 38, 20), (sel.centerx, sel.y + 8), center=True)
            for d, rr in ((-1, pygame.Rect(sel.x + 4, sel.y + 4, 40, 32)),
                          (1, pygame.Rect(sel.right - 44, sel.y + 4, 40, 32))):
                self.button(rr, "◀" if d < 0 else "▶", (lambda dd=d: self.cycle_start(dd)), True, "big")
        else:
            self.blit_text("small", "Point d'arrivée de votre navire", (240, 226, 196), (x1, pr.bottom + 8),
                           shadow=(0, 0, 0))
            self.button(pygame.Rect(x1, pr.bottom + 30, 380, 36), "Autre continent au hasard",
                        self.reroll_world, True, "head")
        # --- niveaux
        x2 = 860
        self.blit_text("big", "Niveau", (240, 226, 196), (x2, 84), shadow=(0, 0, 0))
        for i, lv in enumerate(LEVELS):
            r = pygame.Rect(x2, 124 + i * 96, 390, 86)
            self.choice_card(r, st["level"] == i, (lambda ii=i: self.set_setup("level", ii)))
            self.blit_text("title", lv["name"], dark, (r.x + 14, r.y + 8))
            for s in range(5):
                c = (196, 150, 50) if s <= i else (210, 196, 166)
                pygame.draw.circle(self.screen, c, (r.right - 90 + s * 16, r.y + 22), 6)
            text = f"{lv['desc']} Or de départ : {lv['gold']}."
            for j, line in enumerate(self.wrap("small", text, 360)[:3]):
                self.blit_text("small", line, mid, (r.x + 14, r.y + 38 + j * 15))
        # --- boutons
        self.menu_button(pygame.Rect(30, SCREEN_H - 84, 200, 54), "Retour", lambda: setattr(self, "mode", "title"))
        self.menu_button(pygame.Rect(SCREEN_W - 420, SCREEN_H - 84, 390, 54), "Commencer l'aventure",
                         self.menu_start, True, primary=True)

    def flag_art(self, k):
        cache = self.__dict__.setdefault("_flags", {})
        if k not in cache:
            cache[k] = make_flag(k, 88, 60)
        return cache[k]

    # =================================================== Pères fondateurs
    def has(self, father):
        return father in getattr(self, "fathers", ())

    def father_cost(self):
        return 40 + 60 * len(self.fathers)

    def father_candidates(self):
        cands = []
        for cat in FATHER_CATS:
            opts = [k for k, f in FATHERS.items() if f["cat"] == cat and k not in self.fathers]
            if opts:
                cands.append(self.rng.choice(opts))
        return cands

    def ask_father(self):
        cands = self.father_candidates()
        if not cands:
            self.father_choice = "aucun"
            return
        buttons = [(f"{FATHERS[k]['name']} ({FATHERS[k]['cat']})", (lambda kk=k: self.choose_father(kk)))
                   for k in cands]
        lines = self.wrap("text", "Le Congrès continental cherche un nouveau père fondateur. Les cloches de vos "
                                  "colonies le convaincront de rejoindre la cause.", 520)
        for k in cands:
            lines += self.wrap("small", f"• {FATHERS[k]['name']} : {FATHERS[k]['desc']}", 520)
        self.dialog = dict(title="Congrès continental", lines=lines, buttons=buttons)

    def choose_father(self, k):
        self.father_choice = k
        self.msg(f"Le Congrès courtise {FATHERS[k]['name']} ({self.father_bells}/{self.father_cost()} cloches).",
                 (40, 70, 140))

    def fathers_turn(self, bells):
        self.father_bells += bells
        k = self.father_choice
        if k and k != "aucun" and self.father_bells >= self.father_cost():
            self.father_bells -= self.father_cost()
            self.fathers.add(k)
            self.father_choice = None
            self.apply_father(k)
            self.turn_events.append((f"{FATHERS[k]['name']} rejoint le Congrès continental ! "
                                     f"{FATHERS[k]['desc']}", (40, 70, 140), True))
        if self.has("lasalle"):
            for c in self.colonies:
                if c.pop >= 3:
                    c.built.add("palissade")

    def apply_father(self, k):
        if k == "fugger":
            for g, m in self.market.items():
                m[0], m[3] = MARKET_BASE[g][0], 0
        elif k == "bolivar":
            for c in self.colonies:
                c.bells += c.pop * BELLS_PER_COLONIST // 5
        elif k == "pocahontas":
            for v in self.villages:
                v.alarm = 0
        elif k == "jones":
            coastal = [c for c in self.colonies if any(0 <= c.x + dx < MAP_W and 0 <= c.y + dy < MAP_H
                                                       and is_water(self.terrain[c.y + dy][c.x + dx])
                                                       for dx, dy in DIRS8)]
            if coastal:
                self.units.append(Unit("fregate", coastal[0].x, coastal[0].y))
            elif self.indep is None:
                self.europe_ships.append(Unit("fregate", 0, 0))
        elif k == "coronado":
            for c in self.rival_colonies:
                self.reveal(c.x, c.y, 2)

    def sail_turns(self):
        return SAIL_TURNS - (1 if self.has("magellan") else 0)

    # =================================================== École
    def school_turn(self, c):
        teachers = c.in_building("ecole")
        for t in teachers:
            if not t.skill or t.skill in ("serviteur", "criminel", "converti"):
                continue
            t.teach = getattr(t, "teach", 0) + 1
            if t.teach < TEACH_TURNS:
                continue
            students = [w for w in c.workers if w not in teachers and w.skill in (None, "serviteur", "criminel")]
            if not students:
                t.teach = TEACH_TURNS
                continue
            t.teach = 0
            s = min(students, key=lambda w: {None: 0, "serviteur": 1, "criminel": 2}[w.skill])
            old = s.name
            s.skill = t.skill if s.skill is None else (None if s.skill == "serviteur" else "serviteur")
            self.turn_events.append((f"École de {c.name} : {old.lower()} devient {s.name.lower()}.",
                                     (30, 100, 30), True))

    # =================================================== Routes commerciales
    def route_menu(self, u):
        if not u.t.get("capacity"):
            self.msg("Seuls les navires et les chariots suivent des routes commerciales.", (150, 40, 30))
            return
        if u.route:
            r = u.route
            b = "l'Europe" if r["b"] == "europe" else self.route_name(r["b"])
            self.dialog = dict(title="Route commerciale",
                               lines=[f"{self.route_name(r['a'])} → {b}",
                                      f"Marchandises : {', '.join(g.lower() for g in r['goods']) or 'aucune'}"],
                               buttons=[("Nouvelle route", lambda: self.route_pick_a(u)),
                                        ("Arrêter la route", lambda: self.stop_route(u)), ("Fermer", None)])
            return
        self.route_pick_a(u)

    def route_name(self, pos):
        c = self.colony_at(*pos)
        return c.name if c else "(colonie perdue)"

    def route_colonies(self, u):
        res = []
        for c in self.colonies:
            if (c.x, c.y) == (u.x, u.y) or self.find_path(u, c.x, c.y):
                res.append(c)
        return res[:9]

    def route_pick_a(self, u):
        cols = self.route_colonies(u)
        if not cols:
            self.msg("Aucune colonie accessible pour une route.", (150, 40, 30))
            return
        self.dialog = dict(title="Route : point de chargement",
                           lines=["Dans quelle colonie charger les marchandises ?"],
                           buttons=[(c.name, (lambda cc=c: self.route_pick_b(u, cc))) for c in cols]
                           + [("Annuler", None)])

    def route_pick_b(self, u, a):
        cols = [c for c in self.route_colonies(u) if c is not a]
        buttons = [(c.name, (lambda cc=c: self.route_pick_goods(u, a, (cc.x, cc.y), set()))) for c in cols]
        if u.is_ship and self.indep is None:
            buttons.append((f"Europe — vendre à {EUROPE_PORT}", lambda: self.route_pick_goods(u, a, "europe", set())))
        self.dialog = dict(title="Route : destination", lines=[f"Chargement à {a.name}. Où livrer ?"],
                           buttons=buttons + [("Annuler", None)])

    def route_pick_goods(self, u, a, b, chosen):
        def toggle(g):
            ch = set(chosen)
            ch.symmetric_difference_update({g})
            self.route_pick_goods(u, a, b, ch)
        buttons = [(("✓ " if g in chosen else "") + g, (lambda gg=g: toggle(gg))) for g in GOODS]
        buttons.append(("Valider la route", lambda: self.set_route(u, a, b, [g for g in GOODS if g in chosen])))
        buttons.append(("Annuler", None))
        self.dialog = dict(title="Route : marchandises",
                           lines=["Cochez les marchandises à transporter."], buttons=buttons, cols=3)

    def set_route(self, u, a, b, goods):
        if not goods:
            self.msg("Choisissez au moins une marchandise.", (150, 40, 30))
            self.route_pick_goods(u, a, b, set())
            return
        u.route = dict(a=(a.x, a.y), b=b, goods=goods, leg="a")
        u.state, u.goto = "", None
        dest = "l'Europe" if b == "europe" else self.route_name(b)
        self.msg(f"Route commerciale : {a.name} → {dest} ({', '.join(g.lower() for g in goods)}).", (40, 70, 140))
        self.route_step(u)
        self.run_goto(u)
        if self.selected is u:
            self.select_next()

    def stop_route(self, u):
        u.route, u.goto = None, None
        self.msg(f"{u.name} quitte sa route commerciale.")

    def route_step(self, u):
        r = u.route
        if not r or u not in self.units or u.carrier:
            return
        for _ in range(2):
            tgt = r["a"] if r["leg"] == "a" else r["b"]
            if tgt == "europe":
                if not u.goto:
                    self.goto_europe(u)
                return
            c = self.colony_at(*tgt)
            if c is None:
                self.turn_events.append((f"{u.name} : une colonie de sa route est perdue, route annulée.",
                                         (170, 80, 20), False))
                u.route, u.goto = None, None
                return
            if (u.x, u.y) != tgt:
                if not u.goto:
                    u.goto = tgt
                return
            if r["leg"] == "a":
                for g in r["goods"]:
                    n = min(HOLD, c.stock[g])
                    while n > 0:
                        k = self.load_hold(u, g, n)
                        if k <= 0:
                            break
                        c.stock[g] -= k
                        n = min(HOLD, c.stock[g])
                r["leg"] = "b"
            else:
                for g, n in u.goods:
                    c.stock[g] += n
                u.goods = []
                r["leg"] = "a"
            u.goto = None

    def europe_route_arrival(self, ship):
        """Un navire en route commerciale vend tout en Europe et repart aussitôt."""
        while ship.goods:
            self.eu_sell(ship, 0)
        ship.route["leg"] = "a"
        self.sail_to_america(ship)

    # =================================================== Europe : logique
    def random_immigrant(self):
        w = IMMIGRANT_WEIGHTS
        if getattr(self, "fathers", None) and "brewster" in self.fathers:
            w = [(k, n) for k, n in w if k not in ("serviteur", "criminel")]
        keys, weights = zip(*w)
        return random.choices(keys, weights)[0]

    def buy_price(self, g):
        sell, spread, _, _ = self.market[g]
        return sell + spread

    def sell_price(self, g):
        return self.market[g][0]

    def market_move(self, g, qty):
        """qty > 0 : vente par le joueur (le prix baisse) ; qty < 0 : achat (il monte)."""
        m = self.market[g]
        base = MARKET_BASE[g][0]
        m[3] += qty
        vol = m[2] * (2 if self.nation == "hollande" else 1)
        while m[3] >= vol:
            m[3] -= vol
            if m[0] > 1:
                m[0] -= 1
                self.msg(f"Le prix {('du ' if g[0] not in 'AEIOU' else 'de l’')}{g.lower()} baisse en Europe "
                         f"({m[0]}).", (150, 90, 30))
        while m[3] <= -m[2]:
            m[3] += m[2]
            if m[0] < base * 3 + 4:
                m[0] += 1
                self.msg(f"Le prix {('du ' if g[0] not in 'AEIOU' else 'de l’')}{g.lower()} monte en Europe "
                         f"({m[0]}).", (150, 90, 30))

    def recruit_price(self):
        base = int((200 + 40 * self.immigrants) * self.D["cross"] * (0.8 if self.nation == "angleterre" else 1))
        return max(80, base - base * self.crosses // (2 * self.cross_need))

    def sail_to_europe(self, ship):
        if ship.carrier or not ship.is_ship or ship not in self.units or self.europe_closed():
            return
        ship.passengers = [u for u in self.units if u.carrier is ship]
        for u in ship.passengers:
            self.units.remove(u)
            u.goto, u.work = None, None
        self.units.remove(ship)
        ship.home = (ship.x, ship.y)
        ship.dest, ship.eta, ship.goto = "europe", self.sail_turns(), None
        self.voyages.append(ship)
        self.msg(f"{ship.name} fait voile vers l'Europe ({self.sail_turns()} tours).", (40, 70, 140))
        if self.selected is ship or (self.selected and self.selected.carrier is ship):
            self.selected = None
            self.select_next()

    def ask_sail(self, ship):
        if self.indep is not None:
            return
        self.dialog = dict(title="Haute mer",
                           lines=[f"{ship.name} a atteint la haute mer.",
                                  f"Faire voile vers {EUROPE_PORT} ? (traversée : {self.sail_turns()} tours)"],
                           buttons=[("Cap sur l'Europe", lambda: self.sail_to_europe(ship)),
                                    ("Rester ici", None)])
        self.msg("En haute mer, la touche V permet de partir pour l'Europe à tout moment.")

    def sail_to_america(self, ship):
        if ship not in self.europe_ships:
            return
        self.europe_ships.remove(ship)
        ship.dest, ship.eta = "amerique", self.sail_turns()
        self.voyages.append(ship)
        if self.eu_ship is ship:
            self.eu_ship = None
        self.msg(f"{ship.name} quitte {EUROPE_PORT} pour le Nouveau Monde.", (40, 70, 140))

    def arrival_tile(self, ship):
        """Case de retour : celle du départ, sinon une case de haute mer à l'est."""
        if ship.home and is_water(self.terrain[ship.home[1]][ship.home[0]]):
            return ship.home
        for x in range(MAP_W - 1, 0, -1):
            for y in (MAP_H // 2, MAP_H // 2 - 5, MAP_H // 2 + 5):
                if self.terrain[y][x] == HIGHSEAS:
                    return (x, y)
        return (MAP_W - 1, MAP_H // 2)

    def voyages_turn(self):
        ev = self.turn_events
        for ship in list(self.voyages):
            ship.eta -= 1
            if ship.eta > 0:
                continue
            self.voyages.remove(ship)
            if ship.dest == "europe":
                self.europe_ships.append(ship)
                if ship.route:
                    ship.dest = None
                    self.europe_route_arrival(ship)
                    ev.append((f"{ship.name} (route commerciale) a vendu sa cargaison à {EUROPE_PORT}.",
                               (40, 70, 140), False))
                    continue
                ev.append((f"{ship.name} est arrivé à {EUROPE_PORT}.", (40, 70, 140), True, "europe"))
            else:
                x, y = self.arrival_tile(ship)
                ship.x, ship.y = x, y
                ship.moves = ship.t["moves"] * MP
                ship.sail_asked = True            # pas de question en arrivant d'Europe
                self.units.append(ship)
                for u in ship.passengers:
                    u.x, u.y, u.carrier, u.state, u.moves = x, y, ship, "S", 0
                    self.units.append(u)
                ship.passengers = []
                self.reveal(x, y, ship.t["sight"])
                ev.append((f"{ship.name} est de retour dans le Nouveau Monde.", (40, 70, 140), True))
            ship.dest = None

    def immigration_turn(self):
        if self.indep is not None:
            return
        if self.crosses >= self.cross_need:
            self.crosses -= self.cross_need
            skill = self.pool.pop(random.randrange(3))
            self.pool.append(self.random_immigrant())
            self.add_immigrant(skill)
            self.cross_need += 5 if self.nation == "angleterre" else 8
            u = self.docks[-1]
            self.turn_events.append((f"Attirés par la liberté religieuse, un nouvel immigrant ({u.name.lower()}) "
                                     f"attend sur les quais de {EUROPE_PORT}.", (40, 70, 140), True, "europe"))

    def add_immigrant(self, skill):
        u = Unit("colon", 0, 0)
        u.skill = skill or None
        self.docks.append(u)
        self.immigrants += 1
        return u

    def recruit(self, i):
        price = self.recruit_price()
        if self.gold < price:
            self.msg("Pas assez d'or pour recruter.", (150, 40, 30))
            return
        self.gold -= price
        skill = self.pool.pop(i)
        self.pool.append(self.random_immigrant())
        u = self.add_immigrant(skill)
        self.cross_need += 4
        self.msg(f"Recrutement : {u.name} ({price} pièces d'or).", (40, 70, 140))

    def train(self, skill, price):
        if self.gold < price:
            self.msg("Pas assez d'or.", (150, 40, 30))
            return
        self.gold -= price
        u = Unit("soldat" if skill == "veteran" else "colon", 0, 0)
        u.skill = skill
        self.docks.append(u)
        self.msg(f"Formation : {u.name} vous attend sur les quais ({price} pièces d'or).", (40, 70, 140))

    def buy_artillery(self):
        if self.gold < self.art_price:
            return
        self.gold -= self.art_price
        self.docks.append(Unit("artillerie", 0, 0))
        self.msg(f"Artillerie achetée ({self.art_price} pièces d'or).", (40, 70, 140))
        self.art_price += 100

    def buy_ship(self, kind, price):
        if self.gold < price:
            self.msg("Pas assez d'or pour ce navire.", (150, 40, 30))
            return
        self.gold -= price
        ship = Unit(kind, 0, 0)
        self.europe_ships.append(ship)
        self.eu_ship = ship
        self.msg(f"Vous achetez : {ship.name} ({price} pièces d'or).", (40, 70, 140))

    def load_hold(self, ship, g, n):
        """Ajoute n unités d'un bien dans les cales ; renvoie la quantité réellement chargée."""
        loaded = 0
        for h in ship.goods:
            if h[0] == g and h[1] < HOLD and n > 0:
                k = min(n, HOLD - h[1])
                h[1] += k
                n -= k
                loaded += k
        while n > 0 and self.free_holds(ship) > 0:
            k = min(n, HOLD)
            ship.goods.append([g, k])
            n -= k
            loaded += k
        return loaded

    def eu_buy(self, ship, g):
        price = self.buy_price(g)
        space = sum(HOLD - h[1] for h in ship.goods if h[0] == g) + HOLD * self.free_holds(ship)
        n = min(HOLD, space, self.gold // price)
        if n <= 0:
            self.msg("Pas assez d'or ou plus de place dans les cales.", (150, 40, 30))
            return
        n = self.load_hold(ship, g, n)
        self.gold -= n * price
        self.market_move(g, -n)
        self.msg(f"Achat de {n} {g.lower()} pour {n * price} pièces d'or.", (40, 70, 140))

    def eu_sell(self, ship, i):
        g, n = ship.goods.pop(i)
        gross = n * self.sell_price(g)
        net = gross - gross * self.tax // 100
        self.gold += net
        self.market_move(g, n)
        self.msg(f"Vente de {n} {g.lower()} : {net} pièces d'or"
                 + (f" (impôt {self.tax} %)." if self.tax else "."), (40, 70, 140))
        if gross >= 300 and self.tax < 70 and random.random() < 0.08 * self.D["tax"]:
            self.raise_taxes()

    def raise_taxes(self):
        old = self.tax
        self.tax = min(70, self.tax + random.randint(2, 5))
        self.dialog = dict(title="Le roi augmente les impôts",
                           lines=self.wrap("text", f"Pour financer ses guerres en Europe, Sa Majesté porte "
                                                   f"l'impôt sur le commerce de {old} % à {self.tax} %.", 500),
                           buttons=[("Nous paierons", None)])

    def eu_equip(self, u, what):
        if what == "missionnaire":
            u.kind = "missionnaire"
            self.msg("L'Église bénit votre nouveau missionnaire.", (40, 70, 140))
            return
        if u.kind == "missionnaire" and what == "colon":
            u.kind = "colon"
            return
        if what == "dragon" and u.kind == "soldat":
            cost = EQUIP * self.buy_price("Chevaux")
            if self.gold >= cost:
                self.gold -= cost
                self.market_move("Chevaux", -EQUIP)
                u.kind = "dragon"
            return
        if what == "colon" and u.kind == "dragon":
            gain = 2 * EQUIP * 1
            for g in ("Chevaux", "Mousquets"):
                v = EQUIP * self.sell_price(g)
                self.gold += v - v * self.tax // 100
                self.market_move(g, EQUIP)
            u.kind = "colon"
            return
        if what in ("soldat", "pionnier", "eclaireur"):
            g = {"soldat": "Mousquets", "pionnier": "Outils", "eclaireur": "Chevaux"}[what]
            qty = PIONEER_TOOLS if what == "pionnier" else EQUIP
            cost = qty * self.buy_price(g)
            if self.gold < cost:
                self.msg("Pas assez d'or.", (150, 40, 30))
                return
            self.gold -= cost
            self.market_move(g, -qty)
            u.kind = what
            if what == "pionnier":
                u.tools = qty
            self.msg(f"{u.name} équipé pour {cost} pièces d'or.", (40, 70, 140))
        elif what == "colon":
            g = {"soldat": "Mousquets", "pionnier": "Outils", "eclaireur": "Chevaux"}[u.kind]
            n = u.tools if u.kind == "pionnier" else EQUIP
            gain = n * self.sell_price(g)
            gain -= gain * self.tax // 100
            self.gold += gain
            self.market_move(g, n)
            u.kind, u.tools = "colon", 0
            self.msg(f"Équipement revendu : {gain} pièces d'or.", (40, 70, 140))

    def europe_closed(self):
        if self.indep is not None:
            self.dialog = dict(title="Ports fermés", lines=["Depuis la déclaration d'indépendance, les ports",
                                                            "du royaume vous sont fermés."],
                               buttons=[("Bien", None)])
            return True
        return False

    def open_europe(self):
        if self.europe_closed():
            return
        self.europe_view = True
        self.colony_view = None
        self.cv_drag = None
        self.cv_drags, self.cv_drops, self.cv_buttons = [], [], []
        if self.eu_ship not in self.europe_ships:
            self.eu_ship = self.europe_ships[0] if self.europe_ships else None

    # =================================================== Europe : écran
    def draw_hold_cell(self, r, item, faded=False):
        scr = self.screen
        pygame.draw.rect(scr, (200, 180, 136) if not faded else (214, 196, 156), r, border_radius=4)
        pygame.draw.rect(scr, (160, 124, 76), r, 1, border_radius=4)
        if item is None:
            self.blit_text("small", "vide", (150, 120, 80), (r.centerx, r.centery - 8), center=True)
        elif isinstance(item, Unit):
            spr = self.worker_sprite(item.kind, 2, item.skill)
            scr.blit(spr, spr.get_rect(center=(r.centerx, r.centery - 4)))
        else:
            g, n = item
            scr.blit(self.icons2[g], (r.centerx - 16, r.y + 4))
            self.blit_text("small", str(n), (60, 38, 20), (r.centerx, r.bottom - 17), center=True)

    def ship_holds(self, ship):
        items = list(self.cargo(ship)) + [h for h in ship.goods]
        return items + [None] * (ship.t["capacity"] - len(items))

    def draw_europe_screen(self):
        scr = self.screen
        self.cv_drags, self.cv_drops, self.cv_buttons = [], [], []
        dark, mid, warn, good = (60, 38, 20), (110, 70, 30), (170, 40, 30), (30, 110, 40)
        scr.blit(self.wood_full, (0, 0))
        dragging = self.cv_drag["obj"] if self.cv_drag and self.cv_drag["moved"] else None
        # en-tête
        pygame.draw.rect(scr, (40, 26, 14), (0, 0, SCREEN_W, 46))
        pygame.draw.line(scr, (190, 150, 80), (0, 45), (SCREEN_W, 45), 2)
        x = 16 + self.blit_text("title", f"Europe — port de {EUROPE_PORT}", (240, 214, 150), (16, 9),
                                shadow=(0, 0, 0))
        self.blit_text("text", f"{self.year_label()}  ·  Trésor : {self.gold} pièces d'or  ·  "
                               f"Impôt : {self.tax} %", (230, 214, 180), (x + 20, 15), shadow=(0, 0, 0))
        self.button(pygame.Rect(SCREEN_W - 196, 7, 184, 32), "Retour au Nouveau Monde",
                    lambda: setattr(self, "europe_view", False), True, "small")

        # quais
        r = pygame.Rect(12, 54, 620, 170)
        self.parchment(r)
        self.blit_text("head", "Sur les quais", dark, (r.x + 10, r.y + 6))
        self.blit_text("small", "Glissez une personne sur un navire pour l'embarquer.", mid, (r.x + 150, r.y + 9))
        for i, u in enumerate(self.docks[:7]):
            cr = pygame.Rect(r.x + 10 + i * 86, r.y + 32, 80, 84)
            sel = u is self.eu_unit
            pygame.draw.rect(scr, (236, 216, 150) if sel else (206, 186, 142), cr, border_radius=4)
            pygame.draw.rect(scr, (120, 80, 30) if sel else (160, 124, 76), cr, 2 if sel else 1, border_radius=4)
            if u is not dragging:
                spr = self.worker_sprite(u.kind, 2, u.skill)
                scr.blit(spr, spr.get_rect(center=(cr.centerx, cr.y + 22)))
            for j, line in enumerate(self.wrap("small", short_label(u), 76)[:2]):
                self.blit_text("small", line, dark, (cr.centerx, cr.y + 44 + j * 15), center=True)
            self.cv_drags.append((cr, "dock", u))
        if len(self.docks) > 7:
            self.button(pygame.Rect(r.right - 108, r.y + 4, 98, 22), f"+{len(self.docks) - 7} autres ›",
                        lambda: self.docks.append(self.docks.pop(0)), True, "small")
        if not self.docks:
            self.blit_text("small", "Personne n'attend. Recrutez ou formez des colons, ou accumulez des croix.",
                           mid, (r.x + 10, r.y + 60))
        self.cv_drops.append((r, "docks", None))
        u = self.eu_unit if self.eu_unit in self.docks else None
        if u:
            bx, by = r.x + 10, r.bottom - 36
            if u.kind == "colon":
                opts = []
                for what, g in (("soldat", "Mousquets"), ("pionnier", "Outils"), ("eclaireur", "Chevaux")):
                    cost = (PIONEER_TOOLS if what == "pionnier" else EQUIP) * self.buy_price(g)
                    opts.append((f"{UNIT_TYPES[what]['name']} ({cost} or)", what, self.gold >= cost))
                opts.append(("Missionnaire (béni)", "missionnaire", True))
                for i, (label, what, ok) in enumerate(opts):
                    self.button(pygame.Rect(bx + i * 150, by, 144, 28), label,
                                (lambda w=what: self.eu_equip(u, w)), ok, "small")
            elif u.kind in ("artillerie", "artillerie_ab"):
                pass
            else:
                self.button(pygame.Rect(bx, by, 290, 28),
                            "Redevenir colon" if u.kind == "missionnaire" else "Revendre l'équipement",
                            lambda: self.eu_equip(u, "colon"), True, "small")
                if u.kind == "soldat":
                    cost = EQUIP * self.buy_price("Chevaux")
                    self.button(pygame.Rect(bx + 300, by, 290, 28), f"Dragon : 50 chevaux ({cost} or)",
                                lambda: self.eu_equip(u, "dragon"), self.gold >= cost, "small")

        # recrutement
        r = pygame.Rect(640, 54, 628, 170)
        self.parchment(r)
        self.blit_text("head", "Recrutement", dark, (r.x + 10, r.y + 6))
        price = self.recruit_price()
        self.blit_text("small", f"Croix : {self.crosses} / {self.cross_need} — à {self.cross_need} croix, "
                                "un immigrant vient gratuitement.", mid, (r.x + 130, r.y + 9))
        for i, skill in enumerate(self.pool):
            cr = pygame.Rect(r.x + 10 + i * 204, r.y + 32, 196, 128)
            pygame.draw.rect(scr, (214, 194, 150), cr, border_radius=4)
            pygame.draw.rect(scr, (160, 124, 76), cr, 1, border_radius=4)
            spr = self.worker_sprite("colon", 2, skill or None)
            scr.blit(spr, (cr.x + 8, cr.y + 8))
            name = SKILLS[skill]["name"] if skill else "Colon libre"
            for j, line in enumerate(self.wrap("text", name, 140)[:2]):
                self.blit_text("text", line, dark, (cr.x + 50, cr.y + 10 + j * 18))
            self.button(pygame.Rect(cr.x + 8, cr.bottom - 36, cr.width - 16, 28), f"Recruter ({price} or)",
                        (lambda k=i: self.recruit(k)), self.gold >= price, "small")

        # navires au port
        r = pygame.Rect(12, 232, 816, 214)
        self.parchment(r)
        self.blit_text("head", "Navires au port", dark, (r.x + 10, r.y + 6))
        ships = self.europe_ships
        if not ships:
            self.blit_text("small", "Aucun navire. Envoyez-en un par la haute mer, ou achetez-en un au chantier.",
                           mid, (r.x + 10, r.y + 40))
        if len(ships) > 4:
            self.button(pygame.Rect(r.x + 420, r.y + 32, 98, 22), f"+{len(ships) - 4} autres ›",
                        lambda: ships.append(ships.pop(0)), True, "small")
        for i, sh in enumerate(ships[:4]):
            cr = pygame.Rect(r.x + 10 + i * 100, r.y + 32, 94, 70)
            sel = sh is self.eu_ship
            pygame.draw.rect(scr, (236, 216, 150) if sel else (206, 186, 142), cr, border_radius=4)
            pygame.draw.rect(scr, (120, 80, 30) if sel else (160, 124, 76), cr, 2 if sel else 1, border_radius=4)
            spr = self.sprite_for(sh.kind, None, 2)
            scr.blit(spr, spr.get_rect(center=(cr.centerx, cr.y + 26)))
            self.blit_text("small", SHORT_SHIP[sh.kind], dark, (cr.centerx, cr.bottom - 18), center=True)
            self.cv_drags.append((cr, "eship", sh))
            self.cv_drops.append((cr, "ship", sh))
        sh = self.eu_ship if self.eu_ship in ships else None
        if sh:
            self.blit_text("small", f"Cales de : {sh.name} — cliquez une cale pour vendre, "
                                    "un bien du marché pour acheter 100.", mid, (r.x + 10, r.y + 108))
            for i, item in enumerate(self.ship_holds(sh)):
                hr = pygame.Rect(r.x + 10 + i * 76, r.y + 128, 70, 62)
                if item is dragging:
                    item = None
                self.draw_hold_cell(hr, item)
                if isinstance(item, Unit):
                    self.cv_drags.append((hr, "passenger", (sh, item)))
                elif item is not None:
                    self.cv_drags.append((hr, "ehold", (sh, i - len(self.cargo(sh)))))
                self.cv_drops.append((hr, "ship", sh))
            self.button(pygame.Rect(r.right - 236, r.bottom - 40, 224, 30), "Faire voile vers l'Amérique",
                        lambda: self.sail_to_america(sh), True, "small")

        # chantier naval + navires en mer
        r = pygame.Rect(836, 232, 432, 214)
        self.parchment(r)
        self.blit_text("head", "Chantier naval", dark, (r.x + 10, r.y + 6))
        for i, (kind, pr) in enumerate(SHIP_PRICES):
            t = UNIT_TYPES[kind]
            br = pygame.Rect(r.x + 10, r.y + 30 + i * 25, r.width - 20, 22)
            arm = f", combat {NAVAL[kind][0]}" if NAVAL[kind][0] else ""
            self.button(br, f"{t['name']} — {t['capacity']} cales, {t['moves']} mvts{arm} — {pr} or",
                        (lambda k=kind, p=pr: self.buy_ship(k, p)), self.gold >= pr, "small")
        ap = self.art_price
        self.button(pygame.Rect(r.x + 10, r.y + 30 + len(SHIP_PRICES) * 25, r.width - 20, 22),
                    f"Artillerie (sur les quais) — {ap} or", self.buy_artillery, self.gold >= ap, "small")
        if self.voyages:
            v = self.voyages[0]
            way = "→ Europe" if v.dest == "europe" else "→ Amérique"
            more = f" (+{len(self.voyages) - 1})" if len(self.voyages) > 1 else ""
            self.blit_text("small", f"En mer : {v.name} {way}, {v.eta} t.{more}", mid, (r.x + 10, r.bottom - 22))

        # marché
        r = pygame.Rect(12, 454, 1256, 158)
        self.parchment(r)
        self.blit_text("head", "Marché", dark, (r.x + 12, r.y + 6))
        self.blit_text("small", "prix de vente / prix d'achat, par unité — glissez un bien sur un navire "
                                "pour en acheter 100, ou une cale ici pour la vendre", mid, (r.x + 90, r.y + 9))
        cw = (r.width - 20) // len(GOODS)
        for i, g in enumerate(GOODS):
            cell = pygame.Rect(r.x + 10 + i * cw + 2, r.y + 32, cw - 4, r.height - 42)
            pygame.draw.rect(scr, (214, 194, 150), cell, border_radius=4)
            scr.blit(self.icons2[g], (cell.centerx - 16, cell.y + 6))
            name = g if self.fonts["small"].size(g)[0] < cw - 6 else g[:7] + "."
            self.blit_text("small", name, mid, (cell.centerx, cell.y + 42), center=True)
            self.blit_text("head", f"{self.sell_price(g)}/{self.buy_price(g)}", dark,
                           (cell.centerx, cell.y + 64), center=True)
            self.cv_drags.append((cell, "market", g))
        self.cv_drops.append((r, "market", None))

        # formation
        r = pygame.Rect(12, 620, 1256, 168)
        self.parchment(r)
        self.blit_text("head", "Former des experts", dark, (r.x + 12, r.y + 6))
        self.blit_text("small", "Un expert produit deux fois plus dans sa spécialité.", mid, (r.x + 190, r.y + 9))
        for i, (skill, pr) in enumerate(TRAINING):
            cr = pygame.Rect(r.x + 12 + (i % 5) * 248, r.y + 34 + (i // 5) * 64, 240, 58)
            pygame.draw.rect(scr, (214, 194, 150), cr, border_radius=4)
            spr = self.worker_sprite("colon", 2, skill)
            scr.blit(spr, (cr.x + 6, cr.y + 13))
            sk = SKILLS[skill]
            self.blit_text("text", sk["name"], dark, (cr.x + 46, cr.y + 6))
            what = sk.get("tile") or (BUILDINGS[sk["bld"]]["out"] if sk.get("bld") else None)
            self.blit_text("small", f"{what} ×2" if what else "Combat +50 %", mid, (cr.x + 46, cr.y + 28))
            self.button(pygame.Rect(cr.right - 74, cr.y + 14, 68, 30), f"{pr}",
                        (lambda k=skill, p=pr: self.train(k, p)), self.gold >= pr, "small")

        self.draw_tooltip()
        if dragging is not None:
            if isinstance(dragging, Unit):
                spr = self.worker_sprite(dragging.kind, 3, dragging.skill) if not dragging.is_ship else None
            elif isinstance(dragging, str):
                spr = self.icons2[dragging]
            elif isinstance(dragging, tuple) and isinstance(dragging[1], Unit):
                spr = self.worker_sprite(dragging[1].kind, 3, dragging[1].skill)
            else:
                spr = self.icons2[dragging[0].goods[dragging[1]][0]] if dragging[1] < len(dragging[0].goods) else None
            if spr:
                scr.blit(spr, spr.get_rect(center=self.cv_drag["pos"]))

    def europe_mouse(self, ev):
        if ev.type == pygame.MOUSEBUTTONDOWN and ev.button == 1:
            for rect, cb in reversed(self.cv_buttons):
                if rect.collidepoint(ev.pos):
                    cb()
                    return
            for rect, kind, obj in reversed(self.cv_drags):
                if rect.collidepoint(ev.pos):
                    self.cv_drag = dict(kind=kind, obj=obj, start=ev.pos, pos=ev.pos, moved=False)
                    return
        elif ev.type == pygame.MOUSEMOTION and self.cv_drag:
            self.cv_drag["pos"] = ev.pos
            sx, sy = self.cv_drag["start"]
            if abs(ev.pos[0] - sx) + abs(ev.pos[1] - sy) > 5:
                self.cv_drag["moved"] = True
        elif ev.type == pygame.MOUSEBUTTONUP and ev.button == 1 and self.cv_drag:
            d, self.cv_drag = self.cv_drag, None
            kind, obj = d["kind"], d["obj"]
            if not d["moved"]:
                if kind == "dock":
                    self.eu_unit = obj
                elif kind == "eship":
                    self.eu_ship = obj
                elif kind == "market" and self.eu_ship in self.europe_ships:
                    self.eu_buy(self.eu_ship, obj)
                elif kind == "ehold":
                    sh, i = obj
                    if sh in self.europe_ships and i < len(sh.goods):
                        self.eu_sell(sh, i)
                elif kind == "passenger":
                    sh, u = obj
                    if u in sh.passengers:
                        sh.passengers.remove(u)
                        self.docks.append(u)
                return
            target = self.drop_target(ev.pos)
            if not target:
                return
            tkind, tobj = target
            if kind == "dock" and tkind == "ship" and obj in self.docks:
                if self.free_holds(tobj) > 0:
                    self.docks.remove(obj)
                    tobj.passengers.append(obj)
                else:
                    self.msg("Plus de place à bord.", (150, 40, 30))
            elif kind == "market" and tkind == "ship":
                self.eu_ship = tobj
                self.eu_buy(tobj, obj)
            elif kind == "ehold" and tkind == "market":
                sh, i = obj
                if sh in self.europe_ships and i < len(sh.goods):
                    self.eu_sell(sh, i)
            elif kind == "passenger" and tkind == "docks":
                sh, u = obj
                if u in sh.passengers:
                    sh.passengers.remove(u)
                    self.docks.append(u)
        elif ev.type == pygame.MOUSEBUTTONDOWN and ev.button == 3:
            self.europe_view = False

    # =================================================== écran de colonie
    def outside_units(self, c):
        """Unités aux portes : à terre sur la case, ou à bord d'un navire au port."""
        res = []
        for u in self.units:
            if u.x == c.x and u.y == c.y:
                res.append(u)
        res.sort(key=lambda u: (not u.is_ship, u.carrier is not None))
        return res

    def button(self, rect, label, cb, enabled=True, font="text"):
        mouse = mouse_pos()
        hover = enabled and rect.collidepoint(mouse)
        bg = (96, 62, 30) if enabled else (150, 130, 100)
        if hover:
            bg = (126, 84, 42)
        rad = 0 if STYLE == "pixel" else 5
        pygame.draw.rect(self.screen, bg, rect, border_radius=rad)
        pygame.draw.rect(self.screen, (230, 200, 130) if enabled else (190, 170, 130), rect, 1, border_radius=rad)
        if STYLE == "pixel":
            pygame.draw.line(self.screen, shade(bg, 1.35), (rect.x + 1, rect.y + 1), (rect.right - 2, rect.y + 1))
            pygame.draw.line(self.screen, shade(bg, 0.6), (rect.x + 1, rect.bottom - 2), (rect.right - 2, rect.bottom - 2))
        s = self.text(font, label, (255, 240, 200) if enabled else (230, 220, 200))
        self.screen.blit(s, s.get_rect(center=rect.center))
        if enabled:
            self.cv_buttons.append((rect, cb))

    def worker_sprite(self, kind="colon", scale=2, skill=None):
        return self.sprite_for(kind, skill, scale)

    def draw_colony_screen(self):
        c = self.colony_view
        scr = self.screen
        self.cv_drags, self.cv_drops, self.cv_buttons, self.cv_clicks = [], [], [], []
        rep = self.colony_report(c)
        dark, mid, warn, good = (60, 38, 20), (110, 70, 30), (170, 40, 30), (30, 110, 40)
        scr.blit(self.wood_full, (0, 0))
        dragging = self.cv_drag["obj"] if self.cv_drag and self.cv_drag["moved"] else None

        # -- en-tête
        pygame.draw.rect(scr, (40, 26, 14), (0, 0, SCREEN_W, 46))
        pygame.draw.line(scr, (190, 150, 80), (0, 45), (SCREEN_W, 45), 2)
        self.blit_text("title", c.name, (240, 214, 150), (16, 9), shadow=(0, 0, 0))
        info = (f"{c.pop} habitant{'s' if c.pop > 1 else ''}  ·  {self.year_label()}  ·  "
                f"fondée en {self.year_label(c.founded_turn)}  ·  Trésor : {self.gold} pièces d'or")
        self.blit_text("text", info, (230, 214, 180), (30 + self.fonts["title"].size(c.name)[0], 15),
                       shadow=(0, 0, 0))
        self.button(pygame.Rect(SCREEN_W - 196, 7, 184, 32), "Retour à la carte",
                    lambda: setattr(self, "colony_view", None))

        # -- bâtiments
        for i, key in enumerate(BUILD_ORDER):
            b = BUILDINGS[key]
            r = pygame.Rect(12 + (i % 4) * 187, 54 + (i // 4) * 136, 179, 128)
            avail = not b.get("needs") or b["needs"] in c.built
            self.parchment(r)
            if not avail:
                veil = pygame.Surface(r.size, pygame.SRCALPHA)
                veil.fill((90, 70, 50, 110))
                scr.blit(veil, r.topleft)
            scr.blit(self.icons2[b["out"]], (r.x + 8, r.y + 8))
            self.blit_text("head", b["name"], dark, (r.x + 48, r.y + 6))
            out, pot = rep["bld"][key]
            if not avail:
                self.blit_text("small", "À construire :", warn, (r.x + 48, r.y + 28))
                self.blit_text("small", PROJECTS[b["needs"]]["name"], warn, (r.x + 48, r.y + 44))
            elif key == "ecole":
                ts = c.in_building("ecole")
                if ts:
                    t0 = ts[0]
                    self.blit_text("small", f"Forme : {SKILL_SHORT.get(t0.skill, '?').lower()}", good, (r.x + 48, r.y + 28))
                    left = TEACH_TURNS - getattr(t0, "teach", 0)
                    self.blit_text("small", f"Élève prêt dans {left} t." if left > 0 else "Aucun élève à former",
                                   mid, (r.x + 48, r.y + 44))
                else:
                    self.blit_text("small", "Placez un expert", mid, (r.x + 48, r.y + 28))
                    self.blit_text("small", "pour former les colons", mid, (r.x + 48, r.y + 44))
            else:
                self.blit_text("small", f"+{out} {b['out'].lower()}", good if out else mid, (r.x + 48, r.y + 28))
                if b["inp"] and out < pot:
                    self.blit_text("small", f"Manque de {b['inp'].lower()} !", warn, (r.x + 48, r.y + 44))
                elif b["inp"] and out:
                    self.blit_text("small", f"(−{out} {b['inp'].lower()})", mid, (r.x + 48, r.y + 44))
                elif not len(c.in_building(key)):
                    self.blit_text("small", f"{b.get('slots', SLOTS)} postes", mid, (r.x + 48, r.y + 44))
            ws = c.in_building(key)
            for j in range(b.get("slots", SLOTS)):
                sr = pygame.Rect(r.x + 10 + j * 54, r.y + 66, 50, 54)
                pygame.draw.rect(scr, (200, 180, 136), sr, border_radius=4)
                pygame.draw.rect(scr, (160, 124, 76), sr, 1, border_radius=4)
                if j < len(ws) and ws[j] is not dragging:
                    spr = self.worker_sprite("colon", 2, ws[j].skill)
                    scr.blit(spr, spr.get_rect(center=sr.center))
                    self.cv_drags.append((sr, "worker", ws[j]))
            if avail:
                self.cv_drops.append((r, "bld", key))

        # -- terres autour de la colonie
        S = 112
        gx, gy = 772 + (496 - 3 * S) // 2, 54
        pygame.draw.rect(scr, (30, 18, 8), (gx - 4, gy - 4, 3 * S + 8, 3 * S + 8))
        taken = self.tiles_taken(c)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                x, y = c.x + dx, c.y + dy
                r = pygame.Rect(gx + (dx + 1) * S, gy + (dy + 1) * S, S, S)
                if not (0 <= x < MAP_W and 0 <= y < MAP_H) or not self.explored[y][x]:
                    pygame.draw.rect(scr, (0, 0, 0), r)
                    continue
                tile = self.map_surf.subsurface((x * T, y * T, T, T))
                scr.blit(pygame.transform.scale(tile, (S, S)), r)
                if (dx, dy) == (0, 0):
                    scr.blit(pygame.transform.scale(self.colony_sprite, (S - 16, S - 16)), (r.x + 8, r.y))
                    items = list(self.center_yield(c).items())
                    self._yield_strip(r, items)
                    continue
                why = self.tile_status(c, dx, dy, taken)
                w = c.on_tile(dx, dy)
                if w and w is not dragging:
                    g, n = rep["tiles"].get((dx, dy), (w.job[3], 0))
                    spr = self.worker_sprite("colon", 2, w.skill)
                    sr = spr.get_rect(center=(r.centerx, r.y + 36))
                    scr.blit(spr, sr)
                    self.cv_drags.append((r, "worker", w))
                    self._yield_strip(r, [(g, n)])
                elif why:
                    if why.startswith("terre des"):
                        self.cv_drags.append((r, "nativeland", (x, y)))
                    veil = pygame.Surface((S, S), pygame.SRCALPHA)
                    veil.fill((0, 0, 0, 120))
                    scr.blit(veil, r)
                    for i, line in enumerate(self.wrap("small", why[0].upper() + why[1:], S - 10)[:3]):
                        self.blit_text("small", line, (255, 230, 200), (r.centerx, r.y + 38 + i * 15),
                                       shadow=(0, 0, 0), center=True)
                else:
                    y_ = self.tile_yields(x, y)
                    g = self.best_good(y_)
                    self._yield_strip(r, [(g, y_[g])], faded=True)
                if not why or w:
                    self.cv_drops.append((r, "tile", (dx, dy)))
                pygame.draw.rect(scr, (30, 18, 8), r, 1)
        self.blit_text("small", "Clic sur une case travaillée : changer ce qu'elle produit.",
                       (230, 210, 170), (772 + 248, gy + 3 * S + 10), shadow=(0, 0, 0), center=True)

        # -- aux portes
        r = pygame.Rect(772, 428, 496, 168)
        self.parchment(r)
        self.blit_text("head", "Aux portes de la colonie", dark, (r.x + 10, r.y + 6))
        outside = self.outside_units(c)
        if not (self.cv_sel in outside):
            self.blit_text("small", "Glissez un colon ici pour qu'il quitte son emploi.", mid, (r.x + 220, r.y + 9))
        ship_sel = self.cv_sel if (self.cv_sel in outside and self.cv_sel.t.get("capacity")) else None
        for i, u in enumerate(outside[:6 if ship_sel else 12]):
            cr = pygame.Rect(r.x + 10 + (i % 6) * 80, r.y + 32 + (i // 6) * 64, 74, 60)
            sel = u is self.cv_sel
            pygame.draw.rect(scr, (236, 216, 150) if sel else (206, 186, 142), cr, border_radius=4)
            pygame.draw.rect(scr, (120, 80, 30) if sel else (160, 124, 76), cr, 2 if sel else 1, border_radius=4)
            if u is not dragging:
                spr = self.worker_sprite(u.kind, 2, u.skill) if not u.t.get("capacity") \
                    else self.sprite_for(u.kind, None, 2)
                scr.blit(spr, spr.get_rect(center=(cr.centerx, cr.y + 22)))
            label = short_label(u)
            self.blit_text("small", label, dark, (cr.centerx, cr.y + 42), center=True)
            if u.carrier:
                tag = pygame.Rect(cr.right - 30, cr.y + 2, 28, 14)
                pygame.draw.rect(scr, (60, 90, 140), tag, border_radius=3)
                self.blit_text("small", "bord", (240, 240, 250), (tag.centerx, tag.y - 1), center=True)
            self.cv_drags.append((cr, "unit", u))
            if u.t.get("capacity"):
                self.cv_drops.append((cr, "ship", u))
        if not outside:
            self.blit_text("small", "Personne : les unités qui entrent dans la colonie apparaissent ici.",
                           mid, (r.x + 10, r.y + 40))
        self.cv_drops.append((r, "outside", None))
        su = self.cv_sel if self.cv_sel in outside else None
        if su:
            bx, by = r.x + 10, r.bottom - 38
            self.button(pygame.Rect(r.right - 150, r.y + 4, 140, 24), "Sortir sur la carte",
                        lambda: self.activate_from_colony(su), not su.carrier or su.carrier.moves > 0, "small")
        if ship_sel:
            for i, item in enumerate(self.ship_holds(ship_sel)):
                hr = pygame.Rect(r.x + 10 + i * 78, r.bottom - 70, 72, 62)
                self.draw_hold_cell(hr, item)
                if isinstance(item, Unit):
                    self.cv_drags.append((hr, "unit", item))
                elif item is not None:
                    self.cv_drags.append((hr, "hold", (ship_sel, i - len(self.cargo(ship_sel)))))
                self.cv_drops.append((hr, "ship", ship_sel))
        elif su:
            if su.carrier:
                pass
            elif su.kind == "colon":
                opts = [(f"Soldat ({EQUIP} mousq.)", "soldat", c.stock["Mousquets"] >= EQUIP),
                        (f"Pionnier ({min(PIONEER_TOOLS, c.stock['Outils'])} outils)", "pionnier",
                         c.stock["Outils"] >= WORK_TOOLS),
                        (f"Éclaireur ({EQUIP} chev.)", "eclaireur", c.stock["Chevaux"] >= EQUIP),
                        ("Missionnaire", "missionnaire", True)]
                for i, (label, what, ok) in enumerate(opts):
                    self.button(pygame.Rect(bx + i * 120, by, 114, 30), label,
                                (lambda w=what: self.equip(c, su, w)), ok, "small")
            elif su.kind in ("soldat", "eclaireur", "missionnaire", "dragon"):
                label = {"soldat": f"Désarmer (+{EQUIP} mousquets)", "eclaireur": f"Descendre de cheval "
                         f"(+{EQUIP} chevaux)", "missionnaire": "Redevenir colon",
                         "dragon": f"Descendre de cheval (+{EQUIP} chevaux)"}[su.kind]
                self.button(pygame.Rect(bx, by, 236, 30), label,
                            lambda: self.equip(c, su, "colon" if su.kind != "dragon" else "soldat"), True, "small")
                if su.kind == "soldat":
                    self.button(pygame.Rect(bx + 244, by, 230, 30), f"Dragon ({EQUIP} chevaux)",
                                lambda: self.equip(c, su, "dragon"), c.stock["Chevaux"] >= EQUIP, "small")
            elif su.kind == "pionnier":
                self.button(pygame.Rect(bx, by, 228, 30), f"Reprendre les outils (+{su.tools})",
                            lambda: self.equip(c, su, "colon"), True, "small")
                need = 100 - su.tools
                self.button(pygame.Rect(bx + 236, by, 240, 30), f"Compléter les outils (→ 100)",
                            lambda: self.equip(c, su, "refill"), need > 0 and c.stock["Outils"] > 0, "small")

        # -- nourriture
        r = pygame.Rect(12, 462, 240, 134)
        self.parchment(r)
        scr.blit(self.icons["Nourriture"], (r.x + 10, r.y + 8))
        self.blit_text("head", "Nourriture", dark, (r.x + 32, r.y + 6))
        p, cns, net = rep["prod"]["Nourriture"], rep["cons"]["Nourriture"], rep["net"]["Nourriture"]
        self.blit_text("small", f"Production : {p}   Consommation : {cns}", dark, (r.x + 10, r.y + 32))
        stock = c.stock["Nourriture"]
        bar = pygame.Rect(r.x + 10, r.y + 54, r.width - 20, 14)
        pygame.draw.rect(scr, (170, 150, 110), bar, border_radius=3)
        fill = bar.copy()
        fill.width = int(bar.width * min(1, stock / GROWTH_FOOD))
        pygame.draw.rect(scr, (110, 160, 60), fill, border_radius=3)
        pygame.draw.rect(scr, (110, 80, 40), bar, 1, border_radius=3)
        self.blit_text("small", f"Réserve : {stock} / {GROWTH_FOOD}", dark, (r.x + 10, r.y + 72))
        if net > 0:
            turns = math.ceil((GROWTH_FOOD - stock) / net)
            txt, col = f"+{net} par tour : nouveau colon dans {turns} tour{'s' if turns > 1 else ''}", good
        elif net == 0:
            txt, col = "Production juste suffisante : pas de croissance", mid
        else:
            turns = stock // -net
            txt, col = f"{net} par tour : famine dans {turns} tour{'s' if turns > 1 else ''} !", warn
        for i, line in enumerate(self.wrap("small", txt, r.width - 20)[:2]):
            self.blit_text("small", line, col, (r.x + 10, r.y + 92 + i * 16))

        # -- construction
        r = pygame.Rect(260, 462, 300, 134)
        self.parchment(r)
        scr.blit(self.icons["Marteaux"], (r.x + 10, r.y + 8))
        self.blit_text("head", "Construction", dark, (r.x + 32, r.y + 6))
        hp = rep["prod"]["Marteaux"]
        if c.project:
            pj = PROJECTS[c.project]
            self.blit_text("text", pj["name"], dark, (r.x + 10, r.y + 30))
            bar = pygame.Rect(r.x + 10, r.y + 52, r.width - 20, 14)
            pygame.draw.rect(scr, (170, 150, 110), bar, border_radius=3)
            fill = bar.copy()
            fill.width = int(bar.width * min(1, c.hammers / pj["h"]))
            pygame.draw.rect(scr, (190, 140, 70), fill, border_radius=3)
            pygame.draw.rect(scr, (110, 80, 40), bar, 1, border_radius=3)
            tl = f"Marteaux : {c.hammers} / {pj['h']}  (+{hp} par tour)"
            if pj["tools"]:
                tl += f" · outils {min(c.stock['Outils'], pj['tools'])}/{pj['tools']}"
            self.blit_text("small", tl, dark, (r.x + 10, r.y + 70))
            if getattr(c, "bought", False):
                self.blit_text("small", "Achat réglé : achevé à la fin du tour.", good, (r.x + 10, r.y + 86))
            elif hp == 0:
                self.blit_text("small", "Placez un charpentier (avec du bois) !", warn, (r.x + 10, r.y + 86))
            elif c.pop < pj["pop"]:
                self.blit_text("small", f"Requiert {pj['pop']} habitants.", warn, (r.x + 10, r.y + 86))
            else:
                left = max(0, pj["h"] - c.hammers)
                self.blit_text("small", f"Achevé dans {math.ceil(left / hp)} tour(s)." if left else
                               "Prêt à être achevé.", good, (r.x + 10, r.y + 86))
        else:
            self.blit_text("text", "Aucune construction en cours", mid, (r.x + 10, r.y + 34))
        built = [PROJECTS[k]["name"] for k in PROJECT_ORDER if k in c.built]
        self.blit_text("small", "Bâti : " + (", ".join(built) if built else "rien encore"), mid,
                       (r.x + 10, r.bottom - 22))
        self.button(pygame.Rect(r.right - 96, r.y + 6, 86, 24), "Changer",
                    lambda: setattr(self, "cv_menu", True), True, "small")
        if c.project:
            price = self.project_price(c)
            if price > 0:
                self.button(pygame.Rect(r.right - 150, r.y + 30, 140, 22), f"Acheter ({price} or)",
                            lambda: self.ask_buy_project(c), self.gold >= price, "small")
            elif getattr(c, "bought", False):
                self.blit_text("small", "Payé : achevé ce tour", (30, 110, 40), (r.right - 150, r.y + 33))

        # -- cloches et croix
        r = pygame.Rect(568, 462, 184, 134)
        self.parchment(r)
        scr.blit(self.icons["Cloches"], (r.x + 10, r.y + 8))
        self.blit_text("head", "Liberté", dark, (r.x + 32, r.y + 6))
        sol = c.sol()
        self.blit_text("small", f"Cloches : {c.bells} (+{rep['prod']['Cloches']})", dark, (r.x + 10, r.y + 32))
        self.blit_text("small", f"Soutien : {sol} %", good if sol >= 50 else dark, (r.x + 10, r.y + 50))
        self.blit_text("small", f"Bonus de production : +{rep['bonus']}", good if rep["bonus"] else mid,
                       (r.x + 10, r.y + 68))
        scr.blit(self.icons["Croix"], (r.x + 10, r.y + 90))
        self.blit_text("small", f"Croix : {self.crosses} (+{rep['prod']['Croix']})", dark, (r.x + 30, r.y + 92))
        self.blit_text("small", f"Immigrant à {self.cross_need} croix", mid, (r.x + 10, r.y + 110))

        # -- entrepôt
        r = pygame.Rect(12, 604, 1256, 184)
        self.parchment(r)
        cap = c.capacity()
        self.blit_text("head", f"Entrepôt  —  capacité {cap} par marchandise", dark, (r.x + 12, r.y + 6))
        self.cv_drops.append((r, "warehouse", None))
        if ship_sel:
            self.blit_text("small", f"Cliquez un bien pour charger 100 à bord ({ship_sel.name.lower()}), "
                                    "une cale pour la décharger.", (30, 110, 40),
                           (r.x + 30 + self.fonts["head"].size(f"Entrepôt  —  capacité {cap} par marchandise")[0],
                            r.y + 9))
        cw = (r.width - 20) // len(GOODS)
        for i, g in enumerate(GOODS):
            cx = r.x + 10 + i * cw
            cell = pygame.Rect(cx + 2, r.y + 32, cw - 4, r.height - 42)
            pygame.draw.rect(scr, (214, 194, 150), cell, border_radius=4)
            scr.blit(self.icons2[g], (cell.centerx - 16, cell.y + 6))
            name = g if self.fonts["small"].size(g)[0] < cw - 6 else g[:7] + "."
            self.blit_text("small", name, mid, (cell.centerx, cell.y + 42), center=True)
            st = c.stock[g]
            n = rep["net"][g]
            over = g != "Nourriture" and st + n > cap
            self.cv_drags.append((cell, "good", g))
            self.blit_text("head", str(st), warn if over else dark, (cell.centerx, cell.y + 64), center=True)
            if n:
                self.blit_text("text", f"{n:+d}", good if n > 0 else warn, (cell.centerx, cell.y + 92), center=True)
            if over:
                self.blit_text("small", "plein !", warn, (cell.centerx, cell.y + 116), center=True)

        # -- menu des constructions
        if self.cv_menu:
            self.draw_project_menu(c)
        else:
            self.draw_tooltip()

        # -- objet glissé
        if dragging is not None:
            if isinstance(dragging, str):
                spr = self.icons2[dragging]
            elif isinstance(dragging, tuple):
                sh, i = dragging
                spr = self.icons2[sh.goods[i][0]] if i < len(sh.goods) else None
            elif isinstance(dragging, Unit) and dragging.is_ship:
                spr = self.sprite_for(dragging.kind, None, 2)
            else:
                spr = self.worker_sprite(dragging.kind if isinstance(dragging, Unit) else "colon", 3,
                                         dragging.skill)
            if spr:
                scr.blit(spr, spr.get_rect(center=self.cv_drag["pos"]))

    def draw_tooltip(self):
        """Infobulle avec le nom complet de l'unité ou de l'habitant survolé."""
        if self.cv_drag and self.cv_drag["moved"]:
            return
        pos = mouse_pos()
        for rect, kind, obj in reversed(self.cv_drags):
            if not rect.collidepoint(pos):
                continue
            if isinstance(obj, tuple) and len(obj) == 2 and isinstance(obj[1], Unit):
                obj = obj[1]
            if isinstance(obj, (Unit, Worker)):
                text = obj.name
                if isinstance(obj, Unit) and obj.kind == "pionnier":
                    text += f" — {obj.tools} outils"
                if isinstance(obj, Worker) and obj.job:
                    text += " — clic : changer la production" if obj.job[0] == "tile" else ""
            elif isinstance(obj, str):
                text = obj
            else:
                return
            surf = self.text("small", text, (255, 244, 220))
            r = surf.get_rect(topleft=(pos[0] + 14, pos[1] + 16)).inflate(12, 6)
            r.clamp_ip(self.screen.get_rect())
            pygame.draw.rect(self.screen, (40, 26, 14), r, border_radius=4)
            pygame.draw.rect(self.screen, (190, 150, 80), r, 1, border_radius=4)
            self.screen.blit(surf, surf.get_rect(center=r.center))
            return

    def _yield_strip(self, r, items, faded=False):
        h = 22
        bg = pygame.Surface((r.width, h), pygame.SRCALPHA)
        bg.fill((20, 12, 6, 120 if faded else 190))
        self.screen.blit(bg, (r.x, r.bottom - h))
        x = r.x + 6
        col = (200, 190, 170) if faded else (255, 240, 200)
        for g, n in items:
            self.screen.blit(self.icons[g], (x, r.bottom - h + 3))
            x += 18
            x += self.blit_text("small", str(n), col, (x, r.bottom - h + 3)) + 8

    def draw_project_menu(self, c):
        veil = pygame.Surface((SCREEN_W, SCREEN_H), pygame.SRCALPHA)
        veil.fill((0, 0, 0, 120))
        self.screen.blit(veil, (0, 0))
        opts = [k for k in PROJECT_ORDER if k not in c.built]
        r = pygame.Rect(0, 0, 600, 90 + 60 * (len(opts) + 1))
        r.center = (SCREEN_W // 2, SCREEN_H // 2)
        self.parchment(r)
        dark = (60, 38, 20)
        self.blit_text("title", "Que construire ?", dark, (r.centerx, r.y + 14), center=True)
        y = r.y + 56
        for k in opts + [None]:
            row = pygame.Rect(r.x + 16, y, r.width - 32, 52)
            hover = row.collidepoint(mouse_pos())
            cur = k == c.project
            pygame.draw.rect(self.screen, (236, 216, 160) if hover or cur else (214, 194, 150), row, border_radius=4)
            pygame.draw.rect(self.screen, (120, 80, 30) if cur else (160, 124, 76), row, 1, border_radius=4)
            if k is None:
                self.blit_text("head", "Ne rien construire", dark, (row.x + 12, row.y + 14))
            else:
                pj = PROJECTS[k]
                cost = f"{pj['h']} marteaux" + (f" + {pj['tools']} outils" if pj["tools"] else "")
                if pj["pop"] > 1:
                    cost += f" · {pj['pop']} habitants min."
                if pj.get("needs") and pj["needs"] not in c.built:
                    cost += f" · requiert : {PROJECTS[pj['needs']]['name']}"
                self.blit_text("head", pj["name"], dark, (row.x + 12, row.y + 5))
                self.blit_text("small", cost, (110, 70, 30), (row.x + 150, row.y + 8))
                self.blit_text("small", pj["desc"], dark, (row.x + 12, row.y + 30))
            self.cv_buttons.append((row, (lambda key=k: self.set_project(c, key))))
            y += 60

    def colony_load(self, c, ship, g):
        n = min(HOLD, c.stock[g])
        if n <= 0:
            self.msg(f"Il n'y a pas de {g.lower()} dans l'entrepôt.", (150, 40, 30))
            return
        n = self.load_hold(ship, g, n)
        if n:
            c.stock[g] -= n
            self.msg(f"{n} {g.lower()} chargés à bord ({ship.name.lower()}).", (30, 90, 30))
        elif self.cargo(ship):
            self.msg("Cales pleines : faites d'abord descendre les passagers (glissez-les hors du navire).",
                     (150, 40, 30))
        else:
            self.msg("Les cales sont pleines.", (150, 40, 30))

    def colony_unload(self, c, ship, i):
        if i < len(ship.goods):
            g, n = ship.goods.pop(i)
            c.stock[g] += n

    def activate_from_colony(self, u):
        if u.carrier:
            u = u.carrier
        u.state = ""
        if u.work:
            u.work = None
        self.selected = u
        self.colony_view = None
        self.center_on(u.x, u.y)

    def project_price(self, c):
        """Prix pour achever tout de suite la construction en cours (comme dans l'original)."""
        if not c.project or getattr(c, "bought", False):
            return 0
        pj = PROJECTS[c.project]
        left_h = max(0, pj["h"] - c.hammers)
        left_t = max(0, pj["tools"] - c.stock["Outils"])
        if left_h == 0 and left_t == 0:
            return 0
        tool_price = max(2, self.buy_price("Outils")) * 2
        price = left_h * 13 + left_t * tool_price
        if c.hammers == 0:
            price *= 2                     # rien n'a encore été commencé : c'est bien plus cher
        return price

    def ask_buy_project(self, c):
        price = self.project_price(c)
        pj = PROJECTS[c.project]
        self.dialog = dict(title=f"Acheter : {pj['name']}",
                           lines=self.wrap("text", f"Des artisans achèveront « {pj['name']} » à {c.name} dès la fin "
                                                   f"du tour, pour {price} pièces d'or (vous en avez {self.gold}).",
                                           500)
                           + ([""] + self.wrap("small", "Astuce : le prix est divisé par deux dès que les travaux "
                                                        "ont commencé (au moins un marteau).", 500)
                              if c.hammers == 0 else []),
                           buttons=[("Acheter", lambda: self.buy_project(c)), ("Annuler", None)])

    def buy_project(self, c):
        price = self.project_price(c)
        if not price or self.gold < price:
            self.msg("Pas assez d'or.", (150, 40, 30))
            return
        pj = PROJECTS[c.project]
        self.gold -= price
        c.hammers = max(c.hammers, pj["h"])
        c.stock["Outils"] = max(c.stock["Outils"], pj["tools"])
        if c.pop < pj["pop"] or (pj.get("needs") and pj["needs"] not in c.built):
            self.msg(f"Payé, mais {pj['name']} ne sera achevé qu'une fois les conditions remplies.", (170, 80, 20))
        else:
            c.bought = True
            self.msg(f"{pj['name']} sera achevé à {c.name} à la fin du tour ({price} pièces d'or).", (30, 90, 30))

    def set_project(self, c, key):
        if key != c.project and c.project and key:
            c.hammers = min(c.hammers, PROJECTS[key]["h"])
        c.project = key
        self.cv_menu = False

    def equip(self, c, u, what):
        if what == "soldat" and c.stock["Mousquets"] >= EQUIP:
            c.stock["Mousquets"] -= EQUIP
            u.kind = "soldat"
        elif what == "pionnier" and c.stock["Outils"] >= WORK_TOOLS:
            n = min(PIONEER_TOOLS, c.stock["Outils"])
            c.stock["Outils"] -= n
            u.kind, u.tools = "pionnier", n
        elif what == "eclaireur" and c.stock["Chevaux"] >= EQUIP:
            c.stock["Chevaux"] -= EQUIP
            u.kind = "eclaireur"
            u.moves = min(u.moves, UNIT_TYPES["colon"]["moves"] * MP)
        elif what == "missionnaire":
            u.kind = "missionnaire"
        elif what == "dragon" and u.kind == "soldat" and c.stock["Chevaux"] >= EQUIP:
            c.stock["Chevaux"] -= EQUIP
            u.kind = "dragon"
        elif what == "soldat" and u.kind == "dragon":
            c.stock["Chevaux"] += EQUIP
            u.kind = "soldat"
            u.moves = min(u.moves, MP)
        elif what == "refill" and u.kind == "pionnier":
            n = min(100 - u.tools, c.stock["Outils"])
            c.stock["Outils"] -= n
            u.tools += n
        elif what == "colon":
            if u.kind == "soldat":
                c.stock["Mousquets"] += EQUIP
            elif u.kind == "pionnier":
                c.stock["Outils"] += u.tools
                u.tools = 0
            elif u.kind == "eclaireur":
                c.stock["Chevaux"] += EQUIP
            u.kind = "colon"
            u.moves = min(u.moves, MP)
            u.work, u.state = None, ""

    def colony_mouse(self, ev):
        c = self.colony_view
        if ev.type == pygame.MOUSEBUTTONDOWN and ev.button == 1:
            for rect, cb in reversed(self.cv_buttons):
                if rect.collidepoint(ev.pos):
                    cb()
                    return
            if self.cv_menu:
                self.cv_menu = False
                return
            for rect, kind, obj in reversed(self.cv_drags):
                if rect.collidepoint(ev.pos):
                    self.cv_drag = dict(kind=kind, obj=obj, start=ev.pos, pos=ev.pos, moved=False)
                    return
        elif ev.type == pygame.MOUSEMOTION and self.cv_drag:
            self.cv_drag["pos"] = ev.pos
            sx, sy = self.cv_drag["start"]
            if abs(ev.pos[0] - sx) + abs(ev.pos[1] - sy) > 5:
                self.cv_drag["moved"] = True
        elif ev.type == pygame.MOUSEBUTTONUP and ev.button == 1 and self.cv_drag:
            d, self.cv_drag = self.cv_drag, None
            if not d["moved"]:
                if d["kind"] == "worker" and d["obj"] in c.workers and d["obj"].job and d["obj"].job[0] == "tile":
                    self.cycle_tile_good(c, d["obj"])
                elif d["kind"] == "unit":
                    self.cv_sel = d["obj"]
                elif d["kind"] == "good":
                    sh = self.cv_sel
                    if sh in self.outside_units(c) and sh.t.get("capacity"):
                        self.colony_load(c, sh, d["obj"])
                elif d["kind"] == "hold":
                    self.colony_unload(c, *d["obj"])
                elif d["kind"] == "nativeland":
                    self.claim_land(*d["obj"])
                return
            target = self.drop_target(ev.pos)
            if target:
                self.colony_drop(c, d["kind"], d["obj"], *target)
        elif ev.type == pygame.MOUSEBUTTONDOWN and ev.button == 3 and not self.cv_menu:
            self.colony_view = None

    def colony_drop(self, c, kind, obj, tkind, tobj):
        if kind == "worker" and obj not in c.workers:
            return
        if kind == "unit" and (obj not in self.units or (obj.x, obj.y) != (c.x, c.y)):
            return
        if kind == "worker":
            w = obj
            if tkind == "tile":
                self.assign_tile(c, w, *tobj)
            elif tkind == "bld":
                self.assign_building(c, w, tobj)
            elif tkind == "outside":
                u = self.leave_colony(c, w)
                if u:
                    self.cv_sel = u
        elif kind == "good" and tkind == "ship":
            self.cv_sel = tobj
            self.colony_load(c, tobj, obj)
        elif kind == "hold" and tkind == "warehouse":
            self.colony_unload(c, *obj)
        elif kind == "unit" and tkind == "ship" and not obj.is_ship:
            if obj.carrier is tobj:
                return
            if not tobj.is_ship or obj.kind == "chariot":
                self.msg("Un chariot ne transporte que des marchandises.", (150, 40, 30))
                return
            if self.free_holds(tobj) > 0:
                obj.carrier, obj.state, obj.goto, obj.moves = tobj, "S", None, 0
                if obj.work:
                    obj.work = None
            else:
                self.msg("Plus de place à bord.", (150, 40, 30))
        elif kind == "unit" and tkind == "outside" and obj.carrier:
            obj.carrier, obj.state = None, ""
        elif kind == "unit" and tkind in ("tile", "bld") and not obj.is_ship \
                and obj.kind not in ("chariot", "artillerie", "artillerie_ab"):
            u = obj
            if tkind == "tile" and (self.tile_status(c, *tobj) or c.on_tile(*tobj)):
                self.msg("Cette case n'est pas disponible.", (150, 40, 30))
                return
            if tkind == "bld" and len(c.in_building(tobj)) >= SLOTS:
                self.msg("Ce bâtiment est complet.", (150, 40, 30))
                return
            if u.work:
                u.work, u.state = None, ""
            w = self.join_colony(c, u)
            if tkind == "tile":
                self.assign_tile(c, w, *tobj)
            else:
                self.assign_building(c, w, tobj)
            if self.cv_sel is u:
                self.cv_sel = None

    def draw_dialog(self):
        d = self.dialog
        lines = d["lines"]
        cols = d.get("cols", 1)
        vertical = len(d["buttons"]) > 3
        w = 560 if cols == 1 else 640
        rows = math.ceil(len(d["buttons"]) / cols)
        h = 90 + 22 * len(lines) + (40 * rows + 14 if vertical else 50)
        r = pygame.Rect(VIEW_X + (VIEW_W - w) // 2, VIEW_Y + (VIEW_H - h) // 2 - 40, w, h)
        sh = pygame.Surface((r.width + 12, r.height + 12), pygame.SRCALPHA)
        sh.fill((0, 0, 0, 110))
        self.screen.blit(sh, (r.x - 2, r.y + 4))
        self.parchment(r)
        dark = (60, 38, 20)
        self.blit_text("title", d["title"], dark, (r.centerx, r.y + 14), center=True)
        pygame.draw.line(self.screen, (160, 124, 76), (r.x + 30, r.y + 48), (r.right - 30, r.y + 48))
        for i, line in enumerate(lines):
            self.blit_text("text", line, dark, (r.x + 30, r.y + 62 + i * 22))
        rects = []
        n = len(d["buttons"])
        bw = 150
        total = n * bw + (n - 1) * 16
        bx = r.centerx - total // 2
        for i, (label, _) in enumerate(d["buttons"]):
            if vertical and cols > 1:
                cw = (r.width - 40) // cols
                br = pygame.Rect(r.x + 20 + (i % cols) * cw, r.bottom - 12 - 40 * (rows - i // cols), cw - 8, 34)
            elif vertical:
                br = pygame.Rect(r.x + 60, r.bottom - 12 - 40 * (n - i), r.width - 120, 34)
            else:
                br = pygame.Rect(bx + i * (bw + 16), r.bottom - 48, bw, 34)
            rects.append(br)
            pygame.draw.rect(self.screen, (96, 62, 30) if i == 0 else (130, 100, 64), br, border_radius=5)
            pygame.draw.rect(self.screen, (230, 200, 130), br, 1, border_radius=5)
            s = self.text("head", label, (255, 240, 200))
            self.screen.blit(s, s.get_rect(center=br.center))
        d["_rects"] = rects

    # -------------------------------------------------------------- boucle
    def run(self):
        while self.running:
            for ev in pygame.event.get():
                if UI_SCALE != 1 and hasattr(ev, "pos"):
                    ev = pygame.event.Event(ev.type, dict(ev.dict, pos=(int(ev.pos[0] / UI_SCALE),
                                                                       int(ev.pos[1] / UI_SCALE))))
                if ev.type == pygame.QUIT:
                    self.running = False
                elif ev.type == pygame.VIDEORESIZE and not self.fullscreen:
                    self.display = pygame.display.get_surface()
                    self.on_resize()
                elif ev.type == pygame.KEYDOWN and ev.key == pygame.K_F11:
                    self.toggle_fullscreen()
                elif ev.type == pygame.KEYDOWN and ev.key == pygame.K_F10:
                    self.toggle_style()
                elif self.mode != "game":
                    self.menu_event(self.page_event(ev))
                elif ev.type == pygame.KEYDOWN:
                    self.handle_key(ev)
                elif ev.type in (pygame.MOUSEMOTION, pygame.MOUSEBUTTONDOWN, pygame.MOUSEBUTTONUP,
                                 pygame.MOUSEWHEEL):
                    if ev.type == pygame.MOUSEMOTION and getattr(self, "drag_minimap", False):
                        mm = self.minimap_rect()
                        if mm.collidepoint(ev.pos):
                            self.center_on((ev.pos[0] - mm.x) // 3, (ev.pos[1] - mm.y) // 3)
                    self.handle_mouse(ev)
            self.draw()
            self.clock.tick(FPS)
        pygame.quit()


def main():
    seed = None
    if len(sys.argv) > 1 and sys.argv[1].isdigit():
        seed = int(sys.argv[1])
    Game(seed, menu=True).run()


if __name__ == "__main__":
    main()
