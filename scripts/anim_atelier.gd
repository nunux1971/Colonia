## L'ANIMATION d'un bâtiment de la ville (écran de colonie), posée par-dessus son dessin :
## des volutes de fumée qui montent des cheminées, et des roues à aubes qui tournent.
##
## Le dessin du bâtiment est fixe (batiments.png) ; ce nœud ne dessine que ce qui bouge.
## Les positions sont données dans le repère du petit dessin (96 × 48 pixels) ; à l'écran,
## le dessin est agrandi ×2 et décalé de DECALAGE (voir EcranColonie._batiment).
##
## Comme pour les passants, aucun état n'est gardé : tout se calcule à partir de l'heure,
## et l'animation continue sans à-coup quand l'écran se reconstruit.
class_name AnimAtelier
extends Control

const DECALAGE := Vector2(4, 0)

## Ce qui s'anime, pour chaque métier et chaque niveau (1 à 3) :
## "f" : les cheminées (le haut, d'où sort la fumée) ; "r" : les roues (centre et rayon).
const ANIMATIONS := {
	"forge": {1: {"f": [Vector2(17, 7)]}, 2: {"f": [Vector2(45, 5)]}, 3: {"f": [Vector2(14, 1), Vector2(50, 1)]}},
	"distil": {2: {"f": [Vector2(28, 5)]}, 3: {"f": [Vector2(52, 0)]}},
	"pellet": {3: {"f": [Vector2(52, 7)]}},
	"charp": {2: {"r": [Vector3(54, 32, 10)]}, 3: {"r": [Vector3(54, 30, 13)]}},
	"tisser": {3: {"r": [Vector3(60, 32, 11)]}},
}

var fumees: Array = []
var roues: Array = []
var _depuis := 0.0


## Prépare l'animation d'un bâtiment ; renvoie null s'il n'a rien qui bouge.
static func pour(cle: String, niveau: int) -> AnimAtelier:
	var par_niveau: Dictionary = ANIMATIONS.get(cle, {})
	if not par_niveau.has(niveau):
		return null
	var a := AnimAtelier.new()
	a.fumees = par_niveau[niveau].get("f", [])
	a.roues = par_niveau[niveau].get("r", [])
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func _process(delta: float) -> void:
	_depuis += delta
	if _depuis >= 0.08:          # environ 12 images par seconde, comme un vieux jeu
		_depuis = 0.0
		queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# La fumée : 5 volutes par cheminée, chacune à une étape différente de sa montée.
	# « phase » va de 0 (elle sort) à 1 (elle s'est dissipée) : la volute monte, grossit,
	# dérive avec le vent et pâlit.
	for i in fumees.size():
		var bouche: Vector2 = DECALAGE + (fumees[i] as Vector2) * 2.0
		for k in 5:
			var phase := fposmod(t * 0.35 + k / 5.0 + i * 0.13, 1.0)
			var ou := bouche + Vector2(sin(phase * 5.0 + k) * 4.0 + phase * 10.0, -phase * 46.0)
			var rayon := 3.0 + phase * 7.0
			var gris := 0.78 + phase * 0.15
			draw_circle(ou, rayon, Color(gris, gris, gris * 0.98, (1.0 - phase) * 0.55))
	# Les roues : 8 aubes qui tournent sur le bord (le dessin fixe donne la roue).
	for roue in roues:
		var v: Vector3 = roue
		var centre := DECALAGE + Vector2(v.x, v.y) * 2.0
		var rayon := v.z * 2.0
		for k in 8:
			var angle := t * 1.4 + k * TAU / 8.0
			var p := centre + Vector2(cos(angle), sin(angle)) * rayon
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color8(184, 140, 96))
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 2)), Color8(214, 176, 120))
		# Des gouttes qui tombent de la roue, côté rivière.
		for k in 3:
			var chute := fposmod(t * 1.8 + k / 3.0, 1.0)
			var g := centre + Vector2(rayon * 0.7 + k * 3.0, rayon * 0.2 + chute * rayon * 0.8)
			draw_rect(Rect2(g, Vector2(2, 2)), Color(0.75, 0.86, 0.96, 1.0 - chute))
