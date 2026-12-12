## Un peu de VIE sur la carte, de temps en temps, là où regarde le joueur :
##   - des MOUETTES qui passent au-dessus des côtes, en battant des ailes ;
##   - une BALEINE qui fait surface au large et souffle ;
##   - de la FUMÉE qui monte des villages amérindiens.
## Rien de tout ça ne compte pour le jeu : c'est du décor, dessiné dans _draw().
## Seulement sur les cases explorées, et seulement dans la partie visible de la carte.
class_name Faune
extends Node2D

const TAILLE := RenduCarte.TAILLE

var carte: DonneesCarte
var brouillard: Brouillard
var camera: Camera2D
var amerindiens: Amerindiens

## Les apparitions en cours : {"sorte", "depart", "debut", "duree", "direction", "nombre"}.
var _scenes: Array[Dictionary] = []
var _prochaine := 2.0


func _process(delta: float) -> void:
	_prochaine -= delta
	if _prochaine <= 0.0:
		_prochaine = randf_range(3.0, 7.0)
		_nouvelle_scene()
	var maintenant := _temps()
	# (assign : filter rend un tableau sans type, qu'on recopie dans notre tableau typé.)
	_scenes.assign(_scenes.filter(func(s: Dictionary) -> bool: return maintenant - s["debut"] < s["duree"]))
	queue_redraw()


func _temps() -> float:
	return Time.get_ticks_msec() / 1000.0


## La partie visible de la carte, en cases.
func _zone_visible() -> Rect2i:
	var vue: Vector2 = get_viewport_rect().size / camera.zoom
	var coin := (camera.get_screen_center_position() - vue / 2.0) / TAILLE
	var debut := Vector2i(coin.floor()).clamp(Vector2i.ZERO, Vector2i(carte.largeur - 1, carte.hauteur - 1))
	var fin := Vector2i((coin + vue / TAILLE).ceil()).clamp(Vector2i.ZERO, Vector2i(carte.largeur, carte.hauteur))
	return Rect2i(debut, fin - debut)


func _nouvelle_scene() -> void:
	if carte == null or camera == null:
		return
	var zone := _zone_visible()
	# On tire quelques cases au hasard dans la vue, et on garde la première qui convient.
	var sorte := "mouettes" if randf() < 0.65 else "baleine"
	for essai in 30:
		var c := zone.position + Vector2i(randi() % maxi(1, zone.size.x), randi() % maxi(1, zone.size.y))
		if not carte.dans_la_carte(c.x, c.y) or not brouillard.est_explore(c) or not carte.est_eau(c.x, c.y):
			continue
		var cotiere := CarteVivante._touche_terre(carte, c.x, c.y)
		if sorte == "mouettes" and not cotiere:
			continue
		if sorte == "baleine" and carte.terrain_en(c.x, c.y) != "haute_mer":
			continue
		_scenes.append({"sorte": sorte, "depart": Vector2(c * TAILLE) + Vector2(16, 16), "debut": _temps(),
				"duree": 6.0 if sorte == "mouettes" else 3.5,
				"direction": Vector2.from_angle(randf() * TAU), "nombre": randi_range(2, 3)})
		return


func _draw() -> void:
	if carte == null:
		return
	var maintenant := _temps()
	for s in _scenes:
		var age: float = maintenant - s["debut"]
		if s["sorte"] == "mouettes":
			_mouettes(s, age)
		else:
			_baleine(s, age)
	_fumees(maintenant)


## Deux ou trois mouettes en vol : de petits « v » qui battent des ailes et dérivent.
func _mouettes(s: Dictionary, age: float) -> void:
	var dir: Vector2 = s["direction"]
	for k in s["nombre"]:
		var p: Vector2 = s["depart"] + dir * age * 26.0 + Vector2(k * 9, (k % 2) * 6).rotated(dir.angle())
		p = p.floor()
		var ailes_hautes := int(age * 4.0 + k) % 2 == 0
		var blanc := Color(0.97, 0.97, 0.95)
		var bord := Color(0.15, 0.15, 0.2, 0.8)
		var y_aile := -2.0 if ailes_hautes else 1.0
		for pts in [[Vector2(-3, y_aile), Vector2(0, 0)], [Vector2(0, 0), Vector2(3, y_aile)]]:
			draw_line(p + pts[0] + Vector2(0, 1), p + pts[1] + Vector2(0, 1), bord, 1.0)
			draw_line(p + pts[0], p + pts[1], blanc, 1.0)


## Une baleine : son dos sombre émerge, elle souffle un jet d'eau, puis replonge.
func _baleine(s: Dictionary, age: float) -> void:
	var p: Vector2 = s["depart"]
	var montee := clampf(minf(age, s["duree"] - age) / 0.8, 0.0, 1.0)   # émerge puis replonge
	var dos := Color(0.12, 0.16, 0.22, montee)
	draw_rect(Rect2(p + Vector2(-6, -1), Vector2(12, 2 + montee * 2)), dos)
	draw_rect(Rect2(p + Vector2(-4, -2), Vector2(8, 1)), Color(0.25, 0.3, 0.38, montee))
	# Le souffle, entre 0,8 et 2,4 secondes : des gouttes qui montent puis s'étalent.
	if age > 0.8 and age < 2.4:
		var k := (age - 0.8) / 1.6
		for j in 6:
			var ecart := (j - 2.5) * 1.6 * k
			var hauteur := 4.0 + 10.0 * sin(k * PI) * (1.0 - absf(j - 2.5) / 4.0)
			draw_rect(Rect2((p + Vector2(ecart, -hauteur)).floor(), Vector2(1, 1)),
					Color(0.9, 0.95, 1.0, 0.9 * (1.0 - k)))


## La fumée des villages visibles : trois bouffées grises qui montent en boucle.
func _fumees(maintenant: float) -> void:
	if amerindiens == null:
		return
	var zone := _zone_visible().grow(1)
	for v in amerindiens.villages:
		if not zone.has_point(v.case) or not brouillard.est_explore(v.case):
			continue
		var base := Vector2(v.case * TAILLE) + Vector2(14, 0)
		for j in 3:
			var k := fmod(maintenant * 0.35 + j / 3.0 + (v.case.x * 7 + v.case.y * 13) % 10 / 10.0, 1.0)
			var p := base + Vector2(sin(k * 6.0 + j) * 2.0 + k * 4.0, -k * 18.0)
			var r := 1.5 + k * 2.5
			draw_rect(Rect2(p.floor() - Vector2(r, r), Vector2(r * 2, r * 2)).abs(), Color(0.82, 0.82, 0.8, 0.45 * (1.0 - k)))
