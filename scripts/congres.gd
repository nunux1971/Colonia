## Le CONGRÈS CONTINENTAL et ses PÈRES FONDATEURS.
##
## Comme dans l'original : les cloches de toutes nos colonies servent aussi à convaincre
## de grands personnages de rejoindre la cause. On choisit un candidat parmi cinq (un par
## domaine : commerce, politique, militaire, religion, exploration) ; quand assez de
## cloches sont réunies, il entre au Congrès et son effet dure jusqu'à la fin de la partie.
##
## Les effets sont lus un peu partout dans le jeu avec  Congres.a("jefferson")  :
## une fonction « static » qui interroge le Congrès de la partie en cours (Congres.actuel).
class_name Congres
extends RefCounted

const DOMAINES := ["Commerce", "Politique", "Militaire", "Religion", "Exploration"]
const PERES := {
	"smith": {"nom": "Adam Smith", "domaine": "Commerce", "effet": "Permet de construire les usines (+50 % de production)."},
	"stuyvesant": {"nom": "Peter Stuyvesant", "domaine": "Commerce", "effet": "Permet de construire des douanes."},
	"minuit": {"nom": "Peter Minuit", "domaine": "Commerce", "effet": "Les Amérindiens cèdent leurs terres sans paiement."},
	"dewitt": {"nom": "Jan de Witt", "domaine": "Commerce",
			"effet": "Nos navires peuvent vendre leurs marchandises dans les ports des colonies rivales en paix (prix européen, sans impôt ni boycott)."},
	"fugger": {"nom": "Jakob Fugger", "domaine": "Commerce", "effet": "Les prix européens retrouvent leur niveau d'origine."},
	"jefferson": {"nom": "Thomas Jefferson", "domaine": "Politique", "effet": "+20 % de cloches."},
	"paine": {"nom": "Thomas Paine", "domaine": "Politique", "effet": "Les cloches augmentent du taux d'impôt royal."},
	"bolivar": {"nom": "Simón Bolívar", "domaine": "Politique", "effet": "+20 % de soutien dans toutes les colonies."},
	"franklin": {"nom": "Benjamin Franklin", "domaine": "Politique", "effet": "Les rivaux acceptent toujours la paix."},
	"washington": {"nom": "George Washington", "domaine": "Militaire", "effet": "Toute victoire fait un vétéran."},
	"revere": {"nom": "Paul Revere", "domaine": "Militaire",
			"effet": "Sans garnison, les colons prennent les mousquets de l'entrepôt pour se défendre."},
	"cortes": {"nom": "Hernán Cortés", "domaine": "Militaire",
			"effet": "Le roi transporte nos trésors sans prendre sa part ; les cités pillées livrent plus d'or."},
	"drake": {"nom": "Francis Drake", "domaine": "Militaire", "effet": "Corsaires +50 % au combat."},
	"jones": {"nom": "John Paul Jones", "domaine": "Militaire", "effet": "Une frégate rejoint votre flotte."},
	"penn": {"nom": "William Penn", "domaine": "Religion", "effet": "+50 % de croix."},
	"brewster": {"nom": "William Brewster", "domaine": "Religion",
			"effet": "Plus de criminels ni de serviteurs parmi les immigrants."},
	"brebeuf": {"nom": "Jean de Brébeuf", "domaine": "Religion",
			"effet": "Les missions apaisent mieux les tribus et convertissent deux fois plus."},
	"sepulveda": {"nom": "Juan Ginés de Sepúlveda", "domaine": "Religion",
			"effet": "Une victoire contre un village amérindien amène souvent un converti."},
	"lascasas": {"nom": "Bartolomé de las Casas", "domaine": "Religion",
			"effet": "Tous les convertis deviennent des colons libres."},
	"pocahontas": {"nom": "Pocahontas", "domaine": "Religion", "effet": "Toutes les tribus oublient leur colère."},
	"desoto": {"nom": "Hernando de Soto", "domaine": "Exploration",
			"effet": "Les ruines rapportent toujours quelque chose ; nos unités à terre voient plus loin."},
	"hudson": {"nom": "Henry Hudson", "domaine": "Exploration", "effet": "+100 % de fourrures récoltées."},
	"lasalle": {"nom": "Cavelier de La Salle", "domaine": "Exploration",
			"effet": "Toute colonie de 3 habitants reçoit une palissade."},
	"magellan": {"nom": "Fernand de Magellan", "domaine": "Exploration",
			"effet": "Traversées plus courtes d'un tour, navires +1 mouvement."},
	"coronado": {"nom": "Francisco de Coronado", "domaine": "Exploration", "effet": "Les colonies rivales sont révélées."},
}

## Le Congrès de la partie en cours (remplacé à chaque nouvelle partie ou chargement).
static var actuel: Congres

var jeu: Jeu
var membres: Array[String] = []
## Le candidat qu'on cherche à convaincre ("" = pas encore choisi) et les cloches réunies.
var candidat := ""
var cloches := 0
var _hasard := RandomNumberGenerator.new()


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	actuel = self
	_hasard.randomize()


## Le père fondateur « cle » siège-t-il au Congrès ?
static func a(cle: String) -> bool:
	return actuel != null and cle in actuel.membres


## Cloches nécessaires pour le prochain : de plus en plus à chaque nouveau membre.
func cout() -> int:
	return 40 + 60 * membres.size()


## Un candidat au hasard par domaine (parmi ceux qui ne siègent pas encore).
func candidats_possibles() -> Array[String]:
	var liste: Array[String] = []
	for domaine in DOMAINES:
		var choix: Array[String] = []
		for cle in PERES:
			if PERES[cle]["domaine"] == domaine and not cle in membres:
				choix.append(cle)
		if not choix.is_empty():
			liste.append(choix[_hasard.randi_range(0, choix.size() - 1)])
	return liste


## Les cloches du tour. Renvoie un message si un père fondateur rejoint le Congrès.
func tour(cloches_du_tour: int) -> String:
	cloches += cloches_du_tour
	var message := ""
	if candidat != "" and cloches >= cout():
		cloches -= cout()
		var cle := candidat
		membres.append(cle)
		candidat = ""
		_appliquer(cle)
		message = "%s rejoint le Congrès continental ! %s" % [PERES[cle]["nom"], PERES[cle]["effet"]]
	# Effets qui agissent à chaque tour.
	if a("lasalle"):
		for c in jeu.colonies:
			if c.population() >= 3 and not "palissade" in c.construits:
				c.construits.append("palissade")
				c.queue_redraw()
	if a("coronado"):
		for c in jeu.colonies_rivales:
			jeu.brouillard.reveler(c.case, 1)
	return message


## Les effets immédiats, au moment où le père fondateur arrive.
func _appliquer(cle: String) -> void:
	match cle:
		"fugger":
			for bien in jeu.europe.marche:
				jeu.europe.marche[bien]["vente"] = Europe.MARCHE_DEPART[bien][0]
				jeu.europe.marche[bien]["cumul"] = 0
		"bolivar":
			for c in jeu.colonies:
				c.cloches += c.population() * Colonie.CLOCHES_PAR_COLON / 5
		"lascasas":
			# Les convertis deviennent des colons libres : sur la carte et dans les colonies.
			for u in jeu.unites:
				if u.specialite == "converti":
					u.specialite = ""
					u.queue_redraw()
			for c in jeu.colonies:
				for h in c.habitants:
					if h.specialite == "converti":
						h.specialite = ""
				c.queue_redraw()
		"pocahontas":
			for v in jeu.amerindiens.villages:
				v.alarme = 0.0
		"jones":
			var fregate := jeu.creer_unite("fregate", jeu.carte.depart)
			fregate.case_depart_europe = jeu.carte.depart
		"coronado":
			for c in jeu.colonies_rivales:
				jeu.brouillard.reveler(c.case, 2)


func rapport() -> String:
	var lignes := PackedStringArray()
	if membres.is_empty():
		lignes.append("Aucun père fondateur ne siège encore au Congrès.")
	else:
		lignes.append("Membres du Congrès :")
		for cle in membres:
			lignes.append("  · %s : %s" % [PERES[cle]["nom"], PERES[cle]["effet"]])
	lignes.append("")
	if candidat != "":
		lignes.append("Candidat : %s — %d / %d cloches." % [PERES[candidat]["nom"], cloches, cout()])
	else:
		lignes.append("Aucun candidat choisi (%d cloches en réserve)." % cloches)
	return "\n".join(lignes)
