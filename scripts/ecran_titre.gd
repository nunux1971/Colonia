## L'ÉCRAN DE TITRE, puis le choix de la partie, ÉTAPE PAR ÉTAPE comme dans l'original :
##   - le menu : commencer dans un Nouveau Monde inconnu, en Amérique, personnaliser le
##     Nouveau Monde, charger une partie, quitter ;
##   - puis une question à la fois : la DIFFICULTÉ, la NATION (on entend son hymne), le
##     monde (seulement si on personnalise : sorte de carte, taille, numéro) et, en
##     Amérique, le LIEU D'ARRIVÉE (une région de la liste, ou un point cliqué sur la carte).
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
## Pas de nation par défaut : le joueur doit choisir (et entend alors son hymne).
var _nation := ""
var _difficulte := 3            # Conquistador (0 : Initiation)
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

## Le lieu d'arrivée : un indice dans GeographieAmeriques.LIEUX_ARRIVEE, ou -1 pour un
## point cliqué sur l'aperçu (_point_libre, en longitude et latitude).
var _lieu := 0
var _point_libre := Vector2.ZERO
var _col_arrivee: VBoxContainer
var _liste_lieux: OptionButton
var _apercu: TextureRect
var _nom_lieu: Label
## L'aperçu de la carte des Amériques, calculé une seule fois (une petite carte de 48 cases).
const APERCU_LARGEUR := 48
const APERCU_ECHELLE := 5
static var _image_apercu: Image
static var _hauteur_apercu := 0
const COULEURS_APERCU := {
	"haute_mer": Color(0.09, 0.19, 0.42), "ocean": Color(0.14, 0.30, 0.58),
	"plaine": Color(0.70, 0.66, 0.30), "herbage": Color(0.27, 0.48, 0.21), "prairie": Color(0.46, 0.62, 0.25),
	"savane": Color(0.70, 0.61, 0.30), "desert": Color(0.84, 0.71, 0.49), "toundra": Color(0.50, 0.53, 0.44),
	"marais": Color(0.35, 0.47, 0.30), "marecage": Color(0.22, 0.35, 0.24), "arctique": Color(0.86, 0.90, 0.95),
}


## F11 : plein écran ou fenêtre (le choix est gardé pour les prochaines fois).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		ThemeJeu.basculer_plein_ecran()
		get_viewport().set_input_as_handled()


func _ready() -> void:
	ThemeJeu.appliquer()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var sons := Sons.new()
	add_child(sons)
	sons.jouer_musique("titre")          # le thème du titre, pas celui de la carte

	# Le fond : l'illustration du galion au couchant (outils/generer_titre.py), agrandie
	# pour COUVRIR toute la fenêtre (quitte à rogner un peu les bords), en gros pixels nets.
	var fond := TextureRect.new()
	fond.texture = load(ThemeJeu.DOSSIER + "titre.png")
	fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fond.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fond.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	# (0.28.0) Par-dessus, l'illustration s'anime : étoiles, nuages, mouettes, reflets.
	add_child(TitreAnime.new())

	# Le titre en haut ; le menu en bas à droite, sur la mer (le galion reste visible à
	# gauche). L'écran de choix de la partie, plus large, prend toute la largeur.
	var marges := MarginContainer.new()
	marges.set_anchors_preset(Control.PRESET_FULL_RECT)
	for cote in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		marges.add_theme_constant_override(cote, 36)
	add_child(marges)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 16)
	marges.add_child(pile)
	pile.add_child(_titre())
	var espace := Control.new()
	espace.size_flags_vertical = Control.SIZE_EXPAND_FILL     # pousse le menu vers le bas
	pile.add_child(espace)
	# Le numéro de version en bas à gauche, comme « Version 2.26 » sur l'écran de l'original.
	var version := Label.new()
	version.text = "Colonia  version %s" % ThemeJeu.version()
	version.add_theme_color_override("font_color", ThemeJeu.CREME)
	version.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.02))
	version.add_theme_constant_override("shadow_offset_x", 2)
	version.add_theme_constant_override("shadow_offset_y", 2)
	# Ancré en bas à gauche : les « offsets » se comptent depuis ce coin.
	version.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	version.offset_left = 16
	version.offset_top = -44
	version.offset_bottom = -12
	add_child(version)
	_chronique()
	_menu = _construire_menu()
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_END
	pile.add_child(_menu)
	_choix = PanelContainer.new()
	_choix.visible = false
	_choix.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pile.add_child(_choix)
	_construire_choix()
	# Le titre et le menu apparaissent en fondu.
	_menu.modulate.a = 0.0
	var fondu := create_tween()
	fondu.tween_interval(0.3)
	fondu.tween_property(_menu, "modulate:a", 1.0, 0.8)


# ================================================================== le titre

func _titre() -> Control:
	var bloc := VBoxContainer.new()
	bloc.add_theme_constant_override("separation", 4)
	# Le logo « COLONIA » (outils/generer_logo.py), affiché ×2 en gros pixels nets.
	var logo := TextureRect.new()
	logo.texture = load(ThemeJeu.DOSSIER + "logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.custom_minimum_size = logo.texture.get_size() * 2
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.material = _materiau_logo()
	bloc.add_child(logo)
	var sous_titre := Label.new()
	sous_titre.text = "Le Nouveau Monde  ·  1492"
	sous_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeJeu.en_titre(sous_titre)
	sous_titre.add_theme_color_override("font_color", ThemeJeu.CREME)
	sous_titre.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.02))
	sous_titre.add_theme_constant_override("shadow_offset_x", 3)
	sous_titre.add_theme_constant_override("shadow_offset_y", 3)
	bloc.add_child(sous_titre)
	return bloc


## Le logo flotte doucement, et un reflet de lumière le traverse de temps en temps
## (0.28.0). Un petit programme pour la carte graphique (shader), écrit ici.
func _materiau_logo() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec2 taille = vec2(426.0, 81.0);
void vertex() {
	VERTEX.y += round(sin(TIME * 1.1) * 3.0);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = floor(UV * taille) / taille;          // sur la grille des pixels du logo
	float bande = px.x - px.y * 0.35;
	float pos = mod(TIME * 0.16, 1.0) * 2.6 - 0.8;   // un passage toutes les 6 secondes
	float reflet = step(abs(bande - pos), 0.035);
	COLOR = vec4(c.rgb + vec3(0.32, 0.28, 0.18) * reflet * c.a, c.a);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## En bas, au centre : une ligne de chronique (une date de la conquête du Nouveau Monde)
## qui change toutes les huit secondes, en fondu.
const CHRONIQUE := [
	"1492 — Christophe Colomb atteint les Antilles.",
	"1497 — Jean Cabot longe les côtes de Terre-Neuve.",
	"1534 — Jacques Cartier explore le golfe du Saint-Laurent.",
	"1565 — Les Espagnols fondent Saint-Augustin, en Floride.",
	"1607 — Fondation de Jamestown, en Virginie.",
	"1608 — Samuel de Champlain fonde Québec.",
	"1620 — Le Mayflower accoste à Plymouth.",
	"1682 — Cavelier de La Salle descend le Mississippi jusqu'à son embouchure.",
	"1776 — Les treize colonies déclarent leur indépendance.",
]


func _chronique() -> void:
	var ligne := Label.new()
	ligne.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ligne.add_theme_color_override("font_color", ThemeJeu.CREME)
	ligne.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.02))
	ligne.add_theme_constant_override("shadow_offset_x", 2)
	ligne.add_theme_constant_override("shadow_offset_y", 2)
	ligne.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ligne.offset_left = -500
	ligne.offset_right = 500
	ligne.offset_top = -44
	ligne.offset_bottom = -12
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ligne)
	var i := [randi() % CHRONIQUE.size()]
	ligne.text = CHRONIQUE[i[0]]
	ligne.modulate.a = 0.0
	var t := create_tween().set_loops()
	t.tween_property(ligne, "modulate:a", 0.9, 1.2)
	t.tween_interval(6.0)
	t.tween_property(ligne, "modulate:a", 0.0, 1.2)
	t.tween_callback(func() -> void:
		i[0] = (i[0] + 1) % CHRONIQUE.size()
		ligne.text = CHRONIQUE[i[0]])


# ================================================================== le menu

## Le menu (0.28.0, plus soigné) : « Nouvelle partie » et ses quatre façons de
## commencer, puis la suite (charger, panthéon, options, quitter), séparées par un filet.
func _construire_menu() -> Control:
	var cadre := PanelContainer.new()
	cadre.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cadre.add_theme_stylebox_override("panel", ThemeJeu.style_cadre_dore())   # le cadre doré
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 8)
	pile.custom_minimum_size = Vector2(460, 0)
	cadre.add_child(pile)
	pile.add_child(_entete("Nouvelle partie"))
	# Une nouveauté : la partie d'initiation, pour apprendre en jouant.
	var apprendre := _bouton("Apprendre à jouer (partie d'initiation)", _commencer_initiation)
	apprendre.tooltip_text = ("Une petite carte, le niveau Initiation, les conseils et les objectifs guidés.\n"
			+ "Votre navire emporte tout de suite un soldat, un pionnier, un fermier et un éclaireur.")
	pile.add_child(apprendre)
	# Comme dans l'original : trois façons de commencer.
	pile.add_child(_bouton("Un Nouveau Monde inconnu", _commencer_parcours.bind(2, false)))
	pile.add_child(_bouton("L'Amérique", _commencer_parcours.bind(0, false)))
	pile.add_child(_bouton("Personnaliser le Nouveau Monde", _commencer_parcours.bind(1, true)))
	pile.add_child(_filet())
	var charger := _bouton("Charger une partie", _charger)
	charger.disabled = not Sauvegarde.existe_une()
	pile.add_child(charger)
	pile.add_child(_bouton("Panthéon des gouverneurs", func() -> void: Pantheon.ouvrir(self)))
	var options := _bouton("Options", func() -> void: FenetreOptions.ouvrir(self))
	options.tooltip_text = "Résolution, plein écran, images par seconde, taille de l'interface, effets d'image, vue 2.5D…"
	pile.add_child(options)
	pile.add_child(_bouton("Quitter", get_tree().quit))
	return cadre


## Un titre de section dans le menu, à l'encre sur le parchemin du cadre.
func _entete(texte: String) -> Label:
	var l := Label.new()
	l.text = texte
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeJeu.en_titre(l)
	l.add_theme_color_override("font_color", ThemeJeu.ENCRE)
	return l


## Un filet doré entre deux groupes de boutons.
func _filet() -> Control:
	var f := ColorRect.new()
	f.color = Color(0.62, 0.46, 0.2, 0.8)
	f.custom_minimum_size = Vector2(0, 2)
	var marge := MarginContainer.new()
	marge.add_theme_constant_override("margin_left", 40)
	marge.add_theme_constant_override("margin_right", 40)
	marge.add_theme_constant_override("margin_top", 4)
	marge.add_theme_constant_override("margin_bottom", 4)
	marge.add_child(f)
	return marge


func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.pressed.connect(action)
	return b


# ------------------------------------------------------------------ les étapes

## Les étapes du parcours choisi, dans l'ordre : "difficulte", "nation", "monde", "arrivee".
var _etapes: Array[String] = []
var _etape := 0
## Les cadres de chaque étape (construits une fois, montrés un par un).
var _cadres := {}
var _bouton_suivant: Button


## Un choix du menu : on prépare les étapes, et on montre la première.
func _commencer_parcours(carte: int, personnaliser: bool) -> void:
	_choisir_carte(carte)
	_boutons_carte[carte].button_pressed = true
	_etapes = ["difficulte", "nation"]
	if personnaliser:
		_etapes.append("monde")
	_etape = 0
	_menu.visible = false
	_choix.visible = true
	_montrer_etape()


## L'étape « arrivée » n'existe que pour les Amériques (la carte peut changer à l'étape
## « monde ») : on la calcule au moment de passer à la suite.
func _etapes_effectives() -> Array[String]:
	var liste: Array[String] = []
	liste.assign(_etapes)
	if CARTES[_carte]["cle"] != "inconnue":
		liste.append("arrivee")
	return liste


func _montrer_etape() -> void:
	var liste := _etapes_effectives()
	for cle in _cadres:
		_cadres[cle].visible = cle == liste[_etape]
	var derniere := _etape == liste.size() - 1
	_bouton_suivant.text = "Partir pour le Nouveau Monde !" if derniere else "Suivant"
	# On ne passe pas l'étape « nation » sans avoir choisi.
	_bouton_suivant.disabled = liste[_etape] == "nation" and _nation == ""
	if liste[_etape] == "arrivee":
		_actualiser_arrivee()


func _suivant() -> void:
	if _etape >= _etapes_effectives().size() - 1:
		_commencer()
		return
	_etape += 1
	_montrer_etape()


func _precedent() -> void:
	if _etape == 0:
		_montrer_menu()
		return
	_etape -= 1
	_montrer_etape()


func _montrer_menu() -> void:
	_choix.visible = false
	_menu.visible = true


## « Charger une partie » : la liste des parties enregistrées, puis on lance la partie choisie.
func _charger() -> void:
	ChoixSauvegarde.ouvrir(self, "charger", func(n: int) -> void:
		var donnees := Sauvegarde.lire(n)
		if donnees.is_empty():
			return
		Jeu.partie_a_charger = donnees
		get_tree().change_scene_to_file.call_deferred(SCENE_JEU))


# ================================================================== le choix de la partie

## Les étapes, chacune dans son cadre (une seule visible à la fois), et les boutons
## Retour / Suivant en bas.
func _construire_choix() -> void:
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 12)
	pile.custom_minimum_size = Vector2(560, 0)
	_choix.add_child(pile)
	var colonnes := VBoxContainer.new()
	pile.add_child(colonnes)

	# --- la difficulté
	var col_difficulte := _colonne("Choisissez la difficulté", colonnes)
	_cadres["difficulte"] = col_difficulte
	var groupe_difficulte := ButtonGroup.new()
	for i in Regles.DIFFICULTES.size():
		col_difficulte.add_child(_option(Regles.DIFFICULTES[i]["nom"], groupe_difficulte, i == _difficulte,
				_choisir_difficulte.bind(i)))
	_desc_difficulte = _texte_long(col_difficulte)

	# --- la nation (aucune choisie d'avance)
	var col_nation := _colonne("Quelle nation représentez-vous ?", colonnes)
	_cadres["nation"] = col_nation
	var groupe_nation := ButtonGroup.new()
	for cle in Regles.NATIONS:
		var b := _option(Regles.NATIONS[cle]["nom"], groupe_nation, false, _choisir_nation.bind(cle))
		b.icon = _carre_de_couleur(Regles.NATIONS[cle]["couleur"])
		col_nation.add_child(b)
	_atout = _texte_long(col_nation)

	# --- le monde : la carte, puis sa taille
	var col_monde := _colonne("Personnalisez le Nouveau Monde", colonnes)
	_cadres["monde"] = col_monde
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

	# --- le lieu d'arrivée (seulement pour les Amériques)
	_col_arrivee = _colonne("Où accoster ?", colonnes)
	_cadres["arrivee"] = _col_arrivee
	_liste_lieux = OptionButton.new()
	for lieu in GeographieAmeriques.LIEUX_ARRIVEE:
		_liste_lieux.add_item(lieu[1])
	_liste_lieux.item_selected.connect(_choisir_lieu)
	_col_arrivee.add_child(_liste_lieux)
	_apercu = TextureRect.new()
	_apercu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_apercu.stretch_mode = TextureRect.STRETCH_SCALE
	_apercu.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST     # gros pixels nets
	_apercu.mouse_filter = Control.MOUSE_FILTER_STOP
	_apercu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apercu.tooltip_text = "Cliquez près d'une côte : votre navire arrivera là."
	_apercu.gui_input.connect(_clic_apercu)
	_apercu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_col_arrivee.add_child(_apercu)
	_nom_lieu = _texte_long(_col_arrivee)
	_nom_lieu.custom_minimum_size.y = 40

	# --- les boutons
	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 16)
	bas.alignment = BoxContainer.ALIGNMENT_END
	pile.add_child(bas)
	bas.add_child(_bouton("Retour", _precedent))
	_bouton_suivant = _bouton("Suivant", _suivant)
	bas.add_child(_bouton_suivant)
	_actualiser_textes()


func _colonne(titre: String, parent: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.custom_minimum_size = Vector2(560, 0)
	var t := Label.new()
	t.text = titre
	ThemeJeu.en_titre(t)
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
	l.custom_minimum_size = Vector2(560, 80)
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
	_actualiser_arrivee()
	if _bouton_suivant:
		_bouton_suivant.disabled = false
	# On entend l'hymne de la nation choisie (la musique du titre reprend après).
	if Sons.actuel:
		Sons.actuel.jouer_hymne(cle)


func _choisir_lieu(i: int) -> void:
	_lieu = i
	_actualiser_arrivee()


## Un clic sur l'aperçu : la position du clic devient une longitude et une latitude.
func _clic_apercu(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var f: Vector2 = event.position / _apercu.size        # de 0 à 1 dans chaque sens
	_point_libre = Vector2(
			lerpf(GeographieAmeriques.LON_OUEST, GeographieAmeriques.LON_EST, f.x),
			lerpf(GeographieAmeriques.LAT_NORD, GeographieAmeriques.LAT_SUD, f.y))
	_lieu = -1
	_liste_lieux.select(-1)          # aucun lieu de la liste
	Sons.jouer("clic")
	_actualiser_arrivee()


## Le point visé, en longitude et latitude (null au hasard : on ne sait pas encore où).
func _cible() -> Variant:
	if _lieu == -1:
		return _point_libre
	var lieu: Array = GeographieAmeriques.LIEUX_ARRIVEE[_lieu]
	if lieu[0] == "historique":
		return GeographieAmeriques.CIBLES_NATIONS[_nation]
	return lieu[2]


## Redessine l'aperçu (la carte, et une croix rouge sur le lieu visé) et son texte.
func _actualiser_arrivee() -> void:
	if _col_arrivee == null:
		return
	if CARTES[_carte]["cle"] == "inconnue" or _nation == "":
		return
	if _image_apercu == null:
		# La vraie carte, en tout petit (elle est toujours la même : on la garde).
		var petite := GenerateurCarte.generer(1492, APERCU_LARGEUR, 0, "france", "reelle")
		_hauteur_apercu = petite.hauteur
		_image_apercu = Image.create(petite.largeur, petite.hauteur, false, Image.FORMAT_RGBA8)
		for y in petite.hauteur:
			for x in petite.largeur:
				var c: Color = COULEURS_APERCU.get(petite.terrain_en(x, y), Color.GRAY)
				if petite.relief_en(x, y) == 2:
					c = c.darkened(0.35)
				elif petite.foret_en(x, y):
					c = c.darkened(0.18)
				_image_apercu.set_pixel(x, y, c)
		_apercu.custom_minimum_size = Vector2(APERCU_LARGEUR, _hauteur_apercu) * APERCU_ECHELLE
	var image := _image_apercu.duplicate()
	var cible: Variant = _cible()
	if cible is Vector2:
		var p := Vector2i(
				roundi(inverse_lerp(GeographieAmeriques.LON_OUEST, GeographieAmeriques.LON_EST, cible.x) * APERCU_LARGEUR),
				roundi(inverse_lerp(GeographieAmeriques.LAT_NORD, GeographieAmeriques.LAT_SUD, cible.y) * _hauteur_apercu))
		for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = p + d
			if q.x >= 0 and q.y >= 0 and q.x < image.get_width() and q.y < image.get_height():
				image.set_pixelv(q, Color(0.95, 0.1, 0.05) if d != Vector2i.ZERO else Color.WHITE)
	_apercu.texture = ImageTexture.create_from_image(image)
	if _lieu == -1:
		_nom_lieu.text = "Point choisi : %d° %s, %d° O.\nLe navire abordera la côte la plus proche." % [
				absi(roundi(_point_libre.y)), "N" if _point_libre.y >= 0 else "S", absi(roundi(_point_libre.x))]
	elif GeographieAmeriques.LIEUX_ARRIVEE[_lieu][0] == "hasard":
		_nom_lieu.text = "Une côte tirée au sort, la surprise au bout de la traversée."
	else:
		_nom_lieu.text = "Ou cliquez sur la carte pour choisir un autre point de la côte."


func _choisir_difficulte(i: int) -> void:
	_difficulte = i
	_actualiser_textes()


func _choisir_taille(i: int) -> void:
	_taille = i


func _choisir_carte(i: int) -> void:
	_carte = i
	_actualiser_textes()
	_actualiser_arrivee()


func _actualiser_textes() -> void:
	if _nation == "":
		_atout.text = "Chaque nation a son atout. Cliquez sur l'une d'elles pour l'entendre et le découvrir."
	else:
		var n: Dictionary = Regles.NATIONS[_nation]
		_atout.text = "%s (port : %s)\n%s" % [n["nom"], n["port"], n["atout"]]
	var d: Dictionary = Regles.DIFFICULTES[_difficulte]
	_desc_difficulte.text = "%s\nTrésor de départ : %d or." % [d["desc"], d["or"]]
	if _desc_carte:
		_desc_carte.text = CARTES[_carte]["desc"]
		_graine.editable = CARTES[_carte]["cle"] != "reelle"


## La partie d'initiation : pas de choix à faire, on part tout de suite (France, niveau
## Initiation, petit Nouveau Monde inconnu). Le jeu remet les conseils et les objectifs.
func _commencer_initiation() -> void:
	Jeu.parametres = {"nation": "france", "difficulte": 0, "carte": "inconnue",
			"taille": Vector2i(56, 42), "graine": 0, "arrivee": null, "initiation": true}
	get_tree().change_scene_to_file.call_deferred(SCENE_JEU)


func _commencer() -> void:
	var graine := 0
	if _graine.text.strip_edges().is_valid_int():
		graine = int(_graine.text.strip_edges())
	# Le lieu d'arrivée (pas pour un Nouveau Monde inconnu, qui n'a pas de géographie).
	var arrivee: Variant = null
	if CARTES[_carte]["cle"] != "inconnue":
		arrivee = _cible()
		if _lieu >= 0 and GeographieAmeriques.LIEUX_ARRIVEE[_lieu][0] == "hasard":
			var possibles := GeographieAmeriques.LIEUX_ARRIVEE.filter(func(l: Array) -> bool: return l[2] != null)
			arrivee = possibles[randi() % possibles.size()][2]
	Jeu.parametres = {"nation": _nation, "difficulte": _difficulte, "carte": CARTES[_carte]["cle"],
			"taille": TAILLES[_taille]["taille"], "graine": graine, "arrivee": arrivee}
	get_tree().change_scene_to_file.call_deferred(SCENE_JEU)
