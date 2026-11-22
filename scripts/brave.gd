## Un BRAVE : un guerrier amérindien qui se promène autour de son village.
##
## Il ne se bat pas (pas encore) : il anime la carte et apporte parfois des cadeaux aux
## colonies voisines quand sa tribu est amicale. Ses déplacements sont décidés par
## Amerindiens._tour_des_braves().
class_name Brave
extends Node2D

const TAILLE := 32

static var _planche: Texture2D

var case: Vector2i
## Son village d'origine (il ne s'en éloigne pas de plus de 5 cases).
var village: Village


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
