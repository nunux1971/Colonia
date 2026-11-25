## Un HABITANT d'une colonie et son poste de travail.
##
## Comme dans l'original : un soldat ou un pionnier qui s'installe REDEVIENT UN COLON ;
## son équipement (mousquets, outils) va au stock de la colonie. Ce qu'il garde, c'est
## sa SPÉCIALITÉ (fermier expert, maître forgeron… : à venir), dans « specialite ».
##
## Le poste est soit une case autour de la colonie (dx, dy = décalage par rapport au
## centre, et le bien produit), soit un bâtiment (sa clé dans Regles.BATIMENTS).
class_name Habitant
extends RefCounted

var type := "colon"       # dans une colonie, tout le monde est colon
var specialite := ""      # son expertise : un expert produit deux fois plus à son métier
## L'apprentissage « sur le tas » : le métier qu'un colon libre pratique, et depuis combien
## de tours. Plus il pratique, plus il a de chances de devenir expert (voir Colonie.tour).
var metier_pratique := ""
var experience := 0
## Maître d'école : tours passés à former l'élève en cours.
var enseignement := 0
## Où il travaille : "" (sans emploi), "case" ou "batiment".
var poste := ""
var dx := 0
var dy := 0
var bien := ""          # bien produit sur la case
var batiment := ""      # clé du bâtiment


func _init(specialite_ := "") -> void:
	specialite = specialite_


func nom() -> String:
	return Unite.nom_de(type, specialite)


func travaille_sur_case(x: int, y: int) -> bool:
	return poste == "case" and dx == x and dy == y


func affecter_case(x: int, y: int, bien_produit: String) -> void:
	poste = "case"
	dx = x
	dy = y
	bien = bien_produit
	batiment = ""


func affecter_batiment(cle: String) -> void:
	poste = "batiment"
	batiment = cle
	bien = ""
