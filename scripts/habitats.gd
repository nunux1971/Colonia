## Le dessin des HABITATS : colonies, villages amérindiens, ruines (assets/tuiles/habitats.png)
## et fortifications (assets/tuiles/fortifications.png), produits par outils/generer_habitats.py.
##
## Chaque dessin fait 48 × 48 pixels : un peu plus qu'une case (32 × 32), pour qu'un clocher
## ou une palissade puisse déborder. La case elle-même est la partie (8, 12) → (40, 44) du
## dessin : on le pose donc 8 pixels à gauche et 12 pixels au-dessus du coin de la case.
class_name Habitats
extends RefCounted

const TAILLE := 48
## Où poser le dessin par rapport au coin haut-gauche de la case.
const ICI := Rect2(-8, -12, TAILLE, TAILLE)

## Les colonnes de habitats.png.
const HAMEAU := 0
const BOURG := 1
const VILLE := 2
const CAMPEMENT := 3      # les villages amérindiens : 3 + Village.GENRES[genre]["colonne"]
const RUINES := 6

## Les colonnes de fortifications.png.
const FORTS := {"palissade": 0, "fort": 1, "forteresse": 2}

static var _planche: Texture2D
static var _forts: Texture2D


## Dessine un habitat sur `item` (un Node2D ou un Control, pendant son _draw).
## couleur : celle du propriétaire (toits, peintures, fanions) ;
## fort : "", "palissade", "fort" ou "forteresse" ; ici : où et à quelle taille dessiner.
static func dessiner(item: CanvasItem, colonne: int, couleur: Color, fort := "", ici := ICI) -> void:
	if _planche == null:
		_planche = load("res://assets/tuiles/habitats.png")
		_forts = load("res://assets/tuiles/fortifications.png")
	var avec_fort := FORTS.has(fort)
	var f: int = FORTS.get(fort, 0)
	# L'arrière du mur d'enceinte d'abord : les maisons passent devant…
	if avec_fort:
		item.draw_texture_rect_region(_forts, ici, Rect2(f * TAILLE, 0, TAILLE, TAILLE))
	item.draw_texture_rect_region(_planche, ici, Rect2(colonne * TAILLE, 0, TAILLE, TAILLE))
	# Les parties en gris, multipliées par la couleur du propriétaire (« modulate »).
	item.draw_texture_rect_region(_planche, ici, Rect2(colonne * TAILLE, TAILLE, TAILLE, TAILLE), couleur)
	# … et l'avant du mur cache le pied des maisons.
	if avec_fort:
		item.draw_texture_rect_region(_forts, ici, Rect2(f * TAILLE, TAILLE, TAILLE, TAILLE))


## La colonne d'une colonie selon sa population.
static func colonne_colonie(population: int) -> int:
	if population >= 8:
		return VILLE
	return BOURG if population >= 4 else HAMEAU


## La meilleure fortification construite dans une colonie ("" s'il n'y en a pas).
static func fort_de(construits: Array) -> String:
	for f in ["forteresse", "fort", "palissade"]:
		if f in construits:
			return f
	return ""
