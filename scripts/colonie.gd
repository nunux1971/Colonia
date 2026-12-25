## Une COLONIE sur la carte.
##
## Elle contient le MODÈLE ÉCONOMIQUE de la colonie (habitants et leurs postes, entrepôt,
## constructions, calcul de la production) et se dessine sur la carte : maisons, toits à la
## couleur de la nation, population ; le nom est un Label enfant.
## L'AFFICHAGE détaillé est fait par l'écran de colonie (ecran_colonie.gd), qui ne fait
## qu'appeler les fonctions de cette classe : la logique reste ici, à un seul endroit.
class_name Colonie
extends Node2D

const TAILLE := 32


var nom: String
## À qui appartient la colonie : "" = le joueur, sinon une nation rivale.
var proprietaire := ""
## Pour les colonies rivales : compte les tours jusqu'à l'arrivée d'un nouvel habitant.
var minuteur := 0
var case: Vector2i
var couleur_nation: Color
var tour_fondation: int
## Les habitants, avec leur poste de travail (voir habitant.gd).
var habitants: Array[Habitant] = []
## L'entrepôt : marchandise → quantité (rempli dans _init).
var entrepot := {}
## Constructions terminées (clés de Regles.PROJETS) et construction en cours.
var construits: Array[String] = []
var projet := "docks"
var marteaux := 0
var cloches := 0
## Les nouvelles de la colonie au dernier tour (naissance, chantier fini, élève formé…) :
## l'écran de colonie les affiche à l'ouverture. (Pas sauvegardées : c'est passager.)
var nouvelles := PackedStringArray()
## Les ALERTES montrées sur la carte, au-dessus de la colonie : [icône, texte]…
## L'icône est un bien (« Nourriture », « Outils »…) ou « portes ». Voir actualiser_alertes.
var alertes: Array = []
## Les cases dont le dessin a changé pendant le tour (un filon épuisé) : le jeu les
## redessine, puis vide la liste.
var cases_a_redessiner: Array[Vector2i] = []
## Les réglages de la DOUANE (si elle est construite) : les marchandises qu'elle ne vend
## PAS, et la quantité à garder dans l'entrepôt (elle vend ce qui dépasse).
var douane_exclus: Array[String] = ["Nourriture", "Outils", "Mousquets", "Chevaux"]
var douane_garder := 50
## Le bâtiment en GRÈVE ce tour ("" = aucun) : une colonie très mécontente (satisfaction −3)
## s'arrête parfois de travailler. Voir Gouvernement.
var greve := ""
## Les ateliers qui manquaient de matière première au dernier tour (clé → vrai) : on
## n'annonce une pénurie qu'au tour où elle COMMENCE (0.28.0), pas à chaque tour.
var _penuries := {}

## Équipement d'une unité : déposé au stock quand elle entre, repris quand on l'équipe aux portes.
const EQUIPEMENT_SOLDAT := 50       # mousquets : colon → soldat
const EQUIPEMENT_DRAGON := 50       # chevaux : soldat → dragon, colon → éclaireur
const OUTILS_PIONNIER_MAX := 100    # un pionnier complet porte 100 outils
const OUTILS_PIONNIER_MIN := 20     # il en faut au moins 20 pour un travail

## Les 8 cases autour de la colonie, en décalages par rapport à son centre.
const VOISINES := [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]


func _init(nom_colonie: String, case_colonie: Vector2i, couleur: Color, tour_actuel: int) -> void:
	nom = nom_colonie
	case = case_colonie
	couleur_nation = couleur
	tour_fondation = tour_actuel
	for bien in Regles.MARCHANDISES:
		entrepot[bien] = 0
	position = Vector2(case * TAILLE)
	_creer_etiquette()


## Le nom est un nœud enfant (Label) avec un z_index élevé : il passe ainsi
## AU-DESSUS des unités et des navires voisins, alors que les maisons restent dessous.
var _etiquette: Label


## Montre ou cache le nom. Comme il passe au-dessus de tout (z_index 10), il passerait
## aussi au-dessus du brouillard : le jeu le cache tant que la case n'est pas explorée.
func montrer_nom(oui: bool) -> void:
	if _etiquette:
		_etiquette.visible = oui


func _creer_etiquette() -> void:
	var etiquette := Label.new()
	_etiquette = etiquette
	etiquette.text = nom
	etiquette.z_index = 10
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# La boîte du texte : 4 cases de large, centrée sous la colonie.
	etiquette.position = Vector2(-1.5 * TAILLE, TAILLE - 3)
	etiquette.size = Vector2(4 * TAILLE, 14)
	# Police pixel à sa taille ×1 : c'est la caméra qui l'agrandit, avec la carte.
	etiquette.add_theme_font_size_override("font_size", ThemeJeu.PETITE)
	etiquette.add_theme_color_override("font_color", Color.WHITE)
	etiquette.add_theme_color_override("font_outline_color", Color.BLACK)
	etiquette.add_theme_constant_override("outline_size", 2)
	# Le texte ne doit pas « attraper » les clics de souris destinés à la carte.
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(etiquette)


func population() -> int:
	return habitants.size()


func capacite() -> int:
	if "entrepot_agrandi" in construits:
		return Regles.CAPACITE_ENTREPOT * 3
	return Regles.CAPACITE_ENTREPOT * (2 if "entrepot" in construits else 1)


# ------------------------------------------------------------------ arrivée d'une unité

## Une unité s'installe dans la colonie : elle devient habitant, et son équipement
## (mousquets du soldat, outils du pionnier) va à l'entrepôt. On lui trouve un poste.
## Renvoie un petit texte décrivant ce qui a été déposé (vide s'il n'y a rien).
## « occupees » : les cases déjà exploitées par d'autres colonies (voir jeu.gd).
func accueillir(u: Unite, carte: DonneesCarte, brouillard: Brouillard, occupees: Dictionary) -> String:
	var depot := ""
	match u.type:
		"soldat":
			entrepot["Mousquets"] += EQUIPEMENT_SOLDAT
			depot = "+%d mousquets à l'entrepôt" % EQUIPEMENT_SOLDAT
		"eclaireur":
			entrepot["Chevaux"] += EQUIPEMENT_DRAGON
			depot = "+%d chevaux à l'entrepôt" % EQUIPEMENT_DRAGON
		"dragon":
			entrepot["Mousquets"] += EQUIPEMENT_SOLDAT
			entrepot["Chevaux"] += EQUIPEMENT_DRAGON
			depot = "+%d mousquets et +%d chevaux à l'entrepôt" % [EQUIPEMENT_SOLDAT, EQUIPEMENT_DRAGON]
		"pionnier":
			entrepot["Outils"] += u.outils
			if u.outils > 0:
				depot = "+%d outils à l'entrepôt" % u.outils
	# Comme dans l'original : il redevient un simple colon, mais garde sa spécialité.
	var h := Habitant.new(u.specialite)
	habitants.append(h)
	placement_automatique(h, carte, brouillard, occupees)
	queue_redraw()
	return depot


## Place un habitant sur la case libre qui donne le plus de nourriture ; s'il n'y en a
## plus, sur la case libre qui rapporte le plus (bois, minerai…) ; sinon dans un atelier
## qui a encore de la place (avant, il allait toujours chez le charpentier, même complet).
func placement_automatique(h: Habitant, carte: DonneesCarte, brouillard: Brouillard, occupees: Dictionary) -> void:
	var meilleure := Vector2i.ZERO
	var meilleure_nourriture := 0
	var autre := Vector2i.ZERO
	var autre_n := 0
	for d in VOISINES:
		if statut_case(d, carte, brouillard, occupees) != "" or habitant_sur(d) != null:
			continue
		var c: Vector2i = case + d
		var r := Regles.rendement_case(carte, c.x, c.y)
		var n: int = r.get("Nourriture", 0)
		if n > meilleure_nourriture:
			meilleure = d
			meilleure_nourriture = n
		var b := Regles.meilleur_bien(r)
		if r.get(b, 0) > autre_n:
			autre = d
			autre_n = r.get(b, 0)
	if meilleure_nourriture > 0:
		h.affecter_case(meilleure.x, meilleure.y, "Nourriture")
		return
	if autre_n > 0:
		var c: Vector2i = case + autre
		h.affecter_case(autre.x, autre.y, Regles.meilleur_bien(Regles.rendement_case(carte, c.x, c.y)))
		return
	for cle in ["charp", "hotel", "forge", "tisser", "tabagie", "distil", "pellet", "armu", "chapelle"]:
		if affecter_batiment(h, cle) == "":
			return
	h.affecter_batiment("charp")      # (au pire, tout est plein : un de plus chez le charpentier)


# ------------------------------------------------------------------ placer au mieux

## « Placer au mieux » (bouton de l'écran de colonie) : répartit tous les habitants,
## sauf les maîtres d'école, comme le ferait un joueur prudent :
##   1. chaque expert à son métier (le forgeron à la forge, le bûcheron en forêt…) ;
##   2. assez de nourriture pour que personne n'ait faim ;
##   3. du bois et un charpentier, pour que le chantier avance ;
##   4. un colon à l'hôtel de ville (des cloches) ;
##   5. les autres sur les cases qui rapportent le plus.
## « interdites » : les cases qu'on ne peut pas prendre (exploitées par une autre colonie,
## terres amérindiennes non achetées). Renvoie un résumé de la production obtenue.
func placer_au_mieux(carte: DonneesCarte, brouillard: Brouillard, interdites: Dictionary) -> String:
	var a_placer: Array[Habitant] = []
	for h in habitants:
		if not (h.poste == "batiment" and h.batiment == "ecole"):
			h.poste = ""                  # tout le monde quitte son poste…
			a_placer.append(h)
	# … puis on les replace, dans l'ordre des priorités.
	# 1. Les experts des ateliers, dans leur bâtiment.
	for h in a_placer.duplicate():
		for cle in Regles.METIERS_BATIMENTS:
			if Regles.METIERS_BATIMENTS[cle] == h.specialite and affecter_batiment(h, cle) == "":
				a_placer.erase(h)
				break
	# 2. Les experts des champs, sur la meilleure case pour leur bien.
	for h in a_placer.duplicate():
		for bien in Regles.METIERS_CASES:
			if Regles.METIERS_CASES[bien] == h.specialite:
				var d := _meilleure_case(carte, brouillard, interdites, h, bien)
				if d != Vector2i(99, 99):
					h.affecter_case(d.x, d.y, bien)
					a_placer.erase(h)
				break
	# 3. La nourriture : fermiers et pêcheurs d'abord, puis ceux qui sont faits pour
	# les champs (convertis, criminels, serviteurs), puis les autres.
	var ordre := ["fermier", "pecheur", "converti", "criminel", "serviteur", ""]
	a_placer.sort_custom(func(x: Habitant, y: Habitant) -> bool:
		var ix := ordre.find(x.specialite)
		var iy := ordre.find(y.specialite)
		return (ix if ix >= 0 else 99) < (iy if iy >= 0 else 99))
	while not a_placer.is_empty() and rapport(carte)["net"]["Nourriture"] < 0:
		var h: Habitant = a_placer[0]
		var d := _meilleure_case(carte, brouillard, interdites, h, "Nourriture")
		if d == Vector2i(99, 99):
			break
		h.affecter_case(d.x, d.y, "Nourriture")
		a_placer.remove_at(0)
	# 4. Le chantier : du bois, et quelqu'un pour en faire des marteaux.
	if projet != "" and not a_placer.is_empty() and batiment_disponible("charp"):
		if rapport(carte)["prod"]["Bois"] < 3:
			var bucheron := _le_moins_savant(a_placer)
			var d := _meilleure_case(carte, brouillard, interdites, bucheron, "Bois")
			if d != Vector2i(99, 99):
				bucheron.affecter_case(d.x, d.y, "Bois")
				a_placer.erase(bucheron)
		if not a_placer.is_empty() and dans_batiment("charp").is_empty():
			var ouvrier := _le_plus_libre(a_placer)
			if affecter_batiment(ouvrier, "charp") == "":
				a_placer.erase(ouvrier)
	# 5. Des cloches.
	if not a_placer.is_empty() and dans_batiment("hotel").is_empty():
		var orateur := _le_plus_libre(a_placer)
		if affecter_batiment(orateur, "hotel") == "":
			a_placer.erase(orateur)
	# 6. Les autres : la case qui rapporte le plus ; sinon un atelier qui a sa matière.
	for h in a_placer:
		var d := _meilleure_case(carte, brouillard, interdites, h, "")
		if d != Vector2i(99, 99):
			var c: Vector2i = case + d
			h.affecter_case(d.x, d.y, Regles.meilleur_bien(Regles.rendement_case(carte, c.x, c.y)))
			continue
		var place := false
		for cle in ["charp", "hotel", "forge", "tisser", "tabagie", "distil", "pellet", "armu", "chapelle"]:
			if affecter_batiment(h, cle) == "":
				place = true
				break
		if not place:
			h.affecter_batiment("charp")      # (au pire : un de plus chez le charpentier)
	queue_redraw()
	var net: Dictionary = rapport(carte)["net"]
	return "Colons répartis : nourriture %+d, bois %+d, marteaux %+d, cloches %+d par tour." % [
			net["Nourriture"], net["Bois"], net["Marteaux"], net["Cloches"]]


## La case libre la plus productive pour ce bien (« » : pour le bien qui rapporte le
## plus), en comptant le savoir de l'habitant. Vector2i(99, 99) : aucune case.
func _meilleure_case(carte: DonneesCarte, brouillard: Brouillard, interdites: Dictionary,
		h: Habitant, bien: String) -> Vector2i:
	var meilleure := Vector2i(99, 99)
	var meilleur_score := 0
	for d in VOISINES:
		var c: Vector2i = case + d
		if interdites.has(c) or habitant_sur(d) != null or statut_case(d, carte, brouillard, {}) != "":
			continue
		var r := Regles.rendement_case(carte, c.x, c.y)
		var b := bien if bien != "" else Regles.meilleur_bien(r)
		var n: int = r.get(b, 0)
		if n <= 0:
			continue
		if b == "Nourriture":
			if (h.specialite == "pecheur" and carte.est_eau(c.x, c.y)) or (h.specialite == "fermier" and not carte.est_eau(c.x, c.y)):
				n += 2
		elif Regles.METIERS_CASES.get(b, "") == h.specialite:
			n *= 2
		if h.specialite == "converti" and b in ["Nourriture", "Fourrures", "Sucre", "Tabac", "Coton"]:
			n += 1
		if n > meilleur_score:
			meilleure = d
			meilleur_score = n
	return meilleure


## Pour un travail des champs : de préférence un criminel, un serviteur ou un converti.
func _le_moins_savant(liste: Array[Habitant]) -> Habitant:
	for s in ["criminel", "serviteur", "converti", ""]:
		for h in liste:
			if h.specialite == s:
				return h
	return liste[0]


## Pour un atelier : de préférence un colon libre (un criminel y travaille mal).
func _le_plus_libre(liste: Array[Habitant]) -> Habitant:
	for s in ["", "serviteur", "converti", "criminel"]:
		for h in liste:
			if h.specialite == s:
				return h
	return liste[0]


# ------------------------------------------------------------------ alertes

## Ce qui ne va pas (ou ira bientôt mal) dans la colonie, pour l'afficher sur la carte :
## famine, entrepôt bientôt plein, chantier bloqué ou à l'arrêt, unités aux portes.
## « aux_portes » : le nombre d'unités qui attendent des ordres sur la case.
func actualiser_alertes(carte: DonneesCarte, aux_portes: int) -> void:
	var avant := alertes.size()
	alertes = []
	var r := rapport(carte)
	var net: Dictionary = r["net"]
	if net["Nourriture"] < 0:
		alertes.append(["Nourriture", "Famine : il manque %d de nourriture par tour (réserve : %d)." % [
				-net["Nourriture"], entrepot["Nourriture"]]])
	for bien in Regles.MARCHANDISES:
		if bien != "Nourriture" and net[bien] > 0 and entrepot[bien] + net[bien] > capacite():
			alertes.append([bien, "Entrepôt plein au prochain tour : %s (le surplus sera perdu)." % bien.to_lower()])
			break
	if projet != "":
		var p: Dictionary = Regles.PROJETS[projet]
		if marteaux >= p["marteaux"] and entrepot["Outils"] < p["outils"]:
			alertes.append(["Outils", "Chantier bloqué : il manque %d outils pour %s." % [
					p["outils"] - entrepot["Outils"], p["nom"]]])
		elif marteaux >= p["marteaux"] and population() < p["pop"]:
			alertes.append(["Marteaux", "Chantier bloqué : il faut %d habitants pour %s." % [p["pop"], p["nom"]]])
		elif net["Marteaux"] <= 0:
			alertes.append(["Marteaux", "Chantier à l'arrêt : personne ne fait de marteaux (bois + charpentier)."])
	elif not projets_possibles(carte).is_empty():
		alertes.append(["Marteaux", "Aucune construction en cours : choisissez-en une dans l'écran de la colonie."])
	# Un atelier qui manque de matière première (le charpentier sans bois…).
	for cle in r["batiments"]:
		var entree: String = Regles.BATIMENTS[cle]["entree"]
		var b: Array = r["batiments"][cle]
		if entree != "" and not dans_batiment(cle).is_empty() and b[0] < b[1]:
			alertes.append([entree, "%s : il manque %s (%d au lieu de %d)." % [nom_batiment(cle),
					_du(entree), b[0], b[1]]])
			break
	if aux_portes > 0:
		alertes.append(["portes", "%d unité%s attend%s vos ordres aux portes." % [aux_portes,
				"s" if aux_portes > 1 else "", "ent" if aux_portes > 1 else ""]])
	if alertes.size() != avant or not alertes.is_empty():
		queue_redraw()


## Un habitant quitte la colonie : il sort comme simple colon (avec sa spécialité).
## Pour en refaire un soldat ou un pionnier, on l'équipe aux portes (voir equiper).
func faire_sortir(h: Habitant) -> Dictionary:
	habitants.erase(h)
	queue_redraw()
	return {"type": "colon", "specialite": h.specialite,
			"message": "Un colon sort de la colonie. Glissez-lui des mousquets ou des outils pour l'équiper."}


## Équipe une unité qui attend aux portes avec des marchandises du stock :
##   - 50 mousquets font d'un colon un soldat ;
##   - 50 chevaux font d'un soldat un dragon, et d'un colon un éclaireur ;
##   - 50 mousquets font aussi d'un éclaireur un dragon ;
##   - des outils (20 au moins, 100 au plus) font d'un colon un pionnier,
##     ou complètent les outils d'un pionnier.
## Renvoie un message (réussite ou refus).
func equiper(u: Unite, bien: String) -> String:
	match bien:
		"Mousquets":
			# colon → soldat ; éclaireur → dragon
			if not u.type in ["colon", "eclaireur"]:
				return "Seul un colon ou un éclaireur peut recevoir des mousquets."
			if entrepot["Mousquets"] < EQUIPEMENT_SOLDAT:
				return "Il faut %d mousquets pour armer une unité." % EQUIPEMENT_SOLDAT
			entrepot["Mousquets"] -= EQUIPEMENT_SOLDAT
			u.annuler_ordres()        # (0.18.0) équipée autrement : ses ordres ne valent plus
			u.changer_type("soldat" if u.type == "colon" else "dragon")
			return "L'unité prend les armes : c'est maintenant un %s." % u.nom().to_lower()
		"Chevaux":
			# colon → éclaireur ; soldat → dragon
			if not u.type in ["colon", "soldat"]:
				return "Seul un colon ou un soldat peut recevoir des chevaux."
			if entrepot["Chevaux"] < EQUIPEMENT_DRAGON:
				return "Il faut %d chevaux pour monter une unité." % EQUIPEMENT_DRAGON
			entrepot["Chevaux"] -= EQUIPEMENT_DRAGON
			u.annuler_ordres()
			u.changer_type("eclaireur" if u.type == "colon" else "dragon")
			return "L'unité monte à cheval : c'est maintenant un %s." % u.nom().to_lower()
		"Outils":
			if not u.type in ["colon", "pionnier"]:
				return "Seul un colon ou un pionnier peut prendre des outils."
			var pris := mini(OUTILS_PIONNIER_MAX - u.outils, entrepot["Outils"])
			if u.type == "colon" and pris < OUTILS_PIONNIER_MIN:
				return "Il faut au moins %d outils pour faire un pionnier." % OUTILS_PIONNIER_MIN
			if pris <= 0:
				return "Ce pionnier a déjà tous ses outils."
			entrepot["Outils"] -= pris
			u.outils += pris
			u.annuler_ordres()
			u.changer_type("pionnier")
			return "Le pionnier prend %d outils (il en a maintenant %d)." % [pris, u.outils]
	return "On ne peut pas équiper une unité avec : %s." % bien.to_lower()


## L'inverse : l'unité rend une partie de son équipement à l'entrepôt.
## (Dans les deux sens, l'unité perd ses ordres : un pionnier fortifié en attendant ses
## outils ne reste pas fortifié quand il les reçoit.)
##   quoi = "Mousquets" : soldat → colon, dragon → éclaireur ;
##   quoi = "Chevaux"   : dragon → soldat, éclaireur → colon ;
##   quoi = "Outils"    : pionnier → colon (tous ses outils).
func desequiper(u: Unite, quoi: String) -> String:
	match quoi:
		"Mousquets":
			if not u.type in ["soldat", "dragon"]:
				return "Cette unité n'a pas de mousquets."
			entrepot["Mousquets"] += EQUIPEMENT_SOLDAT
			u.annuler_ordres()
			u.changer_type("colon" if u.type == "soldat" else "eclaireur")
		"Chevaux":
			if not u.type in ["dragon", "eclaireur"]:
				return "Cette unité n'a pas de chevaux."
			entrepot["Chevaux"] += EQUIPEMENT_DRAGON
			u.annuler_ordres()
			u.changer_type("soldat" if u.type == "dragon" else "colon")
		"Outils":
			if u.type != "pionnier":
				return "Cette unité n'a pas d'outils."
			entrepot["Outils"] += u.outils
			u.outils = 0
			u.annuler_ordres()
			u.changer_type("colon")
		_:
			return ""
	return "%s rendu%s à l'entrepôt : c'est maintenant un %s." % [quoi, "s", u.nom().to_lower()]


# ------------------------------------------------------------------ cases autour

## Peut-on travailler sur la case située au décalage « d » ? Renvoie la raison du refus,
## ou une chaîne vide si c'est possible.
func statut_case(d: Vector2i, carte: DonneesCarte, brouillard: Brouillard, occupees: Dictionary) -> String:
	var c: Vector2i = case + d
	if not carte.dans_la_carte(c.x, c.y):
		return "hors de la carte"
	# (Pour les colonies rivales, gérées par l'ordinateur, il n'y a pas de brouillard : null.)
	if brouillard != null and not brouillard.est_explore(c):
		return "case inconnue"
	if occupees.has(c):
		return "exploitée par %s" % occupees[c]
	if carte.est_eau(c.x, c.y) and not "docks" in construits:
		return "il faut des docks pour pêcher"
	if Regles.rendement_case(carte, c.x, c.y).is_empty():
		return "case improductive"
	return ""


func habitant_sur(d: Vector2i) -> Habitant:
	for h in habitants:
		if h.travaille_sur_case(d.x, d.y):
			return h
	return null


## Envoie un habitant travailler sur une case. Renvoie un message d'erreur, ou "".
func affecter_case(h: Habitant, d: Vector2i, carte: DonneesCarte, brouillard: Brouillard,
		occupees: Dictionary) -> String:
	var refus := statut_case(d, carte, brouillard, occupees)
	if refus != "":
		return "Case indisponible : %s." % refus
	var autre := habitant_sur(d)
	if autre != null and autre != h:
		return "Un colon travaille déjà sur cette case."
	if h.travaille_sur_case(d.x, d.y):
		return ""
	var c: Vector2i = case + d
	h.affecter_case(d.x, d.y, Regles.meilleur_bien(Regles.rendement_case(carte, c.x, c.y)))
	return ""


## Change le bien produit sur une case (on passe au suivant dans la liste de la case).
func changer_bien(h: Habitant, carte: DonneesCarte) -> void:
	var c: Vector2i = case + Vector2i(h.dx, h.dy)
	var biens := Regles.rendement_case(carte, c.x, c.y).keys()
	if biens.size() > 1:
		h.bien = biens[(biens.find(h.bien) + 1) % biens.size()]


# ------------------------------------------------------------------ bâtiments

func dans_batiment(cle: String) -> Array[Habitant]:
	var liste: Array[Habitant] = []
	for h in habitants:
		if h.poste == "batiment" and h.batiment == cle:
			liste.append(h)
	return liste


## Le NIVEAU d'un bâtiment : 0 s'il n'existe pas encore, puis 1, 2 ou 3 selon les
## constructions faites (voir Regles.NIVEAUX : maison → atelier → usine).
func niveau_batiment(cle: String) -> int:
	var niveau := 0
	for etape in Regles.NIVEAUX[cle]:
		if etape[0] == "" or etape[0] in construits:
			niveau += 1
		else:
			break
	return niveau


## Son nom au niveau atteint (« Maison du forgeron », « Forge », « Fonderie »…).
func nom_batiment(cle: String) -> String:
	var niveaux: Array = Regles.NIVEAUX[cle]
	return niveaux[maxi(0, niveau_batiment(cle) - 1)][1]


## Ce qu'il faut construire pour l'avoir (« » s'il existe déjà).
func construction_requise(cle: String) -> String:
	if niveau_batiment(cle) > 0:
		return ""
	return Regles.PROJETS[Regles.NIVEAUX[cle][0][0]]["nom"]


func batiment_disponible(cle: String) -> bool:
	return niveau_batiment(cle) > 0


## Nombre de places : 3, sauf l'école (1 maître, 2 au collège, 3 à l'université).
func places_batiment(cle: String) -> int:
	return niveau_batiment(cle) if cle == "ecole" else Regles.PLACES_PAR_BATIMENT


## Défense de la colonie : palissade ×2, fort ×2,5, forteresse ×3.
func defense() -> float:
	if "forteresse" in construits:
		return 3.0
	if "fort" in construits:
		return 2.5
	if "palissade" in construits:
		return 2.0
	return 1.0


## Le nom de la défense (pour les messages), ou "".
func nom_defense() -> String:
	for cle in ["forteresse", "fort", "palissade"]:
		if cle in construits:
			return Regles.PROJETS[cle]["nom"]
	return ""


## Envoie un habitant travailler dans un bâtiment. Renvoie un message d'erreur, ou "".
func affecter_batiment(h: Habitant, cle: String) -> String:
	if not batiment_disponible(cle):
		return "Il faut d'abord construire : %s." % construction_requise(cle)
	var occupants := dans_batiment(cle)
	if h in occupants:
		return ""
	var places := places_batiment(cle)
	if occupants.size() >= places:
		return "%s est complet (%d place%s)." % [nom_batiment(cle), places, "s" if places > 1 else ""]
	if cle == "ecole":
		if not Regles.NIVEAU_SAVOIR.has(h.specialite):
			return "Seul un expert peut enseigner."
		if Regles.NIVEAU_SAVOIR[h.specialite] > niveau_batiment("ecole"):
			return "Pour enseigner ce savoir, il faut %s." % ("un collège" if Regles.NIVEAU_SAVOIR[h.specialite] == 2
					else "une université")
	h.affecter_batiment(cle)
	return ""


# ------------------------------------------------------------------ production

## Cloches nécessaires par habitant pour un soutien à l'indépendance de 100 %.
const CLOCHES_PAR_COLON := 200


## Le SOUTIEN À L'INDÉPENDANCE (en %) : les cloches accumulées, rapportées à la population.
## Plus la colonie grandit, plus il faut de cloches pour la garder acquise à la cause.
func soutien() -> int:
	if population() == 0:
		return 0
	return mini(100, cloches * 100 / (population() * CLOCHES_PAR_COLON))


## Les « Fils de la Liberté » travaillent avec ardeur : +1 par travailleur à 50 % de
## soutien, +2 à 100 % (comme dans l'original).
## À l'inverse, trop de TORIES (les colons fidèles au roi) freinent le travail : au-delà
## d'un seuil qui dépend de la difficulté (6 en Conquistador), −1 par travailleur, et −2
## au-delà du double. Une grande colonie a donc besoin de cloches !
func bonus_liberte() -> int:
	var s := soutien()
	if s >= 100:
		return 2
	if s >= 50:
		return 1
	return -penalite_tories()


## Le nombre de tories : les colons qui ne soutiennent pas l'indépendance.
func tories() -> int:
	return population() - population() * soutien() / 100


## 0, 1 ou 2 (voir bonus_liberte).
func penalite_tories() -> int:
	var seuil: int = Regles.reglage("tories")
	var t := tories()
	if t > 2 * seuil:
		return 2
	if t > seuil:
		return 1
	return 0

## Ce qu'un ouvrier produit dans un bâtiment, comme dans l'original : un colon libre
## produit le taux normal (3), un expert le double (6), un serviteur 2, un criminel 1.
func _taux_ouvrier(h: Habitant, cle: String, taux: int) -> int:
	if h.specialite == Regles.METIERS_BATIMENTS.get(cle, "-"):
		return taux * 2
	match h.specialite:
		"serviteur", "converti":      # un converti, peu habitué aux ateliers, comme un serviteur
			return taux * 2 / 3
		"criminel":
			return taux / 3
	return taux


## La case de la colonie produit toute seule : de la nourriture et un second bien.
func rendement_centre(carte: DonneesCarte) -> Dictionary:
	var r := Regles.rendement_case(carte, case.x, case.y)
	var res := {"Nourriture": maxi(2, r.get("Nourriture", 0))}
	var autre := ""
	for bien in r:
		if bien != "Nourriture" and (autre == "" or r[bien] > r[autre]):
			autre = bien
	if autre != "":
		res[autre] = r[autre]
	return res


## Calcule ce que la colonie produit et consomme en un tour, sans rien modifier.
## Renvoie un dictionnaire :
##   prod, cons, net : bien → quantité (net = prod − cons)
##   batiments       : clé → [production réelle, production possible]
##   cases           : décalage (Vector2i) → [bien, quantité]
func rapport(carte: DonneesCarte) -> Dictionary:
	var prod := {}
	var cons := {}
	for bien in Regles.MARCHANDISES + Regles.PRODUITS_SPECIAUX:
		prod[bien] = 0
		cons[bien] = 0

	var centre := rendement_centre(carte)
	for bien in centre:
		prod[bien] += centre[bien]

	var cases := {}
	var bonus := bonus_liberte()
	# La SATISFACTION (impôt colonial, liberté, tories) : +10 % de production par point,
	# −10 % par point négatif — sauf la nourriture, qui joue sur la croissance.
	var satisfaction := Gouvernement.satisfaction(self)
	var facteur := Gouvernement.multiplicateur(satisfaction)
	var recolte := {}                  # ce que les cases produisent, bien par bien
	for h in habitants:
		if h.poste == "case":
			var c: Vector2i = case + Vector2i(h.dx, h.dy)
			var n: int = Regles.rendement_case(carte, c.x, c.y).get(h.bien, 0)
			# Un expert dans son métier : +2 pour le fermier et le pêcheur, le double sinon.
			if n > 0 and h.specialite == Regles.metier(h, carte, case):
				n = n + 2 if h.specialite in ["fermier", "pecheur"] else n * 2
			# Un converti connaît la terre : +1 aux champs, à la pêche, à la chasse et aux
			# plantations (comme dans l'original).
			if n > 0 and h.specialite == "converti" and h.bien in ["Nourriture", "Fourrures", "Sucre", "Tabac", "Coton"]:
				n += 1
			if n > 0:
				n = maxi(1, n + bonus)       # les tories ralentissent, sans tout arrêter
			if h.bien == "Fourrures" and Congres.a("hudson"):
				n *= 2                       # Henry Hudson : fourrures doublées
			prod[h.bien] += n
			recolte[h.bien] = recolte.get(h.bien, 0) + n
			cases[Vector2i(h.dx, h.dy)] = [h.bien, n]
	if satisfaction != 0:
		for bien in recolte:
			if bien != "Nourriture":
				prod[bien] += roundi(recolte[bien] * facteur) - recolte[bien]

	cons["Nourriture"] += Regles.NOURRITURE_PAR_COLON * population()

	# Les bâtiments, dans l'ordre de production : chacun ne transforme que la matière
	# première disponible (stock + production du tour − ce qui est déjà consommé).
	var batiments := {}
	for cle in Regles.ORDRE_PRODUCTION:
		var b: Dictionary = Regles.BATIMENTS[cle]
		if not batiment_disponible(cle):
			batiments[cle] = [0, 0]
			continue
		# Niveau 2 et plus (atelier, scierie, église…) : chaque ouvrier produit le double.
		var niveau := niveau_batiment(cle)
		var double := 2 if niveau >= 2 else 1
		var possible: int = b.get("base", 0) * double
		for h in dans_batiment(cle):
			possible += maxi(1, _taux_ouvrier(h, cle, b["taux"]) * double + bonus)
		if cle == "hotel":
			# Presse +50 %, journal +50 %, Jefferson +20 %, Paine + le taux d'impôt.
			var multiplicateur := 1.0 + (0.5 if "imprimerie" in construits else 0.0) \
					+ (0.5 if "journal" in construits else 0.0)
			if Congres.a("jefferson"):
				multiplicateur += 0.2
			if Congres.a("paine"):
				multiplicateur += Congres.actuel.jeu.europe.impot / 100.0
			possible = int(possible * multiplicateur)
		if cle == "chapelle" and Congres.a("penn"):
			possible = possible * 3 / 2      # William Penn : +50 % de croix
		if satisfaction != 0:
			possible = roundi(possible * facteur)
		if cle == greve:
			possible = 0                     # en grève : rien ce tour
		# Une usine (niveau 3) : ses ouvriers PEUVENT produire 50 % de plus…
		if niveau >= 3:
			possible = possible * 3 / 2
		# … mais on ne produit jamais plus que la matière première disponible : une
		# unité de matière donne une unité de produit (12 minerais → 12 outils).
		var produit := possible
		if b["entree"] != "":
			var dispo: int = entrepot[b["entree"]] + prod[b["entree"]] - cons[b["entree"]]
			produit = clampi(dispo, 0, possible)
			cons[b["entree"]] += produit
		prod[b["sortie"]] += produit
		batiments[cle] = [produit, possible]

	# L'IMPÔT COLONIAL fait sonner des cloches (« pas de taxation sans représentation ») :
	# voir Gouvernement.cloches.
	prod["Cloches"] += Gouvernement.cloches(self)

	# L'ÉLEVAGE, comme dans l'original : à partir de 2 chevaux, le troupeau s'agrandit
	# quand la colonie a de la nourriture EN TROP ; chaque poulain mange 1 de nourriture.
	# Au plus 1 poulain par tranche de 10 chevaux (+1), et jamais plus de la moitié du
	# surplus : il en reste pour faire grandir la colonie.
	var poulains := poulains_du_tour(prod["Nourriture"] - cons["Nourriture"])
	prod["Chevaux"] += poulains
	cons["Nourriture"] += poulains

	var net := {}
	for bien in prod:
		net[bien] = prod[bien] - cons[bien]
	return {"prod": prod, "cons": cons, "net": net, "batiments": batiments, "cases": cases,
			"poulains": poulains, "satisfaction": satisfaction}


## La nourriture qu'il faut accumuler pour qu'un colon naisse : 200, 10 % de moins par
## point de satisfaction (10 % de plus par point négatif).
func nourriture_croissance() -> int:
	return roundi(Regles.NOURRITURE_CROISSANCE * (1.0 - 0.1 * Gouvernement.satisfaction(self)))


## Combien de chevaux naissent ce tour, avec ce surplus de nourriture (voir rapport).
func poulains_du_tour(surplus: int) -> int:
	var troupeau: int = entrepot["Chevaux"]
	if troupeau < 2 or surplus <= 0 or troupeau >= capacite():
		return 0
	var n := mini(troupeau / 10 + 1, (surplus + 1) / 2)
	return clampi(n, 0, capacite() - troupeau)


## Fin de tour : applique la production, la croissance et les constructions.
## Renvoie { "evenements": [textes…], "naissances": nombre de nouveaux colons,
##           "croix": croix produites (elles vont à l'Europe : voir Europe.ajouter_croix) }.
func tour(carte: DonneesCarte) -> Dictionary:
	var evenements: Array[String] = []
	# Un chantier devenu impossible (des docks loin de l'eau, dans une ancienne partie) :
	# on passe au premier chantier possible.
	if projet != "" and not projet in projets_possibles(carte):
		var possibles := projets_possibles(carte)
		projet = possibles[0] if not possibles.is_empty() else ""
	var naissances := 0
	var r := rapport(carte)
	evenements.append_array(_annoncer_penuries(r))
	for bien in Regles.MARCHANDISES:
		entrepot[bien] += r["net"][bien]
	# Les filons d'argent s'épuisent à force d'être exploités.
	for h in habitants:
		if h.poste == "case" and h.bien == "Argent":
			var c: Vector2i = case + Vector2i(h.dx, h.dy)
			var res := carte.ressource_en(c.x, c.y)
			if res > 0 and Regles.RESSOURCES[res]["bien"] == "Argent" and carte.exploiter_filon(c.x, c.y):
				evenements.append("Le filon d'argent de %s est épuisé !" % nom)
				cases_a_redessiner.append(c)
	marteaux += r["prod"]["Marteaux"]
	cloches += r["prod"]["Cloches"]

	# Famine
	if entrepot["Nourriture"] < 0:
		entrepot["Nourriture"] = 0
		if population() > 1:
			habitants.pop_back()
			evenements.append("Famine à %s : un colon est mort de faim !" % nom)
		else:
			evenements.append("%s manque de nourriture : la famine menace !" % nom)

	# Croissance
	if entrepot["Nourriture"] >= nourriture_croissance():
		entrepot["Nourriture"] -= nourriture_croissance()
		naissances += 1
		evenements.append("%s prospère : un nouveau colon est né !" % nom)

	# Apprentissage sur le tas : un colon libre qui pratique un métier peut en devenir
	# expert. Sa chance grandit avec l'expérience : 0,05 % par tour de pratique, jusqu'à 5 %
	# par tour (au bout de 100 tours). En moyenne, il faut une quarantaine de tours.
	for h in habitants:
		var m := Regles.metier(h, carte, case)
		if h.specialite != "" or m == "" or m in Regles.METIERS_SAVANTS:
			continue
		if m != h.metier_pratique:          # nouveau métier : on repart de zéro
			h.metier_pratique = m
			h.experience = 0
		h.experience = mini(h.experience + 1, 200)
		# Sur une case à ressource (de son bien), on apprend deux fois plus vite.
		var chance := mini(h.experience, 100) / 2000.0
		if h.poste == "case":
			var c: Vector2i = case + Vector2i(h.dx, h.dy)
			var res := carte.ressource_en(c.x, c.y)
			if res > 0 and Regles.RESSOURCES[res]["bien"] == h.bien:
				chance *= 2
		if randf() < chance:
			h.specialite = m
			h.experience = 0
			evenements.append("%s : à force de pratique, un colon libre devient %s !" % [nom,
					String(Regles.SPECIALITES[m]["nom"]).to_lower()])

	# L'école : chaque maître forme un élève en DUREE_ENSEIGNEMENT tours.
	evenements.append_array(_enseigner())

	# Construction
	var unite_construite := ""
	if projet != "":
		var p: Dictionary = Regles.PROJETS[projet]
		if marteaux >= p["marteaux"]:
			if population() < p["pop"]:
				marteaux = p["marteaux"]
				evenements.append("%s : il faut %d habitants pour bâtir : %s." % [nom, p["pop"], p["nom"]])
			elif entrepot["Outils"] < p["outils"]:
				marteaux = p["marteaux"]
				evenements.append("%s : %s attend %d outils." % [nom, p["nom"], p["outils"] - entrepot["Outils"]])
			else:
				entrepot["Outils"] -= p["outils"]
				marteaux -= p["marteaux"]
				if p.has("unite"):
					# Une unité : le jeu la fera apparaître sur la case de la colonie.
					unite_construite = p["unite"]
					evenements.append("%s a fabriqué : %s !" % [nom, p["nom"]])
				else:
					construits.append(projet)
					evenements.append("%s a terminé : %s !" % [nom, p["nom"]])
				# (0.28.0) Le chantier S'ARRÊTE : c'est au joueur de choisir la suite. Avant,
				# la colonie enchaînait d'elle-même sur un autre bâtiment.
				projet = ""
				if not projets_possibles(carte).is_empty():
					evenements.append("%s ne construit plus rien : choisissez la prochaine construction dans l'écran de la colonie." % nom)

	# Entrepôt plein : le surplus est perdu (sauf la nourriture).
	var perdus: Array[String] = []
	for bien in Regles.MARCHANDISES:
		if bien != "Nourriture" and entrepot[bien] > capacite():
			perdus.append("%d %s" % [entrepot[bien] - capacite(), bien.to_lower()])
			entrepot[bien] = capacite()
	if not perdus.is_empty():
		evenements.append("Entrepôt de %s plein : %s perdus." % [nom, ", ".join(perdus)])

	queue_redraw()
	return {"evenements": evenements, "naissances": naissances, "croix": r["prod"]["Croix"],
			"cloches": r["prod"]["Cloches"], "unite": unite_construite}


## Les PÉNURIES (0.28.0) : un atelier où travaillent des colons, mais qui n'a pas assez de
## matière première pour eux (un charpentier sans bois, un forgeron sans minerai…). On
## l'annonce au tour où la pénurie commence, puis on se tait tant qu'elle dure.
func _annoncer_penuries(r: Dictionary) -> Array[String]:
	var annonces: Array[String] = []
	var maintenant := {}
	for cle in r["batiments"]:
		var entree: String = Regles.BATIMENTS[cle]["entree"]
		var b: Array = r["batiments"][cle]
		if entree == "" or dans_batiment(cle).is_empty() or b[0] >= b[1]:
			continue
		maintenant[cle] = true
		if not _penuries.has(cle):
			var sortie := String(Regles.BATIMENTS[cle]["sortie"]).to_lower()
			if b[0] == 0:
				annonces.append("%s n'a plus %s : %s est à l'arrêt (plus %s)." % [nom, _de(entree),
						_le(nom_batiment(cle)), _de(sortie)])
			else:
				annonces.append("%s manque %s : %s ne fait que %s au lieu de %d." % [nom, _de(entree),
						_le(nom_batiment(cle)), _nombre(b[0], sortie), b[1]])
	_penuries = maintenant
	return annonces


## « de bois », « d'outils » (en minuscules).
static func _de(bien: String) -> String:
	var mot := bien.to_lower()
	return ("d'" if mot.left(1) in ["a", "e", "i", "o", "u", "h", "é"] else "de ") + mot


## « du bois », « des outils », « des fourrures » (en minuscules).
static func _du(bien: String) -> String:
	var mot := bien.to_lower()
	return ("des " if mot in ["fourrures", "outils", "mousquets", "cigares", "manteaux", "chevaux"] else "du ") + mot


## Un bien au singulier quand il n'y en a qu'un (« 1 marteau », « 1 outil »).
static func _nombre(n: int, bien: String) -> String:
	var mot := bien.to_lower()
	if n == 1 and (mot.ends_with("x") or mot.ends_with("s")) and mot != "bois":
		mot = mot.left(mot.length() - 1)
	return "%d %s" % [n, mot]


## « la charpenterie », « l'atelier de tissage », « la forge » : le nom d'un bâtiment
## avec son article. (Les noms de NIVEAUX : Charpenterie, Atelier de charpentier,
## Scierie, Forge, Fonderie…) Masculins : atelier, comptoir, entrepôt ; sinon féminin.
static func _le(nom_bat: String) -> String:
	var mot := nom_bat.left(1).to_lower() + nom_bat.substr(1)
	if mot.left(1) in ["a", "e", "i", "o", "u", "h", "é"]:
		return "l'" + mot
	if mot.begins_with("comptoir") or mot.begins_with("magasin"):
		return "le " + mot
	return "la " + mot


## Ce qu'un maître d'école enseigne, comme dans l'original : un petit criminel devient
## serviteur, un serviteur devient colon libre, un colon libre prend la spécialité du maître.
## Les plus « bas » passent en premier. Renvoie les nouvelles.
## Un maître qui n'a personne à former le fait savoir UNE fois (0.18.1), le tour où il
## aurait dû finir sa leçon : on pense ainsi à le remettre au travail ailleurs.
func _enseigner() -> Array[String]:
	var annonces: Array[String] = []
	var maitres := dans_batiment("ecole")
	for maitre in maitres:
		maitre.enseignement += 1
		if maitre.enseignement < Regles.DUREE_ENSEIGNEMENT:
			continue
		# (DUREE : il vient de finir sa leçon ; DUREE + 1 : il attendait depuis une sauvegarde
		# d'avant la 0.18.1 ; au-delà, il attendait déjà et on l'a déjà dit.)
		var premiere_fois := maitre.enseignement <= Regles.DUREE_ENSEIGNEMENT + 1
		var inactif := raison_maitre_inactif(maitre)
		if inactif != "":
			maitre.enseignement = Regles.DUREE_ENSEIGNEMENT + 1    # il attend
			if premiere_fois:
				annonces.append("École de %s : %s %s Retirez-le de l'école pour qu'il travaille ailleurs." % [
						nom, maitre.nom(), inactif])
			continue
		var eleve := _eleve()
		maitre.enseignement = 0
		var avant := eleve.nom()
		match eleve.specialite:
			"criminel":
				eleve.specialite = "serviteur"
			"serviteur":
				eleve.specialite = ""
			_:
				eleve.specialite = maitre.specialite
		annonces.append("École de %s : %s devient %s." % [nom, avant.to_lower(), eleve.nom().to_lower()])
	return annonces


## Le prochain élève de l'école : un petit criminel d'abord, puis un serviteur, puis un
## colon libre (jamais un maître). null : personne à former.
func _eleve() -> Habitant:
	var maitres := dans_batiment("ecole")
	for niveau in ["criminel", "serviteur", ""]:
		for h in habitants:
			if h.specialite == niveau and not h in maitres:
				return h
	return null


## Pourquoi ce maître d'école ne peut enseigner personne ("" : il le peut). Sert à
## l'annoncer (une fois) et à l'infobulle de l'école.
func raison_maitre_inactif(maitre: Habitant) -> String:
	if Regles.NIVEAU_SAVOIR.get(maitre.specialite, 9) > niveau_batiment("ecole"):
		return "ne peut pas enseigner son savoir ici : il faut %s." % ("un collège"
				if Regles.NIVEAU_SAVOIR.get(maitre.specialite, 9) == 2 else "une université")
	if _eleve() == null:
		return "n'a plus d'élève : il n'y a plus ni colon libre, ni serviteur, ni petit criminel à former dans la colonie."
	return ""


## Les constructions possibles, dans l'ordre conseillé. « carte » sert à savoir si la
## colonie est au bord de l'eau (pour les navires) ; sans elle, pas de navires.
func projets_possibles(carte: DonneesCarte = null) -> Array[String]:
	var liste: Array[String] = []
	for cle in Regles.ORDRE_PROJETS:
		var p: Dictionary = Regles.PROJETS[cle]
		if p.has("requis") and not p["requis"] in construits:
			continue
		if p.has("pere") and not Congres.a(p["pere"]):
			continue
		# Les navires et les docks (donc la cale sèche et le chantier naval, qui les
		# demandent) : seulement au bord de l'eau.
		if (p.get("navire", false) or p.get("cote", false)) and (carte == null or not est_cotiere(carte)):
			continue
		# Un bâtiment ne se construit qu'une fois ; une unité, autant de fois qu'on veut.
		if p.has("unite") or not cle in construits:
			liste.append(cle)
	return liste


func est_cotiere(carte: DonneesCarte) -> bool:
	for d in VOISINES:
		var v: Vector2i = case + d
		if carte.dans_la_carte(v.x, v.y) and carte.est_eau(v.x, v.y):
			return true
	return false


## Les fumées des cheminées : on redessine la colonie 8 fois par seconde.
var _fumee_depuis := 0.0


func _process(delta: float) -> void:
	_fumee_depuis += delta
	if _fumee_depuis >= 0.125:
		_fumee_depuis = 0.0
		queue_redraw()


## Trois volutes grises qui montent au-dessus des toits et s'effacent.
func _dessiner_fumee() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var depart := Vector2(22, -6)                # au-dessus des maisons (repère de la case)
	for k in 3:
		var phase := fmod(t * 0.45 + k / 3.0 + float(get_instance_id() % 7) / 7.0, 1.0)
		var p := depart + Vector2(roundf(sin(phase * 6.0 + k) * 1.5 + phase * 4.0), roundf(-phase * 14.0))
		var gris := Color(0.82, 0.82, 0.8, 0.75 * (1.0 - phase))
		var taille := 1.0 + floorf(phase * 3.0)
		draw_rect(Rect2(p, Vector2(taille, taille)), gris)


func _draw() -> void:
	# Hameau, bourg ou ville selon la population, avec son mur d'enceinte s'il y en a un.
	# Les toits sont gris dans la planche : multipliés par la couleur de la nation, ils
	# deviennent bleus pour la France, rouges pour l'Angleterre… (voir habitats.gd).
	Habitats.dessiner(self, Habitats.colonne_colonie(population()), couleur_nation,
			Habitats.fort_de(construits))
	_dessiner_fumee()
	# Le drapeau de la nation flotte sur la colonie (la colonie est déjà redessinée
	# 8 fois par seconde pour les fumées : le drapeau en profite).
	Unite.dessiner_drapeau(self, Vector2(4, 14), couleur_nation,
			Time.get_ticks_msec() / 1000.0 + get_instance_id() % 11, 13.0)

	# Population, en haut à droite. Sa COULEUR dit la liberté, comme dans l'original
	# (pour les colonies du joueur) : cyan d'ordinaire, vert à 50 % de rebelles (+1),
	# or à 100 % (+2), rouge quand les tories freinent la production.
	# (Aligné à droite : on mesure la largeur du nombre avec get_string_size.)
	var police := ThemeJeu.charger_police()
	var pop := str(population())
	var largeur := police.get_string_size(pop, HORIZONTAL_ALIGNMENT_LEFT, -1, ThemeJeu.PETITE).x
	var x := TAILLE - 2 - largeur
	# Le chiffre est posé sur une petite PLAQUE sombre bordée de la couleur de la nation :
	# lisible sur des toits de n'importe quelle couleur (le cyan se perdait sur le bleu).
	var plaque := Rect2(x - 2, 0, largeur + 3, 11)
	draw_rect(plaque.grow(1), couleur_nation.darkened(0.2))
	draw_rect(plaque, Color(0.08, 0.06, 0.05, 0.92))
	draw_string_outline(police, Vector2(x, 9), pop, HORIZONTAL_ALIGNMENT_LEFT, -1, ThemeJeu.PETITE, 2, Color.BLACK)
	var couleur_pop := Color(0.4, 1, 1)
	if proprietaire == "":
		var bonus := bonus_liberte()
		if bonus >= 2:
			couleur_pop = Color(1, 0.84, 0.2)
		elif bonus == 1:
			couleur_pop = Color(0.45, 1, 0.35)
		elif bonus < 0:
			couleur_pop = Color(1, 0.4, 0.35)
	draw_string(police, Vector2(x, 9), pop, HORIZONTAL_ALIGNMENT_LEFT, -1, ThemeJeu.PETITE, couleur_pop)
	_dessiner_alertes()


## Les alertes : de petites pastilles qui clignotent doucement en bas à gauche de la
## colonie (le détail s'affiche dans le panneau de droite, souris sur la colonie).
func _dessiner_alertes() -> void:
	if alertes.is_empty() or proprietaire != "":
		return
	var eclat := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 250.0)
	for i in alertes.size():
		var coin := Vector2(-4 + i * 11, TAILLE - 10)
		draw_rect(Rect2(coin - Vector2(1, 1), Vector2(12, 12)), Color(0.75, 0.1, 0.05, eclat))
		draw_rect(Rect2(coin, Vector2(10, 10)), Color(0.98, 0.93, 0.8))
		var cle: String = alertes[i][0]
		if cle == "portes":
			var dessin := Unite.sprite("colon", "")
			draw_texture_rect_region(dessin.atlas, Rect2(coin, Vector2(10, 10)), dessin.region)
		else:
			if _icones_biens == null:
				_icones_biens = load("res://assets/tuiles/marchandises.png")
			draw_texture_rect_region(_icones_biens, Rect2(coin + Vector2(1, 1), Vector2(8, 8)),
					Rect2(Regles.indice_icone(cle) * 16, 0, 16, 16))


static var _icones_biens: Texture2D
