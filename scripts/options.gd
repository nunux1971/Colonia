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
## L'ÉCHELLE DE L'ÉCRAN (0.29.0). Le jeu est dessiné pour 1600 × 1000 points ; sur un
## écran plus grand, chaque point devient plusieurs pixels. Pour un dessin en gros pixels
## (pixel art) et une police tracée sur une grille de 9, le plus net est un multiple ENTIER
## (×2 : chaque point fait exactement 2 × 2 pixels). Les choix :
##   "auto"    : le plus grand multiple entier qui tient (×2 en 4K), sauf si l'écran est
##               juste un peu plus grand que 1600 × 1000 (1440p, 1080p) : on remplit alors
##               l'écran ; et en dessous (Steam Deck), on réduit pour que tout tienne ;
##   "ajustee" : remplir l'écran exactement (×1,44 en 2560 × 1440 : un peu moins net) ;
##   "1", "2"… : un multiple entier, tant que le jeu y tient (on voit alors plus de carte).
const BASE := Vector2(1600, 1000)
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


static func echelle_ecran() -> String:
	return str(ThemeJeu.reglage("echelle_ecran", "auto"))


## De combien il faudrait agrandir 1600 × 1000 pour remplir la fenêtre (sans rien couper).
static func ajustement() -> float:
	var arbre := Engine.get_main_loop() as SceneTree
	var taille := Vector2(arbre.root.size) if arbre else BASE
	return maxf(0.1, minf(taille.x / BASE.x, taille.y / BASE.y))


## L'agrandissement réel, pour un choix d'échelle (par défaut, le choix gardé).
static func echelle_effective(choix := "") -> float:
	return calculer_echelle(choix if choix != "" else echelle_ecran(), ajustement())


## Le calcul lui-même, pour un choix et un « ajustement » donnés (testé à part).
static func calculer_echelle(choix: String, ajuste: float) -> float:
	if choix == "ajustee" or ajuste < 1.0:
		return ajuste
	if choix == "auto":
		return floorf(ajuste) if ajuste >= 2.0 else ajuste
	return minf(float(choix), floorf(ajuste)) if choix.is_valid_int() else ajuste


## Les choix possibles sur cet écran : [clé, nom].
static func echelles_possibles() -> Array:
	var ajuste := ajustement()
	var liste := [["auto", "Automatique (×%s)" % _nombre(echelle_effective("auto"))]]
	liste.append(["ajustee", "Remplir l'écran (×%s)" % _nombre(ajuste)])
	for k in range(1, int(floorf(ajuste)) + 1):
		liste.append([str(k), "×%d, pixels nets" % k + (" (plus de carte visible)" if k < floorf(ajuste) else "")])
	return liste


static func _nombre(x: float) -> String:
	return str(snappedf(x, 0.01)).replace(".", ",")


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
	appliquer_echelle_ecran(echelle_ecran())
	# Quand la fenêtre change de taille (plein écran, résolution…), on recalcule.
	var arbre := Engine.get_main_loop() as SceneTree
	if arbre and not arbre.root.size_changed.is_connected(_taille_changee):
		arbre.root.size_changed.connect(_taille_changee)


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


static func appliquer_echelle_ecran(choix: String) -> void:
	ThemeJeu.enregistrer_reglage("echelle_ecran", choix)
	_reechelonner()


static func _taille_changee() -> void:
	_reechelonner()


## Godot remplit déjà la fenêtre (agrandissement « ajustement ») ; le facteur de contenu
## corrige pour obtenir l'agrandissement voulu.
static func _reechelonner() -> void:
	var arbre := Engine.get_main_loop() as SceneTree
	if arbre == null:
		return
	var ajuste := ajustement()
	var voulu := echelle_effective()
	var facteur := voulu / ajuste if ajuste >= 1.0 else 1.0
	if not is_equal_approx(arbre.root.content_scale_factor, facteur):
		arbre.root.content_scale_factor = facteur


static func appliquer_echelle_3d(e: float) -> void:
	ThemeJeu.enregistrer_reglage("echelle_3d", e)
