## Les RUMEURS : des ruines dispersées sur le continent, à explorer.
##
## Une unité qui entre sur une case de ruines les fouille. On peut y trouver :
##   - rien (des vestiges sans valeur) ;
##   - un petit trésor, ou l'or d'une cité oubliée ;
##   - les survivants d'une expédition perdue (un colon gratuit) ;
##   - une vieille carte (les terres alentour sont révélées) ;
##   - rarement, la Fontaine de Jouvence (quatre immigrants attendent à La Rochelle) ;
##   - ou une sépulture amérindienne profanée : la tribu voisine est furieuse.
## L'éclaireur trouve plus souvent quelque chose ; avec Hernando de Soto au Congrès,
## les ruines rapportent toujours quelque chose et ne sont jamais des sépultures.
class_name Rumeurs
extends RefCounted

var jeu: Jeu
## Une ruine par case : { Vector2i: le nœud Ruine affiché sur la carte }.
var ruines := {}
var _hasard := RandomNumberGenerator.new()


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	_hasard.randomize()


## Place les ruines : sur la terre ferme, à 4 cases au moins les unes des autres, loin des
## villages et des colonies, et seulement sur des cases encore inexplorées.
func generer() -> void:
	var carte := jeu.carte
	# Une ruine pour 55 cases de terre (environ 35 sur une carte « Normal »).
	var nombre := Amerindiens._cases_de_terre(carte) / 55
	var candidates: Array[Vector2i] = []
	for y in range(2, carte.hauteur - 2):
		for x in carte.largeur:
			var v := Vector2i(x, y)
			if carte.est_eau(x, y) or carte.terrain_en(x, y) == "arctique" or carte.relief_en(x, y) == 2:
				continue
			if jeu.brouillard.est_explore(v) or jeu.amerindiens.village_proche(v, 1) != null \
					or jeu.colonie_quelconque_en(v) != null:
				continue
			candidates.append(v)
	candidates.shuffle()
	for v in candidates:
		var trop_pres := false
		for autre in ruines:
			if maxi(absi(v.x - autre.x), absi(v.y - autre.y)) < 4:
				trop_pres = true
				break
		if not trop_pres:
			ajouter(v)
			if ruines.size() >= nombre:
				break


func ajouter(case: Vector2i) -> void:
	var r := Ruine.new()
	r.position = Vector2(case * RenduCarte.TAILLE)
	jeu.conteneur_villages.add_child(r)
	ruines[case] = r


func cases() -> Array:
	return ruines.keys()


## Une de nos unités arrive sur « case ». S'il y a des ruines, elle les fouille :
## renvoie le récit de la découverte, ou "" s'il n'y a rien ici.
func explorer(u: Unite) -> String:
	if not ruines.has(u.case):
		return ""
	# Le dessin des ruines ne disparaît que quand l'unité est arrivée dessus à l'écran
	# (avant, il disparaissait pendant qu'elle marchait encore).
	var dessin: Node = ruines[u.case]
	ruines.erase(u.case)
	u.quand_arrive(dessin.queue_free)
	var r := _hasard.randf()
	if u.type == "eclaireur":
		r = 0.2 + r * 0.8                    # l'éclaireur trouve plus souvent quelque chose
	var de_soto := Congres.a("desoto")
	if de_soto:
		r = 0.32 + r * 0.68
	var special := _hasard.randf()
	var village := jeu.amerindiens.village_proche(u.case, 4)
	if special < 0.04 and jeu.independance.etat == "":
		# Le joueur CHOISIT les immigrants parmi les candidats d'Europe : le jeu lui propose
		# le choix juste après le récit (voir Jeu.choisir_jouvence). Leur nombre dépend
		# du niveau : 8 en Découvreur, puis un de moins par niveau (4 en Vice-roi).
		var nombre := mini(8, 9 - Regles.difficulte)     # (Initiation : 8 aussi)
		jeu.jouvence_a_choisir += nombre
		return "Vous découvrez la Fontaine de Jouvence ! La nouvelle se répand en Europe : " \
				+ "%d immigrants vont partir pour %s. À vous de les choisir." % [nombre, Europe.port()]
	if special < 0.08 and village != null and not de_soto:
		jeu.amerindiens.ajouter_alarme(village, 40, 15)
		return "Vos hommes ont profané une sépulture des %s ! Leur colère est terrible." % village.nom_tribu()
	if r < 0.32:
		return "Ces ruines ne renferment que des vestiges sans valeur."
	if r < 0.62:
		var or_trouve := _hasard.randi_range(5, 25) * 10
		jeu.europe.tresor += or_trouve
		return "Vous découvrez un petit trésor : %d pièces d'or !" % or_trouve
	if r < 0.78:
		var colon := jeu.creer_unite("colon", u.case)
		colon.mouvements_restants = 0
		return "Les survivants d'une expédition perdue se joignent à vous : un nouveau colon !"
	if r < 0.88:
		# Une cité oubliée : un vrai trésor, qu'il faut ramener à une colonie côtière.
		var valeur := _hasard.randi_range(10, 50) * 100
		jeu.creer_tresor(u.case, valeur)
		return "Les ruines d'une cité oubliée cachaient un trésor de %d pièces d'or ! Ramenez le convoi dans une colonie au bord de la mer." % valeur
	jeu.brouillard.reveler(u.case, 5)
	return "Une vieille carte trouvée dans les ruines révèle les terres alentour."


## Le dessin d'une ruine (voir habitats.gd).
class Ruine extends Node2D:
	func _draw() -> void:
		Habitats.dessiner(self, Habitats.RUINES, Color.WHITE)
