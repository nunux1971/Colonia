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
	# Un clic pour chaque bouton de l'interface : on surveille tous les nœuds qui
	# apparaissent dans la scène, et on branche le son sur ceux qui sont des boutons.
	get_tree().node_added.connect(_sur_noeud_ajoute)


static func jouer(nom: String, volume_db := 0.0) -> void:
	if actuel != null and is_instance_valid(actuel):
		actuel._jouer(nom, volume_db)


func _jouer(nom: String, volume_db: float) -> void:
	if not bruitages_actifs:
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
