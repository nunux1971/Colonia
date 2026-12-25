## Les DONNÉES de la carte : quel terrain sur chaque case, forêts, reliefs.
##
## Cette classe ne dessine rien : elle décrit le monde. Le dessin est fait par
## RenduCarte (rendu_carte.gd). Séparer « données » et « affichage » est une bonne
## habitude : la logique du jeu (déplacements, production…) n'a besoin que des données.
##
## « class_name » rend la classe utilisable partout dans le projet sous ce nom,
## sans avoir besoin de faire un preload() du fichier.
class_name DonneesCarte
extends RefCounted
# RefCounted : un objet simple, libéré automatiquement quand plus personne ne s'en sert
# (contrairement aux Node, qui vivent dans l'arbre de la scène).

## Noms des terrains d'eau (les autres sont des terres).
const EAUX := ["ocean", "haute_mer"]

var largeur: int = 0
var hauteur: int = 0
## Les tableaux sont « à plat » : la case (x, y) est rangée à l'indice y * largeur + x.
## C'est plus rapide et plus compact qu'un tableau de tableaux.
var terrain: PackedStringArray = PackedStringArray()
var foret: PackedByteArray = PackedByteArray()      # 1 = case boisée
var relief: PackedByteArray = PackedByteArray()     # 0 = plat, 1 = collines, 2 = montagnes
## Aménagements faits par les pionniers (1 = oui). Les colonies comptent comme des routes.
var laboure: PackedByteArray = PackedByteArray()
var route: PackedByteArray = PackedByteArray()
## Les ressources (numéro dans Regles.RESSOURCES, 0 = aucune).
var ressource: PackedByteArray = PackedByteArray()
## Les FLEUVES, comme dans l'original : 0 = aucun, 1 = rivière, 2 = grand fleuve.
## On y circule aussi vite que sur une route, et la case produit davantage.
## Un octet par case : les 2 bits du bas donnent le niveau (lu par fleuve_en), les 4 bits
## suivants les « bras » — vers quels voisins (dans l'ordre de CROIX) l'eau coule vraiment
## (lus par fleuve_bras). Les vieilles sauvegardes n'ont que le niveau : bras = 0.
var fleuve: PackedByteArray = PackedByteArray()
## Les FILONS D'ARGENT s'épuisent, comme dans l'original : { indice de case : tours
## d'exploitation qui restent }. Un filon pas encore entamé n'y figure pas.
var filons := {}
const RESERVE_FILON := 60
var depart: Vector2i = Vector2i.ZERO                # case d'arrivée de la caravelle
## Pour chaque nation rivale, la région où elle s'installe : { "angleterre": Vector2i, … }
var cibles_rivaux := {}
## Pour chaque tribu amérindienne, le cœur de sa région : { "iroquois": Vector2(40, 12.5), … }
## (des Vector2 et non des Vector2i : ce sont des positions « entre » les cases).
var regions_tribus := {}


## Une carte vide (tout à zéro) de la taille voulue : le générateur la remplit ensuite.
static func creer(largeur_carte: int, hauteur_carte: int) -> DonneesCarte:
	var c := DonneesCarte.new()
	c.largeur = largeur_carte
	c.hauteur = hauteur_carte
	var n := largeur_carte * hauteur_carte
	c.terrain.resize(n)
	# (Les Packed…Array se copient quand on les met dans une liste : on les traite un par un.)
	c.foret.resize(n)
	c.relief.resize(n)
	c.laboure.resize(n)
	c.route.resize(n)
	c.ressource.resize(n)
	c.ressource.fill(0)
	c.fleuve.resize(n)
	c.fleuve.fill(0)
	c.foret.fill(0)
	c.relief.fill(0)
	c.laboure.fill(0)
	c.route.fill(0)
	return c


## Charge une carte depuis un fichier JSON (produit par outils/exporter_carte.py).
## « static » : on l'appelle sur la classe elle-même → DonneesCarte.charger("res://…")
static func charger(chemin: String) -> DonneesCarte:
	var texte := FileAccess.get_file_as_string(chemin)
	if texte.is_empty():
		push_error("Impossible de lire la carte : %s" % chemin)
		return null
	var json = JSON.parse_string(texte)   # renvoie un Dictionary, ou null en cas d'erreur
	if json == null:
		push_error("JSON invalide : %s" % chemin)
		return null

	var c := DonneesCarte.new()
	c.largeur = int(json["largeur"])
	c.hauteur = int(json["hauteur"])
	c.terrain = PackedStringArray(json["terrain"])
	# En JSON, tous les nombres sont lus comme des décimaux (float) : on les convertit en entiers.
	for v in json["foret"]:
		c.foret.append(int(v))
	for v in json["relief"]:
		c.relief.append(int(v))
	c.depart = Vector2i(int(json["depart"][0]), int(json["depart"][1]))
	var cibles: Dictionary = json.get("cibles_rivaux", {})
	for nation in cibles:
		c.cibles_rivaux[nation] = Vector2i(int(cibles[nation][0]), int(cibles[nation][1]))
	var regions: Dictionary = json.get("regions_tribus", {})
	for tribu in regions:
		c.regions_tribus[tribu] = Vector2(float(regions[tribu][0]), float(regions[tribu][1]))
	# Au début, rien n'est aménagé : deux tableaux remplis de zéros.
	c.laboure.resize(c.largeur * c.hauteur)
	c.route.resize(c.largeur * c.hauteur)
	c.laboure.fill(0)
	c.route.fill(0)
	c.tracer_fleuves(c.largeur * 7919 + c.hauteur)
	return c


## Indice d'une case dans les tableaux à plat. Les coordonnées hors carte sont
## ramenées au bord le plus proche (pratique pour regarder les voisins sans tests).
func indice(x: int, y: int) -> int:
	x = clampi(x, 0, largeur - 1)
	y = clampi(y, 0, hauteur - 1)
	return y * largeur + x


func terrain_en(x: int, y: int) -> String:
	return terrain[indice(x, y)]


func foret_en(x: int, y: int) -> bool:
	return foret[indice(x, y)] == 1


## Défricher (par exemple quand on fonde une colonie dans une forêt).
func retirer_foret(x: int, y: int) -> void:
	foret[indice(x, y)] = 0
	# Les chênes et le gibier disparaissent avec la forêt.
	var r := ressource_en(x, y)
	if r > 0 and Regles.RESSOURCES[r]["bien"] in ["Bois", "Fourrures"]:
		ressource[indice(x, y)] = 0


func laboure_en(x: int, y: int) -> bool:
	return laboure[indice(x, y)] == 1


func labourer(x: int, y: int) -> void:
	laboure[indice(x, y)] = 1


func route_en(x: int, y: int) -> bool:
	return dans_la_carte(x, y) and route[indice(x, y)] == 1


func poser_route(x: int, y: int) -> void:
	route[indice(x, y)] = 1


func relief_en(x: int, y: int) -> int:
	return relief[indice(x, y)]


func fleuve_en(x: int, y: int) -> int:
	if fleuve.size() != largeur * hauteur or not dans_la_carte(x, y):
		return 0
	return fleuve[indice(x, y)] & 3


## Les bras du fleuve de cette case : un bit par voisin « en croix » (bit i = CROIX[i])
## vers lequel le cours continue — case suivante, case précédente, embouchure ou confluent.
## 0 : pas de fleuve, ou une vieille sauvegarde qui ne les connaît pas.
func fleuve_bras(x: int, y: int) -> int:
	if fleuve.size() != largeur * hauteur or not dans_la_carte(x, y):
		return 0
	return (fleuve[indice(x, y)] >> 2) & 15


## Relie deux cases voisines d'un même cours d'eau : chacune reçoit un bras vers l'autre.
func _relier_fleuve(a: Vector2i, b: Vector2i) -> void:
	var i := CROIX.find(b - a)
	var j := CROIX.find(a - b)
	if dans_la_carte(a.x, a.y):
		fleuve[indice(a.x, a.y)] |= 1 << (2 + i)
	if dans_la_carte(b.x, b.y):
		fleuve[indice(b.x, b.y)] |= 1 << (2 + j)


## Les quatre voisins « en croix » : les fleuves ne coulent qu'en ligne droite ou en
## tournant à angle droit (c'est plus simple à dessiner, case par case).
const CROIX := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## TRACE LES FLEUVES (une fois, à la création de la carte). Chaque fleuve naît dans les
## collines (ou loin à l'intérieur des terres) et descend vers la mer : à chaque pas,
## il va vers une case plus proche de la côte. Au bout de quelques cases, la rivière
## devient un grand fleuve. Deux fleuves qui se rencontrent se rejoignent.
func tracer_fleuves(graine: int) -> void:
	fleuve.resize(largeur * hauteur)
	fleuve.fill(0)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = graine + 77
	# 1. La distance de chaque case de terre à la mer (en pas « en croix »).
	var distance := PackedInt32Array()
	distance.resize(largeur * hauteur)
	distance.fill(9999)
	var file: Array[Vector2i] = []
	for y in hauteur:
		for x in largeur:
			if est_eau(x, y):
				distance[indice(x, y)] = 0
				file.append(Vector2i(x, y))
	var lecture := 0
	var terres := 0
	while lecture < file.size():
		var c := file[lecture]
		lecture += 1
		for d in CROIX:
			var v: Vector2i = c + d
			if dans_la_carte(v.x, v.y) and distance[indice(v.x, v.y)] > distance[indice(c.x, c.y)] + 1:
				distance[indice(v.x, v.y)] = distance[indice(c.x, c.y)] + 1
				file.append(v)
	# 2. Les sources possibles : dans les collines, ou loin de la côte.
	var sources: Array[Vector2i] = []
	for y in range(1, hauteur - 1):
		for x in largeur:
			if est_eau(x, y) or terrain_en(x, y) == "arctique":
				continue
			terres += 1
			var loin := distance[indice(x, y)]
			if loin >= 4 and relief_en(x, y) < 2 and (relief_en(x, y) == 1 or loin >= 6):
				sources.append(Vector2i(x, y))
	# (On mélange avec notre propre hasard : la même graine donne les mêmes fleuves.)
	for i in range(sources.size() - 1, 0, -1):
		var j := hasard.randi_range(0, i)
		var t := sources[i]
		sources[i] = sources[j]
		sources[j] = t
	var nombre_max := maxi(2, terres / 150)
	var nombre := 0
	for s in sources:
		if nombre >= nombre_max:
			break
		if _fleuve_proche(s, 3):
			continue
		var trajet: Array[Vector2i] = [s]
		var c := s
		var rejoint := false
		var de_cote := false          # le pas précédent était-il un pas de côté ?
		while distance[indice(c.x, c.y)] > 1 and trajet.size() < 80:
			var choix: Array[Vector2i] = []       # les cases qui descendent vers la mer
			var cotes: Array[Vector2i] = []       # celles qui restent à la même distance
			for d in CROIX:
				var v: Vector2i = c + d
				if not dans_la_carte(v.x, v.y) or est_eau(v.x, v.y) or v in trajet:
					continue
				if relief_en(v.x, v.y) == 2:
					continue
				var ecart := distance[indice(v.x, v.y)] - distance[indice(c.x, c.y)]
				if ecart < 0:
					choix.append(v)
				elif ecart == 0:
					cotes.append(v)
			if choix.is_empty():
				break
			# De temps en temps, un pas de côté (jamais deux de suite) : le fleuve serpente
			# au lieu de filer tout droit vers la côte.
			var liste := choix
			if not cotes.is_empty() and not de_cote and hasard.randf() < 0.3:
				liste = cotes
			de_cote = liste == cotes
			var suivante: Vector2i = liste[hasard.randi_range(0, liste.size() - 1)]
			trajet.append(suivante)
			c = suivante
			if fleuve_en(c.x, c.y) > 0:
				rejoint = true             # il se jette dans un autre fleuve
				break
		# Une rivière qui n'atteint ni la mer ni un autre fleuve, ou trop courte : non.
		if trajet.size() < 4 or (distance[indice(c.x, c.y)] > 1 and not rejoint):
			continue
		for k in trajet.size():
			var p: Vector2i = trajet[k]
			var niveau := 2 if k >= 7 or (rejoint and k == trajet.size() - 1) else 1
			var ici := indice(p.x, p.y)
			fleuve[ici] = (fleuve[ici] & ~3) | maxi(fleuve[ici] & 3, niveau)
			if k > 0:
				_relier_fleuve(trajet[k - 1], p)     # le cours, case après case
		# L'embouchure : une seule, vers une case de mer voisine.
		if not rejoint:
			for d in CROIX:
				if dans_la_carte(c.x + d.x, c.y + d.y) and est_eau(c.x + d.x, c.y + d.y):
					_relier_fleuve(c, c + d)
					break
		nombre += 1


func _fleuve_proche(c: Vector2i, rayon: int) -> bool:
	for dy in range(-rayon, rayon + 1):
		for dx in range(-rayon, rayon + 1):
			if fleuve_en(c.x + dx, c.y + dy) > 0:
				return true
	return false


## Un tour d'exploitation du filon d'argent de cette case. Rend vrai s'il est épuisé
## (la ressource disparaît alors de la carte).
func exploiter_filon(x: int, y: int) -> bool:
	var k := indice(x, y)
	var reste: int = filons.get(k, RESERVE_FILON) - 1
	if reste > 0:
		filons[k] = reste
		return false
	filons.erase(k)
	ressource[k] = 0
	return true


## Tours d'exploitation qui restent au filon de cette case.
func reserve_filon(x: int, y: int) -> int:
	return filons.get(indice(x, y), RESERVE_FILON)


func ressource_en(x: int, y: int) -> int:
	if ressource.size() != largeur * hauteur:
		return 0
	return ressource[indice(x, y)]


## Les ressources PRÉCIEUSES (0.19.0) : les cultures et les filons, qui font la richesse
## d'une colonie. Elles sont plus fréquentes que les chênes et le gibier, et on peut en
## découvrir en défrichant.
const BIENS_PRECIEUX := ["Tabac", "Coton", "Sucre", "Minerai", "Argent"]
## Chance qu'un défrichage révèle une ressource précieuse (tabac sauvage, filon…).
const CHANCE_DECOUVERTE := 0.3


## Les ressources qui auraient un sens sur cette case : celles dont le bien y est déjà
## produit (du tabac là où pousse le tabac, du poisson sur l'océan près des côtes…).
## « precieuses_seulement » : seulement les cultures et les filons.
func ressources_possibles(x: int, y: int, precieuses_seulement := false) -> Array[int]:
	var possibles: Array[int] = []
	var t := terrain_en(x, y)
	if t == "ocean":
		if precieuses_seulement:
			return possibles
		# Le poisson : sur l'océan, seulement à deux pas d'une côte.
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if not est_eau(x + dx, y + dy):
					possibles.append(1)
					return possibles
	elif not t in EAUX:
		var rendement := Regles.rendement_case(self, x, y)
		for k in range(2, Regles.RESSOURCES.size()):
			var bien: String = Regles.RESSOURCES[k]["bien"]
			if precieuses_seulement and not bien in BIENS_PRECIEUX:
				continue
			# Chênes et gibier : seulement dans une vraie forêt (pas sur des collines
			# ou des montagnes boisées, où l'on ne voit pas d'arbres).
			if bien in ["Bois", "Fourrures"] and relief_en(x, y) > 0:
				continue
			# Un filon de minerai : seulement dans les collines et les montagnes, comme dans
			# l'original (un désert, une toundra ou un marais donnent un peu de minerai,
			# mais on n'y trouve pas de filon).
			if bien == "Minerai" and relief_en(x, y) == 0:
				continue
			if rendement.has(bien):
				possibles.append(k)
	return possibles


## Sème les ressources sur la carte (une fois, à la création) : sur chaque case, de temps
## en temps une ressource qui y a un sens, jamais deux côte à côte. Depuis la 0.19.0, il y
## en a davantage, surtout des précieuses (tabac, coton, canne, minerai, argent) : une case
## qui peut en porter une en reçoit une une fois sur dix, et quand le choix existe, les
## précieuses passent trois fois sur quatre devant les chênes et le gibier.
## 0.27.0 : les CULTURES sauvages (canne à sucre, tabac, coton) ne poussent que sur une
## terre dégagée de leur terrain, et ces terres sont rares (la plupart sont boisées) : on
## n'en voyait que 3 ou 4 de canne par carte, souvent loin. Une terre dégagée qui peut
## porter une culture en reçoit maintenant une une fois sur quatre. Et une culture peut
## aussi se cacher SOUS LA FORÊT d'une terre plate de son terrain (de la canne dans une
## savane boisée…) : elle compte une fois la forêt défrichée.
const CHANCE_CULTURE := 0.25

func placer_ressources(graine: int) -> void:
	ressource.resize(largeur * hauteur)
	ressource.fill(0)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = graine
	for y in range(1, hauteur - 1):
		for x in range(largeur):
			var possibles := ressources_possibles(x, y)
			if possibles.is_empty():
				continue
			var precieuses: Array[int] = []
			var culture := false
			for k in possibles:
				if Regles.RESSOURCES[k]["bien"] in BIENS_PRECIEUX:
					precieuses.append(k)
				if Regles.RESSOURCES[k]["bien"] in Regles.CULTURES:
					culture = true
			# La culture cachée sous la forêt : une possibilité de plus, à égalité avec les
			# chênes et le gibier (pas devant eux : la forêt garde surtout son gibier).
			var cachee := culture_sous_foret(x, y)
			if cachee > 0:
				possibles.append(cachee)
			var chance := CHANCE_CULTURE if culture else (0.10 if not precieuses.is_empty() else 0.07)
			if hasard.randf() > chance:
				continue
			# Pas deux ressources côte à côte.
			if _ressource_autour(x, y, 1):
				continue
			var choix := precieuses if not precieuses.is_empty() and hasard.randf() < 0.75 else possibles
			ressource[indice(x, y)] = choix[hasard.randi_range(0, choix.size() - 1)]


## La culture sauvage qui peut se cacher sous la forêt de (x, y) : celle de son terrain,
## sur une terre plate et boisée (canne à sucre dans une savane ou un marécage boisés,
## tabac dans un herbage, coton dans une plaine ou une prairie). 0 s'il n'y en a pas.
func culture_sous_foret(x: int, y: int) -> int:
	if not foret_en(x, y) or relief_en(x, y) > 0:
		return 0
	var bien: String = Regles.TERRAINS.get(terrain_en(x, y), {}).get("bien", "")
	if not bien in Regles.CULTURES:
		return 0
	for k in range(1, Regles.RESSOURCES.size()):
		if Regles.RESSOURCES[k].get("bien", "") == bien:
			return k
	return 0


## Une culture qui attend sous les arbres : elle ne donne rien tant qu'on n'a pas défriché.
func ressource_sous_foret(x: int, y: int) -> bool:
	var r := ressource_en(x, y)
	return r > 0 and foret_en(x, y) and Regles.RESSOURCES[r]["bien"] in Regles.CULTURES


## Une ressource à « rayon » cases ou moins de (x, y) ?
func _ressource_autour(x: int, y: int, rayon: int) -> bool:
	for dy in range(-rayon, rayon + 1):
		for dx in range(-rayon, rayon + 1):
			if (dx != 0 or dy != 0) and dans_la_carte(x + dx, y + dy) and ressource_en(x + dx, y + dy) > 0:
				return true
	return false


## Une SURPRISE en défrichant (0.19.0) : une fois sur trois environ, la terre dégagée
## révèle une ressource précieuse qui a un sens ici (tabac sauvage sur un herbage, coton
## sur une prairie, un filon dans le désert…). Renvoie son numéro, ou 0. La case doit
## déjà être défrichée (retirer_foret) : c'est le rendement SANS la forêt qui compte.
func decouvrir_ressource(x: int, y: int, tirage: float, choix: float) -> int:
	if ressource_en(x, y) > 0 or tirage >= CHANCE_DECOUVERTE:
		return 0
	var possibles := ressources_possibles(x, y, true)
	if possibles.is_empty():
		return 0
	var k: int = possibles[mini(int(choix * possibles.size()), possibles.size() - 1)]
	ressource[indice(x, y)] = k
	return k


## Retire les chênes et le gibier posés sur des collines ou des montagnes (les premières
## parties avec ressources en avaient : on corrige leurs sauvegardes au chargement).
func nettoyer_ressources() -> void:
	for i in ressource.size():
		var r := ressource[i]
		if r <= 0:
			continue
		var bien: String = Regles.RESSOURCES[r]["bien"]
		if relief[i] > 0 and bien in ["Bois", "Fourrures"]:
			ressource[i] = 0
		elif relief[i] == 0 and bien == "Minerai":    # (0.26.0 : un filon hors du relief)
			ressource[i] = 0


func est_eau(x: int, y: int) -> bool:
	return terrain_en(x, y) in EAUX


func dans_la_carte(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < largeur and y < hauteur
