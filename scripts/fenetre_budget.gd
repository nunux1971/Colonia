## La fenêtre IMPÔT COLONIAL ET BUDGET (touche O, ou menu Rapports) : on y choisit l'impôt
## que versent nos colonies et le partage du revenu entre trésor, science et fêtes. Tout
## se met à jour en direct : revenu, satisfaction et effets, colonie par colonie.
## Les règles elles-mêmes sont dans gouvernement.gd.
class_name FenetreBudget
extends RefCounted

const VERT := Color(0.6, 0.95, 0.6)
const ROUGE := Color(1, 0.6, 0.5)


## Ouvre la fenêtre par-dessus la carte.
static func ouvrir(jeu: Jeu) -> void:
	var g := jeu.gouvernement
	var f := AcceptDialog.new()
	f.title = "Impôt colonial et budget"
	f.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	f.add_child(pile)

	var intro := Label.new()
	intro.text = "Vos colonies vous versent un impôt : habitants × 2 × taux / 10 pièces d'or par tour.\n" \
			+ "Un impôt léger rend les colons heureux et attire les immigrants ; un impôt lourd remplit les caisses."
	pile.add_child(intro)

	# --- l'impôt colonial : un curseur de 0 à 30 %, par pas de 5
	var ligne_impot := HBoxContainer.new()
	ligne_impot.add_theme_constant_override("separation", 12)
	var nom_impot := Label.new()
	nom_impot.custom_minimum_size.x = 170
	ligne_impot.add_child(nom_impot)
	var curseur_impot := HSlider.new()
	curseur_impot.min_value = 0
	curseur_impot.max_value = 30
	curseur_impot.step = 5
	curseur_impot.tick_count = 7
	curseur_impot.ticks_on_borders = true
	curseur_impot.custom_minimum_size.x = 320
	curseur_impot.value = g.impot
	ligne_impot.add_child(curseur_impot)
	var effet_impot := Label.new()
	ligne_impot.add_child(effet_impot)
	pile.add_child(ligne_impot)

	pile.add_child(HSeparator.new())

	# --- le budget : trois curseurs liés (leur somme fait toujours 100 %)
	var curseurs := {}
	var noms := {}
	var effets := {}
	for cle in ["tresor", "science", "fetes"]:
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 12)
		var nom := Label.new()
		nom.custom_minimum_size.x = 170
		ligne.add_child(nom)
		var curseur := HSlider.new()
		curseur.min_value = 0
		curseur.max_value = 100
		curseur.step = 10
		curseur.tick_count = 11
		curseur.ticks_on_borders = true
		curseur.custom_minimum_size.x = 320
		ligne.add_child(curseur)
		var effet := Label.new()
		ligne.add_child(effet)
		pile.add_child(ligne)
		curseurs[cle] = curseur
		noms[cle] = nom
		effets[cle] = effet

	var resume := Label.new()
	pile.add_child(resume)
	pile.add_child(HSeparator.new())

	# --- le tableau des colonies (refait à chaque changement)
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grille := GridContainer.new()
	grille.columns = 5
	grille.add_theme_constant_override("h_separation", 22)
	grille.add_theme_constant_override("v_separation", 4)
	defile.add_child(grille)
	pile.add_child(defile)

	var note := Label.new()
	note.text = "Satisfaction : +10 % de production par point (sauf la nourriture), et 10 % de nourriture en moins pour un nouveau colon.\n" \
			+ "À −3, les colons peuvent faire grève ou repartir en Europe. Les points de science serviront aux découvertes, dans une prochaine version."
	note.add_theme_font_size_override("font_size", 13)
	note.modulate = Color(0.85, 0.85, 0.85)
	pile.add_child(note)

	# --- tout réafficher d'après l'état du gouvernement
	var actualiser := func() -> void:
		nom_impot.text = "Impôt colonial : %d %%" % g.impot
		var s_impot := g.satisfaction_impot()
		effet_impot.text = "satisfaction %+d   ·   croix pour un immigrant ×%.1f" % [s_impot, g.multiplicateur_croix()]
		effet_impot.modulate = VERT if s_impot > 0 else (ROUGE if s_impot < 0 else Color.WHITE)
		var revenu := g.revenu_total()
		var parts := g.repartir(revenu)
		var valeurs := {"tresor": g.part_tresor, "science": g.part_science, "fetes": g.part_fetes}
		var titres := {"tresor": "Trésor", "science": "Science", "fetes": "Fêtes"}
		for cle in curseurs:
			(curseurs[cle] as HSlider).set_value_no_signal(valeurs[cle])
			(noms[cle] as Label).text = "%s : %d %%" % [titres[cle], valeurs[cle]]
		(effets["tresor"] as Label).text = "+%d or par tour" % parts["or"]
		(effets["science"] as Label).text = "+%d points par tour   (accumulés : %d)" % [parts["science"], g.science]
		(effets["fetes"] as Label).text = "%d or dépensés   ·   satisfaction %+d" % [parts["fetes"], g.bonus_fetes()]
		resume.text = "Revenu de vos colonies : %d pièces d'or par tour." % revenu
		for enfant in grille.get_children():
			enfant.queue_free()
		for titre in ["Colonie", "Habitants", "Impôt versé", "Satisfaction", "Effets"]:
			var e := Label.new()
			e.text = titre
			e.modulate = Color(1, 0.85, 0.4)
			grille.add_child(e)
		for c in jeu.colonies:
			var d := g.detail_satisfaction(c)
			var s := Gouvernement.satisfaction(c)
			var morceaux := PackedStringArray()
			for k in ["impot", "fetes", "liberte", "tories"]:
				if d[k] != 0:
					morceaux.append("%s %+d" % [{"impot": "impôt", "fetes": "fêtes", "liberte": "liberté", "tories": "tories"}[k], d[k]])
			var cellules := [c.nom, str(c.population()), "%d or" % g.revenu_colonie(c),
					"%+d%s" % [s, "  (%s)" % ", ".join(morceaux) if not morceaux.is_empty() else ""],
					"production %+d %%   ·   %d nourriture par colon%s" % [s * 10, c.nourriture_croissance(),
							"   ·   risque de grève !" if s <= -3 else ""]]
			for i in cellules.size():
				var l := Label.new()
				l.text = cellules[i]
				if i >= 3:
					l.modulate = VERT if s > 0 else (ROUGE if s < 0 else Color.WHITE)
				grille.add_child(l)
		if jeu.colonies.is_empty():
			var vide := Label.new()
			vide.text = "(aucune colonie)"
			grille.add_child(vide)
		jeu.mettre_a_jour_infos()

	curseur_impot.value_changed.connect(func(v: float) -> void:
		g.impot = int(v)
		actualiser.call())
	for cle in curseurs:
		(curseurs[cle] as HSlider).value_changed.connect(func(v: float) -> void:
			g.regler_part(cle, int(v))
			actualiser.call())
	actualiser.call()

	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	jeu.add_child(f)
	defile.custom_minimum_size = Vector2(900, mini(300, 26 * (jeu.colonies.size() + 1) + 8))
	f.popup_centered()
