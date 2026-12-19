## TEST des listes sans glisser-déposer (0.17.0) : dans une colonie, placer un colon et
## charger un navire ; au port d'Europe, vendre et acheter. Tout est piloté comme à la
## manette (FenetreListe.deplacer / valider). Écrit « OK » ou « ÉCHEC », enregistre une
## capture (user://logs/test_listes.png), puis se ferme.
## Lancer la scène outils/test_listes.tscn (F6).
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
	for i in 3:
		await get_tree().process_frame
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _attendre(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _fermer_fenetres(n: Node) -> void:
	for enfant in n.get_children():
		if enfant is Window and not enfant is FenetreListe:
			enfant.free()


## Les textes des boutons de la liste active.
func _textes() -> Array:
	var l := FenetreListe.active
	if l == null:
		return []
	return l._boutons.map(func(b: Button) -> String: return b.text)


## Choisit dans la liste active le premier bouton dont le texte contient « morceau ».
func _choisir(morceau: String) -> bool:
	var l := FenetreListe.active
	if l == null:
		return false
	for i in l._boutons.size():
		if morceau in l._boutons[i].text and not l._boutons[i].disabled:
			l._aller_a(i)
			l.valider()
			return true
	return false


func _fonder() -> Colonie:
	for y in range(5, jeu.carte.hauteur - 5):
		for x in range(5, jeu.carte.largeur - 5):
			if jeu.carte.est_eau(x, y):
				continue
			var cote := false
			for d in Colonie.VOISINES:
				if jeu.carte.est_eau(x + d.x, y + d.y):
					cote = true
			if not cote:
				continue
			var u := jeu.creer_unite("colon", Vector2i(x, y))
			if jeu.raison_refus_fondation(u) == "":
				jeu._fonder_ici(u)
				return jeu.colonies[-1]
			jeu.retirer_unite(u)
	return null


func _tests() -> void:
	_fermer_fenetres(jeu)
	var c := _fonder()
	verifier("colonie côtière fondée", c != null)
	if c == null:
		return
	_fermer_fenetres(jeu)
	var portes := jeu.creer_unite("colon", c.case)
	var navire := jeu.creer_unite("caravelle", c.case)
	c.entrepot["Fourrures"] = 80
	jeu.ouvrir_colonie(c)
	await _attendre()
	_fermer_fenetres(jeu.ecran_colonie)

	# --- la roue de la colonie
	var ordres: Array = jeu.ecran_colonie.ordres_roue()
	var noms := ordres.map(func(o: Array) -> String: return o[0])
	verifier("la roue de la colonie", "Placer un colon…" in noms and "Charger / décharger…" in noms, ", ".join(noms))

	# --- placer le colon des portes
	jeu.ecran_colonie.liste_colons()
	await _attendre()
	verifier("la liste des colons s'ouvre", FenetreListe.active != null)
	var textes := _textes()
	verifier("le colon des portes y est", textes.any(func(t: String) -> bool: return "aux portes" in t), " | ".join(textes))
	FenetreListe.active.deplacer(1)
	FenetreListe.active.deplacer(-1)
	verifier("la croix se déplace dans la liste", FenetreListe.active._index == 0, str(FenetreListe.active._index))
	_choisir("aux portes")
	await _attendre()
	var postes := _textes()
	verifier("ses postes, avec leur production", postes.size() >= 3 and "+" in postes[0], " | ".join(postes.slice(0, 4)))
	var pop := c.population()
	# Une case s'il y en a une de libre (la carte change à chaque essai), sinon le premier poste.
	if not _choisir("Case "):
		_choisir("+")
	await _attendre(4)
	verifier("le colon entre et prend son poste", c.population() == pop + 1, "%d → %d" % [pop, c.population()])
	verifier("l'unité a quitté les portes", not is_instance_valid(portes) or not portes in jeu.unites)
	verifier("la liste des colons revient (pour enchaîner)", FenetreListe.active != null and "Placer un colon" in FenetreListe.active.title)
	if FenetreListe.active:
		FenetreListe.active.fermer()
	await _attendre()

	# --- déplacer un habitant vers la charpenterie
	jeu.ecran_colonie.liste_colons()
	await _attendre()
	_choisir("Colon")
	await _attendre()
	var vers_batiment := _choisir("charpentier") or _choisir("Scierie")
	await _attendre(4)
	verifier("un habitant passe à la charpenterie", vers_batiment and c.dans_batiment("charp").size() >= 1,
			str(c.dans_batiment("charp").size()))
	if FenetreListe.active:
		FenetreListe.active.fermer()
	await _attendre()

	# --- charger le navire
	jeu.ecran_colonie.liste_transports()
	await _attendre()
	var cargaison := _textes()
	verifier("la cargaison propose les fourrures", cargaison.any(func(t: String) -> bool: return "fourrures" in t),
			" | ".join(cargaison))
	await _attendre()
	if DisplayServer.get_name() != "headless":    # (sans écran, pas de capture possible)
		get_viewport().get_texture().get_image().save_png("user://logs/test_listes.png")
	_choisir("Charger 80 fourrures")
	await _attendre(4)
	verifier("80 fourrures à bord", navire.marchandises.size() == 1 and int(navire.marchandises[0]["quantite"]) == 80,
			str(navire.marchandises))
	verifier("l'entrepôt s'est vidé", c.entrepot["Fourrures"] == 0)
	verifier("la liste de cargaison revient", FenetreListe.active != null)
	_choisir("Décharger")
	await _attendre(4)
	verifier("décharger les remet à l'entrepôt", c.entrepot["Fourrures"] == 80 and navire.marchandises.is_empty())
	if FenetreListe.active:
		FenetreListe.active.fermer()
	jeu.ecran_colonie.fermer()
	await _attendre()

	# --- au port d'Europe : vendre, acheter
	navire.charger("Fourrures", 100)
	jeu.unites.erase(navire)
	navire.get_parent().remove_child(navire)
	jeu.europe.navires_au_port.append(navire)
	jeu.ouvrir_europe()
	await _attendre()
	_fermer_fenetres(jeu.ecran_europe)
	var roue_europe: Array = jeu.ecran_europe.ordres_roue().map(func(o: Array) -> String: return o[0])
	verifier("la roue du port", "Vendre la cargaison…" in roue_europe and "Acheter des marchandises…" in roue_europe,
			", ".join(roue_europe))
	var or_avant := jeu.europe.tresor
	jeu.ecran_europe.liste_vente()
	await _attendre()
	_choisir("Vendre 100 fourrures")
	await _attendre(4)
	verifier("la vente rapporte de l'or", jeu.europe.tresor > or_avant, "%d → %d" % [or_avant, jeu.europe.tresor])
	verifier("les cales sont vides", navire.marchandises.is_empty())
	if FenetreListe.active:
		FenetreListe.active.fermer()
	await _attendre()
	jeu.ecran_europe.liste_achat()
	await _attendre()
	var achats := _textes()
	verifier("la liste d'achat donne les prix", achats.any(func(t: String) -> bool: return "outils" in t and "or)" in t),
			" | ".join(achats.slice(0, 3)))
	var ok := _choisir("outils")
	await _attendre(4)
	verifier("acheter des outils", ok and navire.marchandises.size() == 1 and navire.marchandises[0]["bien"] == "Outils",
			str(navire.marchandises))
	if FenetreListe.active:
		FenetreListe.active.fermer()
	await _attendre()
	verifier("plus aucune liste ouverte", FenetreListe.active == null)
