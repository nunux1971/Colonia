## TEST des fenêtres et menus à la manette (0.16.0) : A / B / croix dans une question,
## dans un menu, et les nouvelles listes (chantier, productions, menus du haut, formation).
## Écrit « OK » ou « ÉCHEC », enregistre une capture (user://logs/test_fenetres.png), puis
## se ferme. Lancer la scène outils/test_fenetres.tscn (F6).
extends Node

var jeu: Jeu
var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _attendre()
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _attendre(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _fermer_tout() -> void:
	for n in [jeu, jeu.ecran_colonie, jeu.ecran_europe]:
		for enfant in n.get_children():
			if enfant is Window:
				enfant.free()
	await _attendre()


func _choisir(morceau: String) -> bool:
	var l := FenetreListe.active
	if l == null:
		return false
	for i in l._boutons.size():
		if morceau in l._boutons[i].text and not l._boutons[i].disabled:
			l._aller_a(i)
			l.valider()
			return true
	return false


func _tests() -> void:
	await _fermer_tout()
	Manette.mode_manette = true

	# --- une question : la croix va de bouton en bouton, A appuie
	var q := ConfirmationDialog.new()
	q.dialog_text = "Payer 100 or ?"
	q.ok_button_text = "Payer"
	q.cancel_button_text = "Refuser"
	var reponse := []
	q.confirmed.connect(func() -> void: reponse.append("payer"))
	q.canceled.connect(func() -> void: reponse.append("refuser"))
	jeu.add_child(q)
	q.popup_centered()
	await _attendre()
	verifier("la manette voit la question", Manette._fenetre_ouverte() == q)
	Manette._commander_fenetre(q, JOY_BUTTON_DPAD_DOWN)   # (rien de spécial : on vise)
	await _attendre()
	verifier("un cadre doré entoure le bouton visé", Manette._cadre_focus.has_area(), str(Manette._cadre_focus))
	if DisplayServer.get_name() != "headless":    # (sans écran, pas de capture possible)
		get_viewport().get_texture().get_image().save_png("user://logs/test_fenetres.png")
	var vise_texte: String = (Manette._vise as Button).text if Manette._vise is Button else "?"
	Manette._commander_fenetre(q, JOY_BUTTON_A)
	await _attendre()
	verifier("A appuie sur le bouton visé", reponse.size() == 1 and \
			((vise_texte == "Payer" and reponse[0] == "payer") or (vise_texte == "Refuser" and reponse[0] == "refuser")),
			"visé : %s, réponse : %s" % [vise_texte, reponse])
	if is_instance_valid(q):
		q.free()

	var q2 := AcceptDialog.new()
	q2.dialog_text = "Une annonce."
	var fermee := []
	q2.canceled.connect(func() -> void: fermee.append(true))
	jeu.add_child(q2)
	q2.popup_centered()
	await _attendre()
	Manette._commander_fenetre(q2, JOY_BUTTON_B)
	await _attendre()
	verifier("B ferme et annule", not q2.visible and fermee == [true])
	q2.free()

	# --- un curseur (Range) : gauche / droite le règlent
	FenetreBudget.ouvrir(jeu)
	await _attendre()
	var budget: Window = Manette._fenetre_ouverte()
	verifier("la fenêtre du budget est commandée", budget is AcceptDialog)
	var impot_avant := jeu.gouvernement.impot
	Manette._fenetre_suivie = null
	Manette._vise = null
	Manette._commander_fenetre(budget, JOY_BUTTON_DPAD_RIGHT)    # le premier curseur : l'impôt
	await _attendre()
	verifier("droite augmente l'impôt de 5 %", jeu.gouvernement.impot == impot_avant + 5,
			"%d → %d" % [impot_avant, jeu.gouvernement.impot])
	Manette._commander_fenetre(budget, JOY_BUTTON_DPAD_LEFT)
	await _attendre()
	verifier("gauche le rebaisse", jeu.gouvernement.impot == impot_avant)
	budget.free()
	await _attendre()

	# --- un menu : la croix descend, A choisit
	var menu := PopupMenu.new()
	menu.add_separator("Titre")
	menu.add_item("Premier", 10)
	menu.add_item("Grisé", 11)
	menu.set_item_disabled(2, true)
	menu.add_item("Troisième", 12)
	var choisi := []
	menu.id_pressed.connect(func(id: int) -> void: choisi.append(id))
	jeu.add_child(menu)
	menu.popup(Rect2i(200, 200, 0, 0))
	await _attendre()
	Manette._actualiser_cadre(menu)
	verifier("le menu vise sa première ligne", menu.get_focused_item() == 1, str(menu.get_focused_item()))
	Manette._commander_fenetre(menu, JOY_BUTTON_DPAD_DOWN)
	verifier("la croix saute la ligne grisée", menu.get_focused_item() == 3, str(menu.get_focused_item()))
	Manette._commander_fenetre(menu, JOY_BUTTON_A)
	await _attendre()
	verifier("A choisit la ligne", choisi == [12] and not menu.visible, str(choisi))
	menu.free()

	# --- les menus du haut, en listes
	jeu.menu_jeu.liste_menus()
	await _attendre()
	verifier("les menus en liste", FenetreListe.active != null and FenetreListe.active._boutons.size() == 6,
			str(FenetreListe.active._boutons.size()) if FenetreListe.active else "aucune")
	_choisir("Rapports")
	await _attendre()
	var textes: Array = FenetreListe.active._boutons.map(func(b: Button) -> String: return b.text) if FenetreListe.active else []
	verifier("le menu Rapports en liste", textes.any(func(t: String) -> bool: return "Conseiller des colonies" in t),
			" | ".join(textes.slice(0, 4)))
	_choisir("Conseiller des colonies")
	await _attendre()
	verifier("le rapport s'ouvre", Manette._fenetre_ouverte() is AcceptDialog)
	await _fermer_tout()

	# --- une colonie : chantier et productions
	var c: Colonie = null
	for y in range(5, jeu.carte.hauteur - 5):
		for x in range(5, jeu.carte.largeur - 5):
			if c == null and not jeu.carte.est_eau(x, y):
				var u := jeu.creer_unite("colon", Vector2i(x, y))
				if jeu.raison_refus_fondation(u) == "":
					jeu._fonder_ici(u)
					c = jeu.colonies[-1]
				else:
					jeu.retirer_unite(u)
	verifier("colonie fondée", c != null)
	if c == null:
		return
	await _fermer_tout()
	jeu.ouvrir_colonie(c)
	await _attendre()
	await _fermer_tout()
	var roue: Array = jeu.ecran_colonie.ordres_roue().map(func(o: Array) -> String: return o[0])
	verifier("la roue propose chantier et productions", "Chantier…" in roue and "Changer une production…" in roue,
			", ".join(roue))
	jeu.ecran_colonie.liste_chantier()
	await _attendre()
	var chantiers: Array = FenetreListe.active._boutons.map(func(b: Button) -> String: return b.text)
	var autre := ""
	for t in chantiers:
		if not "en cours" in t and not "Acheter" in t:
			autre = t
			break
	_choisir(autre)
	await _attendre()
	verifier("le chantier change", Regles.PROJETS[c.projet]["nom"] in autre, "%s / %s" % [c.projet, autre])
	jeu.ecran_colonie.liste_productions()
	await _attendre()
	var avant: String = c.habitants[0].bien
	var change := _choisir("passer à")
	await _attendre()
	verifier("la production de la case change (ou rien d'autre n'y pousse)", not change or c.habitants[0].bien != avant,
			"%s → %s" % [avant, c.habitants[0].bien])
	if FenetreListe.active:
		FenetreListe.active.fermer()
	jeu.ecran_colonie.fermer()
	await _attendre()

	# --- l'Europe : la formation (riche, pour pouvoir payer)
	jeu.europe.tresor = 20000
	jeu.ouvrir_europe()
	await _attendre()
	await _fermer_tout()
	var quais := jeu.europe.quais.size()
	jeu.ecran_europe.liste_formation()
	await _attendre()
	_choisir("Former")
	await _attendre()
	verifier("former un spécialiste l'envoie sur les quais", jeu.europe.quais.size() == quais + 1)
	if FenetreListe.active:
		FenetreListe.active.fermer()
	Manette.mode_manette = false
