## TEST « départ pour l'Europe » (0.17.1) : un navire parti pour l'Europe ne doit laisser
## AUCUNE image sur la carte (la « frégate fantôme »), même si son animation de départ
## est interrompue ; et il réapparaît normalement à son retour.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_depart_europe.tscn (F6).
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
	await get_tree().process_frame
	await get_tree().process_frame
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _secondes(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Deux cases de haute mer voisines, libres.
func _haute_mer() -> Array[Vector2i]:
	for y in range(2, jeu.carte.hauteur - 2):
		for x in range(2, jeu.carte.largeur - 3):
			var a := Vector2i(x, y)
			var b := Vector2i(x + 1, y)
			if jeu.carte.terrain_en(a.x, a.y) == "haute_mer" and jeu.carte.terrain_en(b.x, b.y) == "haute_mer" \
					and jeu.unite_rivale_en(a) == null and jeu.unite_rivale_en(b) == null \
					and jeu.unites_en(a).is_empty() and jeu.unites_en(b).is_empty():
				var r: Array[Vector2i] = [a, b]
				return r
	var aucune: Array[Vector2i] = []
	return aucune


func _sur_la_carte(n: Unite) -> bool:
	return is_instance_valid(n) and n.get_parent() == jeu.conteneur_unites


func _tests() -> void:
	jeu.initiation = false
	var cases := _haute_mer()
	verifier("deux cases de haute mer", cases.size() == 2)
	if cases.size() != 2:
		return

	# --- un départ normal : l'image s'en va à la fin de l'animation
	var f1 := jeu.creer_unite("fregate", cases[0])
	jeu.selectionner(f1)
	jeu.partir_vers_europe(f1)
	verifier("la frégate quitte la liste des unités", not f1 in jeu.unites)
	verifier("elle est en traversée", jeu.europe.voyages.any(func(v: Dictionary) -> bool: return v["navire"] == f1))
	await _secondes(1.5)
	verifier("départ normal : plus d'image sur la carte", not _sur_la_carte(f1))
	verifier("départ normal : opacité remise à 1", f1.modulate.a == 1.0, str(f1.modulate.a))

	# --- un départ dont l'animation est perdue : la frégate part EN PLEIN DÉPLACEMENT,
	# puis sa file d'animation est vidée (ce qui l'empêchait de finir : le fantôme)
	var f2 := jeu.creer_unite("fregate", cases[0])
	f2.deplacer_vers(cases[1])
	jeu.partir_vers_europe(f2)
	f2._apres_animation.clear()
	f2._pas_a_animer.clear()
	if f2._tween:
		f2._tween.kill()
	await _secondes(1.5)
	verifier("animation perdue : l'image est encore là (le bug reproduit)", _sur_la_carte(f2))
	await _secondes(2.0)
	verifier("animation perdue : le filet de sécurité retire l'image", not _sur_la_carte(f2))
	verifier("animation perdue : la frégate est toujours en traversée",
			jeu.europe.voyages.any(func(v: Dictionary) -> bool: return v["navire"] == f2) and not f2 in jeu.unites)

	# --- le retour : elle réapparaît, visible, et le filet ne la retire pas
	jeu.remettre_sur_carte(f2)
	await _secondes(1.0)
	verifier("au retour : de nouveau sur la carte et dans la liste", _sur_la_carte(f2) and f2 in jeu.unites)
	verifier("au retour : bien visible", f2.modulate.a > 0.99, str(f2.modulate.a))

	# --- un retour rapide (avant les 3 s) : le filet ne doit pas l'enlever
	var f3 := jeu.creer_unite("fregate", cases[1])
	jeu.partir_vers_europe(f3)
	await _secondes(1.2)
	jeu.remettre_sur_carte(f3)
	await _secondes(2.5)
	verifier("retour avant le filet : la frégate reste sur la carte", _sur_la_carte(f3) and f3 in jeu.unites)
