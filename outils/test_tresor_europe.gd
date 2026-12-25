## TEST « le trésor arrive en Europe » (0.28.0) : un galion emporte un trésor ; à son
## arrivée, l'or est versé (impôt déduit), une FENÊTRE dit ce qu'on a gagné, et le convoi
## quitte vraiment la partie (avant, il restait dans la liste des unités, détruit).
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_tresor_europe.tscn (F6).
extends Node

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	var jeu: Jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _images(3)
	jeu.initiation = false
	var mer := Vector2i(-1, -1)
	for y in range(2, jeu.carte.hauteur - 2):
		for x in range(2, jeu.carte.largeur - 2):
			if mer == Vector2i(-1, -1) and jeu.carte.terrain_en(x, y) == "haute_mer" and jeu.unites_en(Vector2i(x, y)).is_empty():
				mer = Vector2i(x, y)
	var galion := jeu.creer_unite("galion", mer)
	var convoi := jeu.creer_unite("tresor", mer)
	convoi.valeur = 5000
	galion.embarquer(convoi)
	jeu.selectionner(galion)
	jeu.partir_vers_europe(galion)
	await _images(2)
	verifier("le galion fait voile vers l'Europe", jeu.europe.voyages.any(func(v: Dictionary) -> bool: return v["navire"] == galion))
	for v in jeu.europe.voyages:
		if v["navire"] == galion:
			v["tours"] = 1
	var avant: int = jeu.europe.tresor
	var impot: int = jeu.europe.impot
	jeu.fin_du_tour()
	await _images(3)
	var attendu := 5000 - 5000 * impot / 100
	verifier("l'or est versé, impôt déduit", jeu.europe.tresor - avant >= attendu,
			"%d de plus, %d attendus (impôt %d %%)" % [jeu.europe.tresor - avant, attendu, impot])
	verifier("le convoi quitte la liste des unités (aucune unité détruite n'y reste)",
			jeu.unites.all(func(u: Variant) -> bool: return is_instance_valid(u) and (u as Unite).type != "tresor"))
	var fenetres := jeu.get_children().filter(func(n: Node) -> bool: return n is AcceptDialog and "trésor" in n.title)
	verifier("une fenêtre annonce le trésor", fenetres.size() == 1)
	if fenetres.size() == 1:
		var texte: String = fenetres[0].dialog_text
		verifier("… avec sa valeur, l'impôt et le gain", "5000" in texte and ("+ %d" % attendu) in texte, texte)
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()
