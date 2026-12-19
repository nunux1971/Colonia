## TEST « l'objectif se réduit » (0.20.0) : la touche Tab réduit la fenêtre de l'objectif
## en un petit onglet, et la rouvre ; le choix est gardé dans les réglages. Et en vue 2.5D,
## le fanion des unités se rapproche de la figurine (et revient au coin à l'arrêt).
## Écrit « OK » ou « ÉCHEC », puis se ferme. Les réglages du joueur sont remis à la fin.
## Lancer la scène outils/test_objectif_onglet.tscn (F6).
extends Node

var jeu: Jeu
var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	var replie_avant: Variant = ThemeJeu.reglage("objectif_replie", false)
	ThemeJeu.enregistrer_reglage("objectif_replie", false)
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _images(3)
	await _tests()
	ThemeJeu.enregistrer_reglage("objectif_replie", replie_avant)
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _tab() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_TAB
	e.pressed = true
	Input.parse_input_event(e)
	await _images(2)


func _tests() -> void:
	Objectifs.forces = true
	if jeu.objectifs.courant < 0:
		jeu.objectifs.courant = 0
	jeu._suivre_objectifs()
	var cadre: Objectifs.Cadre = jeu._cadre_objectif
	verifier("la fenêtre de l'objectif est là, ouverte", cadre.visible and not cadre.replie and cadre._consigne.visible)
	var hauteur_ouverte := cadre.size.y
	await _tab()
	verifier("Tab la réduit en onglet", cadre.replie and not cadre._consigne.visible and "(Tab)" in cadre._titre.text,
			cadre._titre.text)
	verifier("l'onglet est plus petit", cadre.size.y < hauteur_ouverte, "%d < %d" % [cadre.size.y, hauteur_ouverte])
	verifier("le choix est gardé", ThemeJeu.reglage("objectif_replie", false) == true)
	jeu._suivre_objectifs()
	verifier("une mise à jour ne la rouvre pas", cadre.replie and not cadre._consigne.visible)
	await _tab()
	verifier("Tab la rouvre", not cadre.replie and cadre._consigne.visible and "Objectif 1 / " in cadre._titre.text,
			cadre._titre.text)
	jeu.reduire_objectif()
	verifier("le menu Jeu la réduit aussi", cadre.replie)
	jeu.reduire_objectif()

	jeu._regler_vue_25d(true)
	verifier("vue 2.5D : le fanion va contre la figurine", Unite.fanion_contre_la_figurine)
	jeu._regler_vue_25d(false)
	verifier("vue normale : le fanion revient au coin", not Unite.fanion_contre_la_figurine)
