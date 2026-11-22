## Script principal de la scène jeu.tscn : il charge et dessine la carte, crée les
## unités, gère le clavier et la souris, et fait avancer les tours.
##
## Organisation de la scène (voir l'onglet « Scène » dans l'éditeur) :
##   Jeu (Node2D, ce script)
##   ├── Carte (Sprite2D)            → l'image de la carte
##   ├── Unites (Node2D)             → contient les unités (créées par le code)
##   ├── Brouillard (Sprite2D)       → brouillard.gd + shader, par-dessus le reste
##   ├── Camera (Camera2D)           → camera_carte.gd
##   └── Interface (CanvasLayer)     → ce qui reste fixe à l'écran
##       ├── Infos (Label)           → année, unité active, mouvements
##       ├── Message (Label)         → dernier message (« Terre en vue ! »…)
##       └── Aide (Label)            → rappel des commandes
##
## L'ordre des enfants compte : ils sont dessinés de haut en bas, donc le brouillard
## (après Carte et Unites) passe par-dessus.
extends Node2D

## Fichier de la carte à charger (modifiable dans l'inspecteur).
@export_file("*.json") var fichier_carte := "res://data/carte_test.json"
## Couleur de la nation du joueur (bleu de France).
@export var couleur_joueur := Color8(40, 78, 190)

## Touches de déplacement → direction. Le pavé numérique permet les diagonales ;
## Début / Pg préc. / Fin / Pg suiv. aussi (pavé numérique verrouillage désactivé).
const DIRECTIONS_TOUCHES := {
	KEY_UP: Vector2i(0, -1), KEY_DOWN: Vector2i(0, 1), KEY_LEFT: Vector2i(-1, 0), KEY_RIGHT: Vector2i(1, 0),
	KEY_KP_8: Vector2i(0, -1), KEY_KP_2: Vector2i(0, 1), KEY_KP_4: Vector2i(-1, 0), KEY_KP_6: Vector2i(1, 0),
	KEY_KP_7: Vector2i(-1, -1), KEY_KP_9: Vector2i(1, -1), KEY_KP_1: Vector2i(-1, 1), KEY_KP_3: Vector2i(1, 1),
	KEY_HOME: Vector2i(-1, -1), KEY_PAGEUP: Vector2i(1, -1), KEY_END: Vector2i(-1, 1), KEY_PAGEDOWN: Vector2i(1, 1),
}

# « @onready » : la variable est remplie au moment où le nœud est prêt,
# donc quand ses enfants existent. « $Carte » = le nœud enfant nommé Carte.
@onready var carte_sprite: Sprite2D = $Carte
@onready var conteneur_unites: Node2D = $Unites
@onready var brouillard: Brouillard = $Brouillard
@onready var camera: Camera2D = $Camera
@onready var label_infos: Label = $Interface/Infos
@onready var label_message: Label = $Interface/Message

var carte: DonneesCarte
var unites: Array[Unite] = []
var unite_active: Unite = null
var tour := 0


## _ready est appelé une fois, quand la scène est chargée et que tous les nœuds existent.
func _ready() -> void:
	carte = DonneesCarte.charger(fichier_carte)
	if carte == null:
		return

	# --- la carte
	var debut := Time.get_ticks_msec()
	var image := RenduCarte.new().dessiner(carte)
	# Une Image est en mémoire « normale » ; une Texture est envoyée à la carte graphique.
	carte_sprite.texture = ImageTexture.create_from_image(image)
	print("Carte dessinée en %d ms" % (Time.get_ticks_msec() - debut))

	# --- le brouillard
	brouillard.initialiser(carte.largeur, carte.hauteur, RenduCarte.TAILLE)

	# --- la caméra
	camera.taille_carte = Vector2(image.get_size())

	# --- la première unité : la caravelle, au point d'arrivée
	var caravelle := creer_unite("caravelle", carte.depart)
	selectionner(caravelle)
	camera.position = caravelle.position + Vector2(RenduCarte.TAILLE, RenduCarte.TAILLE) / 2.0
	camera.limiter()
	afficher_message("%d : votre caravelle aperçoit les côtes du Nouveau Monde." % annee())


# ------------------------------------------------------------------ unités

func creer_unite(type: String, case: Vector2i) -> Unite:
	var u := Unite.new(type, case, couleur_joueur)
	conteneur_unites.add_child(u)   # l'unité entre dans la scène : elle sera affichée
	unites.append(u)
	brouillard.reveler(case, u.portee_vue())
	return u


func selectionner(u: Unite) -> void:
	if unite_active:
		unite_active.selectionnee = false
	unite_active = u
	if u:
		u.selectionnee = true
		camera.suivre(u.position)
	mettre_a_jour_infos()


## Première unité qui peut encore bouger ce tour-ci (ou null s'il n'y en a plus).
func unite_suivante() -> Unite:
	for u in unites:
		if u.mouvements_restants > 0:
			return u
	return null


## Essaie de déplacer l'unité active d'une case dans la direction donnée.
func deplacer_unite_active(direction: Vector2i) -> void:
	var u := unite_active
	if u == null or u.mouvements_restants <= 0:
		return
	var cible := u.case + direction
	if not carte.dans_la_carte(cible.x, cible.y):
		return
	# Règle de base : un navire reste sur l'eau, une unité terrestre sur la terre.
	# (Le débarquement viendra à l'étape suivante.)
	if u.est_navire() and not carte.est_eau(cible.x, cible.y):
		afficher_message("Un navire ne peut pas aller sur la terre ferme.")
		return
	if not u.est_navire() and carte.est_eau(cible.x, cible.y):
		afficher_message("Il faut un navire pour aller en mer.")
		return

	# Avant de révéler : y a-t-il autour de la cible une terre qu'on n'a jamais vue ?
	var nouvelle_terre := _terre_inconnue_autour(cible, u.portee_vue())
	u.deplacer_vers(cible)
	brouillard.reveler(cible, u.portee_vue())
	camera.suivre(Vector2(cible * RenduCarte.TAILLE) + Vector2(RenduCarte.TAILLE, RenduCarte.TAILLE) / 2.0)
	if nouvelle_terre:
		afficher_message("Terre en vue !")

	# Plus de mouvements : on passe automatiquement à l'unité suivante.
	if u.mouvements_restants <= 0:
		selectionner(unite_suivante())
	mettre_a_jour_infos()


func _terre_inconnue_autour(centre: Vector2i, rayon: int) -> bool:
	for y in range(centre.y - rayon, centre.y + rayon + 1):
		for x in range(centre.x - rayon, centre.x + rayon + 1):
			if carte.dans_la_carte(x, y) and not carte.est_eau(x, y) \
					and not brouillard.est_explore(Vector2i(x, y)):
				return true
	return false


# ------------------------------------------------------------------ tours

## Les années passent comme dans l'original : une par tour au début.
func annee() -> int:
	return 1492 + tour


func fin_du_tour() -> void:
	tour += 1
	for u in unites:
		u.nouveau_tour()
	selectionner(unite_suivante())
	afficher_message("Nous sommes en %d." % annee())


# ------------------------------------------------------------------ entrées

## Clavier et souris. _unhandled_input ne reçoit que ce que l'interface n'a pas utilisé.
func _unhandled_input(event: InputEvent) -> void:
	# --- clavier (event.echo = touche maintenue enfoncée : on l'ignore)
	if event is InputEventKey and event.pressed and not event.echo:
		if DIRECTIONS_TOUCHES.has(event.keycode):
			deplacer_unite_active(DIRECTIONS_TOUCHES[event.keycode])
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			fin_du_tour()
		elif event.keycode == KEY_SPACE and unite_active:
			# Espace : l'unité ne bouge plus ce tour-ci.
			unite_active.mouvements_restants = 0
			unite_active.queue_redraw()
			selectionner(unite_suivante())
		elif event.keycode == KEY_C and unite_active:
			camera.position = unite_active.position
			camera.limiter()
		get_viewport().set_input_as_handled()   # la touche est « consommée »

	# --- clic gauche : sélectionner l'unité sous la souris
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# get_global_mouse_position : position de la souris en coordonnées de carte (zoom compris).
		var case := Vector2i((get_global_mouse_position() / RenduCarte.TAILLE).floor())
		for u in unites:
			if u.case == case:
				selectionner(u)
				break


# ------------------------------------------------------------------ interface

func mettre_a_jour_infos() -> void:
	var texte := "%d   ·   Tour %d" % [annee(), tour + 1]
	if unite_active:
		texte += "   ·   %s : mouvements %d/%d" % [unite_active.nom(),
				unite_active.mouvements_restants, unite_active.mouvements_max()]
	else:
		texte += "   ·   Toutes les unités ont joué : Entrée pour finir le tour"
	label_infos.text = texte


func afficher_message(texte: String) -> void:
	label_message.text = texte
