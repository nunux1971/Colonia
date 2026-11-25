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
	ruines[u.case].queue_free()
	ruines.erase(u.case)
	var r := _hasard.randf()
	if u.type == "eclaireur":
		r = 0.2 + r * 0.8                    # l'éclaireur trouve plus souvent quelque chose
	var de_soto := Congres.a("desoto")
	if de_soto:
		r = 0.32 + r * 0.68
	var special := _hasard.randf()
	var village := jeu.amerindiens.village_proche(u.case, 4)
	if special < 0.04 and jeu.independance.etat == "":
		for i in 4:
			var recrue := Europe.recrue(jeu.europe.candidats[_hasard.randi_range(0, 2)])
			jeu.europe.quais.append(jeu.fabriquer_unite(recrue[0], recrue[1]))
		return "Vous découvrez la Fontaine de Jouvence ! La nouvelle se répand en Europe : " \
				+ "quatre immigrants attendent sur les quais de %s." % Europe.port()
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
		var or_trouve := _hasard.randi_range(30, 80) * 10
		jeu.europe.tresor += or_trouve
		return "Les ruines d'une cité oubliée cachaient %d pièces d'or !" % or_trouve
	jeu.brouillard.reveler(u.case, 5)
	return "Une vieille carte trouvée dans les ruines révèle les terres alentour."


## Le dessin d'une ruine (5e colonne de villages.png).
class Ruine extends Node2D:
	static var _planche: Texture2D

	func _init() -> void:
		if _planche == null:
			_planche = load("res://assets/tuiles/villages.png")

	func _draw() -> void:
		draw_texture_rect_region(_planche, Rect2(0, 0, 32, 32), Rect2(4 * 32, 0, 32, 32))
