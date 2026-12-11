## Un BRAVE : un guerrier amérindien qui se promène autour de son village.
##
## En temps de paix, il anime la carte et apporte parfois des cadeaux aux colonies voisines.
## Quand sa tribu est hostile, c'est un GUERRIER (« hostile ») : peint de rouge, il marche
## sur nos colonies pour les piller, et nos soldats peuvent l'attaquer.
## Ses déplacements et ses combats sont décidés par Amerindiens._tour_des_braves().
##
## Comme dans l'original, les tribus se procurent des CHEVAUX et des MOUSQUETS (on les leur
## vend, ils les pillent, ils les prennent à nos soldats vaincus). Quand son village en a
## au moins 25, le brave est ARMÉ (force +1) et/ou MONTÉ (force +1, il va deux fois plus vite).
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
## Un mousquet à la main ?
var arme := false:
	set(valeur):
		arme = valeur
		queue_redraw()
## À cheval ?
var monte := false:
	set(valeur):
		monte = valeur
		queue_redraw()

## Ce qu'il faut à un village pour armer (ou monter) ses braves.
const EQUIPEMENT := 25


func _init(village_brave: Village, case_depart: Vector2i) -> void:
	village = village_brave
	aller_en(case_depart)
	# Il part avec ce que son village possède.
	arme = village_brave.mousquets >= EQUIPEMENT
	monte = village_brave.chevaux >= EQUIPEMENT
	if _planche == null:
		_planche = load("res://assets/tuiles/guerrier.png")


func aller_en(nouvelle_case: Vector2i) -> void:
	case = nouvelle_case
	position = Vector2(case * TAILLE)


## Sa force au combat : 1, +1 avec un mousquet, +1 à cheval.
func force() -> float:
	return 1.0 + (1.0 if arme else 0.0) + (1.0 if monte else 0.0)


## « guerrier », « guerrier armé », « guerrier monté »… (au pluriel : « guerriers armés »).
func nom(pluriel := false) -> String:
	var s := "s" if pluriel else ""
	if arme and monte:
		return "guerrier%s armé%s et monté%s" % [s, s, s]
	if arme:
		return "guerrier%s armé%s" % [s, s]
	if monte:
		return "guerrier%s monté%s" % [s, s]
	return "guerrier" + s


func _draw() -> void:
	# guerrier.png (outils/generer_unites.py) : en haut le guerrier, en dessous les parties
	# grises (plumes, bandeau, pagne, franges) qu'on teinte à la couleur de la tribu.
	# Une colonne par variante : 0 à pied, 1 armé, 2 monté, 3 armé et monté.
	var x := TAILLE * ((1 if arme else 0) + (2 if monte else 0))
	var ici := Rect2(0, 0, TAILLE, TAILLE)
	draw_texture_rect_region(_planche, ici, Rect2(x, 0, TAILLE, TAILLE))
	draw_texture_rect_region(_planche, ici, Rect2(x, TAILLE, TAILLE, TAILLE),
			Regles.TRIBUS[village.tribu]["couleur"])
	if hostile:
		# Un fanion rouge en haut à gauche : sur le sentier de la guerre.
		draw_rect(Rect2(0, 0, 7, 9), Color(0.06, 0.05, 0.04))
		draw_rect(Rect2(1, 1, 5, 7), Color(0.85, 0.12, 0.08))
