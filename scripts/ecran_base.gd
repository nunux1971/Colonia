## CLASSE DE BASE des écrans plein écran (colonie, Europe).
##
## Les deux écrans se ressemblent : fond bois, panneaux parchemin, icônes, jetons qu'on
## fait glisser… Plutôt que d'écrire deux fois ces outils, on les met ici, et chaque
## écran HÉRITE de cette classe :   class_name EcranColonie  extends EcranBase
## Il récupère ainsi toutes les fonctions ci-dessous, et n'écrit que ce qui lui est propre
## (sa fonction rafraichir(), qui construit son contenu).
##
## Le GLISSER-DÉPOSER repose sur trois classes internes (en bas du fichier) :
##   - Jeton     : une image qu'on peut faire glisser (un colon, une unité) ;
##   - Glissable : une petite pile icône + texte qu'on peut faire glisser (une marchandise) ;
##   - ZonePanneau / ZoneLibre : des zones où l'on peut déposer.
## Ce qu'on fait glisser est un dictionnaire de « données », par exemple {"habitant": h},
## {"unite": u}, {"bien": "Bois"}, {"cale": 0, "navire": n}, {"achat": "Outils"}.
## Chaque zone reçoit deux fonctions (Callable) : « accepte » (ce dépôt est-il permis ?)
## et « recoit » (que faire quand on lâche ici ?).
class_name EcranBase
extends Control

signal ferme

const ENCRE := Color(0.24, 0.14, 0.06)          # texte sur parchemin
const PARCHEMIN := Color(0.87, 0.79, 0.60)
const PARCHEMIN_FONCE := Color(0.78, 0.68, 0.48)
const BOIS := Color(0.30, 0.19, 0.10)
const VERT := Color(0.12, 0.45, 0.12)
const ROUGE := Color(0.65, 0.12, 0.08)
const DORE := Color(0.95, 0.85, 0.6)
## 64 = 32 × 2 : agrandissement ENTIER des sprites, pour des pixels nets.
const TAILLE_JETON := 64

var _icones: Texture2D
var _contenu: Control = null
var _texte_message := ""
## Fournie par le jeu : la date (et l'or) pour l'en-tête des écrans, comme dans l'original
## (« Montréal, printemps 1699, or : 14165 »). infos_jeu.call() → texte.
var infos_jeu := Callable()
## Le contenu défile verticalement s'il est plus haut que l'écran. On retient où l'on
## en était, pour ne pas remonter tout en haut à chaque action (l'écran est reconstruit).
var _defilement := 0


func _init() -> void:
	# Occupe tout l'écran, et arrête les clics : la carte dessous ne les reçoit pas.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	# Le fond : des planches de bois, répétées sur tout l'écran.
	var fond := TextureRect.new()
	fond.texture = load(ThemeJeu.DOSSIER + "bois.png")
	fond.stretch_mode = TextureRect.STRETCH_TILE
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	_icones = load("res://assets/tuiles/marchandises.png")
	# Les fondus : visibility_changed est émis chaque fois que « visible » change.
	visibility_changed.connect(_fondu)


## Un fondu à l'ouverture comme à la fermeture, plutôt qu'un changement brutal.
## - À l'ouverture : l'écran part transparent (modulate.a = 0) et apparaît en 0,25 s
##   par-dessus la carte (un « fondu enchaîné »).
## - À la fermeture : l'écran est caché tout de suite (le jeu peut reprendre sans
##   attendre), et un voile sombre posé sur la carte s'efface en 0,3 s.
func _fondu() -> void:
	if not is_inside_tree():
		return
	if visible:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	elif get_parent() != null:
		var voile := ColorRect.new()
		voile.color = Color(0.03, 0.02, 0.01, 0.75)
		voile.set_anchors_preset(Control.PRESET_FULL_RECT)
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE   # il ne bloque pas les clics
		get_parent().add_child(voile)
		# Tout au fond de la couche : il assombrit la carte, mais pas un autre écran qui
		# s'ouvrirait aussitôt (par exemple de la colonie vers l'Europe).
		get_parent().move_child(voile, 0)
		var t := voile.create_tween()
		t.tween_property(voile, "color:a", 0.0, 0.3)
		t.tween_callback(voile.queue_free)


func fermer() -> void:
	visible = false
	_defilement = 0          # à la prochaine ouverture, on repart du haut
	ferme.emit()


## Échap ou Entrée ferment l'écran.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed \
			and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		fermer()


## À redéfinir dans chaque écran : construit tout le contenu.
func rafraichir() -> void:
	pass


## Après chaque action : on retient le message et on reconstruit l'écran.
## call_deferred : la reconstruction a lieu juste APRÈS l'événement en cours (on ne peut pas
## détruire tout de suite la zone qui est justement en train de recevoir un dépôt).
func _apres(message: String) -> void:
	if message != "":
		_texte_message = message
	rafraichir.call_deferred()


## Jette l'ancien contenu et prépare une colonne vide, avec des marges, à remplir.
## La colonne est dans un ScrollContainer : si elle est plus haute que l'écran, une barre
## de défilement apparaît (et la molette fait défiler) au lieu de couper le bas.
func _nouveau_contenu() -> VBoxContainer:
	if _contenu:
		var ancien: ScrollContainer = _contenu.get_child(0)
		_defilement = ancien.scroll_vertical
		_contenu.queue_free()
	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 12)
	add_child(marge)
	_contenu = marge
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	marge.add_child(defile)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 8)
	# EXPAND_FILL : la colonne prend toute la largeur (sinon elle se ferait toute petite).
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.add_child(pile)
	_restaurer_defilement.call_deferred(defile)
	return pile


## On remet la barre où elle était, une image plus tard : il faut d'abord que Godot ait
## calculé la taille du nouveau contenu (« await » attend la prochaine image).
func _restaurer_defilement(defile: ScrollContainer) -> void:
	await get_tree().process_frame
	if is_instance_valid(defile):
		defile.scroll_vertical = _defilement


## Une ligne de titre avec un bouton « Retour » à droite.
func _entete(titre: String, texte_bouton: String) -> Control:
	var ligne := HBoxContainer.new()
	var t := _label(titre, 22, DORE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(t)
	var bouton := Button.new()
	bouton.text = texte_bouton
	bouton.pressed.connect(fermer)
	ligne.add_child(bouton)
	return ligne


# ------------------------------------------------------------------ petits outils

## Un panneau « parchemin » avec un titre. Renvoie la boîte intérieure où ajouter le contenu.
func _panneau(titre: String, parent: Control, fond := PARCHEMIN) -> VBoxContainer:
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", _style(fond))
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 6)
	panneau.add_child(pile)
	if titre != "":
		pile.add_child(_label(titre, 18))
	if parent:
		parent.add_child(panneau)
	return pile


## Un style de cadre : le parchemin encadré de bois du thème, teinté de la couleur
## demandée (modulate_color multiplie chaque pixel : PARCHEMIN donne l'image telle quelle).
func _style(fond: Color) -> StyleBoxTexture:
	var s := ThemeJeu.style_cadre(10)
	s.modulate_color = Color(fond.r / PARCHEMIN.r, fond.g / PARCHEMIN.g, fond.b / PARCHEMIN.b, fond.a)
	return s


func _label(texte: String, taille: int, couleur := ENCRE, contour := false) -> Label:
	var l := Label.new()
	l.text = texte
	# La police pixel n'est nette qu'à 18 ou 27 : on ramène la taille demandée à l'une des deux.
	l.add_theme_font_size_override("font_size", ThemeJeu.taille_pixel(taille))
	# Les grands textes (les titres) prennent la police à empattements.
	if taille >= 20:
		ThemeJeu.en_titre(l)
	l.add_theme_color_override("font_color", couleur)
	if contour:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Un texte qui revient à la ligne tout seul, sur une largeur donnée.
func _texte(texte: String, taille: int, largeur: int, couleur := ENCRE) -> Label:
	var l := _label(texte, taille, couleur)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(largeur, 0)
	return l


func _image(texture: Texture2D, taille: int, mode := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # la taille est fixée par nous, pas par l'image
	t.stretch_mode = mode
	t.custom_minimum_size = Vector2(taille, taille)
	t.size = Vector2(taille, taille)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _texture_icone(bien: String) -> AtlasTexture:
	var morceau := AtlasTexture.new()
	morceau.atlas = _icones
	morceau.region = Rect2(Regles.indice_icone(bien) * 16, 0, 16, 16)
	return morceau


func _icone(bien: String, taille: int) -> TextureRect:
	return _image(_texture_icone(bien), taille)


func _rect_couleur(couleur: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = couleur
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Un emplacement vide (place libre dans un bâtiment, cale vide…).
func _place_vide(couleur := Color(0, 0, 0, 0.12)) -> ColorRect:
	var vide := _rect_couleur(couleur)
	vide.custom_minimum_size = Vector2(TAILLE_JETON, TAILLE_JETON)
	return vide


# ------------------------------------------------------------------ glisser-déposer

## Un jeton qu'on peut faire glisser. « donnees » : ce qu'il transporte.
## « zone » : la zone qui le contient (un dépôt fait SUR le jeton lui est transmis).
func _jeton(texture: Texture2D, donnees: Dictionary, zone: Control, infobulle: String) -> Jeton:
	var j := Jeton.new()
	j.texture = texture
	j.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	j.stretch_mode = TextureRect.STRETCH_SCALE
	j.custom_minimum_size = Vector2(TAILLE_JETON, TAILLE_JETON)
	j.size = Vector2(TAILLE_JETON, TAILLE_JETON)
	j.donnees = donnees
	j.zone = zone
	j.tooltip_text = infobulle
	# PASS : le jeton reçoit la souris (glisser, infobulle) PUIS la transmet à sa zone (clic).
	j.mouse_filter = Control.MOUSE_FILTER_PASS
	return j


## Le jeton d'une unité (colon, soldat, pionnier…), avec son sprite. Une unité qui a des
## ordres (fortifiée, sentinelle…) porte en haut à gauche le même fanion que sur la
## carte, avec sa lettre (F, S, T…) ; l'infobulle le dit en toutes lettres.
func _jeton_unite(u: Unite, zone: Control, infobulle := "") -> Jeton:
	var texte := infobulle if infobulle != "" else u.nom()
	var ordres := u.texte_ordres()
	if ordres != "" and infobulle == "":
		texte += " (%s)" % ordres
	var j := _jeton(Unite.sprite(u.type, u.specialite), {"unite": u}, zone, texte)
	var lettre := u.lettre_ordres()
	if lettre != "":
		j.add_child(_fanion_ordres(lettre, u.couleur_nation))
	return j


## Le petit fanion d'un jeton d'unité : un rectangle de la couleur de la nation, cerclé
## de noir, avec la lettre de ses ordres en blanc (comme sur la carte, en plus grand).
func _fanion_ordres(lettre: String, couleur: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = couleur
	st.border_color = Color(0.06, 0.05, 0.04)
	st.set_border_width_all(2)
	st.content_margin_left = 3
	st.content_margin_right = 3
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(1, 1)
	var l := _label(lettre, 18, Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Une marchandise qu'on peut faire glisser : icône + quantité (ou prix) dessous.
func _glissable(bien: String, texte: String, donnees: Dictionary, infobulle: String,
		couleur := ENCRE) -> Glissable:
	var g := Glissable.new()
	g.donnees = donnees
	g.texture_apercu = _texture_icone(bien)
	g.custom_minimum_size = Vector2(56, 0)
	g.tooltip_text = infobulle
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	var icone := _icone(bien, 32)
	icone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_child(icone)
	var l := _label(texte, 13, couleur)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.add_child(l)
	return g


## Une zone de dépôt en forme de panneau (fond et bordure).
func _zone_panneau(fond: Color, accepte: Callable, recoit: Callable) -> ZonePanneau:
	var z := ZonePanneau.new()
	z.add_theme_stylebox_override("panel", _style(fond))
	z.accepte = accepte
	z.recoit = recoit
	return z


## Une zone de dépôt « libre » : ses enfants sont placés à la main (position).
func _zone_libre(accepte: Callable, recoit: Callable, clic := Callable()) -> ZoneLibre:
	var z := ZoneLibre.new()
	z.accepte = accepte
	z.recoit = recoit
	z.clic = clic
	return z


# ================================================================== classes internes
# Le glisser-déposer de Godot repose sur trois fonctions virtuelles des Control :
#   _get_drag_data(position)       → sur ce qu'on commence à faire glisser : renvoie les données ;
#   _can_drop_data(position, data) → sur ce qu'on survole : accepte-t-on ?
#   _drop_data(position, data)     → quand on lâche sur une zone qui accepte.

## Une image qu'on peut faire glisser (et sur laquelle on peut parfois déposer).
class Jeton extends TextureRect:
	var donnees := {}
	var zone: Control = null
	## Facultatif : un jeton peut accepter lui-même certains dépôts
	## (par exemple des mousquets lâchés SUR une unité pour l'armer).
	var accepte := Callable()
	var recoit := Callable()

	func _get_drag_data(_position: Vector2) -> Variant:
		if donnees.is_empty():
			return null
		var apercu := TextureRect.new()      # l'image qui suit la souris
		apercu.texture = texture
		apercu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		apercu.stretch_mode = TextureRect.STRETCH_SCALE
		apercu.size = size
		apercu.modulate = Color(1, 1, 1, 0.8)
		set_drag_preview(apercu)
		return donnees

	# (On nomme le paramètre « ou » et pas « position » : « position » est déjà une
	# propriété de tous les Control, et Godot avertirait d'une confusion possible.)
	func _can_drop_data(ou: Vector2, data: Variant) -> bool:
		if accepte.is_valid() and accepte.call(data):
			return true
		# Sinon on transmet à la zone qui contient le jeton.
		return zone != null and zone._can_drop_data(ou, data)

	func _drop_data(ou: Vector2, data: Variant) -> void:
		if accepte.is_valid() and accepte.call(data):
			recoit.call(data)
		elif zone != null:
			zone._drop_data(ou, data)

	## Facultatif : une fonction appelée par un simple clic (sans glisser) sur le jeton.
	var clic := Callable()

	## Facultatif : une fonction appelée par un clic DROIT sur le jeton (un menu, souvent).
	var clic_droit := Callable()

	func _gui_input(event: InputEvent) -> void:
		if clic.is_valid() and event is InputEventMouseButton and not event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT and not get_viewport().gui_is_dragging():
			clic.call()
		elif clic_droit.is_valid() and event is InputEventMouseButton and not event.pressed \
				and event.button_index == MOUSE_BUTTON_RIGHT:
			clic_droit.call()
			accept_event()      # le clic droit ne va pas plus loin (pas à la zone)


## Une petite pile (icône + texte) qu'on peut faire glisser : une marchandise.
class Glissable extends VBoxContainer:
	var donnees := {}
	var texture_apercu: Texture2D

	func _get_drag_data(_position: Vector2) -> Variant:
		if donnees.is_empty():
			return null       # null = rien à faire glisser
		var apercu := TextureRect.new()
		apercu.texture = texture_apercu
		apercu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		apercu.size = Vector2(32, 32)
		set_drag_preview(apercu)
		# MAJ (Shift) enfoncée au départ du glisser : on demandera la quantité au dépôt.
		if Input.is_key_pressed(KEY_SHIFT):
			var copie := donnees.duplicate()
			copie["choisir"] = true
			return copie
		return donnees

	# Une marchandise « attrape » la souris (pour pouvoir la faire glisser) : sans ces
	# deux fonctions, un dépôt lâché PILE sur elle serait refusé, au lieu d'aller à la zone
	# qui la contient (le marché, un navire…). C'est ce qui faisait échouer certaines ventes.
	func _can_drop_data(ou: Vector2, data: Variant) -> bool:
		var zone := EcranBase.zone_parente(self)
		return zone != null and zone._can_drop_data(ou, data)

	# Le clic droit est transmis à la zone (par exemple : décharger tout un navire).
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			var zone := EcranBase.zone_parente(self)
			if zone is ZonePanneau and zone.clic_droit.is_valid():
				zone.clic_droit.call()
				accept_event()

	func _drop_data(ou: Vector2, data: Variant) -> void:
		var zone := EcranBase.zone_parente(self)
		if zone != null:
			zone._drop_data(ou, data)


## Faut-il demander la quantité ? Oui si MAJ (Shift) était enfoncée au début du glisser,
## ou l'est au moment où on lâche.
static func choisir_quantite(data: Dictionary) -> bool:
	return data.get("choisir", false) or Input.is_key_pressed(KEY_SHIFT)


## Une petite fenêtre « Combien ? » avec un compteur (SpinBox) de 1 à « maximum ».
## « action » est appelée avec la quantité choisie si on valide.
func demander_quantite(titre: String, maximum: int, action: Callable) -> void:
	if maximum <= 0:
		action.call(0)
		return
	var fenetre := ConfirmationDialog.new()
	fenetre.title = titre
	var pile := VBoxContainer.new()
	pile.add_child(_label("Quantité (de 1 à %d) :" % maximum, 15))
	var compteur := SpinBox.new()
	compteur.min_value = 1
	compteur.max_value = maximum
	compteur.value = maximum
	compteur.step = 1
	compteur.custom_minimum_size = Vector2(200, 0)
	pile.add_child(compteur)
	fenetre.add_child(pile)
	fenetre.ok_button_text = "Valider"
	fenetre.cancel_button_text = "Annuler"
	fenetre.confirmed.connect(func() -> void: action.call(int(compteur.value)))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()
	# Le texte du compteur est sélectionné : on tape directement le nombre voulu.
	compteur.get_line_edit().call_deferred("grab_focus")
	compteur.get_line_edit().call_deferred("select_all")


## La première zone de dépôt (ZonePanneau ou ZoneLibre) qui contient ce nœud.
static func zone_parente(noeud: Node) -> Control:
	var p := noeud.get_parent()
	while p != null:
		if p is ZonePanneau or p is ZoneLibre:
			return p
		p = p.get_parent()
	return null


## PENDANT UN GLISSER, les zones qui acceptent ce qu'on tient s'entourent de vert : on
## voit tout de suite où l'on peut lâcher. Godot prévient chaque Control quand un glisser
## commence (NOTIFICATION_DRAG_BEGIN) et finit (NOTIFICATION_DRAG_END) ; la zone regarde
## alors si elle accepterait les données, et pose (ou retire) un cadre par-dessus elle.
static func eclairer_si_accepte(zone: Control, quoi: int, accepte: Callable) -> void:
	var cadre: Node = zone.get_node_or_null("EclairageDepot")
	if quoi == Control.NOTIFICATION_DRAG_END:
		if cadre:
			cadre.queue_free()
		return
	var data: Variant = zone.get_viewport().gui_get_drag_data()
	if cadre != null or not (data is Dictionary) or not accepte.is_valid() or not accepte.call(data):
		return
	var r := ReferenceRect.new()
	r.name = "EclairageDepot"
	r.editor_only = false
	r.border_color = Color(0.35, 1.0, 0.35, 0.9)
	r.border_width = 3.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	zone.add_child(r)


## Une zone de dépôt en forme de panneau.
class ZonePanneau extends PanelContainer:
	var accepte := Callable()
	var recoit := Callable()
	## Facultatif : une fonction appelée par un clic DROIT sur la zone.
	var clic_droit := Callable()

	func _gui_input(event: InputEvent) -> void:
		if clic_droit.is_valid() and event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_RIGHT:
			clic_droit.call()
			accept_event()

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and accepte.is_valid() and accepte.call(data)

	func _drop_data(_position: Vector2, data: Variant) -> void:
		recoit.call(data)

	func _notification(quoi: int) -> void:
		if quoi == NOTIFICATION_DRAG_BEGIN or quoi == NOTIFICATION_DRAG_END:
			EcranBase.eclairer_si_accepte(self, quoi, accepte)


## Une zone de dépôt « libre » (enfants placés à la main), qui peut aussi réagir à un clic.
class ZoneLibre extends Control:
	var accepte := Callable()
	var recoit := Callable()
	var clic := Callable()
	## Facultatif : pour l'éclairage pendant un glisser, une règle plus stricte que
	## « accepte » (une case acceptée mais indisponible : le dépôt explique pourquoi,
	## mais on ne l'éclaire pas).
	var eclairable := Callable()

	func _notification(quoi: int) -> void:
		if quoi == NOTIFICATION_DRAG_BEGIN or quoi == NOTIFICATION_DRAG_END:
			EcranBase.eclairer_si_accepte(self, quoi, eclairable if eclairable.is_valid() else accepte)

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and accepte.is_valid() and accepte.call(data)

	func _drop_data(_position: Vector2, data: Variant) -> void:
		recoit.call(data)

	# Un simple clic (sans glisser) : on réagit au RELÂCHEMENT du bouton, et seulement si
	# aucun glissement n'est en cours (sinon commencer à faire glisser déclencherait le clic).
	func _gui_input(event: InputEvent) -> void:
		if clic.is_valid() and event is InputEventMouseButton and not event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT and not get_viewport().gui_is_dragging():
			clic.call()
