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
const GRANDE := 27       # ×3 : les titres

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


## À appeler une fois, au démarrage, avant de construire l'interface.
static func appliquer() -> void:
	# Le titre de la fenêtre : quand on lance le jeu depuis l'éditeur, Godot y ajoute
	# « (DEBUG) ». En le redonnant nous-mêmes, on remplace le titre entier.
	DisplayServer.window_set_title(ProjectSettings.get_setting("application/config/name", "Nouveau Monde"))
	var defaut := ThemeDB.get_default_theme()
	# merge_with : ajoute nos réglages au thème par défaut (et remplace ceux qui existent déjà).
	defaut.merge_with(creer())
	defaut.default_font = charger_police()
	defaut.default_font_size = TAILLE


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
	t.set_stylebox("panel", "AcceptDialog", style_cadre(16))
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
