## Une UNITÉ sur la carte : caravelle, colon, soldat, pionnier…
##
## C'est un Node2D qui se dessine lui-même dans _draw() : le sprite tiré de la planche
## unites.png, puis le petit fanion aux couleurs de la nation (comme dans l'original).
## L'unité active CLIGNOTE, autre clin d'œil aux jeux de l'époque.
class_name Unite
extends Node2D

const TAILLE := 32

## Caractéristiques de chaque type d'unité (reprises de la version Python).
## « image » = position du sprite dans unites.png (de gauche à droite).
const TYPES := {
	"caravelle": {"nom": "Caravelle", "mouvements": 4, "domaine": "mer", "vue": 1, "image": 0, "capacite": 2},
	"colon": {"nom": "Colon libre", "mouvements": 1, "domaine": "terre", "vue": 1, "image": 1},
	"soldat": {"nom": "Soldat", "mouvements": 1, "domaine": "terre", "vue": 1, "image": 2},
	"pionnier": {"nom": "Pionnier", "mouvements": 1, "domaine": "terre", "vue": 1, "image": 3},
}

## Planche des sprites, partagée par toutes les unités (« static » : une seule copie en mémoire).
static var _planche: Texture2D

var type: String
var case: Vector2i                 # position sur la carte, en cases
var couleur_nation: Color
var mouvements_restants: int

## TRANSPORT : un navire a une « cargaison » (les unités à son bord) ;
## une unité embarquée connaît son « transporteur ». Les deux liens vont ensemble.
var cargaison: Array[Unite] = []
var transporteur: Unite = null

## Une « propriété avec setter » : à chaque changement, on redessine l'unité.
var selectionnee := false:
	set(valeur):
		selectionnee = valeur
		queue_redraw()

var _visible_clignotement := true
var _tween: Tween


## _init reçoit les arguments de Unite.new(type, case, couleur).
func _init(type_unite: String, case_depart: Vector2i, couleur: Color) -> void:
	type = type_unite
	case = case_depart
	couleur_nation = couleur
	mouvements_restants = mouvements_max()
	position = Vector2(case * TAILLE)
	if _planche == null:
		_planche = load("res://assets/tuiles/unites.png")


func nom() -> String:
	return TYPES[type]["nom"]


func mouvements_max() -> int:
	return TYPES[type]["mouvements"]


func portee_vue() -> int:
	return TYPES[type]["vue"]


func est_navire() -> bool:
	return TYPES[type]["domaine"] == "mer"


## Nombre de places à bord (0 pour une unité terrestre).
## .get(clé, défaut) : renvoie la valeur par défaut si la clé n'existe pas.
func capacite() -> int:
	return TYPES[type].get("capacite", 0)


func places_libres() -> int:
	return capacite() - cargaison.size()


func est_a_bord() -> bool:
	return transporteur != null


# ------------------------------------------------------------------ transport

## Fait monter une unité à bord de ce navire. Elle disparaît de la carte
## (visible = false) mais existe toujours : elle voyage avec le navire.
func embarquer(passager: Unite) -> void:
	cargaison.append(passager)
	passager.transporteur = self
	passager.case = case
	passager.position = position
	passager.mouvements_restants = 0
	passager.selectionnee = false
	passager.visible = false
	queue_redraw()   # pour mettre à jour les petits carrés de cargaison


## Fait descendre un passager sur une case voisine. Comme dans l'original,
## débarquer prend tous les mouvements du tour.
func debarquer(passager: Unite, case_cible: Vector2i) -> void:
	cargaison.erase(passager)
	passager.transporteur = null
	passager.visible = true
	passager.position = position          # il part du navire…
	passager.deplacer_vers(case_cible)    # … et glisse jusqu'au rivage
	passager.mouvements_restants = 0
	queue_redraw()


## Le clignotement : toutes les 0,3 s environ, l'unité sélectionnée apparaît / disparaît.
func _process(_delta: float) -> void:
	var visible_maintenant := not selectionnee or (Time.get_ticks_msec() / 300) % 2 == 0
	# Pendant un déplacement animé, on reste visible.
	if _tween and _tween.is_running():
		visible_maintenant = true
	if visible_maintenant != _visible_clignotement:
		_visible_clignotement = visible_maintenant
		queue_redraw()


## _draw est appelé par Godot quand on a demandé queue_redraw().
## Les coordonnées sont relatives à l'unité : (0, 0) = coin haut-gauche de sa case.
func _draw() -> void:
	if not _visible_clignotement:
		return
	var source := Rect2(TYPES[type]["image"] * TAILLE, 0, TAILLE, TAILLE)
	draw_texture_rect_region(_planche, Rect2(0, 0, TAILLE, TAILLE), source)

	# Fanion : un petit rectangle de la couleur de la nation, cerclé de noir.
	# Il s'assombrit quand l'unité n'a plus de mouvements, comme dans l'original.
	var couleur := couleur_nation if mouvements_restants > 0 else couleur_nation.darkened(0.55)
	var fanion := Rect2(1, 1, 7, 9)
	draw_rect(fanion.grow(1), Color(0.06, 0.05, 0.04))
	draw_rect(fanion, couleur)
	draw_rect(Rect2(1, 1, 7, 1), couleur.lightened(0.35))   # reflet sur le haut

	# Navire : un petit carré blanc par passager à bord, en haut à droite.
	for i in cargaison.size():
		var r := Rect2(TAILLE - 5 - i * 5, 1, 3, 3)
		draw_rect(r.grow(1), Color(0.06, 0.05, 0.04))
		draw_rect(r, Color(0.95, 0.95, 0.9))


## Fait glisser l'unité vers une case voisine (petite animation de 0,12 s).
func deplacer_vers(nouvelle_case: Vector2i) -> void:
	case = nouvelle_case
	mouvements_restants -= 1
	if _tween:
		_tween.kill()
	# Un Tween fait varier une propriété au fil du temps : ici la position.
	_tween = create_tween()
	_tween.tween_property(self, "position", Vector2(case * TAILLE), 0.12)
	# Les passagers voyagent avec le navire (ils sont invisibles, on met juste à jour leur case).
	for passager in cargaison:
		passager.case = case
		passager.position = Vector2(case * TAILLE)
	queue_redraw()


func nouveau_tour() -> void:
	mouvements_restants = mouvements_max()
	queue_redraw()
