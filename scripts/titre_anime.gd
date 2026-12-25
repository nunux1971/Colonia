## L'ANIMATION de l'écran titre (0.28.0), posée sur l'illustration du galion au couchant
## (titre.png, 800 × 500, agrandie pour couvrir la fenêtre) : des étoiles qui
## scintillent, des nuages qui passent, des mouettes, le soleil qui palpite et ses
## reflets qui étincellent sur la mer, des vaguelettes, et un léger assombrissement des
## bords (le menu se lit mieux). Tout est dessiné en GROS PIXELS, sur la grille de
## l'illustration, pour rester dans son style.
class_name TitreAnime
extends Control

const IMAGE := Vector2(800, 500)
const SOLEIL := Vector2(450, 292)
const HORIZON := 300

var _t := 0.0
var _etoiles: Array = []          # [position, phase, vitesse]
var _nuages: Array = []           # [x, y, vitesse, forme (liste de [dx, dy, largeur])]
var _mouettes: Array = []         # [départ, durée, hauteur, amplitude, décalage]
var _reflets: Array = []          # [position, longueur, phase, vitesse]
var _vagues: Array = []           # [x, y, longueur, vitesse]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var r := RandomNumberGenerator.new()
	r.seed = 1492
	for i in 46:
		_etoiles.append([Vector2(r.randi_range(0, 799), r.randi_range(2, 78)), r.randf() * TAU, r.randf_range(0.8, 2.4)])
	for i in 5:
		var forme: Array = []
		var largeur := r.randi_range(50, 110)
		for rang in r.randi_range(2, 4):
			var w := largeur - rang * r.randi_range(10, 22)
			forme.append([r.randi_range(0, largeur - w) if w < largeur else 0, rang * 3, maxi(16, w)])
		_nuages.append([r.randf_range(0, 900), r.randf_range(96, 215), r.randf_range(2.0, 5.5), forme])
	for i in 3:
		_mouettes.append([r.randf() * 50.0, r.randf_range(38.0, 60.0), r.randf_range(70, 170), r.randf_range(6, 16), r.randf() * TAU])
	for i in 70:
		var y := r.randi_range(HORIZON + 3, 498)
		var demi := 8 + (y - HORIZON) * 0.55
		_reflets.append([Vector2(SOLEIL.x + r.randf_range(-demi, demi), y), r.randi_range(2, 8), r.randf() * TAU, r.randf_range(1.5, 4.0)])
	for i in 14:
		_vagues.append([r.randf_range(0, 800), r.randi_range(HORIZON + 30, 495), r.randi_range(6, 18), r.randf_range(3.0, 9.0)])


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## L'illustration est agrandie pour COUVRIR la fenêtre (comme le TextureRect du fond) :
## échelle et décalage, pour dessiner au même endroit qu'elle.
func _echelle() -> float:
	return maxf(size.x / IMAGE.x, size.y / IMAGE.y)


func _origine() -> Vector2:
	return (size - IMAGE * _echelle()) / 2.0


## Un « pixel » de l'illustration (ou une barre de w × h pixels) en (x, y).
func _pixel(x: float, y: float, couleur: Color, w := 1.0, h := 1.0) -> void:
	var e := _echelle()
	draw_rect(Rect2(_origine() + Vector2(floorf(x), floorf(y)) * e, Vector2(w, h) * e), couleur)


func _draw() -> void:
	var e := _echelle()
	var o := _origine()
	# Les étoiles, tout en haut du ciel.
	for s in _etoiles:
		var a := clampf(0.25 + 0.75 * pow(0.5 + 0.5 * sin(_t * s[2] + s[1]), 3.0), 0.0, 1.0)
		_pixel(s[0].x, s[0].y, Color(1, 0.96, 0.85, a))
	# Le soleil palpite doucement (un halo rond, très léger).
	var halo := 0.10 + 0.05 * sin(_t * 0.9)
	for k in 4:
		draw_circle(o + SOLEIL * e, (26 + k * 14) * e, Color(1, 0.75, 0.4, halo / (k + 1)))
	# Les nuages, qui glissent vers la gauche.
	for n in _nuages:
		var x: float = fmod(n[0] - _t * n[2], 1000.0)
		if x < -200:
			x += 1000.0
		for barre in n[3]:
			var dy: int = barre[1]
			var haut := Color(0.95, 0.66, 0.66, 0.55) if dy == 0 else Color(0.62, 0.42, 0.62, 0.5)
			_pixel(x + barre[0], n[1] + dy, haut, barre[2], 2)
			_pixel(x + barre[0] + 4, n[1] + dy + 2, Color(0.42, 0.28, 0.48, 0.45), barre[2] - 8, 1)
	# Les mouettes, ailes en haut, ailes en bas.
	for m in _mouettes:
		var p: float = fmod(_t + m[0], m[1]) / m[1]
		var x := -30.0 + p * 860.0
		var y: float = m[2] + sin(p * TAU * 2.0 + m[4]) * m[3]
		var haut := int(_t * 4.0 + m[4]) % 2 == 0
		var c := Color(0.16, 0.11, 0.18, 0.9)
		for d in [[-3, -2 if haut else 0], [-2, -1], [-1, 0], [0, 0], [1, 0], [2, -1], [3, -2 if haut else 0]]:
			_pixel(x + d[0], y + d[1], c)
	# Les reflets du soleil qui étincellent sur la mer.
	for r in _reflets:
		var a := pow(maxf(0.0, sin(_t * r[3] + r[2])), 6.0)
		if a > 0.05:
			_pixel(r[0].x, r[0].y, Color(1, 0.94, 0.72, a), r[1], 1)
	# Des vaguelettes claires qui passent lentement.
	for v in _vagues:
		var x: float = fmod(v[0] - _t * v[3], 840.0)
		if x < -20:
			x += 840.0
		_pixel(x, v[1], Color(0.62, 0.66, 0.92, 0.35 + 0.2 * sin(_t + v[0])), v[2], 1)
	# Les bords assombris (le menu, à droite, se lit mieux sur la mer).
	_degrade(Rect2(0, 0, size.x * 0.18, size.y), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), true)
	_degrade(Rect2(size.x * 0.62, 0, size.x * 0.38, size.y), Color(0, 0, 0, 0), Color(0.02, 0.01, 0.05, 0.42), true)
	_degrade(Rect2(0, size.y * 0.8, size.x, size.y * 0.2), Color(0, 0, 0, 0), Color(0, 0, 0, 0.4), false)


## Un rectangle en dégradé (horizontal ou vertical), de « de » vers « a ».
func _degrade(r: Rect2, de: Color, a: Color, horizontal: bool) -> void:
	var points := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])
	var couleurs := PackedColorArray([de, a, a, de]) if horizontal else PackedColorArray([de, de, a, a])
	draw_polygon(points, couleurs)
