## La ROUE DES ORDRES de la manette : on maintient Y, les ordres possibles s'affichent en
## cercle au milieu de l'écran, on pointe celui qu'on veut avec le stick gauche, et on
## relâche Y (ou on appuie sur A) pour le donner. B, ou relâcher Y sans rien pointer :
## on referme sans rien faire.
##
## La roue ne sait rien du jeu : Jeu.ordres_roue() lui donne la liste [texte, action], et
## la manette (manette.gd) lui transmet le stick et les boutons.
class_name RoueOrdres
extends Control

## Les ordres sont posés sur une ELLIPSE, plus large que haute : les étiquettes sont larges
## et basses, ainsi elles ne se chevauchent pas, même nombreuses.
const RAYON_X := 250.0            # en pixels de l'image
const RAYON_Y := 165.0
const DORE := Color(1, 0.85, 0.35)

## [texte, action (Callable)] de chaque ordre, dans le sens des aiguilles d'une montre en
## partant du haut.
var entrees: Array = []
## L'ordre pointé (-1 : aucun).
var choix := -1
## Le titre au centre (le nom de l'unité active).
var titre := ""

var _etiquettes: Array[PanelContainer] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## Ouvre la roue avec ces ordres.
func ouvrir(liste: Array, nom: String) -> void:
	entrees = liste
	titre = nom
	choix = -1
	for e in _etiquettes:
		e.queue_free()
	_etiquettes.clear()
	for entree in entrees:
		var cadre := PanelContainer.new()
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color(0.12, 0.09, 0.05, 0.92)
		fond.border_color = Color(0.55, 0.42, 0.2)
		fond.set_border_width_all(2)
		fond.set_corner_radius_all(6)
		fond.content_margin_left = 8
		fond.content_margin_right = 8
		fond.content_margin_top = 3
		fond.content_margin_bottom = 3
		cadre.add_theme_stylebox_override("panel", fond)
		var texte := Label.new()
		texte.text = entree[0]
		texte.add_theme_font_size_override("font_size", 16)
		# Le thème écrit en brun (pour le parchemin) : ici, du clair cerné de noir.
		texte.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
		texte.add_theme_color_override("font_outline_color", Color.BLACK)
		texte.add_theme_constant_override("outline_size", 4)
		cadre.add_child(texte)
		add_child(cadre)
		_etiquettes.append(cadre)
	visible = true
	_placer.call_deferred()        # (les tailles ne sont connues qu'une fois affichées)
	queue_redraw()


## Le stick pointe dans cette direction : l'ordre le plus proche est choisi.
func choisir(direction: Vector2) -> void:
	if entrees.is_empty() or direction.length() < 0.5:
		return
	var pas := TAU / entrees.size()
	# Angle mesuré depuis le haut, dans le sens des aiguilles d'une montre.
	var angle := wrapf(direction.angle() + PI / 2.0, 0.0, TAU)
	var nouveau := int(roundf(angle / pas)) % entrees.size()
	if nouveau != choix:
		choix = nouveau
		_actualiser_choix()


## Donne l'ordre pointé (s'il y en a un) et referme la roue.
func valider() -> void:
	var action: Callable = entrees[choix][1] if choix >= 0 else Callable()
	fermer()
	if action.is_valid():
		action.call_deferred()        # une fois la roue refermée


func fermer() -> void:
	visible = false
	choix = -1


func _position_entree(i: int) -> Vector2:
	var angle := -PI / 2.0 + TAU * i / entrees.size()
	return size / 2.0 + Vector2(cos(angle) * RAYON_X, sin(angle) * RAYON_Y)


func _placer() -> void:
	for i in _etiquettes.size():
		var e := _etiquettes[i]
		e.reset_size()
		e.position = _position_entree(i) - e.size / 2.0
	_actualiser_choix()


func _actualiser_choix() -> void:
	for i in _etiquettes.size():
		var e := _etiquettes[i]
		var pointe := i == choix
		e.modulate = DORE if pointe else Color.WHITE
		e.scale = Vector2(1.1, 1.1) if pointe else Vector2.ONE
		e.pivot_offset = e.size / 2.0
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var centre := size / 2.0
	# Le fond : un cercle aplati (on dessine un cercle dans un repère écrasé en hauteur).
	var r := RAYON_X + 95.0
	draw_set_transform(centre, 0.0, Vector2(1.0, (RAYON_Y + 45.0) / r))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.5))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, Color(0.55, 0.42, 0.2), 3.0)
	draw_set_transform(Vector2.ZERO)
	if choix >= 0:
		draw_line(centre, _position_entree(choix), DORE, 4.0)
	draw_circle(centre, 58.0, Color(0.12, 0.09, 0.05, 0.95))
	var police := get_theme_default_font()
	var lignes := [titre, "Stick : choisir", "Relâcher Y : valider"]
	for i in lignes.size():
		var taille := 16 if i == 0 else 12
		var largeur := police.get_string_size(lignes[i], HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		draw_string(police, centre + Vector2(-largeur / 2.0, -10.0 + i * 20.0), lignes[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, taille, DORE if i == 0 else Color.WHITE)
