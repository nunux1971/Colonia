## TEST (0.16.1) : la question « transporter le trésor ? » attend que la carte soit libre ;
## entre-temps, le roi capture le convoi. Avant la correction, la question retirait le
## convoi avec la fonction de NOS unités : détruit mais resté dans la liste du roi, il
## faisait planter le jeu à l'image suivante (trouvé par outils/simulation_d.tscn).
## Lancer la scène outils/test_tresor_capture.tscn (F6).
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
	# Une colonie, et l'indépendance déclarée (le trésor « reste au pays »).
	var c: Colonie = null
	for y in range(5, jeu.carte.hauteur - 5):
		for x in range(5, jeu.carte.largeur - 5):
			if c == null and not jeu.carte.est_eau(x, y):
				var colon := jeu.creer_unite("colon", Vector2i(x, y))
				if jeu.raison_refus_fondation(colon) == "":
					jeu._fonder_ici(colon)
					c = jeu.colonies[-1]
				else:
					jeu.retirer_unite(colon)
	verifier("colonie fondée", c != null)
	jeu.independance.etat = "guerre"
	var tresor := jeu.creer_tresor(c.case, 1000)
	# Une fenêtre ouverte : la question du trésor attend que la carte soit libre…
	var attente := AcceptDialog.new()
	jeu.add_child(attente)
	attente.popup_centered()
	jeu.sur_la_carte(func() -> void: jeu._proposer_transport_tresor(tresor, c))
	# … et pendant ce temps, le roi capture le convoi.
	jeu.transferer_unite(tresor, "roi")
	verifier("le convoi est passé au roi", tresor in jeu.unites_rivales and not tresor in jeu.unites)
	var or_avant := jeu.europe.tresor
	attente.free()
	for i in 10:
		await get_tree().process_frame
	verifier("la question ne fait rien : le convoi n'est plus à nous", jeu.europe.tresor == or_avant,
			"%d → %d" % [or_avant, jeu.europe.tresor])
	verifier("le convoi est toujours chez le roi, intact", is_instance_valid(tresor) and tresor in jeu.unites_rivales \
			and not tresor.is_queued_for_deletion())
	# Et retirer_unite, même mal employée sur une unité du roi, la retire des deux listes.
	jeu.retirer_unite(tresor)
	verifier("retirer_unite retire aussi de la liste du roi", not tresor in jeu.unites_rivales)
	for i in 5:
		await get_tree().process_frame
	verifier("pas de plantage aux images suivantes", true)
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()
