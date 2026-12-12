## Le MENU DE TEST (touche F12) : des raccourcis pour essayer les règles qui n'arrivent
## qu'après des heures de jeu (trésor, père fondateur, indépendance, intervention…).
##
## Il ne marche que dans une version de DÉBOGAGE (quand on lance le jeu depuis Godot, ou un
## export « avec débogage ») : OS.is_debug_build(). Dans un export normal, F12 ne fait rien.
##
## Utilisation : Triche.ouvrir(jeu). Chaque bouton fait son effet, écrit ce qu'il a fait
## dans la barre de message, et referme la fenêtre.
class_name Triche
extends RefCounted


static func ouvrir(jeu: Jeu) -> void:
	if not OS.is_debug_build():
		return
	var fenetre := AcceptDialog.new()
	fenetre.title = "Menu de test (F12)"
	fenetre.ok_button_text = "Fermer"
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 8)
	grille.add_theme_constant_override("v_separation", 6)
	fenetre.add_child(grille)
	var choix := [
		["+1000 pièces d'or", _or],
		["Colonie : +100 nourriture, bois, chevaux, mousquets, outils", _remplir_colonie],
		["Faire venir un spécialiste au choix…", _specialiste],
		["Liberté à 100 % dans toutes les colonies", _liberte],
		["Convoi de trésor (3000) près de l'unité active", _tresor],
		["Sauter au printemps 1601 (deux tours par an)", _sauter_1600],
		["Faire arriver un père fondateur", _pere],
		["Déclarer l'indépendance (sans condition)", _independance],
		["Intervention étrangère tout de suite", _intervention],
		["Révéler toute la carte", _reveler],
		["Village le plus proche : +50 chevaux, +50 mousquets", _armer_village],
		["Exigence d'un chef amérindien", _exigence],
		["Rendre leurs mouvements à toutes les unités", _mouvements],
		["Le roi déclare une guerre (et des mercenaires)", _guerre_du_roi],
	]
	for c in choix:
		var bouton := Button.new()
		bouton.text = c[0]
		bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var action: Callable = c[1]
		bouton.pressed.connect(func() -> void:
			fenetre.queue_free()
			jeu.afficher_message("[test] " + String(action.call(jeu)))
			jeu.mettre_a_jour_infos())
		grille.add_child(bouton)
	jeu.add_child(fenetre)
	fenetre.popup_centered()


## La colonie où se trouve l'unité active, sinon la première.
static func _colonie(jeu: Jeu) -> Colonie:
	if jeu.unite_active and jeu.colonie_en(jeu.unite_active.case):
		return jeu.colonie_en(jeu.unite_active.case)
	return jeu.colonies[0] if not jeu.colonies.is_empty() else null


static func _or(jeu: Jeu) -> String:
	jeu.europe.tresor += 1000
	return "+1000 pièces d'or (trésor : %d)." % jeu.europe.tresor


static func _remplir_colonie(jeu: Jeu) -> String:
	var c := _colonie(jeu)
	if c == null:
		return "Il faut une colonie."
	for bien in ["Nourriture", "Bois", "Chevaux", "Mousquets", "Outils"]:
		c.entrepot[bien] += 100
	c.queue_redraw()
	return "%s reçoit 100 de nourriture, bois, chevaux, mousquets et outils." % c.nom


static func _liberte(jeu: Jeu) -> String:
	for c in jeu.colonies:
		c.cloches = c.population() * Colonie.CLOCHES_PAR_COLON
		c.queue_redraw()
	return "Toutes les colonies soutiennent l'indépendance à 100 %."


static func _tresor(jeu: Jeu) -> String:
	var case: Vector2i
	if jeu.unite_active and not jeu.unite_active.est_navire() and not jeu.unite_active.est_a_bord():
		case = jeu.unite_active.case
	elif not jeu.colonies.is_empty():
		case = jeu.colonies[0].case
	else:
		return "Il faut une unité à terre ou une colonie."
	var u := jeu.creer_tresor(case, 3000)
	u.mouvements_restants = u.mouvements_max()
	return "Un convoi de trésor de 3000 pièces attend en %s." % str(case)


static func _sauter_1600(jeu: Jeu) -> String:
	jeu.tour = maxi(jeu.tour, Jeu.TOURS_AVANT_1600 + 2)
	return "Nous sommes au %s." % jeu.date_texte().to_lower()


static func _pere(jeu: Jeu) -> String:
	var congres := jeu.congres
	if congres.candidat == "":
		var possibles := congres.candidats_possibles()
		if possibles.is_empty():
			return "Tous les pères fondateurs sont déjà au Congrès."
		congres.candidat = possibles[0]
	congres.cloches = congres.cout()
	var message := congres.tour(0)
	if not congres.membres.is_empty():
		jeu.ecran_congres.ouvrir_salle(congres.membres.back())
	return message


static func _independance(jeu: Jeu) -> String:
	if jeu.independance.etat != "":
		return "L'indépendance est déjà déclarée."
	jeu._proclamer_independance()
	return "Indépendance déclarée."


static func _intervention(jeu: Jeu) -> String:
	var i := jeu.independance
	if not i.en_guerre():
		return "Il faut d'abord déclarer l'indépendance."
	if i.intervention_arrivee:
		return "L'intervention a déjà eu lieu."
	i.cloches_guerre = Independance.SEUIL_INTERVENTION
	var texte := i.ajouter_cloches(0)
	if texte == "":
		return "Pas de colonie côtière pour accueillir les alliés."
	jeu._annoncer("Intervention étrangère", texte, "Vive la liberté !")
	return "Les alliés débarquent."


static func _reveler(jeu: Jeu) -> String:
	var c := jeu.carte
	var rayon := maxi(c.largeur, c.hauteur)
	jeu.brouillard.reveler(Vector2i(c.largeur / 2, c.hauteur / 2), rayon)
	return "Toute la carte est révélée."


static func _armer_village(jeu: Jeu) -> String:
	var depuis := jeu.unite_active.case if jeu.unite_active else (jeu.colonies[0].case if not jeu.colonies.is_empty() else Vector2i.ZERO)
	var v := jeu.amerindiens.village_proche(depuis, 40)
	if v == null:
		return "Aucun village à proximité."
	v.chevaux += 50
	v.mousquets += 50
	return "Les %s ont maintenant %d chevaux et %d mousquets : leurs braves seront armés et montés." % [
			v.nom_tribu(), v.chevaux, v.mousquets]


static func _exigence(jeu: Jeu) -> String:
	var c := _colonie(jeu)
	if c == null:
		return "Il faut une colonie."
	var v := jeu.amerindiens.village_proche(c.case, 40)
	if v == null:
		return "Aucun village à proximité."
	var e := jeu.amerindiens._preparer_exigence(v, c)
	if e.is_empty():
		return "Rien à réclamer (entrepôt vide et trésor faible)."
	jeu.amerindiens.exigence = e
	jeu._demander_exigence()
	return "Le chef des %s se présente à %s." % [v.nom_tribu(), c.nom]


static func _mouvements(jeu: Jeu) -> String:
	for u in jeu.unites:
		u.mouvements_restants = u.mouvements_max()
		u.queue_redraw()
	return "Toutes les unités peuvent de nouveau bouger."


static func _guerre_du_roi(jeu: Jeu) -> String:
	for nation in Regles.nations_rivales():
		var e: Dictionary = jeu.rivaux.etat[nation]
		if not e["elimine"] and e["posture"] == "paix":
			e["rencontre"] = true
			jeu.rivaux.declarer_guerre(nation)
			jeu.rivaux.guerres_du_roi.append(nation)
			jeu.annoncer_diplomatie()
			return "Le roi déclare la guerre aux %s (mercenaires : une chance sur deux, s'il y a assez d'or)." \
					% jeu.rivaux.nom_peuple(nation)
	return "Aucune nation en paix avec nous."


## Ouvre une seconde fenêtre : un bouton par spécialité. Le colon choisi apparaît aux
## portes de la colonie (celle de l'unité active, sinon la première), ou à côté de
## l'unité active s'il n'y a pas de colonie. Un vétéran arrive en soldat, un pionnier
## avec ses 100 outils, un éclaireur à cheval.
static func _specialiste(jeu: Jeu) -> String:
	var c := _colonie(jeu)
	var case: Vector2i
	if c:
		case = c.case
	elif jeu.unite_active and not jeu.unite_active.est_a_bord() and not jeu.unite_active.est_navire():
		case = jeu.unite_active.case
	else:
		return "Il faut une colonie ou une unité à terre."
	var fenetre := AcceptDialog.new()
	fenetre.title = "Quel spécialiste ?"
	fenetre.ok_button_text = "Fermer"
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 6)
	grille.add_theme_constant_override("v_separation", 4)
	fenetre.add_child(grille)
	for cle in Regles.SPECIALITES:
		if cle == "royal":
			continue
		var bouton := Button.new()
		bouton.text = Regles.SPECIALITES[cle]["nom"]
		var specialite: String = cle
		bouton.pressed.connect(func() -> void:
			var type := "colon"
			match specialite:
				"veteran", "continental":
					type = "soldat"
				"pionnier":
					type = "pionnier"
				"eclaireur":
					type = "eclaireur"
			var u := jeu.creer_unite(type, case, specialite)
			if type == "pionnier":
				u.outils = Colonie.OUTILS_PIONNIER_MAX
			u.mouvements_restants = u.mouvements_max()
			u.queue_redraw()
			# Dans une colonie, les unités sont cachées sur la carte (sauf l'unité active) :
			# on sélectionne donc le nouveau venu pour qu'on le voie tout de suite.
			jeu.selectionner(u)
			var ou := "aux portes de %s" % jeu.colonie_en(case).nom if jeu.colonie_en(case) else "en %s" % str(case)
			jeu.afficher_message("[test] %s arrive %s (c'est maintenant l'unité active)." % [u.nom(), ou])
			jeu.mettre_a_jour_infos())
		grille.add_child(bouton)
	jeu.add_child(fenetre)
	fenetre.popup_centered()
	return "Choisissez le spécialiste (la fenêtre reste ouverte : on peut en faire venir plusieurs)."
