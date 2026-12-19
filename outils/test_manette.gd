## TEST des commandes de la manette (0.16.0) : la roue des ordres, « Aller à… » par visée,
## et le départ d'Europe avec Entrée (Start). Écrit « OK » ou « ÉCHEC » pour chaque point,
## enregistre une capture de la roue (user://logs/test_roue.png), puis se ferme.
## Lancer la scène outils/test_manette.tscn (F6).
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
	for i in 3:
		await get_tree().process_frame
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _textes(ordres: Array) -> Array:
	return ordres.map(func(o: Array) -> String: return o[0])


func _fermer_fenetres() -> void:
	for enfant in jeu.get_children():
		if enfant is Window:
			enfant.free()


func _tests() -> void:
	_fermer_fenetres()
	var navire := jeu.unite_active
	verifier("une unité active au départ (le navire)", navire != null and navire.est_navire(),
			navire.nom() if navire else "aucune")

	# --- les ordres de la roue
	var ordres := jeu.ordres_roue()
	var textes := _textes(ordres)
	verifier("la roue propose des ordres", ordres.size() >= 5, ", ".join(textes))
	verifier("un navire peut partir pour l'Europe", "Vers l'Europe" in textes)
	verifier("le port d'Europe est toujours là", "Port d'Europe" in textes)
	verifier("pas de « Fonder » pour un navire", not "Fonder une colonie" in textes)
	verifier("pas de labour pour un navire", not "Labourer / défricher" in textes)
	var colon := jeu.creer_unite("pionnier", navire.case + Vector2i(0, 0))
	jeu.selectionner(colon)
	var textes_pionnier := _textes(jeu.ordres_roue())
	verifier("un pionnier peut labourer et tracer une route",
			"Labourer / défricher" in textes_pionnier and "Tracer une route" in textes_pionnier)
	jeu.retirer_unite(colon)
	jeu.selectionner(navire)

	# --- la roue elle-même : pointer au stick, valider
	var roue := RoueOrdres.new()
	add_child(roue)
	var appels := []
	var essai := []
	for i in 8:
		essai.append(["Ordre %d" % i, func() -> void: appels.append(i)])
	roue.ouvrir(essai, "Essai")
	roue.choisir(Vector2(0, -1))
	verifier("stick vers le haut → le premier ordre", roue.choix == 0, str(roue.choix))
	roue.choisir(Vector2(1, 0))
	verifier("stick à droite → un quart de tour", roue.choix == 2, str(roue.choix))
	roue.choisir(Vector2(-0.7, 0.7))
	verifier("stick en bas à gauche → trois huitièmes de tour de plus", roue.choix == 5, str(roue.choix))
	roue.choisir(Vector2(0.1, 0.1))
	verifier("stick presque au repos : le choix ne change pas", roue.choix == 5)
	roue.valider()
	await get_tree().process_frame
	verifier("valider donne l'ordre pointé", appels == [5], str(appels))
	verifier("la roue se referme", not roue.visible)
	roue.ouvrir(essai, "Essai")
	roue.valider()
	await get_tree().process_frame
	verifier("valider sans rien pointer ne fait rien", appels == [5], str(appels))
	roue.queue_free()

	# --- « Aller à… » par visée
	jeu.commencer_visee()
	verifier("la visée commence", jeu.viser_destination)
	var cible := Vector2i(-1, -1)
	for d in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2)]:
		var c: Vector2i = navire.case + d
		if jeu.carte.dans_la_carte(c.x, c.y) and jeu.carte.est_eau(c.x, c.y) \
				and jeu.carte.terrain_en(c.x, c.y) != "haute_mer":
			cible = c
			break
	if cible == Vector2i(-1, -1):
		cible = navire.case + Vector2i(1, 0)
	var avant := navire.case
	jeu._viser(cible)
	verifier("la visée est finie", not jeu.viser_destination)
	verifier("le navire a reçu sa destination (ou y est déjà)", not navire.chemin.is_empty() \
			or navire.case != avant or navire.vers_europe, "case %s → %s" % [avant, cible])
	jeu.commencer_visee()
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.pressed = true
	jeu._unhandled_input(echap)
	verifier("Échap (B) annule la visée", not jeu.viser_destination)

	# --- la roue à l'écran, pour la capture
	_fermer_fenetres()
	Manette.mode_manette = true
	var vraie: RoueOrdres = Manette._roue
	vraie.ouvrir(jeu.ordres_roue(), navire.nom())
	for i in 4:
		await get_tree().process_frame
	vraie.choisir(Vector2(1, 0.3))
	for i in 4:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":    # (sans écran, pas de capture possible)
		get_viewport().get_texture().get_image().save_png("user://logs/test_roue.png")
	vraie.fermer()

	# --- Europe : Entrée (Start) fait partir le navire choisi
	var autre := jeu.creer_unite("caravelle", navire.case)
	jeu.unites.erase(autre)
	autre.get_parent().remove_child(autre)
	jeu.europe.navires_au_port.append(autre)
	jeu.ouvrir_europe()
	for i in 3:
		await get_tree().process_frame
	verifier("l'écran d'Europe est ouvert", jeu.ecran_europe.visible)
	verifier("le bouton de départ nomme sa touche", _bouton_depart(jeu.ecran_europe) != "",
			_bouton_depart(jeu.ecran_europe))
	var entree := InputEventKey.new()
	entree.keycode = KEY_ENTER
	entree.pressed = true
	jeu.ecran_europe._unhandled_input(entree)
	var en_mer := false
	for v in jeu.europe.voyages:
		if v["navire"] == autre:
			en_mer = true
	verifier("Entrée (Start) : le navire part pour le Nouveau Monde", en_mer and not autre in jeu.europe.navires_au_port)
	verifier("l'écran reste ouvert après le départ", jeu.ecran_europe.visible)
	jeu.ecran_europe._unhandled_input(entree)
	verifier("plus de navire au port : Entrée ferme l'écran", not jeu.ecran_europe.visible)
	Manette.mode_manette = false


func _bouton_depart(n: Node) -> String:
	if n is Button and "Partir pour le Nouveau Monde" in (n as Button).text:
		return (n as Button).text
	for enfant in n.get_children():
		var t := _bouton_depart(enfant)
		if t != "":
			return t
	return ""
