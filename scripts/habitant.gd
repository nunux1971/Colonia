## Un HABITANT d'une colonie et son poste de travail.
##
## Le poste est soit une case autour de la colonie (dx, dy = décalage par rapport au
## centre, et le bien produit), soit un bâtiment (sa clé dans Regles.BATIMENTS).
class_name Habitant
extends RefCounted

var type := "colon"
## Où il travaille : "" (sans emploi), "case" ou "batiment".
var poste := ""
var dx := 0
var dy := 0
var bien := ""          # bien produit sur la case
var batiment := ""      # clé du bâtiment


func _init(type_unite := "colon") -> void:
	type = type_unite


func nom() -> String:
	return "Colon libre"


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
