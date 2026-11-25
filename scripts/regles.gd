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
## Les cultures, qui profitent du labour.
const CULTURES := ["Sucre", "Tabac", "Coton"]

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
	# L'école ne produit rien : ses 2 maîtres (des experts) forment les autres colons.
	"ecole":    {"nom": "École", "sortie": "", "entree": "", "taux": 0, "requis": "ecole", "places": 2},
}
## Ordre d'affichage à l'écran…
const ORDRE_BATIMENTS := ["hotel", "chapelle", "charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet", "ecole"]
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
	"ecole":      {"nom": "École", "marteaux": 64, "outils": 30, "pop": 4,
			"desc": "Un expert y forme les colons de la colonie (voir le bâtiment École)."},
	# Projets qui fabriquent une UNITÉ (« unite ») au lieu d'un bâtiment : on peut les
	# refaire autant de fois qu'on veut. « requis » : un bâtiment nécessaire.
	"chariot":    {"nom": "Chariot", "marteaux": 40, "outils": 0, "pop": 1, "unite": "chariot",
			"desc": "Transporte 2 cales de marchandises par voie de terre."},
	"artillerie": {"nom": "Artillerie", "marteaux": 192, "outils": 40, "pop": 1, "unite": "artillerie",
			"requis": "armurerie", "desc": "Canon redoutable en attaque, solide derrière les murs."},
}
const ORDRE_PROJETS := ["docks", "entrepot", "armurerie", "palissade", "imprimerie", "ecole", "chariot", "artillerie"]
## Tours nécessaires à un maître d'école pour former un élève.
const DUREE_ENSEIGNEMENT := 6

## COMBAT : [attaque, défense] de base de chaque type d'unité (voir combat.gd).
const COMBAT := {
	"colon": [0, 1], "pionnier": [0, 1], "eclaireur": [1, 1], "soldat": [2, 2], "dragon": [3, 3],
	"artillerie": [5, 3],
}
## Combat NAVAL : (attaque, défense). Seuls le corsaire et la frégate sont armés ;
## les navires de commerce ne font que se défendre.
const COMBAT_NAVAL := {"caravelle": [0, 2], "marchand": [0, 5], "galion": [0, 8],
		"corsaire": [8, 8], "fregate": [16, 16]}
## Bonus de force selon la spécialité d'une unité militaire.
const BONUS_COMBAT := {"veteran": 1.5, "royal": 1.5, "continental": 2.0}
## Règles militaires (voir combat.gd et Unite.retrograder) :
##   - une défaite fait reculer d'un cran : dragon → soldat → colon ;
##     le vétéran perd alors sa spécialité, sauf s'il est capturé par des Européens ;
##   - après la déclaration d'indépendance, les vétérans FORTIFIÉS dans une colonie
##     sont promus au niveau supérieur : l'armée continentale (voir independance.gd).

## Les NATIONS européennes rivales (le joueur est la France).
## « couleur » : fanions et toits des colonies.
const NATIONS := {
	"angleterre": {"nom": "Angleterre", "peuple": "Anglais", "adjectif": "anglaise",
			"couleur": Color(0.769, 0.157, 0.157)},
	"espagne": {"nom": "Espagne", "peuple": "Espagnols", "adjectif": "espagnole",
			"couleur": Color(0.910, 0.745, 0.157)},
	"hollande": {"nom": "Hollande", "peuple": "Hollandais", "adjectif": "hollandaise",
			"couleur": Color(0.925, 0.471, 0.118)},
}
## La COURONNE : le roi de France, qui enverra son armée si l'on proclame l'indépendance.
## Elle n'est pas dans NATIONS (ce n'est pas une nation rivale qui colonise).
const COURONNE := {"nom": "la Couronne", "peuple": "Troupes royales", "adjectif": "royale",
		"couleur": Color(0.85, 0.85, 0.80)}


## Les informations d'une nation, Couronne comprise (« roi »).
static func nation(cle: String) -> Dictionary:
	return COURONNE if cle == "roi" else NATIONS[cle]


## Les TRIBUS amérindiennes. « genre » : leurs villages sont des campements (nomades),
## des villages ou des cités ; « couleur » : fanions, peintures, toits des temples.
## Chaque village prend la tribu de la région la plus proche (voir DonneesCarte.regions_tribus).
const TRIBUS := {
	"iroquois": {"nom": "Iroquois", "genre": "village", "couleur": Color(0.588, 0.235, 0.157)},
	"cherokee": {"nom": "Cherokees", "genre": "village", "couleur": Color(0.690, 0.486, 0.157)},
	"sioux": {"nom": "Sioux", "genre": "camp", "couleur": Color(0.471, 0.275, 0.549)},
	"apache": {"nom": "Apaches", "genre": "camp", "couleur": Color(0.769, 0.361, 0.196)},
	"azteque": {"nom": "Aztèques", "genre": "ville", "couleur": Color(0.157, 0.510, 0.431)},
	"arawak": {"nom": "Arawaks", "genre": "village", "couleur": Color(0.235, 0.471, 0.706)},
	"inca": {"nom": "Incas", "genre": "ville", "couleur": Color(0.808, 0.651, 0.157)},
	"tupi": {"nom": "Tupis", "genre": "camp", "couleur": Color(0.314, 0.588, 0.235)},
}
## Ce que les Amérindiens peuvent désirer (chaque village en tire trois au hasard).
const DESIRS_INDIENS := ["Rhum", "Cigares", "Tissu", "Manteaux", "Outils", "Mousquets", "Chevaux",
		"Sucre", "Tabac", "Coton"]


## L'humeur d'un village selon sa colère (de 0 à 100).
static func humeur(alarme: float) -> String:
	if alarme < 25:
		return "amicaux"
	if alarme < 50:
		return "méfiants"
	if alarme < 75:
		return "irrités"
	return "hostiles"


const NOMS_COLONIES_RIVALES := {
	"angleterre": ["Jamestown", "Plymouth", "Boston", "Charleston", "Salem", "Hartford", "Providence",
			"Baltimore", "Savannah", "Richmond"],
	"espagne": ["San Agustín", "Santa Fe", "Veracruz", "La Habana", "Cartagena", "San Juan", "Panamá",
			"Santo Domingo", "Campeche", "Pensacola"],
	"hollande": ["Nieuw Amsterdam", "Fort Oranje", "Breukelen", "Haarlem", "Wiltwijck", "Beverwijck",
			"Zwaanendael", "Vlissingen", "Rensselaer", "Middelburg"],
}

## Travaux des pionniers : durée en tours (un pionnier expert va deux fois plus vite).
const DUREE_TRAVAUX := {"defricher": 6, "labourer": 4, "route": 3}


## Les SPÉCIALITÉS (experts). La couleur de l'habit vient de la spécialité, l'objet tenu
## vient de l'équipement (outils…). Un fermier expert à qui l'on donne des outils reste
## fermier expert : il porte simplement une pioche. L'ordre de ce tableau est celui des
## lignes de personnages.png : garder outils/generer_tuiles.py dans le même ordre.
## La clé "" est le colon libre, sans spécialité (habit blanc).
const SPECIALITES := {
	"": {"nom": "Colon libre", "couleur": Color(0.910, 0.894, 0.839)},
	"pionnier": {"nom": "Pionnier expert", "couleur": Color(0.690, 0.353, 0.157)},
	"eclaireur": {"nom": "Éclaireur expert", "couleur": Color(0.392, 0.471, 0.196)},
	"fermier": {"nom": "Fermier expert", "couleur": Color(0.690, 0.549, 0.235)},
	"pecheur": {"nom": "Pêcheur expert", "couleur": Color(0.235, 0.431, 0.588)},
	"bucheron": {"nom": "Bûcheron expert", "couleur": Color(0.588, 0.196, 0.157)},
	"trappeur": {"nom": "Trappeur expert", "couleur": Color(0.471, 0.392, 0.275)},
	"mineur": {"nom": "Mineur expert", "couleur": Color(0.353, 0.353, 0.376)},
	"argentier": {"nom": "Mineur d'argent", "couleur": Color(0.667, 0.675, 0.729)},
	"sucrier": {"nom": "Planteur de canne", "couleur": Color(0.431, 0.627, 0.314)},
	"tabaculteur": {"nom": "Planteur de tabac", "couleur": Color(0.549, 0.431, 0.196)},
	"cotonnier": {"nom": "Planteur de coton", "couleur": Color(0.839, 0.808, 0.588)},
	"charpentier": {"nom": "Maître charpentier", "couleur": Color(0.627, 0.431, 0.196)},
	"forgeron": {"nom": "Maître forgeron", "couleur": Color(0.275, 0.275, 0.298)},
	"armurier": {"nom": "Maître armurier", "couleur": Color(0.314, 0.353, 0.471)},
	"distillateur": {"nom": "Maître distillateur", "couleur": Color(0.510, 0.275, 0.157)},
	"tabagiste": {"nom": "Maître tabagiste", "couleur": Color(0.431, 0.314, 0.196)},
	"tisserand": {"nom": "Maître tisserand", "couleur": Color(0.745, 0.314, 0.392)},
	"pelletier": {"nom": "Maître pelletier", "couleur": Color(0.510, 0.353, 0.235)},
	"homme_etat": {"nom": "Homme d'État", "couleur": Color(0.235, 0.196, 0.353)},
	"predicateur": {"nom": "Prédicateur", "couleur": Color(0.157, 0.141, 0.141)},
	"serviteur": {"nom": "Serviteur sous contrat", "couleur": Color(0.588, 0.549, 0.471)},
	"criminel": {"nom": "Petit criminel", "couleur": Color(0.431, 0.392, 0.353)},
	"converti": {"nom": "Converti", "couleur": Color(0.690, 0.471, 0.314)},
	"veteran": {"nom": "Soldat vétéran", "couleur": Color(0.157, 0.306, 0.745)},
	# Après la déclaration d'indépendance :
	"continental": {"nom": "Armée continentale", "couleur": Color(0.102, 0.157, 0.376)},
	"royal": {"nom": "Troupes royales", "couleur": Color(0.769, 0.133, 0.118)},
}
const ORDRE_SPECIALITES := ["", "pionnier", "eclaireur", "fermier", "pecheur", "bucheron", "trappeur", "mineur", "argentier", "sucrier", "tabaculteur", "cotonnier", "charpentier", "forgeron", "armurier", "distillateur", "tabagiste", "tisserand", "pelletier", "homme_etat", "predicateur", "serviteur", "criminel", "converti", "veteran", "continental", "royal"]

## Le MÉTIER de chaque spécialité : sur une case, le bien produit (la nourriture dépend de
## l'eau : pêcheur ou fermier) ; dans un bâtiment, sa clé.
const METIERS_CASES := {"Bois": "bucheron", "Fourrures": "trappeur", "Minerai": "mineur",
		"Argent": "argentier", "Sucre": "sucrier", "Tabac": "tabaculteur", "Coton": "cotonnier"}
const METIERS_BATIMENTS := {"charp": "charpentier", "forge": "forgeron", "armu": "armurier",
		"distil": "distillateur", "tabagie": "tabagiste", "tisser": "tisserand", "pellet": "pelletier",
		"hotel": "homme_etat", "chapelle": "predicateur"}
## Ces métiers-là ne s'apprennent pas sur le tas (il faudra une école, plus tard).
const METIERS_SAVANTS := ["homme_etat", "predicateur"]


## La spécialité qui correspond au poste d'un habitant ("" s'il n'en a pas).
static func metier(h: Habitant, carte: DonneesCarte, case_colonie: Vector2i) -> String:
	if h.poste == "batiment":
		return METIERS_BATIMENTS.get(h.batiment, "")
	if h.poste == "case":
		if h.bien == "Nourriture":
			var c: Vector2i = case_colonie + Vector2i(h.dx, h.dy)
			return "pecheur" if carte.est_eau(c.x, c.y) else "fermier"
		return METIERS_CASES.get(h.bien, "")
	return ""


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
	# Une terre labourée (et non boisée) donne +1 nourriture et +1 de culture.
	if carte.laboure_en(x, y) and not foret:
		if res.has("Nourriture"):
			res["Nourriture"] += 1
		for culture in CULTURES:
			if res.has(culture):
				res[culture] += 1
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
