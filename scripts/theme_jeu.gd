## Le THÈME de l'interface : police pixel, boutons en bois, fenêtres en parchemin.
##
## Un Theme Godot décrit l'apparence de tous les contrôles (Label, Button, fenêtres…).
## On le fabrique ici, dans le code, puis appliquer() le fond dans le thème PAR DÉFAUT de
## Godot. Pourquoi pas simplement « get_window().theme = … » ? Parce qu'un thème se
## transmet de parent en parent seulement entre contrôles et fenêtres : un CanvasLayer ou
## un Node2D coupe la chaîne. Nos panneaux (sous un CanvasLayer), les noms des colonies
## (sous un Node2D) et les dialogues ne le recevraient pas. Le thème par défaut, lui,
## sert à tous ceux qui n'ont pas de thème : on le complète avec le nôtre.
##
## La police (assets/police/nouveau_monde.ttf, fabriquée par outils/generer_police.py) est
## dessinée sur une grille de 9 pixels : elle n'est parfaitement nette qu'aux tailles
## 9 (×1), 18 (×2) et 27 (×3). D'où les constantes ci-dessous, et taille_pixel().
class_name ThemeJeu
extends RefCounted

const PETITE := 9        # ×1 : sur la carte (que la caméra agrandit déjà)
const TAILLE := 18       # ×2 : le texte courant de l'interface
const GRANDE := 27       # ×3 : les grands chiffres (la date…)
## La police des TITRES (à empattements, assortie au logo) : sa ligne fait 19 pixels,
## elle est nette à 19 (×1) ou 38 (×2). Voir outils/generer_police_titres.py.
const TITRE := 38

const ENCRE := Color(0.24, 0.14, 0.06)          # texte sur parchemin
const CREME := Color(0.97, 0.90, 0.72)          # texte sur bois
const CREME_VIF := Color(1.0, 0.97, 0.85)

const DOSSIER := "res://assets/interface/"

static var police: FontFile


## La police pixel, réglée pour rester nette : ni anticrénelage (pas de pixels gris sur
## les bords), ni « hinting » (pas de déformation pour coller à la grille), ni position
## au sous-pixel (chaque lettre commence sur un pixel entier).
static func charger_police() -> FontFile:
	if police == null:
		police = load("res://assets/police/nouveau_monde.ttf")
		police.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		police.hinting = TextServer.HINTING_NONE
		police.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		# Pour un caractère absent de notre police, Godot prendra la police par défaut.
		var secours: Array[Font] = [ThemeDB.fallback_font]
		police.fallbacks = secours
	return police


## Ramène une taille quelconque à une taille « nette » : 18 pour le texte, 27 pour les titres.
static var _police_titres: FontFile


## La police à empattements des titres, réglée comme la police de base (pixels nets).
static func police_titres() -> FontFile:
	if _police_titres == null:
		_police_titres = load("res://assets/police/colonia_titres.ttf")
		_police_titres.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_police_titres.hinting = TextServer.HINTING_NONE
		_police_titres.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		var secours: Array[Font] = [charger_police()]   # un caractère absent : la police de base
		_police_titres.fallbacks = secours
	return _police_titres


## Donne à un Label la police des titres.
static func en_titre(l: Label) -> void:
	l.add_theme_font_override("font", police_titres())
	l.add_theme_font_size_override("font_size", TITRE)


static func taille_pixel(taille: int) -> int:
	return TAILLE if taille < 20 else GRANDE


## Un style fait d'une image découpée en 9 morceaux : les coins restent tels quels, les
## bords et le centre sont ÉTIRÉS pour couvrir n'importe quelle taille. (Les répéter,
## « TILE », laisse des lignes fines aux raccords : chaque morceau répété « bave » d'un
## pixel sur son voisin dans l'image. Nos images sont donc dessinées pour s'étirer sans
## que ça se voie : des bandes de couleur unie.)
static func style_image(fichier: String, bord: int, marge_interieure: int) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(DOSSIER + fichier)
	s.set_texture_margin_all(bord)
	s.set_content_margin_all(marge_interieure)
	return s


## Le cadre de bois autour d'un parchemin (panneaux, fenêtres, infobulles).
## Bord de 10 pixels : 8 de bois + 2 de liseré sombre. Le liseré doit être DANS le bord ;
## s'il tombait dans le centre, il serait répété et dessinerait un quadrillage.
static func style_cadre(marge_interieure := 14) -> StyleBoxTexture:
	return style_image("cadre.png", 10, marge_interieure)


## Le cadre doré ouvragé (coins ornés d'un rubis) des fenêtres et des grands tableaux.
## Bord de 24 pixels (12 dessinés, agrandis ×2) ; voir cadre_dore() dans generer_interface.py.
static func style_cadre_dore(marge_interieure := 30) -> StyleBoxTexture:
	return style_image("cadre_dore.png", 24, marge_interieure)


## LES RÉGLAGES du joueur (plein écran…), gardés d'une partie à l'autre dans
## user://reglages.cfg (un petit fichier texte, au format « ini »).
const FICHIER_REGLAGES := "user://reglages.cfg"


static func reglage(cle: String, defaut: Variant) -> Variant:
	var cfg := ConfigFile.new()
	cfg.load(FICHIER_REGLAGES)            # s'il n'existe pas encore : rien à lire
	return cfg.get_value("affichage", cle, defaut)


static func enregistrer_reglage(cle: String, valeur: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(FICHIER_REGLAGES)
	cfg.set_value("affichage", cle, valeur)
	cfg.save(FICHIER_REGLAGES)


## Le NUMÉRO DE VERSION du jeu (Projet → Paramètres → Application → Config → Version),
## par exemple « 0.2.0-alpha ». Voir CHANGELOG.md pour ce qui change d'une version à l'autre.
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "?"))


## Le PLEIN ÉCRAN : actif par défaut (au premier lancement), F11 bascule.
static func plein_ecran() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


static func appliquer_plein_ecran(oui: bool) -> void:
	# Lancé depuis l'éditeur, dans la fenêtre de jeu INTÉGRÉE à Godot, seul le mode fenêtré
	# est possible (Godot l'écrirait en avertissement à chaque essai) : on n'essaie pas.
	if Engine.is_embedded_in_editor():
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if oui else DisplayServer.WINDOW_MODE_WINDOWED)


static func basculer_plein_ecran() -> void:
	if Engine.is_embedded_in_editor():
		return
	# (0.28.0) Passe par les options : la fenêtre reprend la résolution choisie.
	Options.appliquer_mode("fenetre" if plein_ecran() else "plein_ecran")


## À appeler une fois, au démarrage, avant de construire l'interface.
static func appliquer() -> void:
	# Le mode de la fenêtre (plein écran par défaut), la résolution, la synchronisation
	# verticale, la limite d'images et la taille de l'interface : voir options.gd. Lancé
	# depuis l'éditeur dans la fenêtre intégrée de Godot, le jeu reste dans cette fenêtre.
	Options.appliquer()
	# Le titre de la fenêtre : quand on lance le jeu depuis l'éditeur, Godot y ajoute
	# « (DEBUG) ». En le redonnant nous-mêmes, on remplace le titre entier.
	DisplayServer.window_set_title(ProjectSettings.get_setting("application/config/name", "Colonia"))
	var defaut := ThemeDB.get_default_theme()
	# merge_with : ajoute nos réglages au thème par défaut (et remplace ceux qui existent déjà).
	defaut.merge_with(creer())
	defaut.default_font = charger_police()
	defaut.default_font_size = TAILLE
	appliquer_grand_texte()
	# Toutes les fenêtres de dialogue, dès qu'elles entrent dans l'arbre des nœuds : si leur
	# texte est trop long pour l'écran, il défilera (molette ou barre). Voir plus bas.
	if not _surveillance:
		_surveillance = true
		(Engine.get_main_loop() as SceneTree).node_added.connect(_sur_noeud_ajoute)


# ------------------------------------------------------------------ grand texte

## L'option « GRAND TEXTE » (menu Jeu) : les textes qu'on LIT — infobulles, fenêtres
## (conseils, annonces, aide), menus, objectifs, lignes du panneau — passent à la taille
## ×3 de la police (27, toujours nette). Les écrans dessinés au pixel près (colonie,
## Europe) gardent leur taille : ils n'auraient plus la place.
static func grand_texte() -> bool:
	# (Gardé en mémoire : on le demande souvent, inutile de relire le fichier à chaque fois.)
	if _grand_texte < 0:
		# Par défaut : oui sur un petit écran (le Steam Deck : 1280 × 800), où le texte,
		# réduit avec toute l'image, deviendrait difficile à lire.
		var petit := DisplayServer.screen_get_size().y <= 820
		_grand_texte = 1 if reglage("grand_texte", petit) else 0
	return _grand_texte == 1


static var _grand_texte := -1


## La taille des textes à lire : normale, ou grande.
static func taille_lecture(normale := TAILLE) -> int:
	return GRANDE if grand_texte() else normale


static func appliquer_grand_texte() -> void:
	var t := ThemeDB.get_default_theme()
	t.set_font_size("font_size", "TooltipLabel", taille_lecture())
	t.set_font_size("font_size", "PopupMenu", taille_lecture())
	t.set_font_size("font_separator_size", "PopupMenu", taille_lecture())


static func basculer_grand_texte() -> void:
	var oui := not grand_texte()
	enregistrer_reglage("grand_texte", oui)
	_grand_texte = 1 if oui else 0
	appliquer_grand_texte()


# ------------------------------------------------------------------ textes longs

## Une seule surveillance, même si appliquer() est appelée à chaque changement de scène.
static var _surveillance := false

## Au-delà de cette part de la hauteur de l'écran, le texte d'une fenêtre défile.
const PART_ECRAN := 0.6


static func _sur_noeud_ajoute(n: Node) -> void:
	if n is AcceptDialog:              # (les ConfirmationDialog en sont aussi)
		if grand_texte():
			(n as AcceptDialog).get_label().add_theme_font_size_override("font_size", GRANDE)
		rendre_defilable(n)
		# Un texte changé plus tard, juste avant l'ouverture : on vérifie encore.
		var verifier := _avant_ouverture.bind(n)
		if not (n as AcceptDialog).about_to_popup.is_connected(verifier):
			(n as AcceptDialog).about_to_popup.connect(verifier)


static func _avant_ouverture(f: AcceptDialog) -> void:
	if rendre_defilable(f):
		# La taille de la fenêtre a déjà été calculée pour le long texte : on la refait.
		(func() -> void:
			if is_instance_valid(f):
				f.reset_size()
				f.move_to_center()).call_deferred()


## Le texte d'une fenêtre trop haut pour l'écran passe dans une zone qui défile : la
## molette de la souris le fait avancer, une barre apparaît à droite. Rend vrai si on
## l'a fait.
static func rendre_defilable(f: AcceptDialog) -> bool:
	if f.dialog_text == "" or f.dialog_autowrap:
		return false
	var haut_max: float = f.get_tree().root.get_visible_rect().size.y * PART_ECRAN
	if f.get_label().get_minimum_size().y <= haut_max:
		return false
	var etiquette := Label.new()
	etiquette.text = f.dialog_text
	if grand_texte():
		etiquette.add_theme_font_size_override("font_size", GRANDE)
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.add_child(etiquette)
	f.dialog_text = ""
	f.get_label().visible = false
	f.add_child(defile)
	var taille := etiquette.get_minimum_size()
	# + 24 : la place de la barre de défilement, pour ne pas couper la fin des lignes.
	defile.custom_minimum_size = Vector2(taille.x + 24, minf(taille.y, haut_max))
	return true


static func creer() -> Theme:
	var t := Theme.new()
	t.default_font = charger_police()
	t.default_font_size = TAILLE

	# --- textes
	t.set_color("font_color", "Label", ENCRE)

	# --- boutons en bois
	var boutons := {"normal": "bouton.png", "hover": "bouton_survol.png", "pressed": "bouton_appui.png",
			"hover_pressed": "bouton_appui.png", "disabled": "bouton.png"}
	for etat in boutons:
		var s := style_image(boutons[etat], 6, 10)
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		if etat == "disabled":
			s.modulate_color = Color(0.7, 0.7, 0.7)
		t.set_stylebox(etat, "Button", s)
	# Le cadre de « focus » (clavier) : rien, il gâcherait le dessin.
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", CREME)
	t.set_color("font_hover_color", "Button", CREME_VIF)
	t.set_color("font_pressed_color", "Button", CREME)
	t.set_color("font_hover_pressed_color", "Button", CREME)
	t.set_color("font_focus_color", "Button", CREME)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.52, 0.4))

	# --- panneaux
	t.set_stylebox("panel", "PanelContainer", style_cadre())
	t.set_stylebox("panel", "Panel", style_cadre())

	# --- fenêtres de dialogue : contenu en parchemin, barre de titre en bois
	t.set_stylebox("panel", "AcceptDialog", style_cadre_dore(30))
	var bordure := StyleBoxFlat.new()
	bordure.bg_color = Color(0.39, 0.25, 0.13)
	bordure.border_color = Color(0.12, 0.06, 0.03)
	bordure.set_border_width_all(2)
	bordure.expand_margin_left = 6
	bordure.expand_margin_right = 6
	bordure.expand_margin_bottom = 6
	bordure.expand_margin_top = 34
	t.set_stylebox("embedded_border", "Window", bordure)
	t.set_stylebox("embedded_unfocused_border", "Window", bordure)
	t.set_color("title_color", "Window", CREME)
	t.set_font_size("title_font_size", "Window", TAILLE)
	t.set_constant("title_height", "Window", 30)

	# --- infobulles
	t.set_stylebox("panel", "TooltipPanel", style_cadre(12))
	t.set_color("font_color", "TooltipLabel", ENCRE)
	t.set_font_size("font_size", "TooltipLabel", TAILLE)

	# --- menus déroulants (touche G)
	t.set_stylebox("panel", "PopupMenu", style_cadre(10))
	t.set_stylebox("hover", "PopupMenu", style_image("bouton_survol.png", 6, 4))
	t.set_color("font_color", "PopupMenu", ENCRE)
	t.set_color("font_hover_color", "PopupMenu", CREME_VIF)
	t.set_color("font_disabled_color", "PopupMenu", Color(0.45, 0.36, 0.25))
	t.set_color("font_separator_color", "PopupMenu", ENCRE)
	return t
