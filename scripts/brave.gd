## Un BRAVE : un guerrier amérindien qui se promène autour de son village.
##
## En temps de paix, il anime la carte et apporte parfois des cadeaux aux colonies voisines.
## Quand sa tribu est hostile, c'est un GUERRIER (« hostile ») : peint de rouge, il marche
## sur nos colonies pour les piller, et nos soldats peuvent l'attaquer.
## Ses déplacements et ses combats sont décidés par Amerindiens._tour_des_braves().
class_name Brave
extends Node2D

const TAILLE := 32

static var _planche: Texture2D

var case: Vector2i
## Son village d'origine (il ne s'en éloigne pas de plus de 5 cases).
var village: Village
## Sur le sentier de la guerre ?
var hostile := false:
	set(valeur):
		hostile = valeur
		queue_redraw()


func _init(village_brave: Village, case_depart: Vector2i) -> void:
	village = village_brave
	aller_en(case_depart)
	if _planche == null:
		_planche = load("res://assets/tuiles/villages.png")


func aller_en(nouvelle_case: Vector2i) -> void:
	case = nouvelle_case
	position = Vector2(case * TAILLE)


func _draw() -> void:
	# Colonne 3 de villages.png : le guerrier ; ligne 1 : plume, bandeau, pagne à teinter.
	var ici := Rect2(0, 0, TAILLE, TAILLE)
	draw_texture_rect_region(_planche, ici, Rect2(3 * TAILLE, 0, TAILLE, TAILLE))
	draw_texture_rect_region(_planche, ici, Rect2(3 * TAILLE, TAILLE, TAILLE, TAILLE),
			Regles.TRIBUS[village.tribu]["couleur"])
	if hostile:
		# Un fanion rouge en haut à gauche : sur le sentier de la guerre.
		draw_rect(Rect2(0, 0, 7, 9), Color(0.06, 0.05, 0.04))
		draw_rect(Rect2(1, 1, 5, 7), Color(0.85, 0.12, 0.08))
