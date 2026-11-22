## Les DONNÉES de la carte : quel terrain sur chaque case, forêts, reliefs.
##
## Cette classe ne dessine rien : elle décrit le monde. Le dessin est fait par
## RenduCarte (rendu_carte.gd). Séparer « données » et « affichage » est une bonne
## habitude : la logique du jeu (déplacements, production…) n'a besoin que des données.
##
## « class_name » rend la classe utilisable partout dans le projet sous ce nom,
## sans avoir besoin de faire un preload() du fichier.
class_name DonneesCarte
extends RefCounted
# RefCounted : un objet simple, libéré automatiquement quand plus personne ne s'en sert
# (contrairement aux Node, qui vivent dans l'arbre de la scène).

## Noms des terrains d'eau (les autres sont des terres).
const EAUX := ["ocean", "haute_mer"]

var largeur: int = 0
var hauteur: int = 0
## Les tableaux sont « à plat » : la case (x, y) est rangée à l'indice y * largeur + x.
## C'est plus rapide et plus compact qu'un tableau de tableaux.
var terrain: PackedStringArray = PackedStringArray()
var foret: PackedByteArray = PackedByteArray()      # 1 = case boisée
var relief: PackedByteArray = PackedByteArray()     # 0 = plat, 1 = collines, 2 = montagnes
var depart: Vector2i = Vector2i.ZERO                # case d'arrivée de la caravelle


## Charge une carte depuis un fichier JSON (produit par outils/exporter_carte.py).
## « static » : on l'appelle sur la classe elle-même → DonneesCarte.charger("res://…")
static func charger(chemin: String) -> DonneesCarte:
	var texte := FileAccess.get_file_as_string(chemin)
	if texte.is_empty():
		push_error("Impossible de lire la carte : %s" % chemin)
		return null
	var json = JSON.parse_string(texte)   # renvoie un Dictionary, ou null en cas d'erreur
	if json == null:
		push_error("JSON invalide : %s" % chemin)
		return null

	var c := DonneesCarte.new()
	c.largeur = int(json["largeur"])
	c.hauteur = int(json["hauteur"])
	c.terrain = PackedStringArray(json["terrain"])
	# En JSON, tous les nombres sont lus comme des décimaux (float) : on les convertit en entiers.
	for v in json["foret"]:
		c.foret.append(int(v))
	for v in json["relief"]:
		c.relief.append(int(v))
	c.depart = Vector2i(int(json["depart"][0]), int(json["depart"][1]))
	return c


## Indice d'une case dans les tableaux à plat. Les coordonnées hors carte sont
## ramenées au bord le plus proche (pratique pour regarder les voisins sans tests).
func indice(x: int, y: int) -> int:
	x = clampi(x, 0, largeur - 1)
	y = clampi(y, 0, hauteur - 1)
	return y * largeur + x


func terrain_en(x: int, y: int) -> String:
	return terrain[indice(x, y)]


func foret_en(x: int, y: int) -> bool:
	return foret[indice(x, y)] == 1


## Défricher (par exemple quand on fonde une colonie dans une forêt).
func retirer_foret(x: int, y: int) -> void:
	foret[indice(x, y)] = 0


func relief_en(x: int, y: int) -> int:
	return relief[indice(x, y)]


func est_eau(x: int, y: int) -> bool:
	return terrain_en(x, y) in EAUX


func dans_la_carte(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < largeur and y < hauteur
