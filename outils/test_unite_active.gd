## TEST « l'unité active au-dessus » (0.28.0) : sur une case à deux unités, l'unité active
## passe toujours devant, même si l'autre était restée « devant » (un navire revenu
## d'Europe…).
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_unite_active.tscn (F6).
extends Node

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	var jeu: Jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await get_tree().process_frame
	var ici := Vector2i(-1, -1)
	for y in range(3, jeu.carte.hauteur - 3):
		for x in range(3, jeu.carte.largeur - 3):
			if ici == Vector2i(-1, -1) and not jeu.carte.est_eau(x, y) and jeu.colonie_en(Vector2i(x, y)) == null:
				ici = Vector2i(x, y)
	var a := jeu.creer_unite("colon", ici)
	var b := jeu.creer_unite("soldat", ici)
	b.z_index = 1                     # une unité restée « devant » d'une ancienne sélection
	jeu.selectionner(a)
	verifier("l'unité active passe devant l'autre", a.z_index > b.z_index, "%d contre %d" % [a.z_index, b.z_index])
	jeu.selectionner(b)
	verifier("… et l'autre, choisie à son tour, aussi", b.z_index > a.z_index, "%d contre %d" % [b.z_index, a.z_index])
	verifier("l'ancienne active n'est plus sélectionnée", not a.selectionnee and b.selectionnee)
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()
