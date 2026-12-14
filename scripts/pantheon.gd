## Le PANTHÉON : les dix meilleures parties, comme le tableau d'honneur de l'original.
## Une partie y entre quand son score est figé (retraite, ou l'an 1850). On le consulte
## depuis l'écran de titre ou le menu Rapports.
##
## Les parties sont gardées dans les réglages (user://reglages.cfg) : elles survivent aux
## nouvelles parties et aux mises à jour du jeu.
class_name Pantheon
extends RefCounted

const PLACES := 10


## Inscrit une partie. Renvoie son rang (1 = la meilleure), ou 0 si elle n'entre pas.
static func inscrire(points: int, annee: int, issue: String) -> int:
	var liste: Array = (ThemeJeu.reglage("pantheon", []) as Array).duplicate()
	var entree := {
		"score": points, "annee": annee, "issue": issue,
		"nation": Regles.NATIONS[Regles.joueur]["nom"],
		"niveau": Regles.DIFFICULTES[Regles.difficulte]["nom"],
		"jour": Time.get_date_string_from_system(),
	}
	liste.append(entree)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	var rang := liste.find(entree) + 1
	liste = liste.slice(0, PLACES)
	ThemeJeu.enregistrer_reglage("pantheon", liste)
	return rang if rang <= PLACES else 0


## La fenêtre du Panthéon, ouverte par-dessus « parent ».
static func ouvrir(parent: Node) -> void:
	var f := AcceptDialog.new()
	f.title = "Le Panthéon des gouverneurs"
	f.ok_button_text = "Fermer"
	var liste: Array = ThemeJeu.reglage("pantheon", [])
	if liste.is_empty():
		f.dialog_text = ("Le Panthéon est encore vide.\n\nUne partie y entre quand son score est figé : " +
				"quand vous prenez votre retraite (menu Jeu), ou en 1850.")
	else:
		var grille := GridContainer.new()
		grille.columns = 6
		grille.add_theme_constant_override("h_separation", 22)
		grille.add_theme_constant_override("v_separation", 4)
		for titre in ["Rang", "Score", "Nation", "Niveau", "Fin de la partie", "Jouée le"]:
			var l := Label.new()
			l.text = titre
			l.add_theme_color_override("font_color", Color(0.55, 0.25, 0.05))
			grille.add_child(l)
		for i in liste.size():
			var e: Dictionary = liste[i]
			for valeur in [str(i + 1), str(int(e["score"])), e["nation"], e["niveau"],
					"%s (%d)" % [e["issue"], int(e["annee"])], e["jour"]]:
				var l := Label.new()
				l.text = str(valeur)
				grille.add_child(l)
		f.add_child(grille)
	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	parent.add_child(f)
	f.popup_centered()
