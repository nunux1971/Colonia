## La BARRE DE MENUS en haut de l'écran, comme dans l'original :
## Jeu · Vue · Ordres · Rapports · Commerce · Colonizopédie.
##
## Chaque menu est un MenuButton (un bouton qui ouvre une liste, un PopupMenu). La plupart
## des choix font exactement ce que fait la touche du clavier indiquée à côté : pour ne pas
## écrire deux fois le même code, on « appuie » sur la touche à la place du joueur
## (Input.parse_input_event), et le jeu réagit comme d'habitude.
class_name MenuJeu
extends PanelContainer

const HAUTEUR := 34

var jeu: Jeu
var rapports: Rapports
## Les menus, gardés aussi en données : [titre, choix]. La roue des ordres de la manette
## les propose sous forme de listes (voir liste_menus), sans viser la barre du haut.
var menus: Array = []


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	rapports = Rapports.new(le_jeu)


func _ready() -> void:
	# Tout en haut, sur la largeur de la carte (le panneau latéral est à droite).
	anchor_left = 0.0
	anchor_right = 1.0
	offset_right = -PanneauLateral.LARGEUR
	offset_bottom = HAUTEUR
	var style := StyleBoxTexture.new()
	style.texture = load(ThemeJeu.DOSSIER + "bois.png")
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_left = 10
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	add_theme_stylebox_override("panel", style)
	var barre := HBoxContainer.new()
	barre.add_theme_constant_override("separation", 18)
	add_child(barre)

	_menu(barre, "Jeu", [
		["Sauvegarder", "F5", KEY_F5], ["Charger", "F9", KEY_F9], [],
		["Musique oui / non", "M", KEY_M], ["Bruitages oui / non", "N", KEY_N],
		["Plein écran oui / non", "F11", KEY_F11],
		["Nouvelles des colonies oui / non", "", "rapport_colonies"],
		["Conseils oui / non", "", "conseils"], ["Revoir tous les conseils", "", "revoir_conseils"],
		["Objectifs oui / non", "", "objectifs"], ["Objectif : réduire / rouvrir", "Tab", "objectif_reduire"], ["Grand texte oui / non", "", "grand_texte"], [],
		["Déclarer l'indépendance…", "", "independance"], [],
		["Se retirer (fin de partie et score)", "", "retirer"],
		["Écran de titre", "F2", KEY_F2], ["Quitter le jeu", "", "quitter"],
	])
	_menu(barre, "Vue", [
		["Statut européen (port de %s)" % Europe.port(), "E", KEY_E], ["Trouver une colonie…", "", "trouver"], [],
		["Zoom avant", "Z", "zoom+"], ["Zoom arrière", "X", "zoom-"], [],
		["Centrer sur l'unité active", "C", KEY_C], ["Aide (toutes les touches)", "H", KEY_H], [],
		["Options d'affichage…", "", "options"],
		["Effets d'image : complets / légers / aucun", "", "effets"],
		["Écran tactile : géré par le jeu / par le système", "", "tactile"],
		["Vue 2.5D oui / non (essai)", "", "vue_25d"],
		["Qualité 2.5D : haute / moyenne / basse", "", "qualite_25d"],
	])
	_menu(barre, "Ordres", [
		["Attendre (unité suivante)", "W", "attendre"], ["Fortifier", "F", KEY_F], ["Sentinelle", "S", KEY_S], [],
		["Fonder / rejoindre une colonie", "B", KEY_B], ["Labourer / défricher", "P", KEY_P], ["Construire une route", "R", KEY_R], [],
		["Aller à…", "G", KEY_G], ["Faire voile vers l'Europe", "V", KEY_V], [],
		["Pas d'ordres (passer)", "Espace", KEY_SPACE], ["Fin du tour", "Entrée", KEY_ENTER], [],
		["Disperser l'unité", "Maj+D", "disperser"],
	])
	_menu(barre, "Rapports", [
		["Informations terrain", "", rapports.terrain], [],
		["Conseiller religieux", "", rapports.religieux], ["Congrès continental", "K", KEY_K],
		["Conseiller du travail", "", rapports.travail], ["Conseiller économique", "", rapports.economie],
		["Impôt colonial", "O", KEY_O], [],
		["Conseiller des colonies", "", rapports.colonies], ["Conseiller militaire", "", rapports.militaire],
		["Conseiller naval", "", rapports.naval],
		["Affaires étrangères", "D", KEY_D], ["Affaires indiennes", "I", KEY_I], [],
		["Score (bilan)", "J", KEY_J], ["Panthéon (meilleures parties)", "", rapports.pantheon], [],
		["Registre des unités", "U", KEY_U],
	])
	_menu(barre, "Commerce", [
		["Route commerciale de l'unité active", "T", KEY_T], ["Routes en service", "", rapports.routes], [],
		["Prix du marché européen", "", rapports.prix],
	])
	_menu(barre, "Colonizopédie", [
		["Premiers pas (guide du débutant)", "", rapports.premiers_pas], [],
		["Unités", "", rapports.encyclopedie_unites], ["Terrains", "", rapports.encyclopedie_terrains],
		["Ressources", "", rapports.encyclopedie_ressources], ["Constructions", "", rapports.encyclopedie_batiments],
		["Pères fondateurs", "", rapports.encyclopedie_peres], [],
		["Règles du jeu", "", rapports.encyclopedie_regles],
	])


## Un menu : « choix » est une liste de [texte, raccourci affiché, action] ; [] = un trait.
## L'action est une touche (int), une fonction (Callable) ou un nom d'action (String).
func _menu(barre: HBoxContainer, titre: String, choix: Array) -> void:
	menus.append([titre, choix])
	var bouton := MenuButton.new()
	bouton.text = titre
	bouton.flat = true
	bouton.add_theme_color_override("font_color", Color(0.95, 0.78, 0.3))
	bouton.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.55))
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.add_theme_color_override("font_pressed_color", Color(1, 0.92, 0.55))
	# Le thème des boutons décale le texte quand on appuie (effet « enfoncé ») : sur un
	# bouton de menu, sans cadre, ça mangeait la fin du mot. Un style vide, avec les MÊMES
	# marges pour tous les états, garde le texte immobile.
	var vide := StyleBoxEmpty.new()
	vide.content_margin_left = 6
	vide.content_margin_right = 6
	vide.content_margin_top = 2
	vide.content_margin_bottom = 2
	for etat in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		bouton.add_theme_stylebox_override(etat, vide)
	barre.add_child(bouton)
	var liste := bouton.get_popup()
	for i in choix.size():
		var c: Array = choix[i]
		if c.is_empty():
			liste.add_separator()
			continue
		liste.add_item(c[0] + ("    (%s)" % c[1] if c[1] != "" else ""), i)
	liste.id_pressed.connect(func(id: int) -> void: _executer(choix[id][2]))


## Manette : les menus du haut, en listes (choisir un menu, puis un de ses choix).
func liste_menus() -> void:
	var options := []
	for m in menus:
		options.append([m[0] + "…", liste_menu.bind(m)])
	FenetreListe.ouvrir(jeu, "Menus", "", options)


func liste_menu(m: Array) -> void:
	var options := []
	for c in m[1]:
		if c.is_empty():
			continue
		var texte: String = c[0]
		if c[1] != "":
			texte += "    (%s)" % Manette.touche(c[1])
		options.append([texte, _executer.bind(c[2])])
	FenetreListe.ouvrir(jeu, m[0], "", options)


func _executer(action: Variant) -> void:
	if action is Callable:
		action.call()
	elif action is int:
		_appuyer(action)
	else:
		match action:
			"independance":
				jeu.ouvrir_diplomatie()
			"retirer":
				jeu.se_retirer()
			"rapport_colonies":
				jeu.basculer_rapport_colonies()
			"conseils":
				jeu.basculer_conseils()
			"objectifs":
				jeu.basculer_objectifs()
			"objectif_reduire":
				jeu.reduire_objectif()
			"grand_texte":
				ThemeJeu.basculer_grand_texte()
				jeu.afficher_message("Grand texte : %s." % ("oui" if ThemeJeu.grand_texte() else "non"))
				jeu.mettre_a_jour_infos()
			"revoir_conseils":
				jeu.revoir_conseils()
			"vue_25d":
				jeu.basculer_vue_25d()
			"qualite_25d":
				jeu.changer_qualite_25d()
			"options":
				FenetreOptions.ouvrir(jeu, jeu)
			"tactile":
				jeu.afficher_message("Écran tactile : %s." % ("géré par le système (sans appui long)"
						if Manette.basculer_tactile() else "géré par le jeu (appui long = clic droit)"))
			"effets":
				if jeu.effets:
					jeu.afficher_message("Effets d'image : %s." % jeu.effets.niveau_suivant())
			"quitter":
				get_tree().quit()
			"trouver":
				_trouver_colonie()
			"zoom+":
				jeu.camera.changer_zoom(+1, jeu.get_viewport_rect().size / 2.0)
			"zoom-":
				jeu.camera.changer_zoom(-1, jeu.get_viewport_rect().size / 2.0)
			"attendre":
				jeu.attendre()
			"disperser":
				jeu.disperser()


## Simule l'appui sur une touche : le jeu le reçoit comme si le joueur l'avait tapée.
func _appuyer(touche: int) -> void:
	var e := InputEventKey.new()
	e.keycode = touche as Key
	e.physical_keycode = touche as Key
	e.pressed = true
	Input.parse_input_event(e)


## La liste des colonies ; un clic centre la carte sur celle choisie.
func _trouver_colonie() -> void:
	if jeu.colonies.is_empty():
		jeu.afficher_message("Vous n'avez encore aucune colonie.")
		return
	var liste := PopupMenu.new()
	for i in jeu.colonies.size():
		liste.add_item("%s (%d habitants)" % [jeu.colonies[i].nom, jeu.colonies[i].population()], i)
	liste.id_pressed.connect(func(i: int) -> void:
		jeu.camera.position = Vector2(jeu.colonies[i].case * RenduCarte.TAILLE)
		jeu.camera.limiter())
	liste.popup_hide.connect(liste.queue_free)
	add_child(liste)
	liste.popup_centered()
