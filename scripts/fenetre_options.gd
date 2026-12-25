## La fenêtre des OPTIONS (0.28.0) : depuis l'écran titre (bouton « Options »), ou en
## partie (menu Vue → « Options d'affichage… »). Chaque choix s'applique tout de suite et
## est gardé d'une partie à l'autre.
##   Affichage  : mode de la fenêtre, résolution, synchronisation verticale, images par
##                seconde, taille de l'interface ;
##   Graphismes : effets d'image, vue 2.5D, qualité 2.5D, échelle de rendu 2.5D, grand texte.
## En partie, les graphismes changent à l'écran aussitôt ; depuis le titre, ils servent à
## la prochaine partie.
class_name FenetreOptions
extends RefCounted

const NOMS_EFFETS := {"complets": "Complets", "legers": "Légers", "aucun": "Aucun"}
const NOMS_QUALITE := {"haute": "Haute", "moyenne": "Moyenne", "basse": "Basse"}


## Ouvre la fenêtre. « jeu » : la partie en cours (null depuis l'écran titre).
static func ouvrir(parent: Node, jeu: Jeu = null) -> AcceptDialog:
	var f := AcceptDialog.new()
	f.title = "Options"
	f.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 6)
	f.add_child(pile)

	# ---------------------------------------------------------------- affichage
	var grille := _section(pile, "Affichage")
	var res := Options.resolutions_possibles()
	# (Les fonctions anonymes copient les variables locales à leur création : on passe
	# par un dictionnaire, qu'elles partagent, pour retrouver la liste des résolutions.)
	var refs := {}
	var modes := Options.MODES.map(func(m: Array) -> String: return m[1])
	_ligne(grille, "Mode", modes, Options.MODES.map(func(m: Array) -> String: return m[0]).find(Options.mode_ecran()),
			func(i: int) -> void:
				Options.appliquer_mode(Options.MODES[i][0])
				(refs["res"] as OptionButton).disabled = Options.MODES[i][0] != "fenetre",
			"Plein écran : le jeu prend tout l'écran, à sa résolution.\n"
			+ "Exclusif : plus rapide sur certaines machines, mais changer de fenêtre (Alt+Tab) est plus lent.")
	var noms_res: Array = res.map(func(r: Vector2i) -> String: return "%d × %d" % [r.x, r.y])
	var actuelle := res.find(Options.resolution())
	if actuelle < 0:
		noms_res.append("%d × %d" % [Options.resolution().x, Options.resolution().y])
		actuelle = noms_res.size() - 1
	var choix_res := _ligne(grille, "Résolution (fenêtre)", noms_res, actuelle,
			func(i: int) -> void:
				if i < res.size():
					Options.appliquer_resolution(res[i]),
			"La taille de la fenêtre. En plein écran, le jeu prend la résolution de l'écran.")
	choix_res.disabled = Options.mode_ecran() != "fenetre"
	refs["res"] = choix_res
	_ligne(grille, "Synchronisation verticale", ["Oui", "Non"], 0 if Options.vsync() else 1,
			func(i: int) -> void: Options.appliquer_vsync(i == 0),
			"Oui : pas de déchirure de l'image, et le jeu ne calcule pas plus d'images que l'écran n'en montre.")
	_ligne(grille, "Images par seconde (au plus)",
			Options.IMAGES.map(func(n: int) -> String: return "Sans limite" if n == 0 else str(n)),
			maxi(0, Options.IMAGES.find(Options.images_max())),
			func(i: int) -> void: Options.appliquer_images_max(Options.IMAGES[i]),
			"30 ou 60 : la batterie dure plus longtemps (Steam Deck, portable).")
	var echelles := Options.echelles_possibles()
	_ligne(grille, "Échelle de l'écran", echelles.map(func(e: Array) -> String: return e[1]),
			maxi(0, echelles.map(func(e: Array) -> String: return e[0]).find(Options.echelle_ecran())),
			func(i: int) -> void:
				Options.appliquer_echelle_ecran(echelles[i][0])
				if jeu and jeu.vue_25d:
					jeu.vue_25d.appliquer_qualite(jeu.vue_25d.qualite)
				f.reset_size.call_deferred()
				f.move_to_center.call_deferred(),
			"Le jeu est dessiné pour 1600 × 1000 points. Sur un grand écran (2560 × 1440, 4K…), chaque point devient\n"
			+ "plusieurs pixels : un multiple entier (×2 en 4K) donne les pixels les plus nets ; « Remplir l'écran »\n"
			+ "prend toute la place, un peu moins net. Un petit multiple montre plus de carte.")

	# ---------------------------------------------------------------- graphismes
	var grille2 := _section(pile, "Graphismes")
	var effets: String = str(ThemeJeu.reglage("effets", "complets"))
	_ligne(grille2, "Effets d'image", EffetsEcran.NIVEAUX.map(func(n: String) -> String: return NOMS_EFFETS[n]),
			maxi(0, EffetsEcran.NIVEAUX.find(effets)),
			func(i: int) -> void:
				var n: String = EffetsEcran.NIVEAUX[i]
				ThemeJeu.enregistrer_reglage("effets", n)
				if jeu and jeu.effets:
					jeu.effets.appliquer(n),
			"Sur la carte : flou de maquette sur les bords, halo de lumière, couleurs chaudes, coins assombris.")
	var vue := bool(ThemeJeu.reglage("vue_25d", false))
	_ligne(grille2, "Vue 2.5D (en relief)", ["Oui", "Non"], 0 if vue else 1,
			func(i: int) -> void:
				ThemeJeu.enregistrer_reglage("vue_25d", i == 0)
				if jeu:
					jeu._regler_vue_25d(i == 0),
			"La carte posée sur un plateau en relief, avec soleil, ombres et figurines debout.")
	var qualite: String = str(ThemeJeu.reglage("qualite_25d", "haute"))
	_ligne(grille2, "Qualité de la vue 2.5D", Vue25D.QUALITES.map(func(q: String) -> String: return NOMS_QUALITE.get(q, q)),
			maxi(0, Vue25D.QUALITES.find(qualite)),
			func(i: int) -> void:
				ThemeJeu.enregistrer_reglage("qualite_25d", Vue25D.QUALITES[i])
				if jeu and jeu.vue_25d:
					jeu.vue_25d.appliquer_qualite(Vue25D.QUALITES[i]),
			"Haute : ombres, flou de profondeur, eau et anticrénelage.\nBasse : pour les petites machines.")
	_ligne(grille2, "Échelle de rendu 2.5D",
			Options.ECHELLES_3D.map(func(e: float) -> String: return "%d %%" % roundi(e * 100)),
			maxi(0, Options.ECHELLES_3D.find(Options.echelle_3d())),
			func(i: int) -> void:
				Options.appliquer_echelle_3d(Options.ECHELLES_3D[i])
				if jeu and jeu.vue_25d:
					jeu.vue_25d.appliquer_qualite(jeu.vue_25d.qualite),
			"Moins de 100 % : la vue 2.5D calcule moins de pixels (plus fluide, un peu moins net).")
	_ligne(grille2, "Grand texte", ["Oui", "Non"], 0 if ThemeJeu.grand_texte() else 1,
			func(i: int) -> void:
				if (i == 0) != ThemeJeu.grand_texte():
					ThemeJeu.basculer_grand_texte()
					if jeu:
						jeu.mettre_a_jour_infos(),
			"Les textes à lire (infobulles, fenêtres, menus) en plus grand.")

	var note := Label.new()
	note.text = "Les choix s'appliquent tout de suite et sont gardés pour les prochaines parties." \
			+ ("" if jeu else "\nLes graphismes de la carte serviront dès la prochaine partie.")
	note.add_theme_color_override("font_color", Color(0.45, 0.32, 0.18))
	pile.add_child(note)

	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	parent.add_child(f)
	f.popup_centered()
	return f


## Un titre de section, puis une grille de deux colonnes (nom, choix).
static func _section(pile: VBoxContainer, titre: String) -> GridContainer:
	var t := Label.new()
	t.text = titre
	ThemeJeu.en_titre(t)
	t.add_theme_color_override("font_color", ThemeJeu.ENCRE)
	pile.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 6)
	pile.add_child(g)
	return g


## Une ligne : le nom de l'option, et la liste des choix (OptionButton).
static func _ligne(g: GridContainer, nom: String, choix: Array, actuel: int, quand: Callable, aide := "") -> OptionButton:
	var l := Label.new()
	l.text = nom
	l.tooltip_text = aide
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(l)
	var o := OptionButton.new()
	for texte in choix:
		o.add_item(str(texte))
	o.select(clampi(actuel, 0, choix.size() - 1))
	o.custom_minimum_size.x = 260
	o.tooltip_text = aide
	o.item_selected.connect(quand)
	g.add_child(o)
	return o
