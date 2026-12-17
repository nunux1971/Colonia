## La fenêtre de l'IMPÔT COLONIAL (touche O, ou menu Rapports) : on y choisit l'impôt que
## l'on fait peser sur les colonies (0 à 30 %). Tout se met à jour en direct :
## satisfaction, cloches et effets, colonie par colonie. Les règles sont dans
## gouvernement.gd. (Le nom du fichier date de la 0.15, quand l'impôt rapportait de l'or
## et qu'un budget le partageait.)
class_name FenetreBudget
extends RefCounted

const VERT := Color(0.6, 0.95, 0.6)
const ROUGE := Color(1, 0.6, 0.5)


## Ouvre la fenêtre par-dessus la carte.
static func ouvrir(jeu: Jeu) -> void:
	var g := jeu.gouvernement
	var f := AcceptDialog.new()
	f.title = "Impôt colonial"
	f.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	f.add_child(pile)

	var intro := Label.new()
	intro.text = "L'impôt colonial ne remplit pas vos caisses : il pèse sur l'humeur des colons.\n" \
			+ "Léger, il les rend heureux et attire les immigrants. Lourd, il les mécontente…\n" \
			+ "mais « pas de taxation sans représentation » : il fait sonner des cloches pour l'indépendance."
	pile.add_child(intro)

	# --- l'impôt colonial : un curseur de 0 à 30 %, par pas de 5
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	var nom_impot := Label.new()
	nom_impot.custom_minimum_size.x = 190
	ligne.add_child(nom_impot)
	var curseur := HSlider.new()
	curseur.min_value = 0
	curseur.max_value = 30
	curseur.step = 5
	curseur.tick_count = 7
	curseur.ticks_on_borders = true
	curseur.custom_minimum_size.x = 320
	curseur.value = g.impot
	ligne.add_child(curseur)
	pile.add_child(ligne)
	var effet := Label.new()
	pile.add_child(effet)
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
			+ "À −3, les colons peuvent faire grève ou repartir en Europe. Cloches : 1 par habitant et par tranche de 10 % au-dessus de 10 %."
	note.add_theme_font_size_override("font_size", 13)
	note.modulate = Color(0.85, 0.85, 0.85)
	pile.add_child(note)

	var actualiser := func() -> void:
		nom_impot.text = "Impôt colonial : %d %%" % g.impot
		var s_impot := g.satisfaction_impot()
		var cloches_par_habitant := maxi(0, g.impot - 10) / 10.0
		effet.text = "Satisfaction %+d   ·   croix pour un immigrant ×%.1f   ·   cloches : %s" % [s_impot,
				g.multiplicateur_croix(), "+%s par habitant et par tour" % String.num(cloches_par_habitant)
				if cloches_par_habitant > 0 else "aucune"]
		effet.modulate = VERT if s_impot > 0 else (ROUGE if s_impot < 0 else Color.WHITE)
		for enfant in grille.get_children():
			enfant.queue_free()
		for titre in ["Colonie", "Habitants", "Satisfaction", "Cloches de l'impôt", "Effets"]:
			var e := Label.new()
			e.text = titre
			e.modulate = Color(1, 0.85, 0.4)
			grille.add_child(e)
		for c in jeu.colonies:
			var d := g.detail_satisfaction(c)
			var s := Gouvernement.satisfaction(c)
			var morceaux := PackedStringArray()
			for k in ["impot", "liberte", "tories"]:
				if d[k] != 0:
					morceaux.append("%s %+d" % [{"impot": "impôt", "liberte": "liberté", "tories": "tories"}[k], d[k]])
			var cloches := Gouvernement.cloches(c)
			var cellules := [c.nom, str(c.population()),
					"%+d%s" % [s, "  (%s)" % ", ".join(morceaux) if not morceaux.is_empty() else ""],
					"+%d par tour" % cloches if cloches > 0 else "—",
					"production %+d %%   ·   %d nourriture par colon%s" % [s * 10, c.nourriture_croissance(),
							"   ·   risque de grève !" if s <= -3 else ""]]
			for i in cellules.size():
				var l := Label.new()
				l.text = cellules[i]
				if i == 2 or i == 4:
					l.modulate = VERT if s > 0 else (ROUGE if s < 0 else Color.WHITE)
				grille.add_child(l)
		if jeu.colonies.is_empty():
			var vide := Label.new()
			vide.text = "(aucune colonie)"
			grille.add_child(vide)
		jeu.mettre_a_jour_infos()

	curseur.value_changed.connect(func(v: float) -> void:
		g.impot = int(v)
		actualiser.call())
	actualiser.call()

	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	jeu.add_child(f)
	defile.custom_minimum_size = Vector2(900, mini(300, 26 * (jeu.colonies.size() + 1) + 8))
	f.popup_centered()
