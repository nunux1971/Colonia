## Les OBJECTIFS GUIDÉS : une suite de petites étapes, de la première colonie jusqu'à
## l'indépendance. Un cadre, en haut à gauche de la carte, montre l'objectif en cours et
## comment l'atteindre ; une fois atteint, il est coché, rapporte un peu d'or, et le
## suivant apparaît. Ainsi, un débutant sait toujours quoi faire ensuite.
##
## Chaque objectif est vérifié en regardant l'état de la partie (des colonies, des
## unités…) : pas besoin de surveiller chaque action du joueur.
class_name Objectifs
extends RefCounted

## [clé, titre, étapes (comment faire, pas à pas), récompense en or].
## L'ordre compte : c'est le parcours. Les étapes disent OÙ cliquer, avec des mots
## simples : elles doivent suffire à quelqu'un qui n'a jamais joué.
const LISTE := [
	["fonder", "Fonder ta première colonie", [
		"Avec les flèches du clavier, amène ton navire tout contre la côte (la terre).",
		"Avance encore d'une case, vers la terre : le jeu demande s'il faut débarquer → réponds Oui.",
		"Un colon est maintenant à terre. Un anneau doré entoure le meilleur endroit : va dessus.",
		"Appuie sur la touche B : ta colonie est fondée !"], 100],
	["nourriture", "Faire travailler un colon aux champs", [
		"Clique sur ta colonie : son écran s'ouvre.",
		"En bas à gauche, « Aux portes », attendent les colons qui ne travaillent pas encore.",
		"En haut à droite, il y a 9 cases de terrain autour de la colonie.",
		"Fais glisser un colon (bouton gauche maintenu) sur une prairie ou une plaine. Il produit de la nourriture."], 100],
	["bois", "Couper du bois", [
		"Dans l'écran de la colonie, fais glisser un colon sur une case de forêt (les arbres).",
		"Regarde l'icône sous lui : si ce n'est pas du bois, clique sur le colon pour changer."], 100],
	["charpentier", "Changer le bois en marteaux", [
		"Dans l'écran de la colonie, cherche la maison du charpentier dans la ville (la souris dessus donne son nom).",
		"Fais glisser un colon devant elle : il transforme le bois en marteaux.",
		"Astuce : le bouton au petit fermier (en bas à droite) place tout le monde pour toi."], 150],
	["construire", "Terminer une construction", [
		"En bas à droite de l'écran de colonie, le bouton au marteau montre le chantier en cours.",
		"Les marteaux le font avancer. Ferme l'écran (Échap) et passe des tours avec Entrée.",
		"Quand la barre est pleine, le bâtiment est construit."], 200],
	["village", "Rendre visite aux Amérindiens", [
		"Sur la carte, les villages amérindiens sont des tentes (ou des maisons).",
		"Sélectionne ton éclaireur (le colon à cheval) et fais-le glisser jusqu'à un village.",
		"Il parle au chef. La souris sur le village montre ensuite tout ce qu'on sait de lui."], 100],
	["vendre", "Vendre des marchandises en Europe", [
		"Dans l'écran de la colonie, ton navire est au port (en bas, au milieu).",
		"Fais glisser des fourrures (ou du bois…) de l'entrepôt (tout en bas) vers le navire.",
		"Sur la carte, envoie le navire vers la haute mer, l'eau bleu foncé : il part pour l'Europe.",
		"Quand il est arrivé, touche E : fais glisser ses cales vers le marché, en bas."], 200],
	["pionnier", "Équiper un pionnier", [
		"Il faut au moins 20 outils dans l'entrepôt de la colonie (sinon, achète-en en Europe).",
		"Dans l'écran de la colonie, clique sur un colon aux portes.",
		"Choisis « Prendre des outils » : il devient pionnier."], 150],
	["labourer", "Labourer un champ", [
		"Sur la carte, amène le pionnier sur une prairie ou une plaine à côté de ta colonie.",
		"Appuie sur la touche P : il laboure (quelques tours). Le champ donnera plus de nourriture.",
		"(La touche R trace une route, ça marche aussi.)"], 200],
	["grandir", "Atteindre 5 colons dans une colonie", [
		"Quand la colonie a de la nourriture en trop, un nouveau colon finit par naître.",
		"Tu peux aussi recruter des colons en Europe (touche E, la taverne) et les ramener en navire.",
		"Un colon qui arrive aux portes : fais-le glisser sur une case ou dans un bâtiment."], 300],
	["deuxieme", "Fonder une deuxième colonie", [
		"Dans l'écran de la colonie, fais glisser un colon vers les portes (en bas à gauche) : il sort.",
		"Ferme l'écran. Sur la carte, des anneaux montrent les bons endroits.",
		"Amène-le sur l'un d'eux et appuie sur B."], 300],
	["soldat", "Armer un soldat", [
		"Il faut 50 mousquets dans l'entrepôt (achète-les en Europe).",
		"Aux portes de la colonie, clique sur un colon → « Armer ».",
		"Sur la carte, sélectionne-le et appuie sur F : il garde la colonie."], 200],
	["cloches", "Faire sonner les cloches de la liberté", [
		"Dans la ville, cherche l'hôtel de ville (la souris dessus donne son nom).",
		"Fais glisser un colon devant : il produit des cloches. Un homme d'État en fait deux fois plus."], 200],
	["pere", "Accueillir un père fondateur", [
		"Les cloches attirent des pères fondateurs au Congrès : chacun donne un avantage.",
		"Passe des tours (Entrée). Touche K pour voir où en est le Congrès."], 300],
	["population", "Atteindre 15 colons en tout", [
		"Plus de nourriture, des recrues en Europe, et des croix (une chapelle et un prédicateur) qui attirent des immigrants."], 400],
	["soutien", "Atteindre 50 % de soutien à l'indépendance", [
		"Encore plus de cloches : des hommes d'État à l'hôtel de ville, puis une imprimerie et un journal.",
		"Le pourcentage s'affiche dans le panneau de droite."], 500],
	["declarer", "Déclarer l'indépendance", [
		"Mets des soldats fortifiés (F) dans chaque colonie.",
		"Touche D → « Proclamer l'indépendance »."], 0],
	["victoire", "Gagner la guerre d'indépendance", [
		"Repousse l'armée du roi : reste derrière les murs, et attaque ses troupes juste après leur débarquement."], 0],
]

var jeu: Jeu
## L'objectif en cours (son numéro dans LISTE) ; LISTE.size() quand tout est fait.
var courant := 0


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu


## Par défaut, les objectifs guident les débutants (Initiation, Découvreur) et se taisent
## aux niveaux plus durs ; le menu Jeu les montre ou les cache, et ce choix est retenu.
## (« objectifs_choix » : le choix du joueur, s'il en a fait un. Une partie d'initiation
## les montre toujours : voir « forces ».)
static func actifs() -> bool:
	return forces or ThemeJeu.reglage("objectifs_choix", Regles.difficulte <= 1)


## Vrai pendant une partie d'initiation : les objectifs sont son fil conducteur.
static var forces := false


## Le numéro d'un objectif dans LISTE (-1 s'il n'existe pas).
static func index_de(cle: String) -> int:
	for i in LISTE.size():
		if LISTE[i][0] == cle:
			return i
	return -1


func fini() -> bool:
	return courant >= LISTE.size()


func titre() -> String:
	return "" if fini() else LISTE[courant][1]


## Les étapes, numérotées, une par ligne.
func consigne() -> String:
	if fini():
		return ""
	var etapes: Array = LISTE[courant][2]
	if etapes.size() == 1:
		return etapes[0]
	var lignes := PackedStringArray()
	for i in etapes.size():
		lignes.append("%d. %s" % [i + 1, etapes[i]])
	return "\n".join(lignes)


## Où l'on en est, pour les objectifs qui se comptent (« » sinon).
func progres() -> String:
	if fini():
		return ""
	match LISTE[courant][0]:
		"construire":
			if not jeu.colonies.is_empty():
				var c: Colonie = jeu.colonies[0]
				if c.projet != "":
					return "Chantier de %s : %d / %d marteaux." % [c.nom, c.marteaux, Regles.PROJETS[c.projet]["marteaux"]]
		"grandir":
			var plus := 0
			for c in jeu.colonies:
				plus = maxi(plus, c.population())
			return "Ta plus grande colonie : %d / 5 colons." % plus
		"population":
			var total := 0
			for c in jeu.colonies:
				total += c.population()
			return "En tout : %d / 15 colons." % total
		"soutien":
			return "Soutien : %d / 50 %%." % jeu.independance.soutien_global()
	return ""


## Vérifie l'objectif en cours (et les suivants, s'ils sont déjà remplis). Renvoie les
## objectifs atteints : [[titre, récompense]…]. « en_silence » : sans récompense (une
## ancienne sauvegarde, où l'on rattrape simplement le joueur là où il en est).
func verifier(en_silence := false) -> Array:
	var atteints := []
	while not fini() and _rempli(LISTE[courant][0]):
		var o: Array = LISTE[courant]
		courant += 1
		if not en_silence:
			jeu.europe.tresor += int(o[3])
			atteints.append([o[1], int(o[3])])
	return atteints


func _rempli(cle: String) -> bool:
	match cle:
		"fonder":
			return not jeu.colonies.is_empty()
		"nourriture":
			return _un_habitant(func(h: Habitant) -> bool: return h.poste == "case" and h.bien == "Nourriture")
		"bois":
			return _un_habitant(func(h: Habitant) -> bool: return h.poste == "case" and h.bien == "Bois")
		"charpentier":
			return _un_habitant(func(h: Habitant) -> bool: return h.poste == "batiment" and h.batiment == "charp")
		"construire":
			return jeu.colonies.any(func(c: Colonie) -> bool: return not c.construits.is_empty())
		"village":
			return jeu.amerindiens.villages.any(func(v: Village) -> bool: return v.visite)
		"vendre":
			return jeu.europe.ventes > 0
		"pionnier":
			return jeu.unites.any(func(u: Unite) -> bool: return u.type == "pionnier")
		"labourer":
			for c in jeu.colonies:
				for d in Colonie.VOISINES + [Vector2i.ZERO]:
					var v: Vector2i = c.case + d
					if jeu.carte.dans_la_carte(v.x, v.y) and (jeu.carte.laboure_en(v.x, v.y) or jeu.carte.route_en(v.x, v.y)):
						return true
			return false
		"grandir":
			return jeu.colonies.any(func(c: Colonie) -> bool: return c.population() >= 5)
		"deuxieme":
			return jeu.colonies.size() >= 2
		"soldat":
			return jeu.unites.any(func(u: Unite) -> bool: return u.type in ["soldat", "dragon"])
		"cloches":
			return _un_habitant(func(h: Habitant) -> bool: return h.poste == "batiment" and h.batiment == "hotel")
		"pere":
			return not jeu.congres.membres.is_empty()
		"population":
			var total := 0
			for c in jeu.colonies:
				total += c.population()
			return total >= 15
		"soutien":
			return jeu.independance.soutien_global() >= 50
		"declarer":
			return jeu.independance.etat != ""
		"victoire":
			return jeu.independance.etat == "gagnee"
	return false


func _un_habitant(condition: Callable) -> bool:
	for c in jeu.colonies:
		for h in c.habitants:
			if condition.call(h):
				return true
	return false


# ------------------------------------------------------------------ le cadre à l'écran

## Le cadre de l'objectif : une FENÊTRE FLOTTANTE, au-dessus de tout (la carte, l'écran
## de la colonie, celui de l'Europe). On la déplace en la faisant glisser ; elle se
## souvient de sa place. Un simple clic (ou la touche Tab) la RÉDUIT en un petit onglet
## « Objectif 3/18 », qui ne gêne plus ; un clic sur l'onglet (ou Tab) la rouvre.
## Réduite, elle le reste d'une partie à l'autre, même quand un nouvel objectif arrive
## (l'onglet brille alors un instant).
class Cadre extends PanelContainer:
	var _titre: Label
	var _consigne: Label
	var _progres: Label
	var replie := false
	var _dernier_titre := ""
	## Pour récrire le titre quand on réduit ou rouvre : le numéro, le total et le titre.
	var _numero := 0
	var _total := 0
	var _nom := ""
	var _style_ouvert: StyleBox
	var _style_onglet: StyleBox
	## Le glisser en cours : où la souris a appuyé (par rapport au cadre), et si elle a
	## assez bougé pour que ce soit un déplacement plutôt qu'un clic.
	var _prise := Vector2(-1, -1)
	var _deplace := false

	func _init() -> void:
		_style_ouvert = ThemeJeu.style_cadre(18)       # (le texte ne colle pas au bord)
		_style_onglet = ThemeJeu.style_cadre(8)
		replie = bool(ThemeJeu.reglage("objectif_replie", false))
		add_theme_stylebox_override("panel", _style_onglet if replie else _style_ouvert)
		var place: Array = ThemeJeu.reglage("objectif_place", [10, MenuJeu.HAUTEUR + 8])
		position = Vector2(float(place[0]), float(place[1]))
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_default_cursor_shape = Control.CURSOR_MOVE
		tooltip_text = ("Faites glisser pour déplacer.  Clic ou Tab : réduire ou rouvrir.\n"
				+ "(Menu Jeu → « Objectifs oui / non » pour le supprimer.)")
		var pile := VBoxContainer.new()
		pile.add_theme_constant_override("separation", 2)
		pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pile)
		_titre = Label.new()
		_titre.add_theme_color_override("font_color", Color(0.45, 0.2, 0.05))
		_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.add_child(_titre)
		_consigne = Label.new()
		_consigne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_consigne.custom_minimum_size.x = 480
		_consigne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.add_child(_consigne)
		_progres = Label.new()
		_progres.add_theme_color_override("font_color", Color(0.15, 0.45, 0.1))
		_progres.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.add_child(_progres)
		gui_input.connect(_entree)

	func _entree(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_prise = e.position
				_deplace = false
			else:
				if not _deplace:                  # un simple clic : réduire / rouvrir
					basculer()
				else:
					ThemeJeu.enregistrer_reglage("objectif_place", [position.x, position.y])
				_prise = Vector2(-1, -1)
			accept_event()
		elif e is InputEventMouseMotion and _prise.x >= 0:
			if _deplace or e.position.distance_to(_prise) > 4:
				_deplace = true
				position = _dans_l_ecran(position + e.position - _prise)
			accept_event()

	## Tab, partout (carte, colonie, Europe) : on lit la touche AVANT l'interface, sauf
	## quand on écrit dans un champ de texte (le nom d'une colonie…).
	func _input(e: InputEvent) -> void:
		if not visible or not (e is InputEventKey) or not e.pressed or e.echo or e.keycode != KEY_TAB:
			return
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
		basculer()
		get_viewport().set_input_as_handled()

	## Réduit en onglet, ou rouvre. Le choix est gardé dans les réglages.
	func basculer() -> void:
		replie = not replie
		ThemeJeu.enregistrer_reglage("objectif_replie", replie)
		_appliquer()

	## Montre le cadre complet, ou le petit onglet.
	func _appliquer() -> void:
		add_theme_stylebox_override("panel", _style_onglet if replie else _style_ouvert)
		if replie:
			_titre.text = "Objectif %d/%d   (Tab)" % [_numero, _total]
		else:
			_titre.text = "Objectif %d / %d : %s" % [_numero, _total, _nom]
		_consigne.visible = not replie
		_progres.visible = not replie and _progres.text != ""
		reset_size()
		position = _dans_l_ecran(position)

	## Jamais hors de l'écran (même après un changement de taille de fenêtre).
	func _dans_l_ecran(p: Vector2) -> Vector2:
		var ecran := get_viewport_rect().size
		return Vector2(clampf(p.x, 0, maxf(0, ecran.x - size.x)), clampf(p.y, 0, maxf(0, ecran.y - size.y)))

	func montrer(numero: int, total: int, titre: String, consigne: String, progres := "") -> void:
		_titre.add_theme_font_size_override("font_size", ThemeJeu.taille_lecture())
		_consigne.add_theme_font_size_override("font_size", ThemeJeu.taille_lecture())
		_progres.add_theme_font_size_override("font_size", ThemeJeu.taille_lecture())
		_consigne.custom_minimum_size.x = 640 if ThemeJeu.grand_texte() else 480
		_numero = numero
		_total = total
		_nom = titre
		_consigne.text = consigne
		_progres.text = progres
		_appliquer()
		# Un nouvel objectif : le cadre (ou l'onglet, s'il est réduit) brille un instant.
		if titre != _dernier_titre:
			_dernier_titre = titre
			modulate = Color(1.6, 1.5, 1.0)
			create_tween().tween_property(self, "modulate", Color.WHITE, 1.2)
