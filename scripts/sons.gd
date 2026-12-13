## Les SONS et la MUSIQUE du jeu.
##
## Les fichiers sont fabriqués par outils/generer_sons.py (synthèse « 8 bits », musiques
## originales). Ce nœud possède :
##   - quelques lecteurs (AudioStreamPlayer) pour les bruitages, qui peuvent ainsi se
##     superposer (un pas, puis une cloche, sans couper le premier) ;
##   - un lecteur pour la musique, qui tourne en boucle.
##
## Partout dans le jeu, on joue un son avec  Sons.jouer("cloche")  : une fonction
## « static » qui passe par le nœud de la partie en cours (Sons.actuel).
## Touche M : musique oui / non ; touche N : bruitages oui / non.
class_name Sons
extends Node

const LECTEURS := 6

static var actuel: Sons

var musique_active := true
var bruitages_actifs := true
var _lecteurs: Array[AudioStreamPlayer] = []
var _musique: AudioStreamPlayer
var _morceau := ""
## Les sons déjà chargés (on ne relit pas le fichier à chaque fois).
var _cache := {}


func _init() -> void:
	actuel = self


func _ready() -> void:
	for i in LECTEURS:
		var l := AudioStreamPlayer.new()
		add_child(l)
		_lecteurs.append(l)
	_musique = AudioStreamPlayer.new()
	_musique.volume_db = -9.0          # la musique reste discrète, sous les bruitages
	add_child(_musique)
	# Quand un morceau joué UNE fois (un hymne) se termine, la musique reprend.
	_musique.finished.connect(_sur_fin_morceau)
	# Un clic pour chaque bouton de l'interface : on surveille tous les nœuds qui
	# apparaissent dans la scène, et on branche le son sur ceux qui sont des boutons.
	get_tree().node_added.connect(_sur_noeud_ajoute)


static func jouer(nom: String, volume_db := 0.0) -> void:
	# (Pendant un changement de scène, l'ancien lecteur existe encore mais n'est plus
	# dans l'arbre : Godot refuse alors de jouer un son. On se tait, simplement.)
	if actuel != null and is_instance_valid(actuel) and actuel.is_inside_tree():
		actuel._jouer(nom, volume_db)


func _jouer(nom: String, volume_db: float) -> void:
	if not bruitages_actifs or not is_inside_tree():
		return
	if not _cache.has(nom):
		_cache[nom] = load("res://assets/sons/%s.wav" % nom)
	# Un lecteur libre ; s'ils sont tous occupés, on prend le premier.
	var lecteur := _lecteurs[0]
	for l in _lecteurs:
		if not l.playing:
			lecteur = l
			break
	lecteur.stream = _cache[nom]
	lecteur.volume_db = volume_db
	lecteur.play()


## Change de musique ("carte", "guerre"…). Rien ne se passe si c'est déjà celle-là.
func jouer_musique(nom: String) -> void:
	if nom == _morceau and _musique.playing:
		return
	_morceau = nom
	var flux: AudioStreamOggVorbis = load("res://assets/musique/%s.ogg" % nom)
	flux.loop = true                   # la musique tourne en boucle
	_musique.stream = flux
	if musique_active:
		_musique.play()


## L'hymne d'une nation (assets/musique/hymne_<nation>.ogg), joué une fois, un peu plus
## fort que la musique de fond ; à la fin, le morceau d'avant reprend.
func jouer_hymne(nation: String) -> void:
	if not musique_active:
		return
	var chemin := "res://assets/musique/hymne_%s.ogg" % nation
	if not ResourceLoader.exists(chemin):
		return
	var flux: AudioStreamOggVorbis = load(chemin)
	flux.loop = false
	_musique.stream = flux
	_musique.volume_db = -4.0
	_musique.play()


func _sur_fin_morceau() -> void:
	# Seuls les morceaux joués une fois s'arrêtent : l'hymne est fini, on reprend.
	_musique.volume_db = -9.0
	var morceau := _morceau
	_morceau = ""
	if morceau != "":
		jouer_musique(morceau)


func basculer_musique() -> bool:
	musique_active = not musique_active
	if musique_active:
		_musique.play()
	else:
		_musique.stop()
	return musique_active


func basculer_bruitages() -> bool:
	bruitages_actifs = not bruitages_actifs
	return bruitages_actifs


func _sur_noeud_ajoute(noeud: Node) -> void:
	if noeud is BaseButton:
		noeud.pressed.connect(_jouer.bind("clic", -6.0))
