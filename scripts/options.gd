## Les OPTIONS D'AFFICHAGE (0.28.0) : mode de la fenêtre, résolution, synchronisation
## verticale, limite d'images par seconde, taille de l'interface, échelle de rendu de la
## vue 2.5D. Tout est gardé dans user://reglages.cfg (voir ThemeJeu.reglage) et appliqué
## au démarrage (ThemeJeu.appliquer), puis dès qu'on change une option (FenetreOptions).
##
## Les options de GRAPHISMES déjà existantes (effets d'image, vue 2.5D, qualité 2.5D,
## grand texte) gardent leurs réglages et leur code ; la fenêtre des options les règle
## aussi.
class_name Options
extends RefCounted

## Les modes de la fenêtre : [clé, nom].
const MODES := [["fenetre", "Fenêtre"], ["plein_ecran", "Plein écran"], ["exclusif", "Plein écran exclusif"]]
## Les tailles de fenêtre proposées (seulement celles qui tiennent sur l'écran).
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900),
		Vector2i(1600, 1000), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1440),
		Vector2i(2560, 1600), Vector2i(3840, 2160)]
## Limite d'images par seconde (0 = sans limite).
const IMAGES := [30, 60, 90, 120, 144, 0]
## Taille de l'interface : agrandit ou réduit TOUT ce qui est dessiné (utile sur le petit
## écran du Steam Deck, ou sur un très grand écran).
const ECHELLES := [0.75, 0.9, 1.0, 1.25, 1.5]
## Échelle de rendu de la vue 2.5D : moins de pixels à calculer, pour les petites machines.
const ECHELLES_3D := [1.0, 0.75, 0.5]


# ------------------------------------------------------------------ lire

static func mode_ecran() -> String:
	var m: String = str(ThemeJeu.reglage("mode_ecran", ""))
	if m == "":                        # (avant 0.28.0 : seulement plein écran oui / non)
		m = "plein_ecran" if ThemeJeu.reglage("plein_ecran", true) else "fenetre"
	return m


static func resolution() -> Vector2i:
	var r: Variant = ThemeJeu.reglage("resolution", [1600, 1000])
	if r is Array and r.size() == 2:
		return Vector2i(int(r[0]), int(r[1]))
	return Vector2i(1600, 1000)


static func vsync() -> bool:
	return bool(ThemeJeu.reglage("vsync", true))


static func images_max() -> int:
	return int(ThemeJeu.reglage("images_max", 0))


static func echelle_interface() -> float:
	return float(ThemeJeu.reglage("echelle_interface", 1.0))


static func echelle_3d() -> float:
	return float(ThemeJeu.reglage("echelle_3d", 1.0))


## Les résolutions qui tiennent sur l'écran (toutes, si on ne connaît pas l'écran).
static func resolutions_possibles() -> Array[Vector2i]:
	var ecran := DisplayServer.screen_get_size()
	var liste: Array[Vector2i] = []
	for r in RESOLUTIONS:
		if ecran.x <= 0 or (r.x <= ecran.x and r.y <= ecran.y):
			liste.append(r)
	if liste.is_empty():
		liste.append(RESOLUTIONS[0])
	return liste


# ------------------------------------------------------------------ appliquer

## Au démarrage : tout ce qui est réglé ici. (Une seule fois par lancement : l'écran titre
## et la partie appellent tous deux ThemeJeu.appliquer, et la fenêtre ne doit pas
## sauter au milieu de l'écran à chaque changement de scène.)
static var _applique := false

static func appliquer() -> void:
	if _applique:
		return
	_applique = true
	appliquer_mode(mode_ecran())
	appliquer_vsync(vsync())
	appliquer_images_max(images_max())
	appliquer_echelle_interface(echelle_interface())


static func appliquer_mode(mode: String) -> void:
	ThemeJeu.enregistrer_reglage("mode_ecran", mode)
	ThemeJeu.enregistrer_reglage("plein_ecran", mode != "fenetre")    # (pour F11)
	# Lancé depuis l'éditeur, dans la fenêtre intégrée à Godot : seul le mode fenêtré existe.
	if Engine.is_embedded_in_editor() or DisplayServer.get_name() == "headless":
		return
	match mode:
		"plein_ecran":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"exclusif":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			appliquer_resolution(resolution())


## La taille de la fenêtre (en mode fenêtre), centrée sur l'écran.
static func appliquer_resolution(r: Vector2i) -> void:
	ThemeJeu.enregistrer_reglage("resolution", [r.x, r.y])
	if Engine.is_embedded_in_editor() or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	DisplayServer.window_set_size(r)
	var ecran := DisplayServer.screen_get_size()
	var coin := DisplayServer.screen_get_position()
	DisplayServer.window_set_position(coin + (ecran - r) / 2)


static func appliquer_vsync(oui: bool) -> void:
	ThemeJeu.enregistrer_reglage("vsync", oui)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if oui else DisplayServer.VSYNC_DISABLED)


static func appliquer_images_max(n: int) -> void:
	ThemeJeu.enregistrer_reglage("images_max", n)
	Engine.max_fps = n


static func appliquer_echelle_interface(e: float) -> void:
	ThemeJeu.enregistrer_reglage("echelle_interface", e)
	var arbre := Engine.get_main_loop() as SceneTree
	if arbre:
		arbre.root.content_scale_factor = e


static func appliquer_echelle_3d(e: float) -> void:
	ThemeJeu.enregistrer_reglage("echelle_3d", e)
