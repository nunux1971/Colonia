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
extends Camera2D

const NIVEAUX_ZOOM := [1, 2, 3, 4]

## Quand l'unité active s'approche du bord de l'écran à moins de cette fraction
## de la vue, la caméra se recentre sur elle.
## « @export » fait apparaître la variable dans l'inspecteur de l'éditeur :
## tu peux la régler sans toucher au code.
@export_range(0.0, 0.45) var marge_suivi := 0.2

## Taille de la carte en pixels (donnée par jeu.gd une fois la carte dessinée).
var taille_carte := Vector2.ZERO

var _niveau := 1          # indice dans NIVEAUX_ZOOM (on démarre en ×2)
var _glisse := false      # vrai pendant qu'on fait glisser la carte à la souris


func _ready() -> void:
	zoom = Vector2.ONE * NIVEAUX_ZOOM[_niveau]


## _unhandled_input reçoit les événements (souris, clavier) qui n'ont pas été
## utilisés par l'interface (boutons, panneaux…). Ainsi, la molette sur un panneau
## ne zoomera pas la carte.
func _unhandled_input(event: InputEvent) -> void:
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
	var vue := get_viewport_rect().size / zoom.x
	var zone := Rect2(position - vue / 2.0, vue).grow(-vue.x * marge_suivi)
	if not zone.has_point(point):
		position = point
		limiter()


## Change de niveau de zoom en gardant fixe le point de la carte situé sous la souris.
func changer_zoom(sens: int, pos_ecran: Vector2) -> void:
	var nouveau := clampi(_niveau + sens, 0, NIVEAUX_ZOOM.size() - 1)
	if nouveau == _niveau:
		return
	# La caméra est au CENTRE de l'écran : un point de l'écran correspond au point
	# de la carte  position + (point - centre de l'écran) / zoom.
	var centre := get_viewport_rect().size / 2.0
	var point_carte := position + (pos_ecran - centre) / zoom.x
	_niveau = nouveau
	zoom = Vector2.ONE * NIVEAUX_ZOOM[_niveau]
	# On replace la caméra pour que ce même point de la carte reste sous la souris.
	position = point_carte - (pos_ecran - centre) / zoom.x
	limiter()


## Empêche de sortir de la carte (si la carte est plus petite que l'écran, on la centre).
func limiter() -> void:
	if taille_carte == Vector2.ZERO:
		return
	var demi_vue := get_viewport_rect().size / 2.0 / zoom.x
	var p := position   # on travaille sur une copie, puis on la réaffecte d'un coup
	for axe in 2:   # 0 = x, 1 = y  (un Vector2 s'indexe comme un petit tableau)
		if taille_carte[axe] <= demi_vue[axe] * 2.0:
			p[axe] = taille_carte[axe] / 2.0
		else:
			p[axe] = clampf(p[axe], demi_vue[axe], taille_carte[axe] - demi_vue[axe])
	# Position arrondie au pixel près : rien n'est dessiné « entre deux pixels ».
	position = p.round()
