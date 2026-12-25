## TEST « les sentinelles montent à bord » (0.28.0) : dans une colonie, une unité en
## sentinelle monte d'elle-même dans un navire au port qui a de la place — quand le
## navire entre au port, ou quand on la met en sentinelle (touche S) alors qu'il y est
## déjà. Une unité fortifiée reste à terre, un navire plein n'embarque personne, et un
## trésor ne monte que sur un galion.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_sentinelles_bord.tscn (F6).
extends Node

var jeu: Jeu
var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _images(3)
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


## Fonde une colonie sur une terre au bord de l'océan ; renvoie [terre, mer].
func _colonie_cotiere() -> Array:
	jeu.initiation = false
	for y in range(4, jeu.carte.hauteur - 4):
		for x in range(4, jeu.carte.largeur - 4):
			var terre := Vector2i(x, y)
			if jeu.carte.est_eau(x, y) or jeu.carte.terrain_en(x, y) == "arctique" or not jeu.unites_en(terre).is_empty():
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var mer: Vector2i = terre + d
				if jeu.carte.terrain_en(mer.x, mer.y) != "ocean" or not jeu.unites_en(mer).is_empty() \
						or jeu.unite_rivale_en(mer) != null:
					continue
				var colon := jeu.creer_unite("colon", terre)
				jeu.selectionner(colon)
				jeu.fonder_colonie()
				if jeu.colonie_en(terre) != null:
					return [terre, mer]
				jeu.retirer_unite(colon)
	return []


func _tests() -> void:
	var lieux := _colonie_cotiere()
	verifier("une colonie au bord de l'océan", not lieux.is_empty())
	if lieux.is_empty():
		return
	var terre: Vector2i = lieux[0]
	var mer: Vector2i = lieux[1]

	# --- le navire entre au port : la sentinelle monte, la fortifiée reste
	var garde := jeu.creer_unite("soldat", terre)
	garde.sentinelle = true
	var fort := jeu.creer_unite("soldat", terre)
	fort.fortifie = true
	var navire := jeu.creer_unite("caravelle", mer)
	navire.mouvements_restants = 9
	jeu.deplacer_unite(navire, terre - mer, false)
	await _images(2)
	verifier("le navire est au port", navire.case == terre)
	verifier("la sentinelle est montée à bord", garde.est_a_bord() and garde.transporteur == navire)
	verifier("… et n'est plus en sentinelle", not garde.sentinelle)
	verifier("l'unité fortifiée reste à terre", not fort.est_a_bord())

	# --- touche S avec le navire déjà au port
	var colon := jeu.creer_unite("colon", terre)
	if jeu.ecran_colonie.visible:
		jeu.ecran_colonie.fermer()
	await _images(2)
	jeu.selectionner(colon)
	var e := InputEventKey.new()
	e.keycode = KEY_S
	e.pressed = true
	# (Directement à la carte : la scène de fondation, encore à l'écran, garde le clavier.)
	jeu._unhandled_input(e)
	await _images(3)
	verifier("S avec un navire au port : l'unité monte à bord", colon.est_a_bord() and colon.transporteur == navire)
	verifier("… et l'unité active n'est plus elle", jeu.unite_active != colon)

	# --- un navire plein n'embarque personne
	while navire.places_libres() > 0:
		navire.charger("Bois", 100)
	var attend := jeu.creer_unite("colon", terre)
	attend.sentinelle = true
	verifier("navire plein : personne ne monte", jeu.embarquer_sentinelles_en(terre, false) == "" and not attend.est_a_bord())

	# --- un trésor : seulement sur un galion
	navire.marchandises.clear()
	attend.sentinelle = false
	var tresor := jeu.creer_unite("tresor", terre)
	tresor.sentinelle = true
	jeu.embarquer_sentinelles_en(terre, false)
	verifier("un trésor ne monte pas sur une caravelle", not tresor.est_a_bord())
	var galion := jeu.creer_unite("galion", terre)
	jeu.embarquer_sentinelles_en(terre, false)
	verifier("… mais sur un galion, oui", tresor.est_a_bord() and tresor.transporteur == galion)
