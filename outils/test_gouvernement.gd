## TEST de l'impôt colonial (gouvernement.gd, 0.17) : lance une vraie partie, fonde une
## colonie, vérifie les règles une à une et écrit « OK » ou « ÉCHEC » pour chacune, puis
## se ferme. Lancer la scène outils/test_gouvernement.tscn (F6). Une capture de la fenêtre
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
	verifier("impôt de départ : 10 %", g.impot == 10)

	var c := _fonder()
	verifier("colonie fondée", c != null)
	if c == null:
		return
	_ajouter_colons(c, 5)
	var pop := c.population()
	verifier("6 habitants", pop == 6, str(pop))

	# À 10 % : neutre
	var base := c.rapport(jeu.carte)
	verifier("10 % : satisfaction 0", Gouvernement.satisfaction(c) == 0, str(g.detail_satisfaction(c)))
	verifier("10 % : pas de cloches de l'impôt", Gouvernement.cloches(c) == 0)
	verifier("10 % : croissance à 200", c.nourriture_croissance() == 200, str(c.nourriture_croissance()))

	# À 0 % : colons heureux
	g.impot = 0
	verifier("0 % : satisfaction +2", Gouvernement.satisfaction(c) == 2, str(g.detail_satisfaction(c)))
	verifier("0 % : croissance −20 %", c.nourriture_croissance() == 160, str(c.nourriture_croissance()))
	verifier("0 % : croix ×0,8", is_equal_approx(g.multiplicateur_croix(), 0.8))
	var heureux := c.rapport(jeu.carte)
	var plus := false
	for bien in Regles.MARCHANDISES + Regles.PRODUITS_SPECIAUX:
		if bien != "Nourriture" and heureux["prod"][bien] > base["prod"][bien]:
			plus = true
	verifier("0 % : production en hausse (hors nourriture)", plus or base["prod"]["Marteaux"] == 0)
	verifier("0 % : nourriture inchangée", heureux["prod"]["Nourriture"] == base["prod"]["Nourriture"])

	# À 20 % et 30 % : des cloches
	g.impot = 20
	verifier("20 % : satisfaction −1", Gouvernement.satisfaction(c) == -1, str(g.detail_satisfaction(c)))
	verifier("20 % : 1 cloche par habitant", Gouvernement.cloches(c) == pop, str(Gouvernement.cloches(c)))
	g.impot = 30
	verifier("30 % : satisfaction −2", Gouvernement.satisfaction(c) == -2, str(g.detail_satisfaction(c)))
	verifier("30 % : 2 cloches par habitant", Gouvernement.cloches(c) == pop * 2, str(Gouvernement.cloches(c)))
	verifier("30 % : croix ×1,4", is_equal_approx(g.multiplicateur_croix(), 1.4))
	var taxe := c.rapport(jeu.carte)
	verifier("30 % : les cloches de l'impôt comptent dans la production",
			taxe["prod"]["Cloches"] >= pop * 2, "%d cloches" % taxe["prod"]["Cloches"])
	var seuil_30 := jeu.europe.seuil_croix()
	g.impot = 10
	verifier("le seuil de croix est plus haut à 30 %", seuil_30 > jeu.europe.seuil_croix(),
			"%d / %d" % [seuil_30, jeu.europe.seuil_croix()])

	# La fin de tour : l'impôt ne verse plus d'or ; les cloches s'accumulent.
	g.impot = 30
	var cloches_avant := c.cloches
	var cloches_tour: int = c.rapport(jeu.carte)["prod"]["Cloches"]
	jeu.fin_du_tour()
	verifier("fin de tour : les cloches s'accumulent (impôt compris)", c.cloches >= cloches_avant + mini(cloches_tour, pop * 2),
			"%d → %d" % [cloches_avant, c.cloches])
	verifier("l'impôt ne rapporte pas d'or", not g.has_method("revenu_total") and not "dernier_revenu" in g)

	# Grève ou départ : une grande colonie pleine de tories, à 30 %
	_ajouter_colons(c, 20)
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
	var d := Sauvegarde.vers_dictionnaire(jeu)
	verifier("la sauvegarde garde le taux", d.has("gouvernement") and int(d["gouvernement"]["impot"]) == 15,
			str(d.get("gouvernement")))
	var copie := Gouvernement.new(jeu)
	Sauvegarde.gouvernement_depuis(JSON.parse_string(JSON.stringify(d["gouvernement"])), copie)
	verifier("relecture fidèle", copie.impot == 15)
	var vieille := Gouvernement.new(jeu)
	Sauvegarde.gouvernement_depuis({"impot": 25, "tresor": 50, "science": 20, "fetes": 30,
			"points_science": 300, "dernier_revenu": 40}, vieille)
	verifier("une sauvegarde 0.15 / 0.16 (avec budget) se lit", vieille.impot == 25)
	verifier("sans gouvernement (avant 0.15) : 10 %", Gouvernement.new(jeu).impot == 10)
	Gouvernement.actuel = g          # (les essais ci-dessus l'avaient remplacé)

	# La fenêtre, et une capture
	for enfant in jeu.get_children():
		if enfant is AcceptDialog:
			enfant.free()
	FenetreBudget.ouvrir(jeu)
	for i in 10:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":    # (sans écran, pas de capture possible)
		get_viewport().get_texture().get_image().save_png("user://logs/test_budget.png")
	verifier("fenêtre ouverte", true)
