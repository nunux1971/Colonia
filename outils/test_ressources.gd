## TEST « des terres plus riches » (0.19.0) :
##   - les nouvelles cartes ont plus de ressources précieuses (tabac, coton, canne,
##     minerai, argent) qu'avec l'ancienne règle, et jamais deux côte à côte ;
##   - un défrichage révèle parfois une ressource précieuse qui a un sens à cet endroit.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_ressources.tscn (F6).
extends Node

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


## Le nombre de ressources précieuses de la carte, et de ressources en tout.
func _compter(carte: DonneesCarte) -> Vector2i:
	var precieuses := 0
	var toutes := 0
	for i in carte.ressource.size():
		var r := carte.ressource[i]
		if r > 0:
			toutes += 1
			if Regles.RESSOURCES[r]["bien"] in DonneesCarte.BIENS_PRECIEUX:
				precieuses += 1
	return Vector2i(precieuses, toutes)


## L'ANCIENNE règle (0.18), pour comparer : 7 % des cases possibles, pas à moins de 3 cases,
## sans préférence.
func _ancienne_regle(carte: DonneesCarte, graine: int) -> void:
	carte.ressource.fill(0)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = graine
	for y in range(1, carte.hauteur - 1):
		for x in range(carte.largeur):
			var possibles := carte.ressources_possibles(x, y)
			if possibles.is_empty() or hasard.randf() > 0.07:
				continue
			if carte._ressource_autour(x, y, 2):
				continue
			carte.ressource[carte.indice(x, y)] = possibles[hasard.randi_range(0, possibles.size() - 1)]


func _ready() -> void:
	var jeu: Jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await get_tree().process_frame
	var carte := jeu.carte

	# --- la nouvelle règle contre l'ancienne, sur la même carte, avec 5 graines
	var nouvelles := 0
	var anciennes := 0
	var cote_a_cote := 0
	var minerai_a_plat := 0
	var minerai_en_relief := 0
	var cannes := 0
	for graine in [11, 22, 33, 44, 55]:
		carte.placer_ressources(graine)
		nouvelles += _compter(carte).x
		for y in carte.hauteur:
			for x in carte.largeur:
				if carte.ressource_en(x, y) > 0 and carte._ressource_autour(x, y, 1):
					cote_a_cote += 1
				if carte.ressource_en(x, y) > 0 and Regles.RESSOURCES[carte.ressource_en(x, y)]["bien"] == "Sucre":
					cannes += 1
				if carte.ressource_en(x, y) > 0 and Regles.RESSOURCES[carte.ressource_en(x, y)]["bien"] == "Minerai":
					if carte.relief_en(x, y) == 0:
						minerai_a_plat += 1
					else:
						minerai_en_relief += 1
		_ancienne_regle(carte, graine)
		anciennes += _compter(carte).x
	print("  ressources précieuses (5 cartes) : %d avant, %d maintenant" % [anciennes, nouvelles])
	verifier("au moins moitié plus de ressources précieuses", nouvelles >= anciennes * 3 / 2,
			"%d contre %d" % [nouvelles, anciennes])
	verifier("jamais deux ressources côte à côte", cote_a_cote == 0, str(cote_a_cote))
	# 0.27.0 : la canne à sucre était bien trop rare (3 ou 4 par carte).
	print("  canne à sucre (5 cartes) : %d" % cannes)
	verifier("de la canne à sucre sur chaque carte (au moins 8 en moyenne)", cannes >= 8 * 5, "%d sur 5 cartes" % cannes)
	# Une culture sous la forêt n'est cultivable qu'une fois la forêt défrichée.
	carte.placer_ressources(11)              # (la boucle a fini sur l'ancienne règle)
	var sous_bois := Vector2i(-1, -1)
	for y in range(1, carte.hauteur - 1):
		for x in carte.largeur:
			if sous_bois == Vector2i(-1, -1) and carte.ressource_sous_foret(x, y):
				sous_bois = Vector2i(x, y)
	verifier("des cultures cachées sous la forêt", sous_bois != Vector2i(-1, -1))
	if sous_bois != Vector2i(-1, -1):
		var bien: String = Regles.RESSOURCES[carte.ressource_en(sous_bois.x, sous_bois.y)]["bien"]
		verifier("… qui ne donnent rien tant que c'est boisé",
				not Regles.rendement_case(carte, sous_bois.x, sous_bois.y).has(bien))
		carte.retirer_foret(sous_bois.x, sous_bois.y)
		verifier("… et donnent double une fois défrichées", not carte.ressource_sous_foret(sous_bois.x, sous_bois.y)
				and int(Regles.rendement_case(carte, sous_bois.x, sous_bois.y).get(bien, 0)) >= 4,
				str(Regles.rendement_case(carte, sous_bois.x, sous_bois.y)))
	verifier("les filons de minerai : seulement en collines et montagnes", minerai_a_plat == 0 and minerai_en_relief > 0,
			"%d à plat, %d en relief" % [minerai_a_plat, minerai_en_relief])
	# Une vieille sauvegarde avec un filon en plaine : il disparaît au chargement.
	var plat := Vector2i(-1, -1)
	for y in range(1, carte.hauteur - 1):
		for x in carte.largeur:
			if plat == Vector2i(-1, -1) and not carte.est_eau(x, y) and carte.relief_en(x, y) == 0:
				plat = Vector2i(x, y)
	carte.ressource[carte.indice(plat.x, plat.y)] = Regles.RESSOURCES.find(
			Regles.RESSOURCES.filter(func(r: Dictionary) -> bool: return r.get("bien", "") == "Minerai")[0])
	carte.nettoyer_ressources()
	verifier("un ancien filon en plaine disparaît au chargement", carte.ressource_en(plat.x, plat.y) == 0)

	# --- la surprise du défrichage, sur un herbage boisé (le tabac y pousse)
	var ici := Vector2i(-1, -1)
	for y in range(2, carte.hauteur - 2):
		for x in range(2, carte.largeur - 2):
			if ici == Vector2i(-1, -1) and carte.terrain_en(x, y) == "herbage" and carte.relief_en(x, y) == 0:
				ici = Vector2i(x, y)
	verifier("un herbage sur la carte", ici != Vector2i(-1, -1))
	if ici != Vector2i(-1, -1):
		var k := carte.indice(ici.x, ici.y)
		carte.ressource[k] = 0
		carte.foret[k] = 1
		carte.retirer_foret(ici.x, ici.y)
		verifier("un tirage malchanceux : pas de surprise",
				carte.decouvrir_ressource(ici.x, ici.y, 0.95, 0.0) == 0 and carte.ressource_en(ici.x, ici.y) == 0)
		var trouvee := carte.decouvrir_ressource(ici.x, ici.y, 0.0, 0.0)
		verifier("un tirage chanceux : une ressource précieuse", trouvee > 0 \
				and Regles.RESSOURCES[trouvee]["bien"] in DonneesCarte.BIENS_PRECIEUX, str(trouvee))
		verifier("… qui a un sens ici (du tabac sur un herbage)", trouvee > 0 and Regles.RESSOURCES[trouvee]["bien"] == "Tabac",
				Regles.RESSOURCES[trouvee].get("nom", "?") if trouvee > 0 else "rien")
		verifier("… avec son article pour le message", Regles.RESSOURCES[trouvee].get("un", "") == "du tabac sauvage")
		verifier("une case qui a déjà sa ressource ne change pas", carte.decouvrir_ressource(ici.x, ici.y, 0.0, 0.0) == 0)

	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()
