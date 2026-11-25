## La MINI-CARTE, en haut du panneau latéral : tout le continent en petit.
##
##   - chaque case devient un carré de 3 × 3 pixels (2 × 2 sur une grande carte), de la
##     couleur moyenne de sa tuile ; les cases inexplorées restent noires ;
##   - par-dessus : nos colonies et celles des rivaux, les villages, nos unités, et le
##     rectangle blanc de la partie visible à l'écran ;
##   - un clic (ou un glisser) déplace la vue à cet endroit.
class_name MiniCarte
extends Control

## Place disponible dans le panneau, en pixels d'écran.
const PLACE := Vector2i(240, 180)

var jeu: Jeu
var echelle := 3
## Couleur moyenne de chaque case (calculée une fois à partir de la grande carte dessinée).
var _couleurs: Image
## L'image affichée : _couleurs, avec le noir des cases inconnues.
var _image: Image
var _texture: ImageTexture
var _derniere_vue := Rect2()


func preparer(le_jeu: Jeu) -> void:
	jeu = le_jeu
	var carte := jeu.carte
	echelle = maxi(1, mini(PLACE.x / carte.largeur, PLACE.y / carte.hauteur))
	custom_minimum_size = Vector2(carte.largeur, carte.hauteur) * echelle
	# La couleur moyenne d'une tuile de 32 × 32 : on réduit la grande image à une case = un pixel.
	# INTERPOLATE_TRILINEAR fait la moyenne de tous les pixels (via des réductions successives).
	_couleurs = jeu.image_carte.duplicate()
	_couleurs.resize(carte.largeur, carte.hauteur, Image.INTERPOLATE_TRILINEAR)
	_image = Image.create(carte.largeur, carte.hauteur, false, Image.FORMAT_RGBA8)
	actualiser()


## Recalcule l'image (après un déplacement : de nouvelles cases ont pu être découvertes).
func actualiser() -> void:
	if jeu == null:
		return
	var carte := jeu.carte
	for y in carte.hauteur:
		for x in carte.largeur:
			var c := Vector2i(x, y)
			_image.set_pixelv(c, _couleurs.get_pixelv(c) if jeu.brouillard.est_explore(c) else Color.BLACK)
	if _texture == null:
		_texture = ImageTexture.create_from_image(_image)
	else:
		_texture.update(_image)
	queue_redraw()


## Une case de la carte → sa position sur la mini-carte (coin haut-gauche du petit carré).
func _vers_mini(case: Vector2i) -> Vector2:
	return Vector2(case * echelle)


func _process(_delta: float) -> void:
	# On ne redessine que si la vue a changé (déplacement de la caméra, zoom).
	var vue := _vue_camera()
	if vue != _derniere_vue:
		_derniere_vue = vue
		queue_redraw()


## La partie de la carte visible à l'écran, en cases (avec des décimales).
func _vue_camera() -> Rect2:
	if jeu == null:
		return Rect2()
	var taille: Vector2 = jeu.camera.taille_vue() / RenduCarte.TAILLE
	return Rect2(jeu.camera.position / RenduCarte.TAILLE - taille / 2.0, taille)


func _draw() -> void:
	if _texture == null:
		return
	var carte := jeu.carte
	draw_texture_rect(_texture, Rect2(Vector2.ZERO, Vector2(carte.largeur, carte.hauteur) * echelle), false)
	var point := Vector2(echelle, echelle)
	# Les villages et les colonies rivales qu'on connaît.
	for v in jeu.amerindiens.villages:
		if jeu.brouillard.est_explore(v.case):
			draw_rect(Rect2(_vers_mini(v.case), point), Regles.TRIBUS[v.tribu]["couleur"])
	for c in jeu.colonies_rivales:
		if jeu.brouillard.est_explore(c.case):
			_carre_cerne(c.case, c.couleur_nation)
	# Nos colonies (un carré cerné de noir) et nos unités (un point blanc).
	for c in jeu.colonies:
		_carre_cerne(c.case, c.couleur_nation)
	for u in jeu.unites:
		if u.visible:
			draw_rect(Rect2(_vers_mini(u.case), point), Color.WHITE if u != jeu.unite_active else Color(1, 0.85, 0.2))
	# Le rectangle de la vue (draw_rect avec filled = false : seulement le contour).
	var vue := _vue_camera()
	var rect := Rect2(vue.position * echelle, vue.size * echelle).intersection(
			Rect2(Vector2.ZERO, Vector2(carte.largeur, carte.hauteur) * echelle))
	draw_rect(rect.grow(-0.5), Color.WHITE, false, 1.0)


func _carre_cerne(case: Vector2i, couleur: Color) -> void:
	var r := Rect2(_vers_mini(case) - Vector2.ONE, Vector2(echelle + 2, echelle + 2))
	draw_rect(r, Color.BLACK)
	draw_rect(r.grow(-1), couleur)


## Clic ou glisser avec le bouton gauche : la caméra va à cet endroit.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_aller_a(event.position)
	elif event is InputEventMouseMotion:
		# button_mask : les boutons enfoncés pendant le mouvement (un bit par bouton).
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_aller_a(event.position)


func _aller_a(point_mini: Vector2) -> void:
	jeu.camera.position = point_mini / echelle * RenduCarte.TAILLE
	jeu.camera.limiter()
	accept_event()
