## TEST « l'écran titre et les options » (0.28.0) : l'écran titre s'anime et propose
## « Options » ; la fenêtre des options règle et garde chaque choix (images par seconde,
## taille de l'interface, synchronisation, effets d'image, qualité 2.5D…) ; en partie,
## les effets d'image et la vue 2.5D changent tout de suite. Les réglages du joueur sont
## remis comme avant à la fin.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_options.tscn (F6).
extends Node

const CLES := ["mode_ecran", "plein_ecran", "resolution", "vsync", "images_max", "echelle_ecran",
		"echelle_3d", "effets", "vue_25d", "qualite_25d"]
## Les valeurs par défaut, pour remettre un réglage que le joueur n'avait pas encore.
const DEFAUTS := {"mode_ecran": "", "plein_ecran": true, "resolution": [1600, 1000], "vsync": true,
		"images_max": 0, "echelle_ecran": "auto", "echelle_3d": 1.0, "effets": "complets",
		"vue_25d": false, "qualite_25d": "haute"}
var echecs := 0
var _sauvegarde := {}


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	for cle in CLES:
		_sauvegarde[cle] = ThemeJeu.reglage(cle, DEFAUTS[cle])
	await _titre()
	await _en_partie()
	for cle in CLES:
		ThemeJeu.enregistrer_reglage(cle, _sauvegarde[cle])
	Engine.max_fps = int(ThemeJeu.reglage("images_max", 0))
	Options.appliquer_echelle_ecran(str(ThemeJeu.reglage("echelle_ecran", "auto")))
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


## Les boutons (et listes) d'une fenêtre, par leur texte.
func _trouver(n: Node, texte: String) -> Node:
	if n is Button and (n as Button).text == texte:
		return n
	for e in n.get_children(true):
		var r := _trouver(e, texte)
		if r:
			return r
	return null


func _listes(n: Node, liste: Array) -> Array:
	if n is OptionButton:
		liste.append(n)
	for e in n.get_children(true):
		_listes(e, liste)
	return liste


## Choisit l'élément « i » d'une liste, comme si le joueur l'avait fait.
func _choisir(o: OptionButton, i: int) -> void:
	o.select(i)
	o.item_selected.emit(i)


func _titre() -> void:
	var titre: Control = (load("res://scenes/titre.tscn") as PackedScene).instantiate()
	add_child(titre)
	await _images(5)
	var anime := titre.get_children().filter(func(e: Node) -> bool: return e is TitreAnime)
	verifier("l'écran titre s'anime", anime.size() == 1)
	if anime.size() == 1:
		var t0: float = anime[0]._t
		await _images(5)
		verifier("… et le temps passe", anime[0]._t > t0)
	var bouton := _trouver(titre, "Options") as Button
	verifier("un bouton « Options »", bouton != null)
	if bouton == null:
		titre.queue_free()
		return
	bouton.pressed.emit()
	await _images(3)
	var f := titre.get_children().filter(func(e: Node) -> bool: return e is AcceptDialog and e.title == "Options")
	verifier("la fenêtre des options s'ouvre", f.size() == 1)
	if f.size() == 1:
		var listes := _listes(f[0], [])
		verifier("dix réglages", listes.size() == 10, str(listes.size()))
		# 0 mode, 1 résolution, 2 vsync, 3 images, 4 interface, 5 effets, 6 vue, 7 qualité, 8 échelle 3D, 9 grand texte
		_choisir(listes[3], Options.IMAGES.find(60))
		verifier("60 images par seconde au plus", Engine.max_fps == 60 and Options.images_max() == 60)
		_choisir(listes[4], 1)
		verifier("l'échelle « remplir l'écran » (gardée)", Options.echelle_ecran() == "ajustee")
		# Le calcul de l'échelle, pour des écrans qu'on n'a pas ici :
		# 4K → ajustement 2,16 ; 2560 × 1440 → 1,44 ; Steam Deck (1280 × 800) → 0,8.
		verifier("4K, automatique : ×2, pixels nets", is_equal_approx(Options.calculer_echelle("auto", 2.16), 2.0))
		verifier("4K, remplir : ×2,16", is_equal_approx(Options.calculer_echelle("ajustee", 2.16), 2.16))
		verifier("4K, ×1 : on voit plus de carte", is_equal_approx(Options.calculer_echelle("1", 2.16), 1.0))
		verifier("2560 × 1440, automatique : remplir (×1,44)", is_equal_approx(Options.calculer_echelle("auto", 1.44), 1.44))
		verifier("2560 × 1440, ×1 net", is_equal_approx(Options.calculer_echelle("1", 1.44), 1.0))
		verifier("jamais plus grand que l'écran (×3 demandé en 4K → ×2)", is_equal_approx(Options.calculer_echelle("3", 2.16), 2.0))
		verifier("Steam Deck : on réduit pour que tout tienne (×0,8)", is_equal_approx(Options.calculer_echelle("auto", 0.8), 0.8)
				and is_equal_approx(Options.calculer_echelle("2", 0.8), 0.8))
		_choisir(listes[2], 1)
		verifier("sans synchronisation verticale (gardé)", not Options.vsync())
		_choisir(listes[5], 1)
		verifier("effets d'image « légers » (gardé)", ThemeJeu.reglage("effets", "") == "legers")
		_choisir(listes[7], 2)
		verifier("qualité 2.5D « basse » (gardé)", ThemeJeu.reglage("qualite_25d", "") == "basse")
		_choisir(listes[8], 1)
		verifier("échelle de rendu 2.5D à 75 % (gardé)", is_equal_approx(Options.echelle_3d(), 0.75))
		_choisir(listes[0], 0)
		verifier("le mode fenêtre rend la résolution choisissable", not (listes[1] as OptionButton).disabled
				and Options.mode_ecran() == "fenetre")
		_choisir(listes[0], 1)
		verifier("en plein écran, la résolution est grisée", (listes[1] as OptionButton).disabled)
		f[0].queue_free()
	titre.queue_free()
	await _images(2)


func _en_partie() -> void:
	var jeu: Jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _images(4)
	var f := FenetreOptions.ouvrir(jeu, jeu)
	await _images(2)
	var listes := _listes(f, [])
	_choisir(listes[5], 2)
	verifier("en partie : les effets d'image changent aussitôt", jeu.effets.niveau == "aucun")
	_choisir(listes[6], 0)
	await _images(3)
	verifier("en partie : la vue 2.5D s'allume", jeu.vue_25d != null and jeu.vue_25d.active)
	_choisir(listes[8], 2)
	verifier("… à l'échelle de rendu choisie", jeu.vue_25d != null and is_equal_approx(jeu.vue_25d._vue_3d.scaling_3d_scale, 0.5))
	_choisir(listes[6], 1)
	await _images(3)
	verifier("en partie : la vue 2.5D s'éteint", not jeu.vue_25d.active)
	f.queue_free()
	jeu.queue_free()
	await _images(2)
