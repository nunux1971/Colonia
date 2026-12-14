## LA MANETTE ET L'ÉCRAN TACTILE (pour le Steam Deck, entre autres).
##
## Ce nœud est chargé une fois pour toutes au démarrage (un « autoload », déclaré dans
## project.godot sous le nom « Manette ») : il travaille sur l'écran de titre comme
## pendant la partie. Le principe : la manette fait semblant d'être une souris et un
## clavier. Le stick gauche déplace un curseur, A clique, les autres boutons « tapent »
## les touches du jeu (Entrée, Espace, B…). Ainsi tout le jeu, écrit pour la souris et le
## clavier, se joue aussi à la manette, sans rien changer ailleurs.
##
##   Stick gauche : le curseur          Stick droit : déplacer la carte
##   A ou R2 : clic (maintenu + stick : faire glisser)      L2 : clic droit
##   B : Échap (fermer, annuler)         X : fonder / entrer (touche B)
##   Y : passer (Espace)                 Start : fin du tour (Entrée)
##   Select : aide (H)                   Croix : déplacer l'unité (flèches)
##   LB / RB : zoom arrière / avant      L3 : labourer (P)    R3 : route (R)
##
## L'ÉCRAN TACTILE : un toucher = un clic, glisser le doigt = faire glisser, et un APPUI
## LONG (une demi-seconde sans bouger) = un clic droit (ordres, menus).
##
## Les événements « inventés » passent par Input.parse_input_event : le jeu les reçoit
## exactement comme s'ils venaient d'une vraie souris ou d'un vrai clavier. Leurs
## positions sont en pixels de la FENÊTRE (avant la mise à l'échelle de l'image).
extends Node

const ZONE_MORTE := 0.2           # en dessous, le stick est considéré au repos
const VITESSE_CURSEUR := 1100.0   # pixels par seconde, stick à fond
const VITESSE_CARTE := 900.0
const APPUI_LONG := 0.55          # secondes
## Le « numéro d'appareil » de nos événements inventés : on les reconnaît ainsi, pour ne
## pas les prendre pour une vraie souris.
const APPAREIL_INVENTE := 4242

## Vrai dès qu'on touche la manette ; faux dès qu'on se sert de la vraie souris. Le jeu
## s'en sert pour nommer les boutons plutôt que les touches dans ses aides.
var mode_manette := false
## Le curseur de la manette, en pixels de la fenêtre.
var _curseur := Vector2.ZERO
var _clic_tenu := false           # A (ou R2) enfoncé : un glisser est peut-être en cours
var _gachettes := {JOY_AXIS_TRIGGER_LEFT: false, JOY_AXIS_TRIGGER_RIGHT: false}
## Le doigt posé sur l'écran : départ, durée, et ce qu'il est devenu.
var _doigt := {}
var _dessin: Control              # la flèche du curseur, dessinée par-dessus tout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Les fenêtres de Godot réagissent d'elles-mêmes à la manette (A = valider…) : avec
	# nos clics inventés, un bouton serait activé deux fois. On retire donc la manette
	# des actions « ui_ » : elle passe uniquement par ce fichier.
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			for e in InputMap.action_get_events(action):
				if e is InputEventJoypadButton or e is InputEventJoypadMotion:
					InputMap.action_erase_event(action, e)
	# La flèche du curseur (le système ne l'affiche pas toujours quand on le déplace
	# par programme, en mode Jeu du Steam Deck par exemple).
	var couche := CanvasLayer.new()
	couche.layer = 100
	add_child(couche)
	_dessin = Control.new()
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dessin.draw.connect(_dessiner_curseur)
	couche.add_child(_dessin)


# ------------------------------------------------------------------ événements

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_bouton(event.button_index, event.pressed)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		if event.axis in _gachettes:
			var appuyee: bool = event.axis_value > 0.5
			if appuyee != _gachettes[event.axis]:
				_gachettes[event.axis] = appuyee
				_passer_en_manette()
				if event.axis == JOY_AXIS_TRIGGER_RIGHT:
					_clic_gauche(appuyee)
				elif appuyee:
					_clic_droit()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		_toucher(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_glisser_doigt(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != APPAREIL_INVENTE and mode_manette:
		mode_manette = false               # la vraie souris reprend la main
		_dessin.queue_redraw()


func _bouton(bouton: int, presse: bool) -> void:
	_passer_en_manette()
	match bouton:
		JOY_BUTTON_A:
			_clic_gauche(presse)
		JOY_BUTTON_B:
			_touche(KEY_ESCAPE, presse)
		JOY_BUTTON_X:
			_touche(KEY_B, presse)
		JOY_BUTTON_Y:
			_touche(KEY_SPACE, presse)
		JOY_BUTTON_START:
			_touche(KEY_ENTER, presse)
		JOY_BUTTON_BACK:
			_touche(KEY_H, presse)
		JOY_BUTTON_LEFT_SHOULDER:
			_touche(KEY_X, presse)
		JOY_BUTTON_RIGHT_SHOULDER:
			_touche(KEY_Z, presse)
		JOY_BUTTON_LEFT_STICK:
			_touche(KEY_P, presse)
		JOY_BUTTON_RIGHT_STICK:
			_touche(KEY_R, presse)
		JOY_BUTTON_DPAD_UP:
			_touche(KEY_UP, presse)
		JOY_BUTTON_DPAD_DOWN:
			_touche(KEY_DOWN, presse)
		JOY_BUTTON_DPAD_LEFT:
			_touche(KEY_LEFT, presse)
		JOY_BUTTON_DPAD_RIGHT:
			_touche(KEY_RIGHT, presse)


func _passer_en_manette() -> void:
	if not mode_manette:
		mode_manette = true
		_curseur = _souris_fenetre()
		_dessin.queue_redraw()
		# La première fois : un conseil qui présente les boutons (s'il y a une partie).
		var jeu := get_tree().current_scene as Jeu
		if jeu:
			jeu.conseils.montrer("manette")


# ------------------------------------------------------------------ chaque image

func _process(delta: float) -> void:
	# --- le stick gauche déplace le curseur (plus on pousse, plus il va vite)
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > ZONE_MORTE:
		_passer_en_manette()
		var force := (stick.length() - ZONE_MORTE) / (1.0 - ZONE_MORTE)
		var taille := Vector2(get_window().size)
		_curseur = (_curseur + stick.normalized() * force * force * VITESSE_CURSEUR * delta).clamp(
				Vector2.ZERO, taille - Vector2.ONE)
		Input.warp_mouse(_curseur)
		var m := InputEventMouseMotion.new()
		m.position = _curseur
		m.global_position = _curseur
		if _clic_tenu:
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
		_inventer(m)
		_dessin.queue_redraw()
	# --- le stick droit déplace la carte (quand aucun écran ne la cache)
	var droit := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if droit.length() > ZONE_MORTE:
		var jeu := get_tree().current_scene as Jeu
		if jeu and jeu.carte_libre():
			jeu.camera.position += droit * VITESSE_CARTE * delta / jeu.camera.zoom.x
			jeu.camera.limiter()
	# --- un doigt immobile assez longtemps : c'est un clic droit
	if not _doigt.is_empty() and not _doigt["glisse"] and not _doigt["long"] \
			and Time.get_ticks_msec() - _doigt["debut"] > APPUI_LONG * 1000:
		_doigt["long"] = true
		_curseur = _doigt["depart"]
		_clic_droit()


# ------------------------------------------------------------------ l'écran tactile

## (Godot sait transformer seul le toucher en souris, mais sans appui long : cette
## conversion est coupée dans project.godot, et faite ici.)
func _toucher(e: InputEventScreenTouch) -> void:
	if e.index != 0:
		return                             # un seul doigt compte
	var ici := _vers_fenetre(e.position)
	if mode_manette:
		mode_manette = false
		_dessin.queue_redraw()
	if e.pressed:
		_doigt = {"depart": ici, "debut": Time.get_ticks_msec(), "glisse": false, "long": false}
		_curseur = ici
		Input.warp_mouse(ici)
		var m := InputEventMouseMotion.new()
		m.position = ici
		m.global_position = ici
		_inventer(m)
		return
	if _doigt.is_empty():
		return
	_curseur = ici
	if _doigt["glisse"]:
		_clic_gauche(false)                # fin du glisser : on lâche
	elif not _doigt["long"]:
		_clic_gauche(true)                 # un toucher bref : un clic
		_clic_gauche(false)
	_doigt = {}


func _glisser_doigt(e: InputEventScreenDrag) -> void:
	if e.index != 0 or _doigt.is_empty() or _doigt["long"]:
		return
	var ici := _vers_fenetre(e.position)
	if not _doigt["glisse"]:
		if ici.distance_to(_doigt["depart"]) < 12:
			return                         # le doigt tremble : ce n'est pas encore un glisser
		_doigt["glisse"] = true
		_curseur = _doigt["depart"]
		_clic_gauche(true)                 # on « appuie » là où le doigt s'est posé
	_curseur = ici
	Input.warp_mouse(ici)
	var m := InputEventMouseMotion.new()
	m.position = ici
	m.global_position = ici
	m.relative = e.relative
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	_inventer(m)


# ------------------------------------------------------------------ événements inventés

func _clic_gauche(presse: bool) -> void:
	_clic_tenu = presse
	_bouton_souris(MOUSE_BUTTON_LEFT, presse)


func _clic_droit() -> void:
	_bouton_souris(MOUSE_BUTTON_RIGHT, true)
	_bouton_souris(MOUSE_BUTTON_RIGHT, false)


func _bouton_souris(bouton: MouseButton, presse: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = bouton
	e.pressed = presse
	e.position = _curseur
	e.global_position = _curseur
	if presse and bouton == MOUSE_BUTTON_LEFT:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	elif presse:
		e.button_mask = MOUSE_BUTTON_MASK_RIGHT
	_inventer(e)


func _touche(code: Key, presse: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = presse
	_inventer(e)


func _inventer(e: InputEvent) -> void:
	e.device = APPAREIL_INVENTE
	Input.parse_input_event(e)


# ------------------------------------------------------------------ positions

## La souris, en pixels de la fenêtre.
func _souris_fenetre() -> Vector2:
	return Vector2(DisplayServer.mouse_get_position() - get_window().position)


## Une position de l'image (après mise à l'échelle) → en pixels de la fenêtre.
func _vers_fenetre(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _dessiner_curseur() -> void:
	if not mode_manette:
		return
	# La flèche est dessinée dans l'image (mise à l'échelle) : on y ramène le curseur.
	var p := get_viewport().get_final_transform().affine_inverse() * _curseur
	var fleche := PackedVector2Array([p, p + Vector2(0, 22), p + Vector2(6, 17), p + Vector2(10, 26),
			p + Vector2(14, 24), p + Vector2(10, 15), p + Vector2(17, 15)])
	_dessin.draw_colored_polygon(fleche, Color.WHITE)
	fleche.append(p)
	_dessin.draw_polyline(fleche, Color.BLACK, 2.0)


# ------------------------------------------------------------------ pour les aides

## Les aides (conseils, objectifs, « Que faire ? ») parlent des touches du clavier. À la
## manette, on les remplace par les boutons : « B : fonder » devient « X : fonder ».
## [motif (expression régulière), remplacement]
const TRADUCTIONS := [
	["les flèches du clavier", "la croix directionnelle"],
	["Flèches ou glisser", "Croix ou glisser"],
	["\\btouche B\\b", "bouton X"], ["\\bsur B\\b", "sur X"], ["\\bB : ", "X : "],
	["\\btouche P\\b", "bouton L3"], ["\\bP ou L : ", "L3 : "], ["\\bP : ", "L3 : "],
	["\\btouche R\\b", "bouton R3"], ["\\bR : ", "R3 : "], ["\\(R : ", "(R3 : "],
	["\\bF : se fortifier", "L2 → Fortifier"], ["appuie sur F\\b", "fais L2 et choisis « Fortifier »"],
	["\\(F\\)", "(L2 → Fortifier)"], ["\\bEntrée", "Start"],
	["\\bEspace\\b", "Y"], ["\\bW : plus tard", "(menu Ordres) plus tard"],
	["\\bClic droit\\b", "L2"], ["\\bclic droit\\b", "L2"], ["\\(Échap\\)", "(bouton B)"],
	["\\bH : ", "Select : "],
]
var _expressions := []


func traduire(texte: String) -> String:
	if not mode_manette:
		return texte
	if _expressions.is_empty():
		for t in TRADUCTIONS:
			var r := RegEx.new()
			r.compile(t[0])
			_expressions.append([r, t[1]])
	for e in _expressions:
		texte = (e[0] as RegEx).sub(texte, e[1], true)
	return texte


## Le nom à montrer pour une touche du jeu : le bouton de la manette si on joue à la
## manette (« B » devient « X », « Entrée » devient « Start »…), la touche sinon.
func touche(clavier: String) -> String:
	if not mode_manette:
		return clavier
	return {"B": "X", "Entrée": "Start", "Espace": "Y", "P": "L3", "R": "R3", "H": "Select",
			"P ou L": "L3", "Échap": "B"}.get(clavier, clavier)
