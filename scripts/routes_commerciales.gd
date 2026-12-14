## Les ROUTES COMMERCIALES : un chariot ou un navire fait la navette tout seul entre deux
## étapes (deux colonies, ou une colonie et l'Europe pour un navire), en chargeant et en
## déchargeant les marchandises choisies. Comme dans l'original, c'est ce qui évite de
## refaire cent fois les mêmes trajets en fin de partie.
##
## Une route est rangée DANS l'unité (Unite.route), sous forme de dictionnaire :
##   { "etapes": [ étape A, étape B ], "suivante": 0 ou 1 }
## et chaque étape :
##   { "lieu": Vector2i (une colonie) ou "europe", "charger": [biens], "decharger": [biens] }
## « charger » : ce qu'on prend à cette étape ; « decharger » : ce qu'on y dépose (ou vend).
class_name RoutesCommerciales
extends RefCounted

var jeu: Jeu


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu


# ================================================================== la fenêtre (touche T)

## Ouvre la fenêtre de la route d'un chariot ou d'un navire.
func ouvrir(u: Unite) -> void:
	if jeu._pas_encore("deuxieme", "les routes commerciales"):
		return
	if not (u.est_navire() or u.type == "chariot"):
		jeu.afficher_message("Seuls les chariots et les navires suivent des routes commerciales.")
		return
	var lieux := _lieux_possibles(u)
	if lieux.size() < 2:
		jeu.afficher_message("Il faut au moins deux étapes possibles (deux colonies, ou une colonie et l'Europe).")
		return
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Route commerciale : %s" % u.nom()
	fenetre.ok_button_text = "Valider la route"
	fenetre.cancel_button_text = "Annuler"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 8)
	fenetre.add_child(pile)

	var existante: Dictionary = u.route
	var choix_etapes: Array[OptionButton] = []
	var cases_a_cocher: Array = []           # [étape][bien] → CheckBox « à charger ici »
	for e in 2:
		var ligne := HBoxContainer.new()
		var titre := Label.new()
		titre.text = "Étape %s :" % ["A", "B"][e]
		titre.custom_minimum_size.x = 100
		ligne.add_child(titre)
		var liste := OptionButton.new()
		for lieu in lieux:
			liste.add_item(_nom_lieu(lieu))
		liste.select(mini(e, lieux.size() - 1))
		if not existante.is_empty():
			var i := lieux.find(existante["etapes"][e]["lieu"])
			if i >= 0:
				liste.select(i)
		ligne.add_child(liste)
		pile.add_child(ligne)
		choix_etapes.append(liste)

	var aide := Label.new()
	aide.text = "Cochez ce qu'on CHARGE à chaque étape (on le décharge, ou le vend en Europe, à l'autre) :"
	pile.add_child(aide)
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 24)
	pile.add_child(grille)
	for texte in ["Marchandise", "Charger en A", "Charger en B"]:
		var l := Label.new()
		l.text = texte
		grille.add_child(l)
	for e in 2:
		cases_a_cocher.append({})
	for bien in Regles.MARCHANDISES:
		var nom := Label.new()
		nom.text = bien
		grille.add_child(nom)
		for e in 2:
			var c := CheckBox.new()
			if not existante.is_empty():
				c.button_pressed = bien in existante["etapes"][e]["charger"]
			grille.add_child(c)
			cases_a_cocher[e][bien] = c

	if not u.route.is_empty():
		fenetre.add_button("Supprimer la route", false, "supprimer")
	fenetre.custom_action.connect(func(_action: StringName) -> void:
		u.route = {}
		u.queue_redraw()
		jeu.afficher_message("%s n'a plus de route commerciale." % u.nom())
		fenetre.queue_free())
	fenetre.confirmed.connect(func() -> void:
		var a = lieux[choix_etapes[0].selected]
		var b = lieux[choix_etapes[1].selected]
		if a == b:
			jeu.afficher_message("Les deux étapes doivent être différentes.")
			return
		var etapes := []
		for e in 2:
			var charger: Array = []
			var decharger: Array = []
			for bien in Regles.MARCHANDISES:
				if cases_a_cocher[e][bien].button_pressed:
					charger.append(bien)
				if cases_a_cocher[1 - e][bien].button_pressed:
					decharger.append(bien)
			etapes.append({"lieu": [a, b][e], "charger": charger, "decharger": decharger})
		u.route = {"etapes": etapes, "suivante": 0}
		u.queue_redraw()
		jeu.afficher_message("%s suit maintenant la route %s ⇄ %s." % [u.nom(), _nom_lieu(a), _nom_lieu(b)])
		demarrer(u))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	jeu.add_child(fenetre)
	fenetre.popup_centered()


## Les étapes possibles : nos colonies que l'unité peut atteindre (côtières pour un
## navire), et l'Europe pour un navire.
func _lieux_possibles(u: Unite) -> Array:
	var lieux: Array = []
	for c in jeu.colonies:
		if c.case == u.case or not jeu.calculer_chemin(u, c.case).is_empty():
			lieux.append(c.case)
	if u.est_navire():
		lieux.append("europe")
	return lieux


func _nom_lieu(lieu: Variant) -> String:
	if lieu is String:
		return "Europe (%s)" % Europe.port()
	var c := jeu.colonie_en(lieu)
	return c.nom if c else "?"


# ================================================================== la navette

## L'unité part vers l'étape suivante (ou fait tout de suite son escale si elle y est).
func demarrer(u: Unite) -> void:
	if u.route.is_empty():
		return
	var etape: Dictionary = u.route["etapes"][u.route["suivante"]]
	var lieu = etape["lieu"]
	if lieu is Vector2i and u.case == lieu:
		escale(u)
		return
	if lieu is String:
		# L'Europe : on file vers la haute mer la plus proche, puis on traverse.
		if jeu.carte.terrain_en(u.case.x, u.case.y) == "haute_mer":
			jeu.partir_vers_europe(u)
			return
		var haute_mer := Itineraire.haute_mer_la_plus_proche(jeu.carte, u.case)
		if haute_mer == Vector2i(-1, -1):
			return
		jeu.donner_destination(u, haute_mer, true)
	else:
		if jeu.colonie_en(lieu) == null:
			# La colonie a disparu (abandonnée, prise…) : la route s'arrête.
			u.route = {}
			jeu.afficher_message("%s : une étape de sa route n'existe plus, il s'arrête." % u.nom())
			return
		jeu.donner_destination(u, lieu)


## Arrivé à une colonie de la route : on décharge, on charge, et on repart vers l'autre étape.
## Renvoie un compte rendu ("" s'il ne s'est rien passé).
func escale(u: Unite) -> String:
	var etape: Dictionary = u.route["etapes"][u.route["suivante"]]
	var c := jeu.colonie_en(u.case)
	var compte := PackedStringArray()
	if c != null:
		# Décharger.
		var i := 0
		while i < u.marchandises.size():
			var cale: Dictionary = u.marchandises[i]
			if cale["bien"] in etape["decharger"]:
				c.entrepot[cale["bien"]] += cale["quantite"]
				compte.append("-%d %s" % [cale["quantite"], String(cale["bien"]).to_lower()])
				u.marchandises.remove_at(i)
			else:
				i += 1
		# Charger tout ce qu'il y a (dans la limite des cales).
		for bien in etape["charger"]:
			var n: int = c.entrepot[bien]
			if n <= 0:
				continue
			var pris := u.charger(bien, n)
			if pris > 0:
				c.entrepot[bien] -= pris
				compte.append("+%d %s" % [pris, bien.to_lower()])
		c.queue_redraw()
	u.queue_redraw()
	# Étape suivante.
	u.route["suivante"] = 1 - u.route["suivante"]
	u.mouvements_restants = 0
	if compte.is_empty():
		return ""
	return "%s à %s : %s." % [u.nom(), c.nom if c else "?", ", ".join(compte)]


## Un navire de la route arrive en Europe : il vend ce qu'il doit y décharger, achète ce
## qu'il doit y charger (une cale par marchandise, si le trésor le permet), puis repart.
func escale_europe(navire: Unite) -> String:
	var etape: Dictionary = navire.route["etapes"][navire.route["suivante"]]
	var europe: Europe = jeu.europe
	var compte := PackedStringArray()
	var avant := europe.tresor
	var i := 0
	while i < navire.marchandises.size():
		var bien: String = navire.marchandises[i]["bien"]
		if bien in etape["decharger"] and not bien in europe.boycotts:
			europe.vendre(navire, i)
			compte.append("vend %s" % bien.to_lower())
		else:
			i += 1
	for bien in etape["charger"]:
		var message := europe.acheter(navire, bien)
		if message.begins_with("Achat"):
			compte.append("achète %s" % bien.to_lower())
	navire.route["suivante"] = 1 - navire.route["suivante"]
	europe.partir_pour_amerique(navire)
	var texte := "%s, en route commerciale, fait escale à %s" % [navire.nom(), Europe.port()]
	if not compte.is_empty():
		texte += " (%s ; trésor %+d)" % [", ".join(compte), europe.tresor - avant]
	return texte + " et repart."


## Chaque tour : les unités en route commerciale arrivées à destination font leur escale
## et repartent. Renvoie les comptes rendus.
func tour() -> Array[String]:
	var messages: Array[String] = []
	for u in jeu.unites.duplicate():
		if u.route.is_empty() or not u.chemin.is_empty() or u.est_a_bord():
			continue
		var etape: Dictionary = u.route["etapes"][u.route["suivante"]]
		if etape["lieu"] is Vector2i and u.case == etape["lieu"]:
			var texte := escale(u)
			if texte != "":
				messages.append(texte)
		demarrer(u)
	return messages
