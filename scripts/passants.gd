## Les PASSANTS de l'écran de colonie : de petits personnages qui vont et viennent dans
## les rues de terre de la ville (dessinées dans sol_ville_libre.png). Plus la colonie est
## peuplée, plus il y a de monde dans les rues (jusqu'à 8).
##
## Ce nœud ne garde AUCUN état : la place de chacun est calculée à partir de l'heure
## (Time.get_ticks_msec). Ainsi, quand l'écran de colonie se reconstruit (à chaque
## action du joueur), les passants continuent leur chemin sans sauter.
class_name Passants
extends Control

## La rue de chaque rangée : sa ligne (en pixels, dans le repère du sol de la ville).
const RUES := [150, 315, 480]   # les rues de sol_ville_libre.png (generer_ville.py)
## Habits des passants : chemise, culotte, chapeau.
const HABITS := [
	[Color8(170, 60, 50), Color8(70, 50, 36), Color8(40, 30, 24)],
	[Color8(60, 90, 150), Color8(90, 70, 50), Color8(30, 30, 34)],
	[Color8(220, 210, 180), Color8(60, 50, 40), Color8(110, 80, 40)],
	[Color8(90, 120, 70), Color8(80, 60, 40), Color8(50, 36, 26)],
	[Color8(150, 110, 160), Color8(70, 60, 60), Color8(36, 30, 30)],
]
const PEAU := Color8(226, 182, 140)

var nombre := 3


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # on clique « à travers »


## Redessiné 10 fois par seconde.
var _depuis := 0.0


func _process(delta: float) -> void:
	_depuis += delta
	if _depuis >= 0.1:
		_depuis = 0.0
		queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var largeur := size.x + 40.0
	for i in nombre:
		# Chacun a sa rue, son sens, sa vitesse et son point de départ (tirés de son numéro).
		var sens := 1.0 if i % 2 == 0 else -1.0
		var vitesse := 18.0 + float((i * 7) % 5) * 4.0          # pixels par seconde
		var x := fposmod(i * 211.0 + sens * vitesse * t, largeur) - 20.0
		var y: float = RUES[i % RUES.size()] + float((i * 5) % 3) * 6.0 - 3.0
		var pas := int(t * 5.0 + i) % 2                         # deux images de marche
		_personnage(Vector2(roundf(x / 2.0) * 2.0, y), HABITS[i % HABITS.size()], pas, sens)


## Un personnage de 6 × 20 pixels (pixels de 2 × 2), les pieds en « pied ».
func _personnage(pied: Vector2, habit: Array, pas: int, sens: float) -> void:
	var x := pied.x
	var y := pied.y
	draw_rect(Rect2(x - 5, y - 1, 10, 3), Color(0, 0, 0, 0.22))   # l'ombre
	# Les jambes : écartées sur une image, serrées sur l'autre.
	var ecart := 2.0 if pas == 0 else 0.0
	draw_rect(Rect2(x - 2 - ecart, y - 6, 2, 6), habit[1])
	draw_rect(Rect2(x + ecart, y - 6, 2, 6), habit[1])
	draw_rect(Rect2(x - 3, y - 14, 6, 8), habit[0])                # le corps
	draw_rect(Rect2(x - 3, y - 14, 6, 2), habit[0].lightened(0.2))
	# Le bras qui balance devant, du côté où il marche.
	draw_rect(Rect2(x + (2.0 if sens > 0 else -4.0), y - 13 + pas, 2, 5), habit[0].darkened(0.25))
	draw_rect(Rect2(x - 2, y - 18, 4, 4), PEAU)                    # la tête
	draw_rect(Rect2(x - 4, y - 20, 8, 2), habit[2])                # le chapeau
	draw_rect(Rect2(x - 2, y - 22, 4, 2), habit[2])
