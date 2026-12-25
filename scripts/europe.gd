## L'EUROPE : le trésor, le marché, l'impôt du roi, les quais du port et les traversées.
##
## Comme pour la colonie, ce fichier contient la LOGIQUE ; l'écran (ecran_europe.gd)
## ne fait qu'afficher et transmettre les gestes du joueur. Règles reprises de la
## version Python : prix qui baissent quand on vend beaucoup, qui montent quand on
## achète, impôt qui augmente de temps en temps après une grosse vente.
##
## Les unités qui ne sont pas sur la carte (sur les quais, en mer, au port d'Europe)
## sont des objets Unite RETIRÉS de la scène : elles existent toujours, avec tout leur
## état, mais ne sont plus affichées. On les remet dans la scène à leur retour.
class_name Europe
extends RefCounted

## Le port d'Europe de notre nation (La Rochelle pour la France, Londres…).
static func port() -> String:
	return Regles.NATIONS[Regles.joueur]["port"]
const DUREE_TRAVERSEE := 3      # tours (un de moins avec Magellan : voir duree_traversee)


static func duree_traversee() -> int:
	return DUREE_TRAVERSEE - (1 if Congres.a("magellan") else 0)
const CALE := 100               # une cale contient 100 unités d'une marchandise

## Marché : prix de vente de départ, écart avec le prix d'achat, et volume échangé
## qui fait bouger le prix d'un point (repris de la version Python).
const MARCHE_DEPART := {
	"Nourriture": [1, 2, 600], "Sucre": [4, 2, 400], "Tabac": [5, 2, 400], "Coton": [3, 2, 400],
	"Fourrures": [4, 2, 350], "Bois": [1, 2, 800], "Minerai": [2, 2, 600], "Argent": [18, 2, 150],
	"Rhum": [11, 1, 300], "Cigares": [11, 1, 300], "Tissu": [11, 1, 300], "Manteaux": [11, 1, 300],
	"Outils": [1, 1, 500], "Mousquets": [2, 1, 500], "Chevaux": [2, 1, 400],
}

## Les candidats à l'émigration : spécialité et poids (plus le poids est grand, plus elle
## est fréquente). La plupart sont des colons libres, parfois un expert.
const IMMIGRANTS := [
	["", 34], ["serviteur", 14], ["criminel", 10],
	["fermier", 3], ["pecheur", 3], ["bucheron", 3], ["mineur", 3], ["argentier", 3],
	# (Pas de trappeur ni de planteurs de tabac, de coton ou de canne : ces savoirs
	# s'apprennent dans le Nouveau Monde, chez les Amérindiens ou au collège. Voir
	# SAVOIRS_DU_NOUVEAU_MONDE.)
	["charpentier", 3], ["forgeron", 3],
	["armurier", 3], ["distillateur", 3], ["tabagiste", 3], ["tisserand", 3], ["pelletier", 3],
	["homme_etat", 3], ["predicateur", 3], ["pionnier", 3], ["eclaireur", 3],
	# Des soldats vétérans : avec leurs mousquets, et parfois aussi des chevaux (dragon).
	["veteran", 3], ["dragon", 1],
]

## Les savoirs qui n'existent pas en Europe (0.18.1) : ni immigrant, ni recrue, ni
## formation. On les apprend chez les Amérindiens, ou d'un maître au collège.
const SAVOIRS_DU_NOUVEAU_MONDE := ["trappeur", "sucrier", "tabaculteur", "cotonnier"]

var tresor := 1000                  # (fixé par la difficulté : voir Jeu.nouvelle_partie)
var impot := 0                      # en pourcentage, prélevé sur les ventes
var marche := {}                    # bien → { "vente", "ecart", "volume", "cumul" }
var quais: Array[Unite] = []        # unités qui attendent au port d'Europe
var navires_au_port: Array[Unite] = []
## Navires en mer : [{ "navire": Unite, "vers": "europe"/"amerique", "tours": n }]
var voyages: Array[Dictionary] = []
## Les CROIX produites par les chapelles de toutes nos colonies. Quand il y en a assez,
## un des trois candidats, chassé d'Europe par l'intolérance religieuse, part de lui-même :
## il apparaît gratuitement sur les quais. Chaque départ rend le suivant plus difficile.
var croix := 0
var immigres_croix := 0
## Canons déjà achetés : chacun rend le suivant plus cher (+100).
var achats_artillerie := 0
## L'IMPÔT DU ROI. Après une grosse vente, le roi exige parfois une hausse : elle attend ici
## la réponse du joueur ({ "nouveau": taux, "bien": marchandise vendue }), vide sinon.
var hausse_proposee := {}
## Les marchandises BOYCOTTÉES (après un refus) : impossible de les vendre ou de les
## acheter en Europe, jusqu'à ce qu'on paie les arriérés.
var boycotts: Array[String] = []
## Les trois candidats proposés au recrutement (spécialités).
var candidats: Array[String] = []
var recrues := 0                    # nombre de recrutements : le prix augmente
var ventes := 0                     # or gagné en tout au marché (pour les objectifs guidés)

var _hasard := RandomNumberGenerator.new()


func _init() -> void:
	_hasard.randomize()
	for bien in MARCHE_DEPART:
		var m: Array = MARCHE_DEPART[bien]
		marche[bien] = {"vente": m[0], "ecart": m[1], "volume": m[2], "cumul": 0}
	for i in 3:
		candidats.append(_tirer_immigrant())


# ------------------------------------------------------------------ marché

func prix_vente(bien: String) -> int:
	return marche[bien]["vente"]


func prix_achat(bien: String) -> int:
	return marche[bien]["vente"] + marche[bien]["ecart"]


## Fait évoluer un prix : quantite > 0 quand le joueur VEND (le prix baisse à force),
## quantite < 0 quand il ACHÈTE (le prix monte). Renvoie un message si le prix a bougé.
func _mouvement_marche(bien: String, quantite: int) -> String:
	var m: Dictionary = marche[bien]
	var plafond: int = MARCHE_DEPART[bien][0] * 3 + 4
	var message := ""
	# Atout de la Hollande : les ventes font baisser les prix deux fois moins vite.
	m["cumul"] += quantite / 2 if Regles.joueur == "hollande" and quantite > 0 else quantite
	while m["cumul"] >= m["volume"]:
		m["cumul"] -= m["volume"]
		if m["vente"] > 1:
			m["vente"] -= 1
			message = "Le prix de %s baisse en Europe (%d)." % [bien.to_lower(), m["vente"]]
	while m["cumul"] <= -m["volume"]:
		m["cumul"] += m["volume"]
		if m["vente"] < plafond:
			m["vente"] += 1
			message = "Le prix de %s monte en Europe (%d)." % [bien.to_lower(), m["vente"]]
	return message


## Vend la cale n° « i » d'un navire. Renvoie un message.
## « quantite » : -1 pour toute la cale, sinon une partie seulement.
func vendre(navire: Unite, i: int, quantite := -1) -> String:
	var cale: Dictionary = navire.marchandises[i]
	if cale["bien"] in boycotts:
		return "%s est boycotté : les marchands de %s refusent d'en acheter." % [cale["bien"], port()]
	var bien: String = cale["bien"]
	var n: int = cale["quantite"] if quantite < 0 else mini(quantite, cale["quantite"])
	cale["quantite"] -= n
	if cale["quantite"] <= 0:
		navire.marchandises.remove_at(i)
	var brut := n * prix_vente(bien)
	var net := brut - brut * impot / 100
	tresor += net
	ventes += net
	var message := "Vente de %d %s : %d pièces d'or" % [n, bien.to_lower(), net]
	if impot > 0:
		message += " (impôt %d %%)" % impot
	message += ". " + _mouvement_marche(bien, n)
	# Après une grosse vente, le roi a parfois besoin d'argent… (l'écran demandera au
	# joueur s'il accepte : voir EcranEurope._demander_hausse).
	if brut >= 300 and impot < 70 and Regles.reglage_ou("hausse_impot", true) and _hasard.randf() < 0.08:
		hausse_proposee = {"nouveau": mini(70, impot + _hasard.randi_range(2, 5)), "bien": bien}
	navire.queue_redraw()
	return message


## Achète une cale (100) d'un bien pour un navire au port. Renvoie un message.
## « quantite » : -1 pour une cale pleine (100), sinon la quantité voulue.
func acheter(navire: Unite, bien: String, quantite := -1) -> String:
	if bien in boycotts:
		return "%s est boycotté : impossible d'en acheter." % bien
	var prix := prix_achat(bien)
	var place := navire.place_pour(bien)
	var n := mini(CALE if quantite < 0 else quantite, mini(place, tresor / prix))
	if place <= 0:
		return "Plus de place dans les cales de ce navire."
	if n <= 0:
		return "Pas assez d'or pour acheter %s (%d pièces l'unité)." % [bien.to_lower(), prix]
	navire.charger(bien, n)
	tresor -= n * prix
	return "Achat de %d %s pour %d pièces d'or. %s" % [n, bien.to_lower(), n * prix, _mouvement_marche(bien, -n)]


## Ce qu'il faut payer au roi pour lever le boycott d'une marchandise (les arriérés).
func prix_levee_boycott(bien: String) -> int:
	return maxi(300, prix_achat(bien) * CALE)


func lever_boycott(bien: String) -> String:
	var prix := prix_levee_boycott(bien)
	if tresor < prix:
		return "Il faut %d pièces d'or pour payer les arriérés." % prix
	tresor -= prix
	boycotts.erase(bien)
	return "Arriérés payés (%d pièces d'or) : le commerce de %s reprend." % [prix, bien.to_lower()]


# ------------------------------------------------------------------ quais et recrutement

## Équipe une unité des quais en achetant directement au marché : 50 mousquets (colon →
## soldat, éclaireur → dragon), 50 chevaux (colon → éclaireur, soldat → dragon) ou des
## outils (colon → pionnier, jusqu'à 100). Renvoie un message.
func equiper(u: Unite, bien: String) -> String:
	if bien in boycotts:
		return "%s est boycotté : impossible d'en acheter." % bien
	var quantite := 0
	var nouveau_type := ""
	match bien:
		"Mousquets":
			if not u.type in ["colon", "eclaireur"]:
				return "Seul un colon ou un éclaireur peut recevoir des mousquets."
			quantite = Colonie.EQUIPEMENT_SOLDAT
			nouveau_type = "soldat" if u.type == "colon" else "dragon"
		"Chevaux":
			if not u.type in ["colon", "soldat"]:
				return "Seul un colon ou un soldat peut recevoir des chevaux."
			quantite = Colonie.EQUIPEMENT_DRAGON
			nouveau_type = "eclaireur" if u.type == "colon" else "dragon"
		"Outils":
			if not u.type in ["colon", "pionnier"]:
				return "Seul un colon ou un pionnier peut prendre des outils."
			quantite = Colonie.OUTILS_PIONNIER_MAX - u.outils
			if quantite <= 0:
				return "Ce pionnier a déjà tous ses outils."
			nouveau_type = "pionnier"
		_:
			return "On ne peut pas équiper une unité avec : %s." % bien.to_lower()
	var cout := quantite * prix_achat(bien)
	if tresor < cout:
		return "Il faut %d pièces d'or pour acheter %d %s." % [cout, quantite, bien.to_lower()]
	tresor -= cout
	if bien == "Outils":
		u.outils += quantite
	u.annuler_ordres()        # (0.18.0) équipée autrement : ses ordres ne valent plus
	u.changer_type(nouveau_type)
	var message := "%d %s achetés (%d pièces d'or) : c'est maintenant un %s." % [quantite, bien.to_lower(), cout,
			u.nom().to_lower()]
	return message + " " + _mouvement_marche(bien, -quantite)


func prix_recrutement() -> int:
	return 200 + 40 * recrues


func _tirer_immigrant() -> String:
	# Les niveaux faciles amènent plus de spécialistes (poids multiplié par « experts ») et
	# moins de serviteurs et de criminels (poids divisé par 2). On calcule les poids, puis
	# on tire au sort comme à une loterie : chaque candidat a autant de billets que son poids.
	var experts: float = Regles.reglage_ou("experts", 1.0)
	var poids: Array[int] = []
	var total := 0
	for c in IMMIGRANTS:
		var p: float = c[1]
		if c[0] in ["serviteur", "criminel"]:
			p /= 2.0 if experts > 1.0 else 1.0
		elif c[0] != "":
			p *= experts
		poids.append(maxi(1, roundi(p)))
		total += poids[-1]
	var tirage := _hasard.randi_range(1, total)
	var choix := ""
	for i in IMMIGRANTS.size():
		tirage -= poids[i]
		if tirage <= 0:
			choix = IMMIGRANTS[i][0]
			break
	# William Brewster choisit les immigrants : plus de criminels ni de serviteurs.
	if choix in ["criminel", "serviteur"] and Congres.a("brewster"):
		return ""
	return choix


## Ce que devient un candidat une fois recruté : [rôle de l'unité, spécialité].
## Les experts arrivent ÉQUIPÉS, comme dans l'original : le pionnier avec ses outils,
## l'éclaireur avec ses chevaux, le vétéran avec ses mousquets (et ses chevaux s'il est dragon).
## Les autres débarquent en simples colons, avec leur spécialité.
static func recrue(candidat: String) -> Array:
	match candidat:
		"pionnier":
			return ["pionnier", "pionnier"]
		"eclaireur":
			return ["eclaireur", "eclaireur"]
		"veteran":
			return ["soldat", "veteran"]
		"dragon":
			return ["dragon", "veteran"]
	return ["colon", candidat]


## FORMER un expert, comme dans l'original : on paie une école de La Rochelle pour qu'un
## spécialiste parte (plus cher qu'un recrutement, mais on choisit le métier).
const FORMATION := {
	"fermier": 1100, "pecheur": 1000, "bucheron": 700, "mineur": 600, "argentier": 1500,
	"charpentier": 900, "forgeron": 1050, "armurier": 1300, "distillateur": 1050, "tabagiste": 1100,
	"tisserand": 1050, "pelletier": 950, "pionnier": 1200, "eclaireur": 1000, "veteran": 2000,
	"predicateur": 1500, "homme_etat": 2000,
}


func former(specialite: String, fabrique: Callable) -> String:
	var prix: int = FORMATION[specialite]
	if tresor < prix:
		return "Pas assez d'or pour former ce spécialiste (%d pièces)." % prix
	tresor -= prix
	var r := recrue(specialite)
	var u: Unite = fabrique.call(r[0], r[1])
	quais.append(u)
	return "Formation terminée : %s vous attend sur les quais (%d pièces d'or)." % [u.nom(), prix]


## Recrute le candidat n° « i ». « fabrique » crée l'unité (fournie par le jeu, qui
## connaît la couleur de la nation). Renvoie un message.
func recruter(i: int, fabrique: Callable) -> String:
	var prix := prix_recrutement()
	if tresor < prix:
		return "Pas assez d'or pour recruter (%d pièces)." % prix
	tresor -= prix
	recrues += 1
	var r := recrue(candidats[i])
	candidats[i] = _tirer_immigrant()
	# (Un pionnier reçoit ses 100 outils à sa création : voir Unite._init.)
	var u: Unite = fabrique.call(r[0], r[1])
	quais.append(u)
	return "Recrutement : %s vous attend sur les quais (%d pièces d'or)." % [u.nom(), prix]


## Un candidat choisi GRATUITEMENT (Fontaine de Jouvence) : il rejoint les quais, et
## un nouveau candidat prend sa place. Renvoie l'unité.
func accueillir(i: int, fabrique: Callable) -> Unite:
	var r := recrue(candidats[i])
	candidats[i] = _tirer_immigrant()
	var u: Unite = fabrique.call(r[0], r[1])
	quais.append(u)
	return u


## Croix nécessaires pour le prochain immigrant.
func seuil_croix() -> int:
	var seuil := 20 + 6 * immigres_croix
	# L'impôt colonial : plus il est lourd, moins on vient s'installer (voir Gouvernement).
	if Gouvernement.actuel != null:
		seuil = roundi(seuil * Gouvernement.actuel.multiplicateur_croix())
	# Atout de l'Angleterre : un tiers de croix en moins.
	return seuil * 2 / 3 if Regles.joueur == "angleterre" else seuil


## Ajoute les croix du tour. Si le seuil est atteint, un candidat (au hasard parmi les
## trois) s'embarque gratuitement. Renvoie un message, ou "" s'il ne se passe rien.
func ajouter_croix(n: int, fabrique: Callable) -> String:
	croix += n
	if croix < seuil_croix():
		return ""
	croix -= seuil_croix()
	immigres_croix += 1
	var i := _hasard.randi_range(0, candidats.size() - 1)
	var r := recrue(candidats[i])
	candidats[i] = _tirer_immigrant()
	var u: Unite = fabrique.call(r[0], r[1])
	quais.append(u)
	return "Fuyant l'intolérance religieuse, un %s attend sur les quais de %s !" % [u.nom().to_lower(), port()]


# ------------------------------------------------------------------ arsenal et chantier naval

## Ce qu'on peut acheter au roi : l'artillerie et les navires (prix de l'original).
const NAVIRES_A_VENDRE := {"caravelle": 1000, "marchand": 2000, "galion": 3000, "corsaire": 2000, "fregate": 5000}


func prix_achat_unite(type: String) -> int:
	if type == "artillerie":
		return 500 + 100 * achats_artillerie
	return NAVIRES_A_VENDRE[type]


## Achète une unité : un navire attend au port, un canon sur les quais.
func acheter_unite(type: String, fabrique: Callable) -> String:
	var prix := prix_achat_unite(type)
	if tresor < prix:
		return "Pas assez d'or (%d pièces)." % prix
	tresor -= prix
	var u: Unite = fabrique.call(type, "")
	if u.est_navire():
		navires_au_port.append(u)
		return "%s acheté (%d pièces d'or) : il vous attend au port." % [u.nom(), prix]
	achats_artillerie += 1
	quais.append(u)
	return "%s achetée (%d pièces d'or) : elle vous attend sur les quais." % [u.nom(), prix]


# ------------------------------------------------------------------ traversées

## Un navire quitte la carte pour l'Europe (il emporte cargaison et passagers).
func partir_pour_europe(navire: Unite) -> void:
	voyages.append({"navire": navire, "vers": "europe", "tours": duree_traversee()})


## Un navire quitte le port d'Europe pour le Nouveau Monde.
func partir_pour_amerique(navire: Unite) -> void:
	navires_au_port.erase(navire)
	voyages.append({"navire": navire, "vers": "amerique", "tours": duree_traversee()})


## Fin de tour : les navires avancent. Renvoie les navires qui arrivent en Amérique
## (le jeu les remet sur la carte), ceux qui arrivent en Europe (le jeu ouvre alors
## l'écran du port) et des messages.
func avancer_voyages() -> Dictionary:
	var arrives_amerique: Array[Unite] = []
	var arrives_europe: Array[Unite] = []
	var messages: Array[String] = []
	# Les trésors vendus : [navire, valeur, impôt en %, gain net, l'unité du convoi].
	# (Le jeu annonce chaque vente dans une fenêtre, et retire l'unité de sa liste.)
	var tresors: Array = []
	for v in voyages.duplicate():
		v["tours"] -= 1
		if v["tours"] > 0:
			continue
		voyages.erase(v)
		var navire: Unite = v["navire"]
		if v["vers"] == "europe":
			navires_au_port.append(navire)
			arrives_europe.append(navire)
			messages.append("%s est arrivée à %s." % [navire.nom(), port()])
			# Un trésor à bord : il est vendu, impôt déduit.
			for p in navire.cargaison.duplicate():
				if p.type == "tresor":
					var net: int = p.valeur - p.valeur * impot / 100
					tresor += net
					navire.cargaison.erase(p)
					p.transporteur = null
					tresors.append([navire, p.valeur, impot, net, p])
					messages.append("Le trésor de %d pièces arrive à %s : il rapporte %d pièces d'or (impôt du roi : %d %%)." % [
							p.valeur, port(), net, impot])
		else:
			arrives_amerique.append(navire)
			messages.append("%s est de retour dans le Nouveau Monde." % navire.nom())
	return {"amerique": arrives_amerique, "europe": arrives_europe, "messages": messages, "tresors": tresors}
