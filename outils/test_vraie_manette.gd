## TEST « comme une vraie manette » (0.16.0) : les boutons sont envoyés à Godot comme ceux
## d'une manette branchée (Input.parse_input_event), et rien n'est appelé directement. On
## vérifie ainsi le chemin complet : une annonce se ferme avec A, une question s'annule avec
## B, une liste se parcourt à la croix, la roue (Y maintenu + stick) envoie un navire vers
## l'Europe, et ses passagers débarquent. Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_vraie_manette.tscn (F6).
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
	await _images(3)
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secondes(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Un bouton de la manette, enfoncé puis relâché (ou seulement l'un des deux).
func _bouton(b: JoyButton, appui := true, relache := true) -> void:
	for presse in ([true] if appui else []) + ([false] if relache else []):
		var e := InputEventJoypadButton.new()
		e.device = Manette._appareil()
		e.button_index = b
		e.pressed = presse
		Input.parse_input_event(e)
		await _images(2)


## Le stick gauche, poussé dans cette direction (Vector2.ZERO : relâché).
func _stick(v: Vector2) -> void:
	for axe in [[JOY_AXIS_LEFT_X, v.x], [JOY_AXIS_LEFT_Y, v.y]]:
		var e := InputEventJoypadMotion.new()
		e.device = Manette._appareil()
		e.axis = axe[0]
		e.axis_value = axe[1]
		Input.parse_input_event(e)
	await _images(2)


func _fermer_tout() -> void:
	for n in [jeu, jeu.ecran_colonie, jeu.ecran_europe]:
		for enfant in n.get_children():
			if enfant is Window:
				enfant.free()
	await _images(2)


func _tests() -> void:
	await _fermer_tout()

	# --- une annonce : A la ferme
	jeu._annoncer("Annonce", "Une nouvelle importante.", "Bien")
	await _images(3)
	var annonce: Window = Manette._fenetre_ouverte()
	verifier("une annonce est ouverte", annonce is AcceptDialog)
	await _bouton(JOY_BUTTON_A)
	await _images(3)
	verifier("A ferme l'annonce", not is_instance_valid(annonce) or not annonce.visible)

	# --- une question : B annule
	var q := ConfirmationDialog.new()
	q.dialog_text = "Payer 100 or ?"
	var reponse := []
	q.confirmed.connect(func() -> void: reponse.append("oui"))
	q.canceled.connect(func() -> void: reponse.append("non"))
	jeu.add_child(q)
	q.popup_centered()
	await _images(3)
	await _bouton(JOY_BUTTON_B)
	verifier("B annule la question", reponse == ["non"] and not q.visible, str(reponse))
	q.free()

	# --- une question : la croix change de bouton, A appuie
	var q2 := ConfirmationDialog.new()
	q2.dialog_text = "Encore ?"
	q2.ok_button_text = "Oui"
	q2.cancel_button_text = "Non"
	var reponse2 := []
	q2.confirmed.connect(func() -> void: reponse2.append("oui"))
	q2.canceled.connect(func() -> void: reponse2.append("non"))
	jeu.add_child(q2)
	q2.popup_centered()
	await _images(3)
	var vise_avant: String = (Manette._vise as Button).text if Manette._vise is Button else "?"
	await _bouton(JOY_BUTTON_DPAD_RIGHT)
	var vise_apres: String = (Manette._vise as Button).text if Manette._vise is Button else "?"
	verifier("la croix change de bouton", vise_avant != vise_apres, "%s → %s" % [vise_avant, vise_apres])
	await _bouton(JOY_BUTTON_A)
	verifier("A appuie sur le bouton visé", reponse2.size() == 1 and \
			((vise_apres == "Oui" and reponse2[0] == "oui") or (vise_apres == "Non" and reponse2[0] == "non")),
			"%s → %s" % [vise_apres, reponse2])
	if is_instance_valid(q2):
		q2.free()

	# --- une liste : la croix descend, A choisit
	var choix := []
	FenetreListe.ouvrir(jeu, "Essai", "", [["Un", func() -> void: choix.append(1)],
			["Deux", func() -> void: choix.append(2)], ["Trois", func() -> void: choix.append(3)]])
	await _images(3)
	await _bouton(JOY_BUTTON_DPAD_DOWN)
	await _bouton(JOY_BUTTON_DPAD_DOWN)
	await _bouton(JOY_BUTTON_A)
	await _images(2)
	verifier("liste : bas, bas, A → le troisième choix", choix == [3], str(choix))
	verifier("la liste s'est refermée", FenetreListe.active == null)

	# --- la roue : Y maintenu, le stick pointe « Vers l'Europe », Y relâché
	# (Le conseil « La manette » s'est ouvert au premier bouton : on le ferme, comme le
	# ferait le joueur. La roue, elle, ne s'ouvre jamais par-dessus une fenêtre.)
	await _images(10)
	await _fermer_tout()
	jeu._annonces_en_attente.clear()
	var navire := jeu.unite_active
	verifier("le navire est l'unité active", navire != null and navire.est_navire())
	var ordres := jeu.ordres_roue()
	var i := -1
	for k in ordres.size():
		if ordres[k][0] == "Vers l'Europe":
			i = k
	verifier("« Vers l'Europe » est dans la roue", i >= 0)
	await _bouton(JOY_BUTTON_Y, true, false)          # Y enfoncé…
	await _secondes(0.4)                              # … maintenu
	verifier("Y maintenu ouvre la roue", Manette._roue.visible)
	var angle := -PI / 2.0 + TAU * i / ordres.size()
	await _stick(Vector2(cos(angle), sin(angle)))
	verifier("le stick pointe le bon ordre", Manette._roue.choix == i, "%d / %d" % [Manette._roue.choix, i])
	await _stick(Vector2.ZERO)
	await _bouton(JOY_BUTTON_Y, false, true)          # Y relâché : l'ordre est donné
	await _images(4)
	verifier("la roue se referme", not Manette._roue.visible)
	var parti := not navire in jeu.unites
	verifier("le navire part vers l'Europe (ou fait route vers la haute mer)",
			parti or (navire.vers_europe and not navire.chemin.is_empty()),
			"parti" if parti else "chemin %d, vers l'Europe : %s" % [navire.chemin.size(), navire.vers_europe])
	await _fermer_tout()

	# --- débarquer : un navire chargé, le long de la côte
	var cote := Vector2i(-1, -1)
	for y in range(3, jeu.carte.hauteur - 3):
		for x in range(3, jeu.carte.largeur - 3):
			if cote == Vector2i(-1, -1) and jeu.carte.terrain_en(x, y) == "ocean":
				for d in Colonie.VOISINES:
					var c: Vector2i = Vector2i(x, y) + d
					if not jeu.carte.est_eau(c.x, c.y) and jeu.amerindiens.village_en(c) == null:
						cote = Vector2i(x, y)
	verifier("une case de mer le long de la côte", cote != Vector2i(-1, -1))
	var bateau := jeu.creer_unite("caravelle", cote)
	var colon := jeu.creer_unite("colon", cote)
	jeu.unites.erase(colon)
	bateau.embarquer(colon)
	jeu.selectionner(bateau)
	var noms := jeu.ordres_roue().map(func(o: Array) -> String: return o[0])
	verifier("« Débarquer… » est dans la roue", "Débarquer…" in noms, ", ".join(noms))
	jeu.liste_debarquement(bateau)
	await _images(3)
	if FenetreListe.active:
		await _bouton(JOY_BUTTON_A)
		await _images(3)
	verifier("le colon est à terre", bateau.cargaison.is_empty() and not jeu.carte.est_eau(colon.case.x, colon.case.y),
			"à bord : %d, case %s" % [bateau.cargaison.size(), colon.case])

	# --- partir pour l'Europe depuis la côte (pas en haute mer) : il y va d'abord
	await _fermer_tout()
	jeu.selectionner(bateau)
	verifier("le navire du débarquement est le long de la côte",
			jeu.carte.terrain_en(bateau.case.x, bateau.case.y) != "haute_mer", jeu.carte.terrain_en(bateau.case.x, bateau.case.y))
	jeu.partir_vers_europe_de_partout()
	await _images(3)
	var en_route := not bateau in jeu.unites or (bateau.vers_europe and (not bateau.chemin.is_empty() \
			or jeu.carte.terrain_en(bateau.case.x, bateau.case.y) == "haute_mer"))
	verifier("depuis la côte : il gagne la haute mer, puis l'Europe", en_route,
			"chemin %d, vers l'Europe : %s" % [bateau.chemin.size(), bateau.vers_europe])
