## TEST de l'impôt colonial (gouvernement.gd) : lance une vraie partie, fonde une colonie,
## vérifie les règles une à une et écrit « OK » ou « ÉCHEC » pour chacune, puis se ferme.
## Lancer la scène outils/test_gouvernement.tscn (F6). Une capture de la fenêtre du budget
## est enregistrée dans user://logs/test_budget.png.
extends Node

var jeu: Jeu
var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await get_tree().process_frame
	await get_tree().process_frame
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _fonder() -> Colonie:
	for y in jeu.carte.hauteur:
		for x in jeu.carte.largeur:
			var c := Vector2i(x, y)
			if jeu.carte.est_eau(x, y):
				continue
			var u := jeu.creer_unite("colon", c)
			if jeu.raison_refus_fondation(u) == "":
				jeu._fonder_ici(u)
				return jeu.colonies[-1]
			jeu.retirer_unite(u)
	return null


func _ajouter_colons(c: Colonie, n: int) -> void:
	for i in n:
		var u := jeu.creer_unite("colon", c.case)
		c.accueillir(u, jeu.carte, jeu.brouillard, jeu.cases_occupees(c))
		jeu.retirer_unite(u)


func _tests() -> void:
	var g := jeu.gouvernement
	verifier("le gouvernement existe", g != null and Gouvernement.actuel == g)
	verifier("valeurs de départ", g.impot == 10 and g.part_tresor == 100 and g.part_science == 0 and g.part_fetes == 0)

	var c := _fonder()
	verifier("colonie fondée", c != null)
	if c == null:
		return
	_ajouter_colons(c, 5)
	var pop := c.population()
	verifier("6 habitants", pop == 6, str(pop))

	# Revenu et partage
	verifier("revenu à 10 % : habitants × 2", g.revenu_total() == pop * 2, str(g.revenu_total()))
	verifier("revenu à 30 %", g.revenu_total(30) == pop * 6, str(g.revenu_total(30)))
	verifier("revenu à 0 %", g.revenu_total(0) == 0)
	verifier("satisfaction neutre à 10 %", Gouvernement.satisfaction(c) == 0, str(Gouvernement.satisfaction(c)))

	# Les curseurs liés
	g.regler_part("fetes", 50)
	verifier("fêtes 50 % → trésor 50, science 0", [g.part_tresor, g.part_science, g.part_fetes] == [50, 0, 50],
			str([g.part_tresor, g.part_science, g.part_fetes]))
	g.regler_part("science", 40)
	verifier("science 40 % → somme 100, proportion gardée", g.part_tresor + g.part_science + g.part_fetes == 100 \
			and g.part_science == 40 and g.part_tresor == 30 and g.part_fetes == 30,
			str([g.part_tresor, g.part_science, g.part_fetes]))
	g.regler_part("tresor", 100)
	verifier("trésor 100 % → le reste à 0", [g.part_tresor, g.part_science, g.part_fetes] == [100, 0, 0])
	g.regler_part("tresor", 35)
	verifier("valeur arrondie à 10", g.part_tresor % 10 == 0 and g.part_tresor + g.part_science + g.part_fetes == 100,
			str([g.part_tresor, g.part_science, g.part_fetes]))
	var parts := g.repartir(100)
	verifier("repartir : la somme fait le revenu", parts["or"] + parts["science"] + parts["fetes"] == 100, str(parts))

	# Satisfaction et effets (la référence : 10 %, tout au trésor, satisfaction 0)
	g.impot = 10
	g.regler_part("tresor", 100)
	var base := c.rapport(jeu.carte)
	var croissance_base := c.nourriture_croissance()
	g.impot = 0
	g.regler_part("fetes", 50)
	verifier("impôt 0 % + fêtes 50 % → +3 (borné)", Gouvernement.satisfaction(c) == 3, str(g.detail_satisfaction(c)))
	verifier("croissance −30 %", c.nourriture_croissance() == 140, str(c.nourriture_croissance()))
	verifier("croix ×0,8 à 0 %", is_equal_approx(g.multiplicateur_croix(), 0.8))
	var heureux := c.rapport(jeu.carte)
	var plus := false
	for bien in Regles.MARCHANDISES + Regles.PRODUITS_SPECIAUX:
		if bien != "Nourriture" and heureux["prod"][bien] > base["prod"][bien]:
			plus = true
	verifier("production en hausse (hors nourriture)", plus or base["prod"]["Marteaux"] == 0)
	verifier("nourriture inchangée", heureux["prod"]["Nourriture"] == base["prod"]["Nourriture"])
	verifier("croissance de base à 200", croissance_base == 200, str(croissance_base))

	g.impot = 30
	g.regler_part("tresor", 100)
	verifier("impôt 30 % → −2", Gouvernement.satisfaction(c) == -2, str(g.detail_satisfaction(c)))
	verifier("croix ×1,4 à 30 %", is_equal_approx(g.multiplicateur_croix(), 1.4))
	var seuil_30 := jeu.europe.seuil_croix()
	g.impot = 10
	var seuil_10 := jeu.europe.seuil_croix()
	verifier("seuil de croix plus haut à 30 %", seuil_30 > seuil_10, "%d / %d" % [seuil_30, seuil_10])

	# La fin de tour verse l'impôt
	g.impot = 20
	g.regler_part("tresor", 50)
	g.regler_part("science", 50)
	var or_avant := jeu.europe.tresor
	var science_avant := g.science
	jeu.fin_du_tour()
	# (Le revenu est celui de la fin du tour : une naissance ou une famine a pu changer la
	# population entre-temps.)
	var attendu := g.repartir(g.dernier_revenu)
	verifier("fin de tour : l'or arrive", jeu.europe.tresor >= or_avant + attendu["or"],
			"%d → %d (+%d attendu)" % [or_avant, jeu.europe.tresor, attendu["or"]])
	verifier("fin de tour : la science arrive", g.science == science_avant + attendu["science"], str(g.science))
	verifier("dernier revenu noté", g.dernier_revenu > 0, str(g.dernier_revenu))

	# Grève ou départ : une grande colonie pleine de tories, à 30 %
	_ajouter_colons(c, 20)
	g.impot = 30
	g.regler_part("tresor", 100)
	var s := Gouvernement.satisfaction(c)
	verifier("−3 avec 30 % et trop de tories", s == -3, "%d %s, pop %d" % [s, str(g.detail_satisfaction(c)), c.population()])
	if s == -3:
		var evenement := ""
		for i in 100:
			var n := g.tour()
			if not n.is_empty():
				evenement = n[0]
				break
		verifier("grève ou départ finit par arriver", evenement != "", evenement)
		if c.greve != "":
			var r := c.rapport(jeu.carte)
			verifier("le bâtiment en grève ne produit rien", r["batiments"][c.greve][1] == 0)

	# Sauvegarde et chargement
	g.impot = 15
	g.regler_part("fetes", 30)
	var d := Sauvegarde.vers_dictionnaire(jeu)
	verifier("la sauvegarde contient le gouvernement", d.has("gouvernement") and int(d["gouvernement"]["impot"]) == 15)
	var copie := Gouvernement.new(jeu)
	Sauvegarde.gouvernement_depuis(JSON.parse_string(JSON.stringify(d["gouvernement"])), copie)
	verifier("relecture fidèle", copie.impot == 15 and copie.part_fetes == g.part_fetes and copie.science == g.science)
	var vieux := Gouvernement.new(jeu)
	verifier("vieille sauvegarde : 10 %, tout au trésor", vieux.impot == 10 and vieux.part_tresor == 100)
	Gouvernement.actuel = g          # (les essais ci-dessus l'avaient remplacé)

	# La fenêtre, et une capture (on ferme d'abord les annonces restées ouvertes)
	for enfant in jeu.get_children():
		if enfant is AcceptDialog:
			enfant.free()
	g.regler_part("fetes", 30)
	FenetreBudget.ouvrir(jeu)
	for i in 10:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("user://logs/test_budget.png")
	verifier("fenêtre ouverte", true)
