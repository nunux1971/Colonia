## TEST « l'écran tactile » : un toucher bref appuie sur un bouton de l'écran,
## et sur le bouton d'une fenêtre ouverte (une annonce).
## Un appui long fait un clic droit.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_tactile.tscn (F6).
extends Node

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	await _images(3)
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Comme _toucher, mais avec le numéro de doigt « index » (sur le Steam Deck, chaque
## toucher a un numéro de plus : 1, 2, 3…).
func _toucher_numero(ecran: Vector2, index: int) -> void:
	var fenetre := get_viewport().get_final_transform() * ecran
	for presse in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = index
		e.position = fenetre
		e.pressed = presse
		Input.parse_input_event(e)
		await _images(2)
	await _images(1)


## Un doigt posé puis levé en « ecran » (coordonnées de l'écran principal, avant mise à
## l'échelle), comme l'envoie le système.
func _toucher(ecran: Vector2, duree := 0.0) -> void:
	var fenetre := get_viewport().get_final_transform() * ecran
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = fenetre
	e.pressed = true
	Input.parse_input_event(e)
	await _images(2)
	if duree > 0:
		await get_tree().create_timer(duree).timeout
		await _images(2)
	var f := InputEventScreenTouch.new()
	f.index = 0
	f.position = fenetre
	f.pressed = false
	Input.parse_input_event(f)
	await _images(3)


func _tests() -> void:
	# 1. Un bouton sur l'écran principal.
	var appuis := [0]
	var bouton := Button.new()
	bouton.text = "Essai"
	bouton.position = Vector2(100, 100)
	bouton.size = Vector2(120, 40)
	bouton.pressed.connect(func() -> void: appuis[0] += 1)
	add_child(bouton)
	await _images(2)
	await _toucher(bouton.get_global_rect().get_center())
	verifier("un toucher appuie sur un bouton de l'écran", appuis[0] == 1, "%d appui(s)" % appuis[0])
	bouton.queue_free()

	# 2. Le bouton OK d'une fenêtre ouverte.
	var fermee := [false]
	var fenetre := AcceptDialog.new()
	fenetre.dialog_text = "Une annonce"
	fenetre.ok_button_text = "Fermer"
	fenetre.confirmed.connect(func() -> void: fermee[0] = true)
	add_child(fenetre)
	fenetre.popup_centered()
	await _images(4)
	var ok := fenetre.get_ok_button()
	var centre := Vector2(fenetre.position) + ok.get_global_rect().get_center()
	await _toucher(centre)
	verifier("un toucher appuie sur le bouton d'une fenêtre", fermee[0], "centre %s" % centre)
	if is_instance_valid(fenetre):
		fenetre.queue_free()
	await _images(2)

	# 3. Un appui long : un clic droit.
	var droits := [0]
	var zone := Control.new()
	zone.position = Vector2(300, 200)
	zone.size = Vector2(100, 100)
	zone.mouse_filter = Control.MOUSE_FILTER_STOP
	zone.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			droits[0] += 1)
	add_child(zone)
	await _images(2)
	await _toucher(zone.get_global_rect().get_center(), Manette.APPUI_LONG + 0.2)
	verifier("un appui long fait un clic droit", droits[0] == 1, "%d clic(s) droit(s)" % droits[0])

	# 3 bis. (0.28.2) Les touchers numérotés 5, 6, 7… (le Steam Deck) : chacun appuie.
	var appuis3 := [0]
	var bouton3 := Button.new()
	bouton3.text = "Essai 3"
	bouton3.position = Vector2(500, 100)
	bouton3.size = Vector2(120, 40)
	bouton3.pressed.connect(func() -> void: appuis3[0] += 1)
	add_child(bouton3)
	await _images(2)
	for n in [5, 6, 7]:
		await _toucher_numero(bouton3.get_global_rect().get_center(), n)
	verifier("des doigts numérotés 5, 6, 7 : trois appuis", appuis3[0] == 3, "%d appui(s)" % appuis3[0])
	# Un deuxième doigt posé pendant le premier ne compte pas.
	var centre3 := get_viewport().get_final_transform() * bouton3.get_global_rect().get_center()
	var ailleurs := get_viewport().get_final_transform() * Vector2(20, 20)
	for ev in [[8, centre3, true], [9, ailleurs, true], [9, ailleurs, false], [8, centre3, false]]:
		var t := InputEventScreenTouch.new()
		t.index = ev[0]
		t.position = ev[1]
		t.pressed = ev[2]
		Input.parse_input_event(t)
		await _images(2)
	verifier("un deuxième doigt pendant le premier est ignoré", appuis3[0] == 4, "%d appui(s)" % appuis3[0])
	bouton3.queue_free()

	# 4. Le tactile « géré par le système » (menu Vue) : un toucher appuie UNE fois
	#    (pas deux : le jeu ne double pas la conversion de Godot). Le réglage est remis.
	var avant: Variant = ThemeJeu.reglage("tactile_systeme", false)
	ThemeJeu.enregistrer_reglage("tactile_systeme", false)
	verifier("le système prend la main", Manette.basculer_tactile() and Input.emulate_mouse_from_touch)
	var appuis2 := [0]
	var bouton2 := Button.new()
	bouton2.text = "Essai 2"
	bouton2.position = Vector2(100, 300)
	bouton2.size = Vector2(120, 40)
	bouton2.pressed.connect(func() -> void: appuis2[0] += 1)
	add_child(bouton2)
	await _images(2)
	await _toucher(bouton2.get_global_rect().get_center())
	verifier("géré par le système : un toucher = un appui", appuis2[0] == 1, "%d appui(s)" % appuis2[0])
	verifier("le jeu reprend la main", not Manette.basculer_tactile() and not Input.emulate_mouse_from_touch)
	ThemeJeu.enregistrer_reglage("tactile_systeme", avant)
	Input.emulate_mouse_from_touch = bool(avant)
