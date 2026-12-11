## Un VILLAGE amérindien sur la carte.
##
## Comme Colonie, c'est un Node2D qui se dessine lui-même : la base (tipis, maisons longues
## ou pyramide) puis, par-dessus, les parties teintées à la couleur de la tribu.
## Les règles qui concernent TOUS les villages (tour de jeu, colère, raids…) sont dans
## amerindiens.gd ; ici, on ne garde que ce qui décrit UN village.
class_name Village
extends Node2D

const TAILLE := 32

## Les trois genres de villages (repris de la version Python) :
##   « or » : trésor du village au départ (au hasard entre les deux bornes) ;
##   « braves » : combien de victoires il faut pour le détruire ;
##   « butin » : or trouvé dans les ruines ;  « defense » : force en combat ;
##   « colonne » : rang du dessin parmi les habitats amérindiens (voir habitats.gd) ;
##   « terres » : rayon des terres qui lui appartiennent ; « prix » : prix de base d'une case.
const GENRES := {
	"camp": {"nom": "campement", "or": [80, 300], "braves": 2, "butin": [50, 250], "defense": 1.0, "colonne": 0,
			"terres": 1, "prix": 60},
	"village": {"nom": "village", "or": [200, 600], "braves": 3, "butin": [150, 600], "defense": 1.5, "colonne": 1,
			"terres": 1, "prix": 120},
	"ville": {"nom": "cité", "or": [800, 2500], "braves": 5, "butin": [1500, 5000], "defense": 2.0, "colonne": 2,
			"terres": 2, "prix": 250},
}


var case: Vector2i
var tribu: String          # clé dans Regles.TRIBUS : "iroquois", "inca"…
var genre: String          # "camp", "village" ou "ville"
## Ce que le village enseigne à un colon libre (une clé de Regles.SPECIALITES).
var competence := "fermier"
## Ce que le village produit (et vendra, plus tard, au commerce).
var produit := "Fourrures"
## Les trois marchandises qu'il désire le plus.
var desirs: Array[String] = []
## La COLÈRE du village, de 0 (amicaux) à 100 (hostiles). Voir Regles.humeur().
var alarme := 0.0
var tresor := 0
var tresor_max := 0
## Victoires encore nécessaires pour détruire le village.
var braves := 2
var parle := false         # un éclaireur a déjà parlé au chef
var instruit := false      # le village a déjà formé un colon
var visite := false        # on sait ce qu'il enseigne et ce qu'il désire
var mission := false       # un prédicateur y a fondé une mission
var chevaux := 0           # chevaux et mousquets acquis (voir Brave : 25 pour équiper)
var mousquets := 0
## Les cases qui appartiennent au village (autour de lui). Pour y travailler, une colonie
## doit les acheter ou les prendre (voir Amerindiens.revendiquer).
var terres: Array[Vector2i] = []


func _init(case_village: Vector2i, tribu_village: String) -> void:
	case = case_village
	tribu = tribu_village
	genre = Regles.TRIBUS[tribu]["genre"]
	braves = GENRES[genre]["braves"]
	position = Vector2(case * TAILLE)


func nom_tribu() -> String:
	return Regles.TRIBUS[tribu]["nom"]


## Prix d'une case de leurs terres : plus ils sont fâchés, plus c'est cher.
func prix_terre() -> int:
	if Congres.a("minuit"):
		return 0                      # Peter Minuit : ils cèdent leurs terres sans paiement
	return int(GENRES[genre]["prix"]) + 10 * (int(alarme) / 10)


## « Village des Iroquois », « Cité des Incas »…
func titre() -> String:
	return "%s des %s" % [String(GENRES[genre]["nom"]).capitalize(), nom_tribu()]


## Ce qu'on sait du village, en une ligne (rien de précis avant la première visite).
func description() -> String:
	var texte := "%s — ils sont %s." % [titre(), Regles.humeur(alarme)]
	if visite:
		var envies := PackedStringArray()
		for d in desirs:
			envies.append(d.to_lower())
		texte += "\nIls enseignent : %s.  Ils désirent : %s." % [
				String(Regles.SPECIALITES[competence]["nom"]).to_lower(), ", ".join(envies)]
		if instruit:
			texte += "\n(Ils ont déjà transmis leur savoir.)"
	if mission:
		texte += "\nUne mission y est établie."
	var equipement := PackedStringArray()
	if mousquets >= Brave.EQUIPEMENT:
		equipement.append("des mousquets")
	if chevaux >= Brave.EQUIPEMENT:
		equipement.append("des chevaux")
	if not equipement.is_empty():
		texte += "\nIls possèdent %s." % " et ".join(equipement)
	return texte


func _draw() -> void:
	# Même principe que les toits des colonies : les peintures et fanions sont gris dans
	# la planche, et prennent ici la couleur de la tribu.
	Habitats.dessiner(self, Habitats.CAMPEMENT + GENRES[genre]["colonne"], Regles.TRIBUS[tribu]["couleur"])
	if mission:
		# Une petite croix blanche cerclée de noir, en haut à gauche.
		draw_rect(Rect2(2, 0, 5, 11), Color(0.06, 0.05, 0.04))
		draw_rect(Rect2(0, 2, 9, 5), Color(0.06, 0.05, 0.04))
		draw_rect(Rect2(3, 1, 3, 9), Color.WHITE)
		draw_rect(Rect2(1, 3, 7, 3), Color.WHITE)
