## La CAMÉRA : déplacement et zoom sur la carte.
##
## Commandes :
##   - molette de la souris : zoom ×1, ×2, ×3, ×4 (centré sur le pointeur) ;
##   - clic droit ou clic molette maintenu : faire glisser la carte.
## (Les flèches servent maintenant à déplacer les unités : voir jeu.gd.)
##
## Le zoom n'utilise que des nombres ENTIERS : un pixel de tuile devient exactement
## 1, 2, 3 ou 4 pixels d'écran. Avec un zoom de 1,5 certains pixels seraient doublés
## et d'autres non : c'est ce qui rendait l'ancienne version floue et irrégulière.
class_name CameraCarte
extends Camera2D

const NIVEAUX_ZOOM := [1, 2, 3, 4]

## Quand l'unité active s'approche du bord de l'écran à moins de cette fraction
## de la vue, la caméra se recentre sur elle.
## « @export » fait apparaître la variable dans l'inspecteur de l'éditeur :
## tu peux la régler sans toucher au code.
@export_range(0.0, 0.45) var marge_suivi := 0.2

## Taille de la carte en pixels (donnée par jeu.gd une fois la carte dessinée).
var taille_carte := Vector2.ZERO
## Largeur (en pixels d'écran) cachée à droite par le panneau latéral. La carte visible
## s'arrête là : tous les calculs de la caméra en tiennent compte.
var marge_droite := 0.0:
	set(valeur):
		marge_droite = valeur
		_ajuster_decalage()

var _niveau := 1          # indice dans NIVEAUX_ZOOM (on démarre en ×2)
var _glisse := false      # vrai pendant qu'on fait glisser la carte à la souris
var _glissement: Tween    # le glissement en douceur vers une unité (voir suivre)


func _ready() -> void:
	zoom = Vector2.ONE * NIVEAUX_ZOOM[_niveau]
	_ajuster_decalage()


## Taille de la partie VISIBLE de la carte (sans le panneau), en pixels de carte.
func taille_vue() -> Vector2:
	return (get_viewport_rect().size - Vector2(marge_droite, 0)) / zoom.x


## Une Camera2D vise le centre de l'écran. Avec le panneau à droite, on veut que « position »
## soit le centre de la partie visible : « offset » décale tout de la moitié du panneau.
## (marge_droite est choisie pour que ce décalage tombe sur un pixel entier à tous les zooms.)
func _ajuster_decalage() -> void:
	offset = Vector2(marge_droite / 2.0 / zoom.x, 0).round()


## Le centre de la partie visible, en pixels d'écran.
func _centre_vue() -> Vector2:
	return Vector2((get_viewport_rect().size.x - marge_droite) / 2.0, get_viewport_rect().size.y / 2.0)


## _unhandled_input reçoit les événements (souris, clavier) qui n'ont pas été
## utilisés par l'interface (boutons, panneaux…). Ainsi, la molette sur un panneau
## ne zoomera pas la carte.
func _unhandled_input(event: InputEvent) -> void:
	# Le joueur reprend la main (glisser, molette) : on arrête un glissement en cours.
	if event is InputEventMouseButton and _glissement:
		_glissement.kill()
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			changer_zoom(+1, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			changer_zoom(-1, event.position)
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_glisse = event.pressed
	elif event is InputEventMouseMotion and _glisse:
		# event.relative : de combien de pixels d'écran la souris a bougé.
		# On divise par le zoom pour convertir en pixels de carte.
		position -= event.relative / zoom.x
		limiter()


## Recentre la caméra sur un point de la carte s'il sort de la zone centrale de l'écran.
func suivre(point: Vector2) -> void:
	var vue := taille_vue()
	var zone := Rect2(position - vue / 2.0, vue).grow(-minf(vue.x, vue.y) * marge_suivi)
	if not zone.has_point(point):
		# On calcule où la caméra doit finir (limitée aux bords de la carte), puis on y
		# GLISSE en un quart de seconde au lieu d'y sauter.
		var depart := position
		position = point
		limiter()
		var arrivee := position
		position = depart
		if _glissement:
			_glissement.kill()
		_glissement = create_tween()
		_glissement.tween_property(self, "position", arrivee, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Change de niveau de zoom en gardant fixe le point de la carte situé sous la souris.
func changer_zoom(sens: int, pos_ecran: Vector2) -> void:
	var nouveau := clampi(_niveau + sens, 0, NIVEAUX_ZOOM.size() - 1)
	if nouveau == _niveau:
		return
	# « position » est au centre de la partie visible : un point de l'écran correspond au
	# point de la carte  position + (point - centre de la vue) / zoom.
	var centre := _centre_vue()
	var point_carte := position + (pos_ecran - centre) / zoom.x
	_niveau = nouveau
	zoom = Vector2.ONE * NIVEAUX_ZOOM[_niveau]
	_ajuster_decalage()
	# On replace la caméra pour que ce même point de la carte reste sous la souris.
	position = point_carte - (pos_ecran - centre) / zoom.x
	limiter()


## Empêche de sortir de la carte (si la carte est plus petite que l'écran, on la centre).
func limiter() -> void:
	if taille_carte == Vector2.ZERO:
		return
	var demi_vue := taille_vue() / 2.0
	var p := position   # on travaille sur une copie, puis on la réaffecte d'un coup
	for axe in 2:   # 0 = x, 1 = y  (un Vector2 s'indexe comme un petit tableau)
		if taille_carte[axe] <= demi_vue[axe] * 2.0:
			p[axe] = taille_carte[axe] / 2.0
		else:
			p[axe] = clampf(p[axe], demi_vue[axe], taille_carte[axe] - demi_vue[axe])
	# Position arrondie au pixel près : rien n'est dessiné « entre deux pixels ».
	position = p.round()
