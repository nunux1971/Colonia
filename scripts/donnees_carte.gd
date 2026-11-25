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
## Aménagements faits par les pionniers (1 = oui). Les colonies comptent comme des routes.
var laboure: PackedByteArray = PackedByteArray()
var route: PackedByteArray = PackedByteArray()
var depart: Vector2i = Vector2i.ZERO                # case d'arrivée de la caravelle
## Pour chaque nation rivale, la région où elle s'installe : { "angleterre": Vector2i, … }
var cibles_rivaux := {}
## Pour chaque tribu amérindienne, le cœur de sa région : { "iroquois": Vector2(40, 12.5), … }
## (des Vector2 et non des Vector2i : ce sont des positions « entre » les cases).
var regions_tribus := {}


## Une carte vide (tout à zéro) de la taille voulue : le générateur la remplit ensuite.
static func creer(largeur_carte: int, hauteur_carte: int) -> DonneesCarte:
	var c := DonneesCarte.new()
	c.largeur = largeur_carte
	c.hauteur = hauteur_carte
	var n := largeur_carte * hauteur_carte
	c.terrain.resize(n)
	# (Les Packed…Array se copient quand on les met dans une liste : on les traite un par un.)
	c.foret.resize(n)
	c.relief.resize(n)
	c.laboure.resize(n)
	c.route.resize(n)
	c.foret.fill(0)
	c.relief.fill(0)
	c.laboure.fill(0)
	c.route.fill(0)
	return c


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
	var cibles: Dictionary = json.get("cibles_rivaux", {})
	for nation in cibles:
		c.cibles_rivaux[nation] = Vector2i(int(cibles[nation][0]), int(cibles[nation][1]))
	var regions: Dictionary = json.get("regions_tribus", {})
	for tribu in regions:
		c.regions_tribus[tribu] = Vector2(float(regions[tribu][0]), float(regions[tribu][1]))
	# Au début, rien n'est aménagé : deux tableaux remplis de zéros.
	c.laboure.resize(c.largeur * c.hauteur)
	c.route.resize(c.largeur * c.hauteur)
	c.laboure.fill(0)
	c.route.fill(0)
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


func laboure_en(x: int, y: int) -> bool:
	return laboure[indice(x, y)] == 1


func labourer(x: int, y: int) -> void:
	laboure[indice(x, y)] = 1


func route_en(x: int, y: int) -> bool:
	return dans_la_carte(x, y) and route[indice(x, y)] == 1


func poser_route(x: int, y: int) -> void:
	route[indice(x, y)] = 1


func relief_en(x: int, y: int) -> int:
	return relief[indice(x, y)]


func est_eau(x: int, y: int) -> bool:
	return terrain_en(x, y) in EAUX


func dans_la_carte(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < largeur and y < hauteur
