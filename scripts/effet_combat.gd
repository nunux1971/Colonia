## Une petite ANIMATION DE COMBAT sur la carte : un éclair de poudre, des étincelles et
## un nuage de fumée qui monte, sur la case attaquée (avec le bruit des mousquets, ou du
## canon pour l'artillerie et les navires). Elle dure 0,7 seconde puis disparaît.
##
## Utilisation :  EffetCombat.jouer(jeu, case, true)   (true = canon, false = mousquets)
## Tout est dessiné dans _draw() à partir du temps écoulé : pas d'image à charger.
class_name EffetCombat
extends Node2D

const DUREE := 0.7

var _temps := 0.0
var _canon := false
## Les étincelles : une direction (angle) et une vitesse chacune, tirées au hasard.
var _etincelles: Array[Vector2] = []


static func jouer(jeu: Jeu, case: Vector2i, canon := false) -> void:
	# Un combat dans une région inexplorée reste caché (pas d'éclair à travers le brouillard).
	if jeu.brouillard and not jeu.brouillard.est_explore(case):
		return
	var e := EffetCombat.new()
	e._canon = canon
	e.position = Vector2(case * RenduCarte.TAILLE) + Vector2.ONE * RenduCarte.TAILLE / 2.0
	e.z_index = 20                      # au-dessus des unités
	for i in 10:
		e._etincelles.append(Vector2(randf() * TAU, randf_range(18.0, 36.0)))
	jeu.add_child(e)
	Sons.jouer("canon" if canon else "mousquets")


func _process(delta: float) -> void:
	_temps += delta
	if _temps >= DUREE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _temps / DUREE              # de 0 à 1
	var taille := 1.4 if _canon else 1.0
	# 1. L'éclair : un disque blanc-jaune qui grossit très vite et s'éteint.
	if t < 0.3:
		var k := t / 0.3
		draw_circle(Vector2.ZERO, (6.0 + 14.0 * k) * taille, Color(1, 0.9, 0.5, 1.0 - k))
		draw_circle(Vector2.ZERO, (3.0 + 6.0 * k) * taille, Color(1, 1, 0.9, 1.0 - k))
	# 2. Les étincelles, projetées en tous sens.
	if t < 0.5:
		for s in _etincelles:
			var p := Vector2.from_angle(s.x) * s.y * taille * (t / 0.5)
			draw_rect(Rect2(p - Vector2.ONE, Vector2(2, 2)), Color(1, 0.75, 0.25, 1.0 - t * 2.0))
	# 3. La fumée : trois bouffées grises qui montent et pâlissent.
	for i in 3:
		var debut := 0.1 + i * 0.08
		if t > debut:
			var k := (t - debut) / (1.0 - debut)
			var centre := Vector2((i - 1) * 6.0, -k * 16.0)
			draw_circle(centre, (5.0 + 7.0 * k) * taille, Color(0.75, 0.75, 0.72, 0.6 * (1.0 - k)))
