## Les SCÈNES ANIMÉES des grands moments, comme dans l'original : la première colonie,
## une cité oubliée et son or, la Fontaine de Jouvence, la déclaration d'indépendance,
## la victoire. Quelques secondes : l'écran s'assombrit, une bande de parchemin glisse,
## le titre apparaît en lettres d'or, des étincelles montent. Un clic (ou une touche)
## l'abrège. Les annonces du jeu attendent qu'elle soit finie (voir Jeu.carte_libre).
class_name SceneAnimee
extends CanvasLayer

## Une scène est-elle à l'écran ? (Une seule à la fois.)
static var en_cours := false

const DUREE := 4.5           # secondes, si personne ne clique

var _titre := ""
var _sous_titre := ""
var _couleur := Color(1, 0.82, 0.3)    # la couleur des étincelles
var _temps := 0.0
var _etincelles: Array = []            # [position, vitesse, vie]
var _dessin: Control
var _bande: PanelContainer


## Joue une scène par-dessus « parent ». « couleur » : celle des étincelles (de l'or pour
## un trésor, du bleu pour la Fontaine, etc.).
static func jouer(parent: Node, titre: String, sous_titre: String, couleur := Color(1, 0.82, 0.3)) -> void:
	if en_cours:
		return
	var s := SceneAnimee.new()
	s._titre = titre
	s._sous_titre = sous_titre
	s._couleur = couleur
	parent.add_child(s)


func _ready() -> void:
	en_cours = true
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Le fond sombre et les étincelles, dessinés par un Control qui couvre l'écran.
	_dessin = Control.new()
	_dessin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dessin.mouse_filter = Control.MOUSE_FILTER_STOP
	_dessin.draw.connect(_dessiner)
	_dessin.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_finir())
	add_child(_dessin)
	# La bande de parchemin, avec le titre et le sous-titre.
	_bande = PanelContainer.new()
	_bande.add_theme_stylebox_override("panel", ThemeJeu.style_cadre_dore(26))
	_bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pile := VBoxContainer.new()
	pile.alignment = BoxContainer.ALIGNMENT_CENTER
	pile.add_theme_constant_override("separation", 8)
	_bande.add_child(pile)
	var t := Label.new()
	t.text = _titre
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeJeu.en_titre(t)
	t.add_theme_color_override("font_color", Color(0.45, 0.2, 0.05))
	pile.add_child(t)
	var st := Label.new()
	st.text = _sous_titre
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size.x = 700
	st.add_theme_color_override("font_color", ThemeJeu.ENCRE)
	pile.add_child(st)
	add_child(_bande)
	_bande.reset_size()
	var ecran := _dessin.get_viewport_rect().size
	var arrivee := Vector2((ecran.x - _bande.size.x) / 2.0, ecran.y * 0.38 - _bande.size.y / 2.0)
	# La bande glisse depuis la gauche, et le tout apparaît en fondu.
	_bande.position = Vector2(-_bande.size.x, arrivee.y)
	_bande.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_bande, "position", arrivee, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bande, "modulate:a", 1.0, 0.6)


func _process(delta: float) -> void:
	_temps += delta
	if _temps > DUREE:
		_finir()
		return
	# De nouvelles étincelles montent du bas de l'écran, et s'éteignent en route.
	var ecran := _dessin.get_viewport_rect().size
	for i in 3:
		_etincelles.append([Vector2(randf() * ecran.x, ecran.y + 4), Vector2(randf_range(-20, 20), randf_range(-160, -70)),
				randf_range(1.5, 3.0)])
	for e in _etincelles:
		e[0] += e[1] * delta
		e[2] -= delta
	_etincelles = _etincelles.filter(func(e: Array) -> bool: return e[2] > 0.0)
	_dessin.queue_redraw()


func _dessiner() -> void:
	var ecran := _dessin.get_viewport_rect().size
	# Le voile sombre : il se pose en une demi-seconde, et se lève à la fin.
	var voile := clampf(_temps / 0.5, 0.0, 1.0) * clampf((DUREE - _temps) / 0.5, 0.0, 1.0)
	_dessin.draw_rect(Rect2(Vector2.ZERO, ecran), Color(0.02, 0.02, 0.05, 0.72 * voile))
	for e in _etincelles:
		var c := _couleur
		c.a = clampf(e[2] / 1.5, 0.0, 1.0) * voile
		_dessin.draw_rect(Rect2(e[0], Vector2(3, 3)), c)


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed) or (event is InputEventJoypadButton and event.pressed):
		get_viewport().set_input_as_handled()
		_finir()


## (Aussi quand la scène disparaît sans finir : un chargement de partie, par exemple.)
func _exit_tree() -> void:
	en_cours = false


func _finir() -> void:
	if is_queued_for_deletion():
		return
	en_cours = false
	queue_free()
