## Les SCINTILLEMENTS de la mer : de petits reflets qui s'allument et s'éteignent sur l'eau,
## pour que la carte vive un peu (comme les vagues animées des jeux de l'époque).
##
## Le dessin de la carte est une grande image fixe : on ne la modifie pas. Ce nœud est posé
## juste au-dessus, et redessine une dizaine de fois par seconde quelques points clairs,
## seulement sur la partie visible de la carte et seulement sur les cases explorées.
class_name Scintillements
extends Node2D

const TAILLE := RenduCarte.TAILLE
## Combien de reflets par case d'eau (en moyenne) et leur rythme.
const PAR_CASE := 2
const PERIODE := 2.6          # secondes pour un cycle complet d'un reflet

var carte: DonneesCarte
var brouillard: Brouillard
var camera: Camera2D
var _depuis := 0.0


func _process(delta: float) -> void:
	# On ne redessine que 10 fois par seconde : assez pour l'œil, et peu coûteux.
	_depuis += delta
	if _depuis >= 0.1:
		_depuis = 0.0
		queue_redraw()


func _draw() -> void:
	if carte == null or camera == null:
		return
	# La partie de la carte à l'écran, en cases (un peu plus large par sécurité).
	var vue: Vector2 = get_viewport_rect().size / camera.zoom
	var coin := (camera.get_screen_center_position() - vue / 2.0) / TAILLE
	var debut := Vector2i(coin.floor()) - Vector2i.ONE
	var fin := Vector2i((coin + vue / TAILLE).ceil()) + Vector2i.ONE
	var t := Time.get_ticks_msec() / 1000.0
	for y in range(maxi(0, debut.y), mini(carte.hauteur, fin.y)):
		for x in range(maxi(0, debut.x), mini(carte.largeur, fin.x)):
			if not carte.est_eau(x, y) or not brouillard.est_explore(Vector2i(x, y)):
				continue
			for k in PAR_CASE:
				# Chaque reflet a sa place et son moment, tirés de ses coordonnées (toujours
				# les mêmes : RenduCarte.h32 est un « hasard » reproductible).
				var h := RenduCarte.h32([x, y, 40 + k])
				var phase := fmod(t / PERIODE + float(h % 1000) / 1000.0, 1.0)
				if phase > 0.18:
					continue                      # éteint la plupart du temps
				var p := Vector2(x * TAILLE + 4 + (h >> 10) % 24, y * TAILLE + 4 + (h >> 16) % 24)
				# Il naît petit, grandit (un petit trait), puis s'éteint.
				var force := 1.0 - absf(phase - 0.09) / 0.09
				var couleur := Color(0.92, 0.97, 1.0, 0.35 + 0.5 * force)
				draw_rect(Rect2(p, Vector2(1, 1)), couleur)
				if force > 0.5:
					draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), Color(couleur, couleur.a * 0.6))
