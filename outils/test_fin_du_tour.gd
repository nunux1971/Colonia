## TEST « fin du tour » (0.18.1) : tant qu'une unité peut encore jouer, Entrée (ou Start,
## ou le bouton) ne finit pas le tour : le jeu montre l'unité et demande confirmation.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_fin_du_tour.tscn (F6).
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


## Ferme toutes les fenêtres ouvertes (annonces, nouvelles, conseils…).
func _fermer_tout() -> void:
	for n in [jeu, jeu.ecran_colonie, jeu.ecran_europe]:
		for enfant in n.get_children():
			if enfant is Window:
				enfant.free()
	jeu._annonces_en_attente.clear()
	await _images(2)


## Une touche du clavier, enfoncée puis relâchée (comme le ferait le joueur).
func _touche(code: Key) -> void:
	for presse in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = presse
		Input.parse_input_event(e)
		await _images(2)


func _tests() -> void:
	await _fermer_tout()
	jeu.initiation = false
	var u := jeu.unite_suivante()
	verifier("au début, une unité peut jouer", u != null)
	if u == null:
		return
	var tour := jeu.tour

	# --- Entrée avec une unité en attente : pas de fin du tour, une question
	jeu.selectionner(null)
	await _touche(KEY_ENTER)
	await _images(3)
	verifier("Entrée ne finit pas le tour", jeu.tour == tour, "tour %d → %d" % [tour, jeu.tour])
	var q: ConfirmationDialog = jeu._question_fin_du_tour
	verifier("la question « Finir le tour quand même ? » est posée", is_instance_valid(q) and q.visible)
	verifier("l'unité qui attend est sélectionnée", jeu.unite_active != null and jeu.peut_encore_jouer(jeu.unite_active),
			str(jeu.unite_active))
	if is_instance_valid(q):
		verifier("la question nomme l'unité", jeu.unite_active.nom() in q.dialog_text, q.dialog_text)

	# --- « Jouer cette unité » : on reste dans le tour
	if is_instance_valid(q):
		q.get_cancel_button().pressed.emit()
		await _images(3)
	verifier("« Jouer cette unité » : toujours le même tour", jeu.tour == tour)
	verifier("la question est fermée", not is_instance_valid(jeu._question_fin_du_tour))

	# --- le bouton du panneau, puis « Finir le tour » : le tour finit
	jeu.panneau.fin_du_tour_demandee.emit()
	await _images(3)
	q = jeu._question_fin_du_tour
	verifier("le bouton « Fin du tour » pose la question aussi", is_instance_valid(q) and q.visible)
	if is_instance_valid(q):
		q.get_ok_button().pressed.emit()
	await _images(6)
	verifier("« Finir le tour » : le tour est fini", jeu.tour == tour + 1, "tour %d → %d" % [tour, jeu.tour])

	# --- plus aucune unité en attente : Entrée finit le tour tout de suite
	await _fermer_tout()
	for v in jeu.unites:
		v.mouvements_restants = 0
	var avant := jeu.tour
	jeu.selectionner(null)
	await _touche(KEY_ENTER)
	await _images(6)
	verifier("sans unité en attente, Entrée finit le tour aussitôt", jeu.tour == avant + 1,
			"tour %d → %d" % [avant, jeu.tour])
	verifier("… sans poser de question", not is_instance_valid(jeu._question_fin_du_tour))
