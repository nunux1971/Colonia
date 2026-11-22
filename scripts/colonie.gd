## Une COLONIE sur la carte.
##
## Pour l'instant elle garde ses habitants et son entrepôt, et se dessine elle-même :
## les maisons, les toits à la couleur de la nation et la population ; le nom est un Label enfant.
## L'économie (production, bâtiments…) viendra avec l'écran de colonie.
class_name Colonie
extends Node2D

const TAILLE := 32

## Noms des colonies françaises, dans l'ordre (repris de la version Python).
const NOMS := [
	"Port-Royal", "Bellerive", "Saint-Laurent", "Fort-Dauphin", "Belle-Anse",
	"Sainte-Croix", "Beaupré", "Montmagny", "Pointe-Noire", "Fort-Louis",
	"Saint-Denis", "Clairefontaine", "Portneuf", "Val-d'Or", "Bonaventure",
	"Saint-Pierre", "Rochebrune", "Fort-Royal", "Mirebeau", "Trois-Rivières",
]

static var _planche: Texture2D

var nom: String
var case: Vector2i
var couleur_nation: Color
var tour_fondation: int
## Les habitants : on retient le type d'unité qui s'est installé (colon, soldat…).
var habitants: Array[String] = []
## L'entrepôt : marchandise → quantité.
var entrepot := {"Outils": 0, "Mousquets": 0}


func _init(nom_colonie: String, case_colonie: Vector2i, couleur: Color, tour: int) -> void:
	nom = nom_colonie
	case = case_colonie
	couleur_nation = couleur
	tour_fondation = tour
	position = Vector2(case * TAILLE)
	if _planche == null:
		_planche = load("res://assets/tuiles/colonies.png")
	_creer_etiquette()


## Le nom est un nœud enfant (Label) avec un z_index élevé : il passe ainsi
## AU-DESSUS des unités et des navires voisins, alors que les maisons restent dessous.
func _creer_etiquette() -> void:
	var etiquette := Label.new()
	etiquette.text = nom
	etiquette.z_index = 10
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# La boîte du texte : 4 cases de large, centrée sous la colonie.
	etiquette.position = Vector2(-1.5 * TAILLE, TAILLE - 3)
	etiquette.size = Vector2(4 * TAILLE, 14)
	etiquette.add_theme_font_size_override("font_size", 11)
	etiquette.add_theme_color_override("font_color", Color.WHITE)
	etiquette.add_theme_color_override("font_outline_color", Color.BLACK)
	etiquette.add_theme_constant_override("outline_size", 3)
	# Le texte ne doit pas « attraper » les clics de souris destinés à la carte.
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(etiquette)


func population() -> int:
	return habitants.size()


## Une unité s'installe dans la colonie : elle devient habitant, et son équipement
## (mousquets du soldat, outils du pionnier) va à l'entrepôt. Renvoie un petit texte
## décrivant ce qui a été déposé (vide s'il n'y a rien).
func accueillir(u: Unite) -> String:
	habitants.append(u.type)
	var depot := ""
	match u.type:
		"soldat":
			entrepot["Mousquets"] += 50
			depot = "+50 mousquets à l'entrepôt"
		"pionnier":
			entrepot["Outils"] += 100
			depot = "+100 outils à l'entrepôt"
	queue_redraw()
	return depot


func _draw() -> void:
	# Petite colonie (1 à 3 habitants) ou grande (4 et plus) : colonne 0 ou 1 de la planche.
	var colonne := 0 if population() < 4 else 1
	var murs := Rect2(colonne * TAILLE, 0, TAILLE, TAILLE)
	var toits := Rect2(colonne * TAILLE, TAILLE, TAILLE, TAILLE)
	var ici := Rect2(0, 0, TAILLE, TAILLE)
	draw_texture_rect_region(_planche, ici, murs)
	# « modulate » : les toits sont en niveaux de gris dans la planche ; multipliés par la
	# couleur de la nation, ils deviennent bleus pour la France, rouges pour l'Angleterre…
	draw_texture_rect_region(_planche, ici, toits, couleur_nation)

	# Population, en haut à droite, en cyan comme dans l'original.
	var police := ThemeDB.fallback_font
	var pop := str(population())
	draw_string_outline(police, Vector2(TAILLE - 9, 10), pop, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color.BLACK)
	draw_string(police, Vector2(TAILLE - 9, 10), pop, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.4, 1, 1))
