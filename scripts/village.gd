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
## La CAPITALE de la tribu (une par tribu, comme dans l'original) : plus de guerriers,
## mieux défendue, plus riche, plus de terres. Si elle tombe, toute la tribu se soumet.
var capitale := false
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
	return "%s des %s%s" % [String(GENRES[genre]["nom"]).capitalize(), nom_tribu(), " (capitale)" if capitale else ""]


## La défense du village (multipliée par ce que valent l'attaquant et le terrain).
func defense() -> float:
	return float(GENRES[genre]["defense"]) * (1.5 if capitale else 1.0)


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


## L'infobulle du village sur la carte (souris immobile dessus, tribu rencontrée) :
## ses relations, son enseignement, son commerce, et ce qu'on peut y faire.
## « prix_produit » : le prix de 100 de ce qu'il vend (calculé par Amerindiens).
func infobulle(prix_produit: int) -> String:
	var l := PackedStringArray()
	l.append(titre())
	# --- les relations
	l.append("Relations : ils sont %s (colère %d / 100)." % [Regles.humeur(alarme), int(alarme)])
	if Congres.a("minuit"):
		l.append("Leurs terres : cédées sans paiement (Peter Minuit).")
	else:
		l.append("Leurs terres : %d or la case autour du village." % prix_terre())
	if capitale:
		l.append("La capitale de la tribu : mieux défendue. Si elle tombe, toute la tribu se soumet.")
	if mission:
		l.append("Une mission y est établie : ils s'apaisent, et des convertis vous rejoignent.")
	var armes := PackedStringArray()
	if mousquets >= Brave.EQUIPEMENT:
		armes.append("armés de mousquets")
	if chevaux >= Brave.EQUIPEMENT:
		armes.append("à cheval")
	if not armes.is_empty():
		l.append("Leurs guerriers sont %s." % " et ".join(armes))
	# --- l'enseignement
	l.append("")
	if not visite:
		l.append("Enseignement et commerce : encore inconnus. Envoyez-y un éclaireur ou un colon.")
	else:
		var metier := String(Regles.SPECIALITES[competence]["nom"]).to_lower()
		if instruit:
			l.append("Enseignement : %s (ils ont déjà formé un colon)." % metier)
		else:
			l.append("Enseignement : %s. Un colon libre ou un serviteur peut l'apprendre :" % metier)
			l.append("    faites-le entrer dans le village.")
		# --- le commerce
		var envies := PackedStringArray()
		for d in desirs:
			envies.append(d.to_lower())
		l.append("Ils désirent : %s (ils les paient mieux)." % ", ".join(envies))
		l.append("Ils vendent : %s (100 pour %d or)." % [produit.to_lower(), prix_produit])
		l.append("Leur or : %s." % ("%d pièces" % tresor if tresor > 0 else "aucun, ils ne peuvent rien acheter"))
	# --- ce qu'on peut y faire
	l.append("")
	if not parle:
		l.append("• Éclaireur : parler au chef (cadeau, renseignements).")
	l.append("• Chariot ou navire chargé : vendre, acheter, offrir un cadeau.")
	if not mission:
		l.append("• Prédicateur : fonder une mission.")
	return "\n".join(l)


func _draw() -> void:
	# Même principe que les toits des colonies : les peintures et fanions sont gris dans
	# la planche, et prennent ici la couleur de la tribu.
	Habitats.dessiner(self, Habitats.CAMPEMENT + GENRES[genre]["colonne"], Regles.TRIBUS[tribu]["couleur"])
	if capitale:
		# La capitale : un grand panache de plumes, en haut à droite (rouge et or).
		var p := Vector2(TAILLE - 8, 1)
		draw_rect(Rect2(p + Vector2(-1, 0), Vector2(8, 11)), Color(0.06, 0.05, 0.04))
		draw_rect(Rect2(p, Vector2(2, 9)), Color(0.85, 0.15, 0.1))
		draw_rect(Rect2(p + Vector2(2, 0), Vector2(2, 9)), Color(1, 0.82, 0.2))
		draw_rect(Rect2(p + Vector2(4, 0), Vector2(2, 9)), Color(0.85, 0.15, 0.1))
	if mission:
		# Une petite croix blanche cerclée de noir, en haut à gauche.
		draw_rect(Rect2(2, 0, 5, 11), Color(0.06, 0.05, 0.04))
		draw_rect(Rect2(0, 2, 9, 5), Color(0.06, 0.05, 0.04))
		draw_rect(Rect2(3, 1, 3, 9), Color.WHITE)
		draw_rect(Rect2(1, 3, 7, 3), Color.WHITE)
