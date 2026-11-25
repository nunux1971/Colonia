## L'ÉCRAN DE TITRE, puis le choix de la partie (comme dans l'original) :
##   - le menu : nouvelle partie, charger la partie, quitter ;
##   - la nouvelle partie : la NATION (chacune a son atout), la DIFFICULTÉ (de Découvreur
##     à Vice-roi), la taille du Nouveau Monde, et une graine facultative.
## Les choix sont rangés dans Jeu.parametres, puis on change de scène vers le jeu.
## (C'est la scène principale du projet : scenes/titre.tscn.)
extends Control

const SCENE_JEU := "res://scenes/jeu.tscn"
## (Pour les Amériques, la hauteur est recalculée : la carte est plus haute que large.)
const TAILLES := [
	{"nom": "Petit", "taille": Vector2i(64, 48)},
	{"nom": "Normal", "taille": Vector2i(80, 60)},
	{"nom": "Grand", "taille": Vector2i(112, 84)},
]

var _menu: Control
var _choix: Control
var _nation := "france"
var _difficulte := 2
var _taille := 1
## La sorte de carte : voir GenerateurCarte (« reelle », « variee », « inconnue »).
const CARTES := [
	{"cle": "reelle", "nom": "L'Amérique", "desc": "La vraie carte des Amériques, toujours la même."},
	{"cle": "variee", "nom": "L'Amérique revisitée", "desc": "Les Amériques, mais côtes et climat changent à chaque partie."},
	{"cle": "inconnue", "nom": "Un Nouveau Monde inconnu", "desc": "Un continent inventé, différent à chaque partie."},
]
var _carte := 0
var _desc_carte: Label
var _boutons_carte: Array[Button] = []
var _atout: Label
var _desc_difficulte: Label
var _graine: LineEdit


func _ready() -> void:
	ThemeJeu.appliquer()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var sons := Sons.new()
	add_child(sons)
	sons.jouer_musique("carte")

	# Le fond : les planches de bois.
	var fond := TextureRect.new()
	fond.texture = load(ThemeJeu.DOSSIER + "bois.png")
	fond.stretch_mode = TextureRect.STRETCH_TILE
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)

	# Tout est centré à l'écran (CenterContainer).
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 16)
	centre.add_child(pile)

	pile.add_child(_titre())
	_menu = _construire_menu()
	pile.add_child(_menu)
	_choix = _construire_choix()
	_choix.visible = false
	pile.add_child(_choix)


# ================================================================== le titre

func _titre() -> Control:
	var bloc := VBoxContainer.new()
	bloc.add_theme_constant_override("separation", 4)
	var titre := Label.new()
	titre.text = "NOUVEAU MONDE"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 54 = 9 × 6 : la police pixel agrandie six fois, toujours nette.
	titre.add_theme_font_size_override("font_size", 54)
	titre.add_theme_color_override("font_color", ThemeJeu.CREME_VIF)
	titre.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.02))
	titre.add_theme_constant_override("shadow_offset_x", 6)
	titre.add_theme_constant_override("shadow_offset_y", 6)
	bloc.add_child(titre)
	var sous_titre := Label.new()
	sous_titre.text = "Une aventure coloniale  ·  1492"
	sous_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sous_titre.add_theme_font_size_override("font_size", ThemeJeu.GRANDE)
	sous_titre.add_theme_color_override("font_color", ThemeJeu.CREME)
	bloc.add_child(sous_titre)
	# La caravelle, agrandie six fois, sur un bout de mer.
	var mer := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.27, 0.58)
	style.border_color = Color(0.05, 0.1, 0.25)
	style.set_border_width_all(4)
	mer.add_theme_stylebox_override("panel", style)
	mer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var navire := TextureRect.new()
	navire.texture = Unite.sprite("caravelle", "")
	navire.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	navire.stretch_mode = TextureRect.STRETCH_SCALE
	navire.custom_minimum_size = Vector2(192, 192)
	mer.add_child(navire)
	bloc.add_child(mer)
	return bloc


# ================================================================== le menu

func _construire_menu() -> Control:
	var cadre := PanelContainer.new()
	cadre.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	pile.custom_minimum_size = Vector2(420, 0)
	cadre.add_child(pile)
	# Comme dans l'original : deux façons de commencer (on peut encore changer ensuite).
	pile.add_child(_bouton("Commencer une partie en Amérique", _montrer_choix.bind(0)))
	pile.add_child(_bouton("Commencer dans un Nouveau Monde inconnu", _montrer_choix.bind(2)))
	var charger := _bouton("Charger la partie sauvegardée", _charger)
	charger.disabled = not Sauvegarde.existe()
	pile.add_child(charger)
	pile.add_child(_bouton("Quitter", get_tree().quit))
	return cadre


func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.pressed.connect(action)
	return b


func _montrer_choix(carte: int) -> void:
	_choisir_carte(carte)
	_boutons_carte[carte].button_pressed = true
	_menu.visible = false
	_choix.visible = true


func _montrer_menu() -> void:
	_choix.visible = false
	_menu.visible = true


func _charger() -> void:
	var donnees := Sauvegarde.lire()
	if donnees.is_empty():
		return
	Jeu.partie_a_charger = donnees
	get_tree().change_scene_to_file(SCENE_JEU)


# ================================================================== le choix de la partie

func _construire_choix() -> Control:
	var cadre := PanelContainer.new()
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 12)
	cadre.add_child(pile)
	var colonnes := HBoxContainer.new()
	colonnes.add_theme_constant_override("separation", 24)
	pile.add_child(colonnes)

	# --- la nation
	var col_nation := _colonne("Votre nation", colonnes)
	var groupe_nation := ButtonGroup.new()
	for cle in Regles.NATIONS:
		var b := _option(Regles.NATIONS[cle]["nom"], groupe_nation, cle == _nation, _choisir_nation.bind(cle))
		b.icon = _carre_de_couleur(Regles.NATIONS[cle]["couleur"])
		col_nation.add_child(b)
	_atout = _texte_long(col_nation)

	# --- la difficulté
	var col_difficulte := _colonne("Difficulté", colonnes)
	var groupe_difficulte := ButtonGroup.new()
	for i in Regles.DIFFICULTES.size():
		col_difficulte.add_child(_option(Regles.DIFFICULTES[i]["nom"], groupe_difficulte, i == _difficulte,
				_choisir_difficulte.bind(i)))
	_desc_difficulte = _texte_long(col_difficulte)

	# --- le monde : la carte, puis sa taille
	var col_monde := _colonne("Le Nouveau Monde", colonnes)
	var groupe_carte := ButtonGroup.new()
	for i in CARTES.size():
		var b := _option(CARTES[i]["nom"], groupe_carte, i == _carte, _choisir_carte.bind(i))
		_boutons_carte.append(b)
		col_monde.add_child(b)
	_desc_carte = _texte_long(col_monde)
	_desc_carte.custom_minimum_size.y = 50
	var groupe_taille := ButtonGroup.new()
	for i in TAILLES.size():
		var t: Vector2i = TAILLES[i]["taille"]
		col_monde.add_child(_option("%s  (%d cases de large)" % [TAILLES[i]["nom"], t.x], groupe_taille, i == _taille,
				_choisir_taille.bind(i)))
	var etiquette := Label.new()
	etiquette.text = "Numéro de carte (facultatif) :"
	col_monde.add_child(etiquette)
	_graine = LineEdit.new()
	_graine.placeholder_text = "au hasard"
	col_monde.add_child(_graine)

	# --- les boutons
	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 16)
	bas.alignment = BoxContainer.ALIGNMENT_END
	pile.add_child(bas)
	bas.add_child(_bouton("Retour", _montrer_menu))
	bas.add_child(_bouton("Partir pour le Nouveau Monde !", _commencer))
	_actualiser_textes()
	return cadre


func _colonne(titre: String, parent: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.custom_minimum_size = Vector2(330, 0)
	var t := Label.new()
	t.text = titre
	t.add_theme_font_size_override("font_size", ThemeJeu.GRANDE)
	col.add_child(t)
	parent.add_child(col)
	return col


## Un bouton « à bascule » : dans un ButtonGroup, un seul peut être enfoncé à la fois
## (comme des boutons radio).
func _option(texte: String, groupe: ButtonGroup, enfonce: bool, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.toggle_mode = true
	b.button_group = groupe
	b.button_pressed = enfonce
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	return b


func _texte_long(parent: Control) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(330, 80)
	parent.add_child(l)
	return l


## Une petite image unie (l'icône de couleur de chaque nation), fabriquée dans le code.
func _carre_de_couleur(couleur: Color) -> ImageTexture:
	var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.08, 0.05, 0.03))
	image.fill_rect(Rect2i(2, 2, 14, 14), couleur)
	return ImageTexture.create_from_image(image)


func _choisir_nation(cle: String) -> void:
	_nation = cle
	_actualiser_textes()


func _choisir_difficulte(i: int) -> void:
	_difficulte = i
	_actualiser_textes()


func _choisir_taille(i: int) -> void:
	_taille = i


func _choisir_carte(i: int) -> void:
	_carte = i
	_actualiser_textes()


func _actualiser_textes() -> void:
	var n: Dictionary = Regles.NATIONS[_nation]
	_atout.text = "%s (port : %s)\n%s" % [n["nom"], n["port"], n["atout"]]
	var d: Dictionary = Regles.DIFFICULTES[_difficulte]
	_desc_difficulte.text = "%s\nTrésor de départ : %d or." % [d["desc"], d["or"]]
	if _desc_carte:
		_desc_carte.text = CARTES[_carte]["desc"]
		_graine.editable = CARTES[_carte]["cle"] != "reelle"


func _commencer() -> void:
	var graine := 0
	if _graine.text.strip_edges().is_valid_int():
		graine = int(_graine.text.strip_edges())
	Jeu.parametres = {"nation": _nation, "difficulte": _difficulte, "carte": CARTES[_carte]["cle"],
			"taille": TAILLES[_taille]["taille"], "graine": graine}
	get_tree().change_scene_to_file(SCENE_JEU)
