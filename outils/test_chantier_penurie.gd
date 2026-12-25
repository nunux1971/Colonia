## TEST « chantier et pénuries » (0.28.0) :
## - un atelier sans matière première (le charpentier sans bois) l'annonce au tour où la
##   pénurie commence, puis se tait tant qu'elle dure, et l'annonce de nouveau si elle
##   revient ;
## - une construction terminée ARRÊTE le chantier (la colonie n'enchaîne plus sur autre
##   chose) et le message dit qu'elle ne construit plus rien ; de même pour une unité.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_chantier_penurie.tscn (F6).
extends Node

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _contient(evenements: Array, texte: String) -> bool:
	return evenements.any(func(e: String) -> bool: return texte in e)


func _ready() -> void:
	var jeu: Jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await get_tree().process_frame
	var carte := jeu.carte
	var ici := Vector2i(-1, -1)
	for y in range(3, carte.hauteur - 3):
		for x in range(3, carte.largeur - 3):
			if ici == Vector2i(-1, -1) and not carte.est_eau(x, y) and carte.relief_en(x, y) == 0 \
					and not carte.foret_en(x, y) and carte.terrain_en(x, y) in ["plaine", "prairie", "herbage", "savane"]:
				ici = Vector2i(x, y)
	var c := Colonie.new("Essai", ici, Color(0.2, 0.3, 0.8), 0)
	add_child(c)
	var charpentier := Habitant.new()
	c.habitants.append(charpentier)
	verifier("un colon chez le charpentier", c.affecter_batiment(charpentier, "charp") == "")
	c.projet = "entrepot"
	c.entrepot["Bois"] = 0
	c.entrepot["Nourriture"] = 100

	# --- la pénurie de bois
	var ev: Array = c.tour(carte)["evenements"]
	verifier("plus de bois : un message", _contient(ev, "n'a plus de bois"), str(ev))
	ev = c.tour(carte)["evenements"]
	verifier("… une seule fois tant que ça dure", not _contient(ev, "bois"), str(ev))
	c.actualiser_alertes(carte, 0)
	verifier("… et une alerte sur la carte", c.alertes.any(func(a: Array) -> bool: return "manque du bois" in a[1]),
			str(c.alertes))
	c.entrepot["Bois"] = 50
	ev = c.tour(carte)["evenements"]
	verifier("du bois revenu : pas de message", not _contient(ev, "bois"), str(ev))
	c.entrepot["Bois"] = 1
	ev = c.tour(carte)["evenements"]
	verifier("un peu de bois seulement : « ne fait que »", _contient(ev, "manque de bois") and _contient(ev, "ne fait que"), str(ev))

	# --- une construction terminée arrête le chantier
	c.entrepot["Bois"] = 50
	c.projet = "entrepot"
	c.marteaux = int(Regles.PROJETS["entrepot"]["marteaux"])
	c.entrepot["Outils"] = 100
	ev = c.tour(carte)["evenements"]
	verifier("l'entrepôt est construit", "entrepot" in c.construits, str(ev))
	verifier("… et le chantier s'arrête", c.projet == "", c.projet)
	verifier("… avec le message « ne construit plus rien »", _contient(ev, "ne construit plus rien"), str(ev))
	c.actualiser_alertes(carte, 0)
	verifier("… et une alerte « aucune construction »", c.alertes.any(func(a: Array) -> bool: return "Aucune construction" in a[1]),
			str(c.alertes))
	ev = c.tour(carte)["evenements"]
	verifier("le tour suivant : toujours rien en chantier", c.projet == "" and not _contient(ev, "a terminé"))

	# --- une unité aussi
	c.projet = "chariot"
	c.marteaux = int(Regles.PROJETS["chariot"]["marteaux"])
	var bilan: Dictionary = c.tour(carte)
	verifier("un chariot fabriqué", bilan["unite"] == "chariot")
	verifier("… et le chantier s'arrête aussi", c.projet == "", c.projet)
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()
