## TEST « les savoirs du Nouveau Monde » (0.18.1) : le trappeur et les planteurs ne
## viennent pas d'Europe (ni immigrant, ni recrue, ni formation), et une ancienne
## sauvegarde qui proposait un trappeur sur les quais en tire un autre.
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_savoirs_europe.tscn (F6).
extends Node

var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	var jeu: Jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await get_tree().process_frame
	var e := jeu.europe
	var interdits: Array = Europe.SAVOIRS_DU_NOUVEAU_MONDE
	verifier("le trappeur est un savoir du Nouveau Monde", "trappeur" in interdits)

	# --- les immigrants : 5 000 tirages, aucun savoir du Nouveau Monde
	var vus := {}
	for i in 5000:
		var spe := e._tirer_immigrant()
		vus[spe] = vus.get(spe, 0) + 1
	var fautifs := PackedStringArray()
	for spe in interdits:
		if vus.has(spe):
			fautifs.append("%s ×%d" % [spe, vus[spe]])
	verifier("aucun immigrant trappeur ni planteur (5 000 tirages)", fautifs.is_empty(), ", ".join(fautifs))
	verifier("des experts arrivent quand même", vus.has("fermier") and vus.has("forgeron"), str(vus.keys()))

	# --- l'académie
	for spe in interdits:
		verifier("l'académie ne forme pas : %s" % spe, not Europe.FORMATION.has(spe))

	# --- une ancienne sauvegarde avec un trappeur sur les quais
	var d := Sauvegarde.europe_vers(e)
	d["candidats"] = ["trappeur", "fermier", "trappeur"]
	Sauvegarde.europe_depuis(d, e, jeu)
	verifier("au chargement, plus de trappeur parmi les candidats", not "trappeur" in e.candidats, str(e.candidats))
	verifier("toujours trois candidats, le fermier gardé", e.candidats.size() == 3 and e.candidats[1] == "fermier",
			str(e.candidats))

	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()
