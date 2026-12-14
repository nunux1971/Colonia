## Les BONS ENDROITS POUR FONDER une colonie, éclairés sur la carte (une aide pour les
## débutants). Quand l'unité active est un colon hors d'une colonie — ou un navire qui
## porte des colons, avant la première colonie —, on note les cases autour d'elle et on
## entoure les trois meilleures : un anneau doré pour la meilleure, vert pour les autres.
##
## La note d'une case : la nourriture de ses voisines (pour faire vivre les colons), la
## moitié de leur meilleure autre production (bois, fourrures, coton…), un bonus pour
## une ressource (gibier, filon…) et pour le bord de mer (le commerce).
class_name SitesFondation
extends Node2D

const RAYON := 6                 # en cases, autour de l'unité active
const NOMBRE := 3                # combien d'endroits on montre

var sites: Array[Vector2i] = []


func calculer(jeu: Jeu) -> void:
	var anciens := sites.duplicate()
	sites.clear()
	var u := jeu.unite_active
	var montrer := u != null and Conseils.actifs() and jeu.colonies.size() < 3
	if montrer:
		if u.est_navire():
			# Un navire : seulement avant la première colonie, s'il porte des colons.
			montrer = jeu.colonies.is_empty() and u.cargaison.any(func(p: Unite) -> bool: return p.type == "colon")
		else:
			# Un colon ; avant la première colonie, toute unité de terre qui peut fonder
			# (le soldat et le pionnier du départ, par exemple).
			var peut_fonder := u.type == "colon" or (jeu.colonies.is_empty()
					and not u.type in ["chariot", "artillerie", "tresor"])
			montrer = peut_fonder and not u.est_a_bord() and jeu.colonie_en(u.case) == null
	if montrer:
		var notes := []                           # [note, case]
		for dy in range(-RAYON, RAYON + 1):
			for dx in range(-RAYON, RAYON + 1):
				var c: Vector2i = u.case + Vector2i(dx, dy)
				var n := note(jeu, c)
				if n > 0:
					notes.append([n, c])
		notes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for e in notes:
			if sites.size() >= NOMBRE:
				break
			# Pas deux anneaux collés : des endroits vraiment différents.
			var trop_pres := false
			for s in sites:
				if maxi(absi(s.x - e[1].x), absi(s.y - e[1].y)) < 2:
					trop_pres = true
			if not trop_pres:
				sites.append(e[1])
	if sites != anciens:
		queue_redraw()


## La note d'une case pour une colonie (0 : on ne peut pas, ou on ne sait pas, y fonder).
static func note(jeu: Jeu, c: Vector2i) -> float:
	var carte := jeu.carte
	if not carte.dans_la_carte(c.x, c.y) or carte.est_eau(c.x, c.y) or not jeu.brouillard.est_explore(c):
		return 0.0
	if jeu.raison_refus_site(c) != "" or jeu.existe_colonie_en(c):
		return 0.0
	var total := 0.0
	var cote := false
	for d in Colonie.VOISINES:
		var v: Vector2i = c + d
		if not carte.dans_la_carte(v.x, v.y):
			continue
		if not jeu.brouillard.est_explore(v):
			total += 1.0                         # inconnu : ni bon ni mauvais
			continue
		var r := Regles.rendement_case(carte, v.x, v.y)
		if carte.est_eau(v.x, v.y):
			cote = true
			total += r.get("Nourriture", 0) * 0.6   # la pêche demande des docks
			continue
		var autre := 0
		for bien in r:
			if bien != "Nourriture":
				autre = maxi(autre, r[bien])
		total += r.get("Nourriture", 0) + autre * 0.5
		if carte.ressource_en(v.x, v.y) > 0:
			total += 4.0
	if cote:
		total += 4.0
	return total


func _draw() -> void:
	var demi := RenduCarte.TAILLE / 2.0
	var eclat := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 300.0)
	for i in sites.size():
		var centre := Vector2(sites[i] * RenduCarte.TAILLE) + Vector2(demi, demi)
		var couleur := Color(1, 0.82, 0.2, eclat) if i == 0 else Color(0.45, 1, 0.4, eclat)
		draw_arc(centre, demi - 1, 0, TAU, 32, Color(0, 0, 0, 0.6), 4.0)
		draw_arc(centre, demi - 1, 0, TAU, 32, couleur, 2.0)


func _process(_delta: float) -> void:
	if not sites.is_empty():
		queue_redraw()                           # l'anneau « respire »
