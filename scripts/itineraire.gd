## ITINÉRAIRES : trouver le chemin d'une unité jusqu'à une case lointaine.
##
## On utilise AStarGrid2D, l'outil de Godot pour les grilles : on lui décrit la carte
## (cases interdites = « solides », cases chères = « poids » plus grand) et il calcule
## le chemin le moins coûteux avec l'algorithme A* (prononcer « A étoile »).
##
## Un navire ne va que sur l'eau et dans les ports de nos colonies ; une unité terrestre
## ne va que sur la terre. Pour la terre, le poids d'une case suit le coût de déplacement
## (forêt, colline, marais ×2, montagne ×3, route ÷3), comme dans jeu.gd.
class_name Itineraire
extends RefCounted


## Le chemin de « depart » à « arrivee », sans la case de départ.
## « ports » : les cases de nos colonies (un navire peut y entrer).
## Renvoie un tableau vide s'il n'existe aucun chemin.
## « bloquees » : cases interdites en plus (colonies et unités des rivaux).
static func chemin(carte: DonneesCarte, navire: bool, ports: Array[Vector2i],
		depart: Vector2i, arrivee: Vector2i, bloquees: Array[Vector2i] = []) -> Array[Vector2i]:
	var grille := AStarGrid2D.new()
	grille.region = Rect2i(0, 0, carte.largeur, carte.hauteur)
	grille.cell_size = Vector2(1, 1)
	# Les déplacements en diagonale sont permis, comme au clavier (pavé numérique).
	grille.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	# Avec les diagonales, la « distance » naturelle est celle du roi aux échecs.
	grille.default_compute_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	grille.default_estimate_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	grille.update()     # obligatoire après avoir réglé la région, avant de marquer les cases

	for y in carte.hauteur:
		for x in carte.largeur:
			var c := Vector2i(x, y)
			var eau := carte.est_eau(x, y)
			if navire:
				grille.set_point_solid(c, not eau and not c in ports)
			elif eau:
				grille.set_point_solid(c, true)
			else:
				grille.set_point_weight_scale(c, _poids_terre(carte, c, ports))
	for c in bloquees:
		grille.set_point_solid(c, true)
	# La case de départ ne doit jamais être bloquée (un navire au port, par exemple).
	grille.set_point_solid(depart, false)
	if grille.is_point_solid(arrivee):
		return []
	var trajet: Array[Vector2i] = grille.get_id_path(depart, arrivee)
	if trajet.size() <= 1:
		return []
	return trajet.slice(1)


## Poids d'une case de terre (1 = case dégagée).
static func _poids_terre(carte: DonneesCarte, c: Vector2i, ports: Array[Vector2i]) -> float:
	if carte.route_en(c.x, c.y) or carte.fleuve_en(c.x, c.y) > 0 or c in ports:
		return 1.0 / 3.0
	if carte.relief_en(c.x, c.y) == 2:
		return 3.0
	if carte.relief_en(c.x, c.y) == 1 or carte.foret_en(c.x, c.y):
		return 2.0
	if carte.terrain_en(c.x, c.y) in ["marais", "marecage"]:
		return 2.0
	return 1.0


## La case de haute mer la plus proche d'un navire, en ne passant que par l'eau.
## C'est un « parcours en largeur » : on explore les cases par cercles de plus en plus
## grands autour du départ ; la première case de haute mer trouvée est la plus proche.
## Renvoie (-1, -1) s'il n'y en a pas.
static func haute_mer_la_plus_proche(carte: DonneesCarte, depart: Vector2i) -> Vector2i:
	var vues := {depart: true}
	var a_voir: Array[Vector2i] = [depart]
	var i := 0
	while i < a_voir.size():
		var c := a_voir[i]
		i += 1
		if carte.terrain_en(c.x, c.y) == "haute_mer":
			return c
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var v := c + Vector2i(dx, dy)
				if carte.dans_la_carte(v.x, v.y) and not vues.has(v) and carte.est_eau(v.x, v.y):
					vues[v] = true
					a_voir.append(v)
	return Vector2i(-1, -1)
