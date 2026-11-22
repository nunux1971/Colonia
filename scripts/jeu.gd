## Script principal de la scène jeu.tscn : il charge la carte, la dessine,
## et place la caméra au point de départ.
##
## Organisation de la scène (voir l'onglet « Scène » dans l'éditeur) :
##   Jeu (Node2D, ce script)
##   ├── Carte (Sprite2D)          → affiche l'image de la carte
##   ├── Camera (Camera2D)         → camera_carte.gd
##   └── Interface (CanvasLayer)   → ce qui reste fixe à l'écran (textes, panneaux)
##       └── Aide (Label)
extends Node2D

## Fichier de la carte à charger (modifiable dans l'inspecteur).
@export_file("*.json") var fichier_carte := "res://data/carte_test.json"

# « @onready » : la variable est remplie au moment où le nœud est prêt,
# donc quand ses enfants existent. « $Carte » = le nœud enfant nommé Carte.
@onready var carte_sprite: Sprite2D = $Carte
@onready var camera: Camera2D = $Camera

var carte: DonneesCarte


## _ready est appelé une fois, quand la scène est chargée et que tous les nœuds existent.
func _ready() -> void:
	carte = DonneesCarte.charger(fichier_carte)
	if carte == null:
		return

	var debut := Time.get_ticks_msec()
	var rendu := RenduCarte.new()
	var image := rendu.dessiner(carte)
	# Une Image est en mémoire « normale » ; une Texture est envoyée à la carte graphique.
	carte_sprite.texture = ImageTexture.create_from_image(image)
	print("Carte dessinée en %d ms" % (Time.get_ticks_msec() - debut))

	# Place la caméra sur la case de départ (au centre de la case).
	camera.taille_carte = Vector2(image.get_size())
	camera.position = (Vector2(carte.depart) + Vector2(0.5, 0.5)) * RenduCarte.TAILLE
	camera.limiter()
