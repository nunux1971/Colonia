## OUTIL : dessine quelques cartes entières, comme le jeu, et les enregistre en PNG
## (dans user://logs/) pour vérifier le dessin des fleuves sans jouer.
## Lancer la scène outils/apercu_fleuves.tscn (F6) : elle se ferme toute seule.
extends Node

const GRAINES := [946400, 655387, 1492]


func _ready() -> void:
	for graine: int in GRAINES:
		var carte := GenerateurCarte.generer(graine, 80, 60, "france", "variee")
		var image := RenduCarte.new().dessiner(carte)
		var cases := 0
		var grands := 0
		for i in carte.fleuve.size():
			if (carte.fleuve[i] & 3) > 0:
				cases += 1
			if (carte.fleuve[i] & 3) == 2:
				grands += 1
		var chemin := "user://logs/apercu_fleuves_%d.png" % graine
		image.save_png(chemin)
		print("Graine %d : %d × %d cases, %d cases de fleuve (%d de grand fleuve) → %s" % [
				graine, carte.largeur, carte.hauteur, cases, grands, ProjectSettings.globalize_path(chemin)])
	get_tree().quit()
