## TEST « le rythme des rivaux » (0.18.0) : 60 tours au niveau Découvreur, où les nations
## rivales doivent s'installer lentement et loin de nous. Seuls les rivaux jouent (et le
## calendrier avance). On vérifie : peu de colonies, au moins 25 tours entre deux
## fondations, aucune à moins de 7 cases de notre colonie, aucun corsaire avant le tour 50,
## et leurs colonies de départ à 16 cases au moins de notre point de départ.
## Puis les mêmes 60 tours en Conquistador, pour comparer (rien n'y change).
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_rythme_rivaux.tscn (F6).
extends Node

const DECOUVREUR := 1
const CONQUISTADOR := 3

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	var avant := Regles.difficulte
	var parametres_avant: Dictionary = Jeu.parametres.duplicate()
	var bilan_facile: Dictionary = await _partie(DECOUVREUR)
	var bilan_normal: Dictionary = await _partie(CONQUISTADOR)
	Regles.difficulte = avant
	Jeu.parametres = parametres_avant
	verifier("Découvreur : moins de colonies rivales qu'en Conquistador (ou autant)",
			bilan_facile["colonies"] <= bilan_normal["colonies"],
			"%d contre %d" % [bilan_facile["colonies"], bilan_normal["colonies"]])
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


## Une partie neuve à ce niveau ; 60 tours des rivaux. Renvoie un petit bilan.
func _partie(niveau: int) -> Dictionary:
	# (Le jeu prend la difficulté dans Jeu.parametres en démarrant, comme depuis l'écran
	# de titre : la régler seulement dans Regles serait écrasé.)
	Jeu.parametres["difficulte"] = niveau
	Regles.difficulte = niveau
	var nom_niveau: String = Regles.DIFFICULTES[niveau]["nom"]
	var jeu: Jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await get_tree().process_frame
	await get_tree().process_frame
	var notre := _fonder_notre_colonie(jeu)
	verifier("%s : notre colonie est fondée" % nom_niveau, notre != null)
	var ecart_min := int(Regles.reglage_ou("distance_rivaux", 3))
	var delai_min := int(Regles.reglage_ou("fondation_rivaux", 0))
	var corsaires_des := int(Regles.reglage_ou("corsaires_des", 0))

	var connues := {}                      # colonie rivale → tour de fondation
	var loin := int(Regles.reglage_ou("depart_rivaux", 6))
	var departs := PackedStringArray()
	var depart_trop_pres := 0
	for c in jeu.colonies_rivales:
		connues[c] = 0
		var d := Rivaux._distance(c.case, jeu.carte.depart)
		departs.append("%s %d" % [c.nom, d])
		if d < loin:
			depart_trop_pres += 1
	# (Sur une carte sans côte assez loin, une nation peut revenir aux 6 cases : on
	# tolère une exception, pas davantage.)
	verifier("%s : les rivaux partent à %d cases au moins de notre départ" % [nom_niveau, loin],
			depart_trop_pres <= 1, ", ".join(departs))
	var fondations := {}                   # nation → tours de ses fondations
	var trop_pres := []
	var corsaire_tot := -1
	for t in range(1, 61):
		jeu.tour = t
		jeu.rivaux.tour()
		for c in jeu.colonies_rivales:
			if not connues.has(c):
				connues[c] = t
				if not fondations.has(c.proprietaire):
					fondations[c.proprietaire] = []
				fondations[c.proprietaire].append(t)
				if notre != null and Rivaux._distance(c.case, notre.case) < ecart_min:
					trop_pres.append("%s à %d cases" % [c.nom, Rivaux._distance(c.case, notre.case)])
		for u in jeu.unites_rivales:
			if u.type in ["corsaire", "fregate"] and corsaire_tot < 0:
				corsaire_tot = t

	# Le bilan.
	var par_nation := PackedStringArray()
	for nation in Regles.nations_rivales():
		par_nation.append("%s %d" % [nation, jeu.rivaux.colonies_de(nation).size()])
	print("  %s, tour 60 : %s ; fondations %s ; premier corsaire : %s" % [nom_niveau, ", ".join(par_nation),
			str(fondations), "aucun" if corsaire_tot < 0 else "tour %d" % corsaire_tot])
	verifier("%s : aucune colonie rivale à moins de %d cases de la nôtre" % [nom_niveau, ecart_min],
			trop_pres.is_empty(), ", ".join(trop_pres))
	var trop_vite := PackedStringArray()
	for nation in fondations:
		var tours: Array = fondations[nation]
		var precedente := 0                # (leur première colonie est fondée au tour 0)
		for t in tours:
			if t - precedente < delai_min:
				trop_vite.append("%s : tours %d puis %d" % [nation, precedente, t])
			precedente = t
	verifier("%s : au moins %d tours entre deux fondations" % [nom_niveau, delai_min], trop_vite.is_empty(),
			", ".join(trop_vite))
	verifier("%s : aucun corsaire avant le tour %d" % [nom_niveau, corsaires_des],
			corsaire_tot < 0 or corsaire_tot >= corsaires_des, "tour %d" % corsaire_tot)
	if niveau == DECOUVREUR:
		for nation in Regles.nations_rivales():
			var n := jeu.rivaux.colonies_de(nation).size()
			verifier("Découvreur : %s n'a pas plus de 3 colonies au tour 60" % nation, n <= 3, str(n))

	var bilan := {"colonies": jeu.colonies_rivales.size()}
	jeu.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return bilan


## Notre colonie, sur la terre la plus proche du point de départ (un colon y fonde).
func _fonder_notre_colonie(jeu: Jeu) -> Colonie:
	var meilleure := Vector2i(-1, -1)
	var distance := 99999
	for y in range(3, jeu.carte.hauteur - 3):
		for x in range(3, jeu.carte.largeur - 3):
			var v := Vector2i(x, y)
			if jeu.rivaux._site_possible(v) and jeu.colonie_quelconque_en(v) == null \
					and jeu.unite_rivale_en(v) == null and Rivaux._distance(v, jeu.carte.depart) < distance:
				var libre := true
				for c in jeu.colonies_rivales:
					if Rivaux._distance(c.case, v) < 4:
						libre = false
				if libre:
					meilleure = v
					distance = Rivaux._distance(v, jeu.carte.depart)
	if meilleure == Vector2i(-1, -1):
		return null
	var colon := jeu.creer_unite("colon", meilleure)
	jeu._fonder_ici(colon)
	return jeu.colonie_en(meilleure)
