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

const PORT := "La Rochelle"
const DUREE_TRAVERSEE := 3      # tours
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
	["fermier", 3], ["pecheur", 3], ["bucheron", 3], ["trappeur", 3], ["mineur", 3], ["argentier", 3],
	["sucrier", 3], ["tabaculteur", 3], ["cotonnier", 3], ["charpentier", 3], ["forgeron", 3],
	["armurier", 3], ["distillateur", 3], ["tabagiste", 3], ["tisserand", 3], ["pelletier", 3],
	["homme_etat", 3], ["predicateur", 3], ["pionnier", 3], ["eclaireur", 3],
]

var tresor := 1000
var impot := 0                      # en pourcentage, prélevé sur les ventes
var marche := {}                    # bien → { "vente", "ecart", "volume", "cumul" }
var quais: Array[Unite] = []        # unités qui attendent au port d'Europe
var navires_au_port: Array[Unite] = []
## Navires en mer : [{ "navire": Unite, "vers": "europe"/"amerique", "tours": n }]
var voyages: Array[Dictionary] = []
## Les trois candidats proposés au recrutement (spécialités).
var candidats: Array[String] = []
var recrues := 0                    # nombre de recrutements : le prix augmente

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
	m["cumul"] += quantite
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
func vendre(navire: Unite, i: int) -> String:
	var cale: Dictionary = navire.marchandises[i]
	navire.marchandises.remove_at(i)
	var bien: String = cale["bien"]
	var n: int = cale["quantite"]
	var brut := n * prix_vente(bien)
	var net := brut - brut * impot / 100
	tresor += net
	var message := "Vente de %d %s : %d pièces d'or" % [n, bien.to_lower(), net]
	if impot > 0:
		message += " (impôt %d %%)" % impot
	message += ". " + _mouvement_marche(bien, n)
	# Après une grosse vente, le roi a parfois besoin d'argent…
	if brut >= 300 and impot < 70 and _hasard.randf() < 0.08:
		var avant := impot
		impot = mini(70, impot + _hasard.randi_range(2, 5))
		message += " Le roi porte l'impôt de %d %% à %d %% !" % [avant, impot]
	navire.queue_redraw()
	return message


## Achète une cale (100) d'un bien pour un navire au port. Renvoie un message.
func acheter(navire: Unite, bien: String) -> String:
	var prix := prix_achat(bien)
	var place := navire.place_pour(bien)
	var n := mini(CALE, mini(place, tresor / prix))
	if place <= 0:
		return "Plus de place dans les cales de ce navire."
	if n <= 0:
		return "Pas assez d'or pour acheter %s (%d pièces l'unité)." % [bien.to_lower(), prix]
	navire.charger(bien, n)
	tresor -= n * prix
	return "Achat de %d %s pour %d pièces d'or. %s" % [n, bien.to_lower(), n * prix, _mouvement_marche(bien, -n)]


# ------------------------------------------------------------------ quais et recrutement

func prix_recrutement() -> int:
	return 200 + 40 * recrues


func _tirer_immigrant() -> String:
	var total := 0
	for c in IMMIGRANTS:
		total += c[1]
	var tirage := _hasard.randi_range(1, total)
	for c in IMMIGRANTS:
		tirage -= c[1]
		if tirage <= 0:
			return c[0]
	return ""


## Recrute le candidat n° « i ». « fabrique » crée l'unité (fournie par le jeu, qui
## connaît la couleur de la nation). Renvoie un message.
func recruter(i: int, fabrique: Callable) -> String:
	var prix := prix_recrutement()
	if tresor < prix:
		return "Pas assez d'or pour recruter (%d pièces)." % prix
	tresor -= prix
	recrues += 1
	var specialite := candidats[i]
	candidats[i] = _tirer_immigrant()
	var u: Unite = fabrique.call("colon", specialite)
	quais.append(u)
	return "Recrutement : %s vous attend sur les quais (%d pièces d'or)." % [u.nom(), prix]


# ------------------------------------------------------------------ traversées

## Un navire quitte la carte pour l'Europe (il emporte cargaison et passagers).
func partir_pour_europe(navire: Unite) -> void:
	voyages.append({"navire": navire, "vers": "europe", "tours": DUREE_TRAVERSEE})


## Un navire quitte le port d'Europe pour le Nouveau Monde.
func partir_pour_amerique(navire: Unite) -> void:
	navires_au_port.erase(navire)
	voyages.append({"navire": navire, "vers": "amerique", "tours": DUREE_TRAVERSEE})


## Fin de tour : les navires avancent. Renvoie la liste des navires qui arrivent
## en Amérique (le jeu les remet sur la carte) et des messages.
func avancer_voyages() -> Dictionary:
	var arrives_amerique: Array[Unite] = []
	var messages: Array[String] = []
	for v in voyages.duplicate():
		v["tours"] -= 1
		if v["tours"] > 0:
			continue
		voyages.erase(v)
		var navire: Unite = v["navire"]
		if v["vers"] == "europe":
			navires_au_port.append(navire)
			messages.append("%s est arrivée à %s." % [navire.nom(), PORT])
		else:
			arrives_amerique.append(navire)
			messages.append("%s est de retour dans le Nouveau Monde." % navire.nom())
	return {"amerique": arrives_amerique, "messages": messages}
