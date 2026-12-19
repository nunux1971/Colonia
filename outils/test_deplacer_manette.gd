## TEST « déplacer une unité à la manette » (0.17.1) : de vrais appuis de manette, comme
## dans test_vraie_manette. On ferme ce qui est ouvert avec A, la croix déplace l'unité
## d'une case, puis le stick vise une case (le trajet s'affiche) et A y envoie l'unité.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_deplacer_manette.tscn (F6).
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


## Un bouton de la manette, enfoncé puis relâché.
func _bouton(b: JoyButton) -> void:
	for presse in [true, false]:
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
	await _images(3)


## Un pas du curseur de case : le stick poussé, puis relâché.
func _pas_de_curseur(v: Vector2) -> void:
	await _stick(v)
	await _stick(Vector2.ZERO)


## Une rangée de 4 cases de terre libres (pas de village, de colonie ni d'unité).
func _rangee_de_terre() -> Vector2i:
	for y in range(4, jeu.carte.hauteur - 4):
		for x in range(4, jeu.carte.largeur - 8):
			var bon := true
			for k in 4:
				var c := Vector2i(x + k, y)
				if jeu.carte.est_eau(c.x, c.y) or jeu.amerindiens.village_en(c) != null \
						or jeu.colonie_quelconque_en(c) != null or jeu.unite_rivale_en(c) != null \
						or not jeu.unites_en(c).is_empty():
					bon = false
					break
			if bon:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _tests() -> void:
	# --- A ferme les fenêtres ouvertes (l'accueil, puis le conseil de la manette)
	for i in 6:
		if Manette._fenetre_ouverte() == null:
			break
		await _bouton(JOY_BUTTON_A)
		await _images(4)
	jeu._annonces_en_attente.clear()
	verifier("A a fermé les fenêtres de départ", Manette._fenetre_ouverte() == null,
			str(Manette._fenetre_ouverte()))

	# --- un éclaireur (4 mouvements) sur une rangée de terre
	var depart := _rangee_de_terre()
	verifier("une rangée de 4 cases de terre", depart != Vector2i(-1, -1))
	if depart == Vector2i(-1, -1):
		return
	jeu.brouillard.reveler(depart + Vector2i(2, 0), 5)
	var u := jeu.creer_unite("eclaireur", depart)
	jeu.selectionner(u)
	await _images(4)
	verifier("l'éclaireur est l'unité active", jeu.unite_active == u)

	# --- la croix : une case vers la droite
	await _bouton(JOY_BUTTON_DPAD_RIGHT)
	await _images(10)
	# (Le conseil de la manette a pu s'ouvrir au premier bouton : on le ferme.)
	if Manette._fenetre_ouverte() != null:
		await _bouton(JOY_BUTTON_A)
		await _images(4)
		if u.case == depart:
			await _bouton(JOY_BUTTON_DPAD_RIGHT)
			await _images(10)
	verifier("la croix déplace l'unité d'une case", u.case == depart + Vector2i(1, 0), str(u.case))
	if jeu.unite_active != u:
		jeu.selectionner(u)
	verifier("le mode manette est actif", Manette.mode_manette and Manette.mode_case)

	# SANS ÉCRAN (Godot lancé avec --headless, par exemple par le MCP) : la souris n'existe
	# pas, le curseur de la manette (qui la déplace) ne peut pas viser. On vérifie alors la
	# même logique directement : le trajet affiché pour une case, puis l'envoi de l'unité.
	var sans_ecran := DisplayServer.get_name() == "headless"
	var visee: Vector2i
	var avant := u.case
	if sans_ecran:
		print("  (sans écran : pas de souris ; le trajet et l'envoi sont vérifiés directement)")
		visee = u.case + Vector2i(2, 0)
		jeu._montrer_trajet_manette(visee)
		verifier("le trajet de l'unité s'affiche", not jeu.trajet.cases.is_empty() and jeu.trajet.cases[-1] == visee,
				str(jeu.trajet.cases))
		verifier("A y enverrait l'unité", jeu._a_envoie_l_unite(visee))
		jeu._viser(visee)
		await _images(20)
	else:
		# --- le stick : le curseur rejoint l'unité, puis deux cases à droite
		await _pas_de_curseur(Vector2(1, 0))
		await _pas_de_curseur(Vector2(1, 0))
		visee = Manette._case
		verifier("le curseur vise une case à droite de l'unité", visee.y == u.case.y and visee.x > u.case.x,
				"curseur %s, unité %s" % [visee, u.case])
		verifier("le curseur est bien sur cette case", jeu.case_sous_souris() == visee,
				"%s / %s" % [jeu.case_sous_souris(), visee])
		verifier("le trajet de l'unité s'affiche", not jeu.trajet.cases.is_empty() and jeu.trajet.cases[-1] == visee,
				str(jeu.trajet.cases))
		# --- A : l'unité y va
		await _bouton(JOY_BUTTON_A)
		await _images(20)
	verifier("A envoie l'unité sur la case visée", u.case == visee or (u.case != avant and u.chemin.size() > 0),
			"case %s, chemin %s" % [u.case, u.chemin])
	verifier("le trajet affiché s'efface", jeu.trajet.cases.is_empty())
	verifier("aucune fenêtre ne s'est ouverte", Manette._fenetre_ouverte() == null, str(Manette._fenetre_ouverte()))

	# --- A sur l'unité active : pas de déplacement
	if jeu.unite_active == u:
		jeu.trajet.effacer()
		verifier("sur l'unité active, A n'envoie nulle part", not jeu._a_envoie_l_unite(u.case))
