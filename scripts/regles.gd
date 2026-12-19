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
## Les RESSOURCES : des cases riches (un banc de poissons, un filon d'argent…). Elles
## DOUBLENT la production de leur bien sur la case, et un colon qui y travaille apprend
## le métier deux fois plus vite. Le numéro (1 à 8) est rangé dans DonneesCarte.ressource
## (0 = pas de ressource) ; c'est aussi la colonne de l'icône dans ressources.png (moins 1).
const RESSOURCES := [
	{},
	{"nom": "Banc de poissons", "bien": "Nourriture"},
	{"nom": "Chênes centenaires", "bien": "Bois"},
	{"nom": "Gibier abondant", "bien": "Fourrures"},
	# (« un » : le nom avec son article, pour « on découvre du tabac sauvage ! ».)
	{"nom": "Tabac sauvage", "bien": "Tabac", "un": "du tabac sauvage"},
	{"nom": "Coton sauvage", "bien": "Coton", "un": "du coton sauvage"},
	{"nom": "Canne à sucre", "bien": "Sucre", "un": "de la canne à sucre"},
	{"nom": "Filon de minerai", "bien": "Minerai", "un": "un filon de minerai"},
	{"nom": "Filon d'argent", "bien": "Argent", "un": "un filon d'argent"},
]

## Nourriture d'une case boisée, selon le terrain.
const NOURRITURE_FORET := {
	"plaine": 3, "herbage": 2, "prairie": 2, "savane": 3, "desert": 2, "toundra": 2, "marais": 1, "marecage": 2,
}

## Bâtiments où travaillent les colons. « entree » = matière première consommée.
## « base » = production sans personne dedans. Le NOM et le NIVEAU dépendent des
## constructions faites : voir NIVEAUX ci-dessous et Colonie.niveau_batiment().
const BATIMENTS := {
	"hotel":    {"nom": "Hôtel de ville", "sortie": "Cloches", "entree": "", "taux": 3, "base": 1},
	"chapelle": {"nom": "Chapelle", "sortie": "Croix", "entree": "", "taux": 2, "base": 1},
	"charp":    {"nom": "Charpenterie", "sortie": "Marteaux", "entree": "Bois", "taux": 3},
	"forge":    {"nom": "Forge", "sortie": "Outils", "entree": "Minerai", "taux": 3},
	"armu":     {"nom": "Armurerie", "sortie": "Mousquets", "entree": "Outils", "taux": 3},
	"distil":   {"nom": "Distillerie", "sortie": "Rhum", "entree": "Sucre", "taux": 3},
	"tabagie":  {"nom": "Tabagie", "sortie": "Cigares", "entree": "Tabac", "taux": 3},
	"tisser":   {"nom": "Atelier de tissage", "sortie": "Tissu", "entree": "Coton", "taux": 3},
	"pellet":   {"nom": "Pelleterie", "sortie": "Manteaux", "entree": "Fourrures", "taux": 3},
	# L'école ne produit rien : ses maîtres (des experts) forment les autres colons.
	"ecole":    {"nom": "École", "sortie": "", "entree": "", "taux": 0},
}
## Les NIVEAUX de chaque bâtiment, comme dans l'original : [construction nécessaire, nom].
## "" = disponible dès la fondation. Effets :
##   niveau 2 (atelier) : chaque ouvrier produit le double ;
##   niveau 3 (usine)   : en plus, les ouvriers peuvent produire 50 % de plus (mais jamais
##                        plus que la matière première disponible : 1 matière = 1 produit)
##                        (les usines demandent Adam Smith au Congrès) ;
##   école / collège / université : 1, 2 ou 3 maîtres, et des savoirs plus avancés.
const NIVEAUX := {
	"hotel": [["", "Hôtel de ville"]],
	"chapelle": [["", "Chapelle"], ["eglise", "Église"]],
	"charp": [["", "Maison du charpentier"], ["scierie", "Scierie"]],
	"forge": [["", "Maison du forgeron"], ["atelier_forge", "Forge"], ["fonderie", "Fonderie"]],
	"armu": [["armurerie", "Armurerie"], ["magasin_armes", "Magasin d'armes"], ["arsenal", "Arsenal"]],
	"distil": [["", "Maison du distillateur"], ["distillerie", "Distillerie"], ["rhumerie", "Rhumerie"]],
	"tabagie": [["", "Maison du tabagiste"], ["tabagie", "Tabagie"], ["manufacture_tabac", "Manufacture de tabac"]],
	"tisser": [["", "Maison du tisserand"], ["atelier_tissage", "Atelier de tissage"], ["filature", "Filature"]],
	"pellet": [["", "Maison du fourreur"], ["comptoir_fourrures", "Comptoir de fourrures"], ["pelleterie", "Usine de fourrures"]],
	"ecole": [["ecole", "École"], ["college", "Collège"], ["universite", "Université"]],
}
## Ordre d'affichage à l'écran…
const ORDRE_BATIMENTS := ["hotel", "chapelle", "charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet", "ecole"]
## … et ordre de calcul : la forge passe avant l'armurerie, qui utilise ses outils.
const ORDRE_PRODUCTION := ["charp", "forge", "armu", "distil", "tabagie", "tisser", "pellet", "hotel", "chapelle"]

## Les savoirs qu'on peut ENSEIGNER, par niveau d'école (1 = école, 2 = collège,
## 3 = université). Un maître ne peut enseigner que dans une école de son niveau ou plus.
## L'école enseigne les métiers de base : fermier, pêcheur, bûcheron, mineur, charpentier.
const NIVEAU_SAVOIR := {
	"fermier": 1, "pecheur": 1, "bucheron": 1, "mineur": 1, "charpentier": 1,
	"trappeur": 2, "argentier": 2, "sucrier": 2, "tabaculteur": 2, "cotonnier": 2, "forgeron": 2, "armurier": 2, "distillateur": 2, "tabagiste": 2,
	"tisserand": 2, "pelletier": 2, "pionnier": 2, "eclaireur": 2, "veteran": 2,
	"homme_etat": 3, "predicateur": 3, "continental": 3,
}

## CONSTRUCTIONS (prix de l'original) : marteaux, outils, population minimale.
##   « requis » : construction nécessaire avant ;  « pere » : père fondateur nécessaire ;
##   « unite »  : fabrique une unité (on peut la refaire) ;  « navire » : seulement sur la côte.
const PROJETS := {
	# --- port
	"docks":      {"nom": "Docks", "marteaux": 52, "outils": 0, "pop": 1, "cote": true,
			"desc": "Permet aux colons de pêcher sur les cases d'eau."},
	"cale_seche": {"nom": "Cale sèche", "marteaux": 80, "outils": 50, "pop": 4, "requis": "docks",
			"desc": "Nos navires endommagés viennent s'y faire réparer."},
	"chantier_naval": {"nom": "Chantier naval", "marteaux": 240, "outils": 100, "pop": 8, "requis": "cale_seche",
			"desc": "Permet de construire des navires dans la colonie."},
	# --- stockage
	"entrepot":   {"nom": "Entrepôt", "marteaux": 80, "outils": 0, "pop": 1,
			"desc": "Porte la capacité de stockage de 100 à 200."},
	"entrepot_agrandi": {"nom": "Entrepôt agrandi", "marteaux": 80, "outils": 20, "pop": 1, "requis": "entrepot",
			"desc": "Porte la capacité de stockage à 300."},
	# --- défense
	"palissade":  {"nom": "Palissade", "marteaux": 64, "outils": 0, "pop": 3,
			"desc": "Défense de la colonie ×2."},
	"fort":       {"nom": "Fort", "marteaux": 120, "outils": 100, "pop": 4, "requis": "palissade",
			"desc": "Défense de la colonie ×2,5. Ses canons tirent sur les navires ennemis voisins."},
	"forteresse": {"nom": "Forteresse", "marteaux": 320, "outils": 100, "pop": 8, "requis": "fort",
			"desc": "Défense de la colonie ×3. Ses canons, plus puissants, tirent sur les navires ennemis voisins."},
	# --- cloches et croix
	"imprimerie": {"nom": "Presse à imprimer", "marteaux": 52, "outils": 20, "pop": 1,
			"desc": "+50 % de cloches à l'hôtel de ville."},
	"journal":    {"nom": "Journal", "marteaux": 120, "outils": 50, "pop": 4, "requis": "imprimerie",
			"desc": "Encore +50 % de cloches (+100 % en tout)."},
	"eglise":     {"nom": "Église", "marteaux": 64, "outils": 0, "pop": 3,
			"desc": "Remplace la chapelle : croix doublées."},
	# --- enseignement
	"ecole":      {"nom": "École", "marteaux": 64, "outils": 0, "pop": 4,
			"desc": "1 maître ; enseigne les métiers de base : fermier, pêcheur, bûcheron, mineur, charpentier."},
	"college":    {"nom": "Collège", "marteaux": 160, "outils": 50, "pop": 8, "requis": "ecole",
			"desc": "2 maîtres ; enseigne aussi les planteurs, le trappeur, le mineur d'argent, les artisans, l'éclaireur, le pionnier et le vétéran."},
	"universite": {"nom": "Université", "marteaux": 240, "outils": 100, "pop": 10, "requis": "college",
			"desc": "3 maîtres ; enseigne tout, y compris homme d'État et prédicateur."},
	# --- ateliers (niveau 2) et usines (niveau 3)
	"scierie":    {"nom": "Scierie", "marteaux": 52, "outils": 0, "pop": 3,
			"desc": "Les charpentiers produisent deux fois plus de marteaux."},
	"atelier_forge": {"nom": "Forge", "marteaux": 64, "outils": 20, "pop": 4,
			"desc": "Les forgerons produisent deux fois plus d'outils."},
	"fonderie":   {"nom": "Fonderie", "marteaux": 240, "outils": 100, "pop": 8, "requis": "atelier_forge", "pere": "smith",
			"desc": "Usine : +50 % d'outils pour le même minerai."},
	"armurerie":  {"nom": "Armurerie", "marteaux": 52, "outils": 0, "pop": 1,
			"desc": "Fabrique des mousquets à partir d'outils."},
	"magasin_armes": {"nom": "Magasin d'armes", "marteaux": 120, "outils": 50, "pop": 4, "requis": "armurerie",
			"desc": "Les armuriers produisent deux fois plus de mousquets."},
	"arsenal":    {"nom": "Arsenal", "marteaux": 240, "outils": 100, "pop": 8, "requis": "magasin_armes", "pere": "smith",
			"desc": "Usine : +50 % de mousquets pour les mêmes outils."},
	"distillerie": {"nom": "Distillerie", "marteaux": 64, "outils": 20, "pop": 4,
			"desc": "Les distillateurs produisent deux fois plus de rhum."},
	"rhumerie":   {"nom": "Rhumerie", "marteaux": 240, "outils": 100, "pop": 8, "requis": "distillerie", "pere": "smith",
			"desc": "Usine : +50 % de rhum pour le même sucre."},
	"tabagie":    {"nom": "Tabagie", "marteaux": 64, "outils": 20, "pop": 4,
			"desc": "Les tabagistes produisent deux fois plus de cigares."},
	"manufacture_tabac": {"nom": "Manufacture de tabac", "marteaux": 240, "outils": 100, "pop": 8, "requis": "tabagie",
			"pere": "smith", "desc": "Usine : +50 % de cigares pour le même tabac."},
	"atelier_tissage": {"nom": "Atelier de tissage", "marteaux": 64, "outils": 20, "pop": 4,
			"desc": "Les tisserands produisent deux fois plus de tissu."},
	"filature":   {"nom": "Filature", "marteaux": 240, "outils": 100, "pop": 8, "requis": "atelier_tissage", "pere": "smith",
			"desc": "Usine : +50 % de tissu pour le même coton."},
	"comptoir_fourrures": {"nom": "Comptoir de fourrures", "marteaux": 64, "outils": 20, "pop": 4,
			"desc": "Les fourreurs produisent deux fois plus de manteaux."},
	"pelleterie": {"nom": "Usine de fourrures", "marteaux": 240, "outils": 100, "pop": 8, "requis": "comptoir_fourrures",
			"pere": "smith", "desc": "Usine : +50 % de manteaux pour les mêmes fourrures."},
	# --- commerce
	"douane":     {"nom": "Douane", "marteaux": 150, "outils": 50, "pop": 1, "pere": "stuyvesant",
			"desc": "Vend chaque tour en Europe le surplus de l'entrepôt (au-delà de 50), même sans navire."},
	# --- unités
	"chariot":    {"nom": "Chariot", "marteaux": 40, "outils": 0, "pop": 1, "unite": "chariot",
			"desc": "Transporte 2 cales de marchandises par voie de terre."},
	"artillerie": {"nom": "Artillerie", "marteaux": 192, "outils": 40, "pop": 1, "unite": "artillerie",
			"requis": "armurerie", "desc": "Canon redoutable en attaque, solide derrière les murs."},
	"n_caravelle": {"nom": "Caravelle", "marteaux": 128, "outils": 40, "pop": 1, "unite": "caravelle", "navire": true,
			"requis": "chantier_naval", "desc": "Petit navire : 2 cales."},
	"n_marchand": {"nom": "Navire marchand", "marteaux": 192, "outils": 80, "pop": 1, "unite": "marchand", "navire": true,
			"requis": "chantier_naval", "desc": "4 cales."},
	"n_galion":   {"nom": "Galion", "marteaux": 320, "outils": 100, "pop": 1, "unite": "galion", "navire": true,
			"requis": "chantier_naval", "desc": "6 cales."},
	"n_corsaire": {"nom": "Corsaire", "marteaux": 256, "outils": 120, "pop": 1, "unite": "corsaire", "navire": true,
			"requis": "chantier_naval", "desc": "Navire armé, rapide ; attaque sans déclarer la guerre."},
	"n_fregate":  {"nom": "Frégate", "marteaux": 512, "outils": 200, "pop": 1, "unite": "fregate", "navire": true,
			"requis": "chantier_naval", "desc": "Le plus puissant navire de guerre : 4 cales."},
}
const ORDRE_PROJETS := ["docks", "entrepot", "palissade", "imprimerie", "scierie", "armurerie", "ecole", "eglise",
		"atelier_forge", "distillerie", "tabagie", "atelier_tissage", "comptoir_fourrures", "magasin_armes",
		"cale_seche", "fort", "journal", "entrepot_agrandi", "college", "douane", "chantier_naval", "forteresse",
		"universite", "fonderie", "arsenal", "rhumerie", "manufacture_tabac", "filature", "pelleterie",
		"chariot", "artillerie", "n_caravelle", "n_marchand", "n_galion", "n_corsaire", "n_fregate"]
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
		"corsaire": [8, 8], "fregate": [16, 16], "vaisseau": [24, 24]}
## Bonus de force selon la spécialité d'une unité militaire.
const BONUS_COMBAT := {"veteran": 1.5, "royal": 1.5, "continental": 2.0}
## Règles militaires (voir combat.gd et Unite.retrograder) :
##   - une défaite fait reculer d'un cran : dragon → soldat → colon ;
##     le vétéran perd alors sa spécialité, sauf s'il est capturé par des Européens ;
##   - après la déclaration d'indépendance, les vétérans FORTIFIÉS dans une colonie
##     sont promus au niveau supérieur : l'armée continentale (voir independance.gd).

## Les NATIONS européennes. Le joueur en choisit une (écran de titre) ; les trois autres
## sont ses rivales. « couleur » : fanions et toits ; « port » : leur port en Europe ;
## « atout » : l'avantage de la nation, comme dans l'original.
const NATIONS := {
	"france": {"nom": "France", "peuple": "Français", "adjectif": "française",
			"couleur": Color(0.157, 0.306, 0.745), "port": "La Rochelle",
			"atout": "Coopération : les Amérindiens s'inquiètent deux fois moins de vos colonies."},
	"angleterre": {"nom": "Angleterre", "peuple": "Anglais", "adjectif": "anglaise",
			"couleur": Color(0.769, 0.157, 0.157), "port": "Londres",
			"atout": "Immigration : il faut un tiers de croix en moins pour attirer des immigrants."},
	"espagne": {"nom": "Espagne", "peuple": "Espagnols", "adjectif": "espagnole",
			"couleur": Color(0.910, 0.745, 0.157), "port": "Séville",
			"atout": "Conquête : +50 % d'attaque contre les Amérindiens."},
	"hollande": {"nom": "Hollande", "peuple": "Hollandais", "adjectif": "hollandaise",
			"couleur": Color(0.925, 0.471, 0.118), "port": "Amsterdam",
			"atout": "Commerce : les prix d'Europe baissent deux fois moins vite, et vous partez avec un navire marchand."},
}

## Les NIVEAUX DE DIFFICULTÉ de l'original. « or » : trésor de départ ; les autres sont
## des multiplicateurs : armée du roi, colère des Amérindiens, tension avec les rivaux.
## Les niveaux FACILES (0.18.0) freinent aussi les nations rivales, pour qu'on ait le temps
## de découvrir le jeu ; sans ces clés, les rivaux vont à leur rythme normal :
##   « depart_rivaux »    : cases au moins entre leur colonie de départ et notre point de départ ;
##   « rythme_rivaux »    : multiplie la vitesse de leur immigration et de leur croissance ;
##   « fondation_rivaux » : tours au moins entre deux fondations d'une même nation ;
##   « distance_rivaux »  : cases au moins entre leurs nouvelles colonies et les nôtres ;
##   « corsaires_des »    : le tour avant lequel aucun corsaire ne sort ;
##   « corsaires »        : multiplie la chance qu'un corsaire sorte.
const DIFFICULTES := [
	# INITIATION (une nouveauté) : pour apprendre sans être puni. Pas de raids ni de
	# tributs exigés, une colère qui monte à peine, pas de tories, pas de hausse d'impôt,
	# des rivaux paisibles, plus d'or au départ.
	{"nom": "Initiation", "eclaireur": true, "guerres_du_roi": false, "experts": 3.0, "or": 2000, "armee": 0.4,
			"colere": 0.25, "tension": 0.3, "tories": 99, "raids": false, "hausse_impot": false,
			"rythme_rivaux": 0.4, "depart_rivaux": 18, "fondation_rivaux": 30, "distance_rivaux": 8, "corsaires_des": 80, "corsaires": 0.3,
			"desc": "Pour apprendre à jouer : pas d'attaques amérindiennes, pas de tories, pas de hausse d'impôt, plus d'or au départ. Les objectifs guidés montrent le chemin."},
	{"nom": "Découvreur", "eclaireur": true, "guerres_du_roi": false, "experts": 2.5, "or": 1000, "armee": 0.6, "colere": 0.6, "tension": 0.6, "tories": 10,
			"rythme_rivaux": 0.5, "depart_rivaux": 16, "fondation_rivaux": 25, "distance_rivaux": 7, "corsaires_des": 50, "corsaires": 0.5,
			"desc": "Pour découvrir le jeu : tout est plus facile, un éclaireur vous attend sur les quais d'Europe, le roi ne vous entraîne pas dans ses guerres, et les nations rivales s'installent plus lentement et plus loin de vous."},
	{"nom": "Explorateur", "experts": 1.5, "or": 800, "armee": 0.8, "colere": 0.8, "tension": 0.8, "tories": 8,
			"rythme_rivaux": 0.75, "depart_rivaux": 10, "fondation_rivaux": 15, "distance_rivaux": 5, "corsaires_des": 25, "corsaires": 0.75,
			"desc": "Un peu d'aide pour vos débuts : les nations rivales vont un peu moins vite."},
	{"nom": "Conquistador", "or": 600, "armee": 1.0, "colere": 1.0, "tension": 1.0, "tories": 6,
			"desc": "L'équilibre voulu : le défi normal."},
	{"nom": "Gouverneur", "or": 400, "armee": 1.3, "colere": 1.2, "tension": 1.2, "tories": 5,
			"desc": "Les rivaux, les tribus et le roi sont plus exigeants."},
	{"nom": "Vice-roi", "or": 200, "armee": 1.6, "colere": 1.5, "tension": 1.5, "tories": 4,
			"desc": "Pour les vétérans du Nouveau Monde."},
]

## La partie en cours : la nation du joueur et le niveau de difficulté (indice dans
## DIFFICULTES). Ce sont des « static var » : une seule valeur, lisible partout.
static var joueur := "france"
static var difficulte := 3      # Conquistador (0 = Initiation)
## Version de la liste DIFFICULTES : en ajoutant « Initiation » en tête, les numéros ont
## tous avancé d'un cran. Une sauvegarde plus ancienne est corrigée en la chargeant.
const VERSION_DIFFICULTES := 2


## Les trois nations rivales du joueur.
static func nations_rivales() -> Array[String]:
	var liste: Array[String] = []
	for cle in NATIONS:
		if cle != joueur:
			liste.append(cle)
	return liste


## Un réglage du niveau de difficulté : Regles.reglage("or") …
static func reglage(cle: String) -> Variant:
	return DIFFICULTES[difficulte][cle]


## Un réglage que seuls certains niveaux ont (sinon, la valeur « defaut »).
static func reglage_ou(cle: String, defaut: Variant) -> Variant:
	return DIFFICULTES[difficulte].get(cle, defaut)
## La COURONNE : notre roi, qui enverra son armée si l'on proclame l'indépendance.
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


## Les noms des colonies de chaque nation (dans l'ordre de fondation).
const NOMS_COLONIES := {
	"france": ["Port-Royal", "Bellerive", "Saint-Laurent", "Fort-Dauphin", "Belle-Anse",
			"Sainte-Croix", "Beaupré", "Montmagny", "Pointe-Noire", "Fort-Louis",
			"Saint-Denis", "Clairefontaine", "Portneuf", "Val-d'Or", "Bonaventure",
			"Saint-Pierre", "Rochebrune", "Fort-Royal", "Mirebeau", "Trois-Rivières"],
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
	"pionnier": {"nom": "Pionnier", "couleur": Color(0.690, 0.353, 0.157)},
	"eclaireur": {"nom": "Éclaireur", "couleur": Color(0.392, 0.471, 0.196)},
	"fermier": {"nom": "Fermier", "couleur": Color(0.690, 0.549, 0.235)},
	"pecheur": {"nom": "Pêcheur", "couleur": Color(0.235, 0.431, 0.588)},
	"bucheron": {"nom": "Bûcheron", "couleur": Color(0.588, 0.196, 0.157)},
	"trappeur": {"nom": "Trappeur", "couleur": Color(0.471, 0.392, 0.275)},
	"mineur": {"nom": "Mineur", "couleur": Color(0.353, 0.353, 0.376)},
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
	"pelletier": {"nom": "Maître fourreur", "couleur": Color(0.510, 0.353, 0.235)},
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
		# Un banc de poissons double la pêche (on revenait trop tôt, avant le doublement
		# des ressources plus bas : le banc ne servait à rien).
		var peche: int = info["nourriture"]
		if carte.ressource_en(x, y) > 0:
			peche *= 2
		return {"Nourriture": peche}
	if terrain == "arctique":
		return {}
	var relief := carte.relief_en(x, y)
	var foret := carte.foret_en(x, y)
	var res := {}
	if relief == 2:
		# Une montagne. (On ne s'arrête plus ici : avant, on renvoyait le résultat tout
		# de suite, et un filon d'argent ou de minerai ne doublait jamais rien.)
		res["Minerai"] = 4
		res["Argent"] = 1
	elif relief == 1:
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
	# Une ressource double la production de son bien (un filon d'argent donne au moins 4).
	var r := carte.ressource_en(x, y)
	if r > 0:
		var bien: String = RESSOURCES[r]["bien"]
		if res.has(bien):
			res[bien] = maxi(res[bien] * 2, 4 if bien == "Argent" else 0)
	# Un FLEUVE arrose et transporte : une rivière donne +1 nourriture et +1 à chaque autre
	# production de la case ; un grand fleuve, +2 nourriture et +1 au reste.
	var f := carte.fleuve_en(x, y)
	if f > 0:
		for bien in res:
			if res[bien] > 0:
				res[bien] += f if bien == "Nourriture" else 1
	# Une ROUTE facilite le transport : +1 à tout ce que la case produit, sauf la
	# nourriture ; +2 si la case est aussi cultivée (labourée) ou porte une ressource.
	if carte.route_en(x, y):
		var bonus_route := 2 if (carte.laboure_en(x, y) and not foret) or r > 0 else 1
		for bien in res:
			if bien != "Nourriture" and res[bien] > 0:
				res[bien] += bonus_route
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
