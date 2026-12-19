## LES EFFETS D'IMAGE (0.19.0, essai « 2.5D ») : flou de maquette en haut et en bas de
## l'écran, halo sur ce qui brille, lumière plus chaude, vignettage. Voir
## shaders/effets_ecran.gdshader.
##
## C'est un rectangle de la taille de l'écran, posé dans le monde AU-DESSUS de la carte, des
## unités et du brouillard (z_index élevé), mais SOUS l'interface (qui est dans un
## CanvasLayer) : les menus et le panneau restent nets. À chaque image, il se recale sur la
## caméra pour couvrir exactement l'écran.
##
## Trois niveaux, au menu Vue (gardés dans les réglages) : complets, légers, aucun.
class_name EffetsEcran
extends Node2D

const SHADER := preload("res://shaders/effets_ecran.gdshader")
const NIVEAUX := ["complets", "legers", "aucun"]
const NOMS := {"complets": "complets", "legers": "légers", "aucun": "aucun"}
## Les forces de chaque effet, par niveau : maquette, halo, couleur, vignettage, et la
## part de l'écran qui reste NETTE au milieu (le flou de maquette ne prend que les bords :
## on doit pouvoir lire ses unités en bas de l'écran).
const FORCES := {
	"complets": [0.7, 1.0, 1.0, 1.0, 0.62],
	"legers": [0.3, 0.6, 0.7, 0.6, 0.78],
	"aucun": [0.0, 0.0, 0.0, 0.0, 1.0],
}

var niveau := "complets"
var _rect: ColorRect
var _matiere: ShaderMaterial


func _ready() -> void:
	z_index = 200
	z_as_relative = false
	_matiere = ShaderMaterial.new()
	_matiere.shader = SHADER
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _matiere
	add_child(_rect)
	var garde: String = str(ThemeJeu.reglage("effets", "complets"))
	appliquer(garde if garde in NIVEAUX else "complets")


func appliquer(nouveau: String) -> void:
	niveau = nouveau
	var f: Array = FORCES[niveau]
	_matiere.set_shader_parameter("force_maquette", f[0])
	_matiere.set_shader_parameter("force_halo", f[1])
	_matiere.set_shader_parameter("force_couleur", f[2])
	_matiere.set_shader_parameter("force_vignette", f[3])
	_matiere.set_shader_parameter("bande_nette", f[4])
	visible = niveau != "aucun"


## Menu Vue : complets → légers → aucun → complets… Renvoie le nom du nouveau niveau.
func niveau_suivant() -> String:
	appliquer(NIVEAUX[(NIVEAUX.find(niveau) + 1) % NIVEAUX.size()])
	ThemeJeu.enregistrer_reglage("effets", niveau)
	return NOMS[niveau]


func _process(_delta: float) -> void:
	if not visible:
		return
	# Couvrir exactement l'écran : l'inverse de la transformation de la caméra.
	var vue := get_viewport()
	global_transform = vue.get_canvas_transform().affine_inverse()
	_rect.size = vue.get_visible_rect().size
	# Inutile de calculer sous un écran de colonie ou d'Europe, qui cache la carte.
	var jeu := get_parent() as Jeu
	# (En vue 2.5D, la 3D a ses propres effets ; et ce rectangle, posé dans le monde 2D,
	# serait dessiné DANS l'image du plateau.)
	_rect.visible = jeu == null or not (jeu.ecran_colonie.visible or jeu.ecran_europe.visible
			or (jeu.vue_25d != null and jeu.vue_25d.active))
