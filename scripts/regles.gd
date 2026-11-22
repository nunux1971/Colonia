## Les RÈGLES du jeu : toutes les données chiffrées au même endroit
## (marchandises, terrains, bâtiments, constructions), reprises de la version Python.
##
## Ce fichier ne contient que des constantes et des fonctions « static » : on ne crée
## jamais d'objet Regles, on écrit simplement Regles.MARCHANDISES, Regles.rendement_case(…).
## L'avantage : pour équilibrer le jeu, il suffit de modifier ce seul fichier.
class_name Regles
extends RefCounted

## Les marchandises, dans l'ordre de l'entrepôt et de la planche marchandises.png.
const MARCHANDISES := [
	"Nourriture", "Sucre", "Tabac", "Coton", "Fourrures", "Bois", "Minerai", "Argent",
	"Rhum", "Cigares", "Tissu", "Manteaux", "Outils", "Mousquets", "Chevaux",
]
## Ce que produisent les bâtiments mais qu'on ne stocke pas comme une marchandise.
## (Ils sont aussi dans la planche d'icônes, après les marchandises.)
const PRODUITS_SPECIAUX := ["Marteaux", "Cloches", "Croix"]

const NOURRITURE_PAR_COLON := 2
const NOURRITURE_CROISSANCE := 200   # nourriture accumulée pour qu'un colon naisse
const PLACES_PAR_BATIMENT := 3
const CAPACITE_ENTREPOT := 100       # par marchandise (200 avec un entrepôt)

## Ce que donne un terrain dégagé : nourriture, et une culture ou ressource.
const TERRAINS := {
	"ocean":     {"nom": "Océan", "nourriture": 4, "bien": "", "quantite": 0},
	"haute_mer": {"nom": "Haute mer", "nourriture": 2, "bien": "", "quantite": 0},
	"plaine":    {"nom": "Plaine", "nourriture": 5, "bien": "Coton", "quantite": 2},
	"herbage":   {"nom": "Herbage", "nourriture": 3, "bien": "Tabac", "quantite": 3},
	"prairie":   {"nom": "Prairie", "nourriture": 3, "bien": "Coton", "quantite": 3},
	"savane":    {"nom": "Savane", "nourriture": 4, "bien": "Sucre", "quantite": 3},
	"desert":    {"nom": "Désert", "nourriture": 2, "bien": "Minerai", "quantite": 2},
	"toundra":   {"nom": "Toundra", "nourriture": 3, "bien": "Minerai", "quantite": 2},
	"marais":    {"nom": "Marais", "nourriture": 3, "bien": "Minerai", "quantite": 2},
	"marecage":  {"nom": "Marécage", "nourriture": 3, "bien": "Sucre", "quantite": 2},
	"arctique":  {"nom": "Arctique", "nourriture": 0, "bien": "", "quantite": 0},
}
## Nourriture d'une case boisée, selon le terrain.
const NOURRITURE_FORET := {
	"plaine": 3, "herbage": 2, "prairie": 2, "savane": 3, "desert": 2, "toundra": 2, "marais": 1, "marecage": 2,
}

## Bâtiments où travaillent les colons. « entree » = matière première consommée.
## « base » = production sans personne dedans. « requis » = construction nécessaire.
const BATIMENTS := {
	"hotel":    {"nom": "Hôtel de ville", "sortie": "Cloches", "entree": "", "taux": 3, "base": 1},
	"chapelle": {"nom": "Chapelle", "sortie": "Croix", "entree": "", "taux": 2, "base": 1},
	"charp":    {"nom": "Charpenterie", "sortie": "Marteaux", "entree": "Bois", "taux": 3},
	"forge":    {"nom": "Forge", "sortie": "Outils", "entree": "Minerai", "taux": 3},
	"armu":     {"nom": "Armurerie", "sortie": "Mousquets", "entree": "Outils", "taux": 3, "requis": "armurerie"},
	"distil":   {"nom": "Distillerie", "sortie": "Rhum", "entree": "Sucre", "taux": 3},
	"tabagie":  {"nom": "Tabagie", "sortie": "Cigares", "entree": "Tabac", "taux": 3},
	"tisser":   {"nom": "Atelier de tissage", "sortie": "Tissu", "entree": "Coton", "taux": 3},
	"pellet":   {"nom": "Pelleterie", "sortie": "Manteaux", "entree": "Fourrures", "taux": 3},
}
## Ordre d'affichage à l'écran…
const ORDRE_BATIMENTS := ["hotel", "chapelle", "charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet"]
## … et ordre de calcul : la forge passe avant l'armurerie, qui utilise ses outils.
const ORDRE_PRODUCTION := ["charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet", "hotel", "chapelle"]

## Constructions : marteaux, outils et population minimale nécessaires.
const PROJETS := {
	"docks":      {"nom": "Docks", "marteaux": 52, "outils": 0, "pop": 1,
			"desc": "Permet aux colons de pêcher sur les cases d'eau."},
	"entrepot":   {"nom": "Entrepôt", "marteaux": 80, "outils": 0, "pop": 1,
			"desc": "Porte la capacité de stockage de 100 à 200."},
	"armurerie":  {"nom": "Armurerie", "marteaux": 52, "outils": 0, "pop": 1,
			"desc": "Fabrique des mousquets à partir d'outils."},
	"palissade":  {"nom": "Palissade", "marteaux": 64, "outils": 0, "pop": 3,
			"desc": "Protège la colonie (utile quand viendront les combats)."},
	"imprimerie": {"nom": "Imprimerie", "marteaux": 52, "outils": 20, "pop": 1,
			"desc": "Augmente de 50 % les cloches de l'hôtel de ville."},
}
const ORDRE_PROJETS := ["docks", "entrepot", "armurerie", "palissade", "imprimerie"]


## Ce qu'un colon peut produire sur une case : { bien: quantité }.
## (Traduction directe de tile_yields() de la version Python ; les labours viendront plus tard.)
static func rendement_case(carte: DonneesCarte, x: int, y: int) -> Dictionary:
	var terrain := carte.terrain_en(x, y)
	var info: Dictionary = TERRAINS[terrain]
	if terrain in DonneesCarte.EAUX:
		return {"Nourriture": info["nourriture"]}
	if terrain == "arctique":
		return {}
	var relief := carte.relief_en(x, y)
	var foret := carte.foret_en(x, y)
	if relief == 2:
		return {"Minerai": 4, "Argent": 1}
	var res := {}
	if relief == 1:
		res["Nourriture"] = 2 if foret else 4
		res["Minerai"] = 4
		if foret:
			res["Bois"] = 4
			res["Fourrures"] = 2
	elif foret:
		res["Nourriture"] = NOURRITURE_FORET.get(terrain, 2)
		if terrain == "desert":
			res["Bois"] = 2
		elif terrain in ["toundra", "marecage"]:
			res["Bois"] = 4
		else:
			res["Bois"] = 6
		if terrain in ["desert", "savane"]:
			res["Fourrures"] = 2
		elif terrain == "toundra":
			res["Fourrures"] = 4
		else:
			res["Fourrures"] = 3
	else:
		res["Nourriture"] = info["nourriture"]
		if info["quantite"] > 0:
			res[info["bien"]] = info["quantite"]
	# On retire les productions nulles.
	var propre := {}
	for bien in res:
		if res[bien] > 0:
			propre[bien] = res[bien]
	return propre


## Le bien le plus intéressant d'une case : la nourriture, sauf si autre chose rapporte plus.
static func meilleur_bien(rendement: Dictionary) -> String:
	var meilleur := "Nourriture"
	var quantite: int = rendement.get("Nourriture", 0)
	for bien in rendement:
		if bien != "Nourriture" and rendement[bien] > quantite:
			meilleur = bien
			quantite = rendement[bien]
	return meilleur


## Position d'un bien dans la planche d'icônes marchandises.png (16 × 16 par icône).
static func indice_icone(bien: String) -> int:
	var i := MARCHANDISES.find(bien)
	if i >= 0:
		return i
	return MARCHANDISES.size() + PRODUITS_SPECIAUX.find(bien)
