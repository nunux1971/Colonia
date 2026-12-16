## Le PANNEAU LATÉRAL en bois, à droite de l'écran, comme dans l'original :
##   - la mini-carte ;
##   - la date et le trésor ;
##   - l'unité active (portrait, mouvements, chargement…) ;
##   - la case sous la souris (terrain, production, propriétaire) ;
##   - les navires en mer ;
##   - les boutons « Fin du tour » et « Aide ».
##
## Il est construit entièrement dans le code (comme les écrans de colonie et d'Europe).
## Le jeu l'appelle quand quelque chose change : actualiser(), survoler(case).
class_name PanneauLateral
extends Control

## 288 pixels : la moitié (144) se divise par 1, 2, 3 et 4, les niveaux de zoom ;
## la caméra peut ainsi se décaler d'un nombre entier de pixels (voir camera_carte.gd).
const LARGEUR := 288
const TAILLE_PORTRAIT := 64

signal fin_du_tour_demandee
signal aide_demandee
## Un clic sur le bloc des messages : le jeu ouvre la liste complète.
signal messages_demandes

var _messages: Label
var _titre_messages: Label

var jeu: Jeu
var mini_carte: MiniCarte
var _date: Label
var _tresor: Label
var _portrait: TextureRect
var _unite_nom: Label
var _unite_details: Label
## « Que faire ? » : les actions possibles de l'unité active (voir Jeu.que_faire).
var _que_faire: Label
var _case_texte: Label
var _navires: Label
var _bloc_navires: Control
var _bouton_fin: Button


func _init() -> void:
	# Ancré à droite, sur toute la hauteur de l'écran.
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -LARGEUR
	offset_right = 0
	# STOP : les clics sur le panneau ne passent pas à la carte dessous.
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Le fond : la texture de bois, répétée (TILE) sur toute la surface.
	var fond := TextureRect.new()
	fond.texture = load(ThemeJeu.DOSSIER + "bois.png")
	fond.stretch_mode = TextureRect.STRETCH_TILE
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	# Un liseré sombre sur le bord gauche, pour séparer le panneau de la carte.
	var lisere := ColorRect.new()
	lisere.color = Color(0.12, 0.07, 0.03)
	lisere.anchor_bottom = 1.0
	lisere.offset_right = 4
	add_child(lisere)

	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 12)
	marge.add_theme_constant_override("margin_left", 16)
	add_child(marge)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	marge.add_child(pile)

	# --- la mini-carte, dans un cadre enfoncé
	var creux := PanelContainer.new()
	creux.add_theme_stylebox_override("panel", ThemeJeu.style_image("creux.png", 4, 4))
	mini_carte = MiniCarte.new()
	mini_carte.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	creux.add_child(mini_carte)
	pile.add_child(creux)

	# --- la date et le trésor
	var bloc_date := _bloc(pile)
	_date = _texte(bloc_date, ThemeJeu.GRANDE)
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tresor = _texte(bloc_date)

	# --- l'unité active : portrait à gauche, nom et mouvements à droite
	var bloc_unite := _bloc(pile)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 8)
	bloc_unite.add_child(ligne)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(TAILLE_PORTRAIT, TAILLE_PORTRAIT)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	ligne.add_child(_portrait)
	_unite_nom = _texte(ligne)
	_unite_nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unite_nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_unite_details = _texte(bloc_unite)
	_que_faire = _texte(bloc_unite, 14)
	_que_faire.add_theme_color_override("font_color", Color(0.45, 0.25, 0.1))
	# Deux lignes au plus : le panneau n'a pas de place à perdre (les boutons du bas
	# doivent rester visibles, même sur un petit écran).
	_que_faire.max_lines_visible = 2
	_que_faire.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	# --- la case sous la souris
	_case_texte = _texte(_bloc(pile))

	# --- les navires hors de la carte
	_navires = _texte(_bloc(pile))
	_bloc_navires = _navires.get_parent().get_parent()

	# --- les messages (avant, un grand bandeau en bas de la carte) : le dernier en
	# quelques lignes ; un clic ouvre tous les messages du tour.
	var bloc_messages := _bloc(pile)
	_titre_messages = _texte(bloc_messages)
	_titre_messages.add_theme_color_override("font_color", Color(0.45, 0.25, 0.1))
	_messages = _texte(bloc_messages, 14)
	_messages.max_lines_visible = 3       # (un clic ouvre tous les messages)
	_messages.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var cadre_messages := bloc_messages.get_parent() as Control
	cadre_messages.mouse_filter = Control.MOUSE_FILTER_STOP
	cadre_messages.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cadre_messages.tooltip_text = "Clic : tous les messages du tour"
	cadre_messages.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			messages_demandes.emit())
	montrer_message("", 0)

	# --- ce qui reste de hauteur pousse les boutons tout en bas
	var ressort := Control.new()
	ressort.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pile.add_child(ressort)
	_bouton_fin = Button.new()
	_bouton_fin.text = "Fin du tour"
	_bouton_fin.tooltip_text = "Touche Entrée"
	_bouton_fin.pressed.connect(fin_du_tour_demandee.emit)
	# FOCUS_NONE : le bouton ne garde pas le « focus » du clavier après un clic. Sinon
	# Espace ou Entrée l'activeraient à nouveau (et finiraient le tour par erreur).
	_bouton_fin.focus_mode = Control.FOCUS_NONE
	pile.add_child(_bouton_fin)
	var aide := Button.new()
	aide.text = "Aide  (H)"
	aide.focus_mode = Control.FOCUS_NONE
	aide.pressed.connect(aide_demandee.emit)
	pile.add_child(aide)


## Le dernier message, et le nombre de messages du tour (pour le titre du bloc).
func montrer_message(texte: String, nombre: int) -> void:
	_titre_messages.text = "Messages (%d) ▸" % nombre if nombre > 0 else "Messages"
	_messages.text = texte if texte != "" else "—"


## Un bloc de parchemin encadré de bois ; renvoie la colonne où ajouter le contenu.
func _bloc(parent: Control) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", ThemeJeu.style_cadre(12))
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 2)
	cadre.add_child(colonne)
	parent.add_child(cadre)
	return colonne


## Un texte qui passe à la ligne tout seul quand il est trop long.
func _texte(parent: Control, taille := ThemeJeu.TAILLE) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", taille)
	l.custom_minimum_size.x = 64
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func preparer(le_jeu: Jeu) -> void:
	jeu = le_jeu
	mini_carte.preparer(jeu)


# ================================================================== mise à jour

func actualiser() -> void:
	if jeu == null:
		return
	_date.text = jeu.date_texte()
	# Le trésor, et ce que l'impôt colonial y versera au prochain tour (sa part « Trésor »).
	var gain: int = jeu.gouvernement.repartir(jeu.gouvernement.revenu_total())["or"]
	_tresor.text = "Tour %d   ·   %d colonie%s\nTrésor : %d or%s\nImpôt du roi : %d %%\nImpôt colonial : %d %%\nCroix : %d / %d" % [jeu.tour + 1,
			jeu.colonies.size(), "s" if jeu.colonies.size() > 1 else "", jeu.europe.tresor,
			"  (+%d)" % gain if gain > 0 else "", jeu.europe.impot, jeu.gouvernement.impot,
			jeu.europe.croix, jeu.europe.seuil_croix()]
	if jeu.congres.candidat != "":
		_tresor.text += "\nCongrès : %s\n(%d / %d cloches)" % [Congres.PERES[jeu.congres.candidat]["nom"],
				jeu.congres.cloches, jeu.congres.cout()]
	match jeu.independance.etat:
		"":
			_tresor.text += "\nSoutien à l'indépendance : %d %%" % jeu.independance.soutien_global()
		"guerre":
			_tresor.text += "\nGUERRE D'INDÉPENDANCE\nArmée royale en route : %d" % jeu.independance.taille_armee()
			if not jeu.independance.intervention_arrivee:
				_tresor.text += "\nIntervention : %d / %d cloches" % [jeu.independance.cloches_guerre,
						Independance.SEUIL_INTERVENTION]
		"gagnee":
			_tresor.text += "\nNation indépendante !"

	var u := jeu.unite_active
	if u:
		_portrait.texture = Unite.sprite(u.type, u.specialite)
		_unite_nom.text = u.nom()
		_unite_details.text = _details_unite(u)
	else:
		_portrait.texture = null
		_unite_nom.text = "Aucune unité"
		_unite_details.text = "Toutes les unités ont joué.\nEntrée : fin du tour."
	# Les conseils coupés (menu Jeu) : les joueurs aguerris n'ont plus besoin de ces lignes.
	_que_faire.visible = Conseils.actifs()
	_que_faire.add_theme_font_size_override("font_size", ThemeJeu.taille_lecture(14))
	_messages.add_theme_font_size_override("font_size", ThemeJeu.taille_lecture(14))
	_messages.max_lines_visible = 2 if ThemeJeu.grand_texte() else 3   # (la place est comptée)
	if _que_faire.visible:
		_que_faire.text = jeu.que_faire(u) if u else ""
		_que_faire.visible = _que_faire.text != ""

	var lignes := PackedStringArray()
	for v in jeu.europe.voyages:
		lignes.append("%s → %s : %d tour%s" % [v["navire"].nom(), "Europe" if v["vers"] == "europe" else "Amérique",
				v["tours"], "s" if v["tours"] > 1 else ""])
	for navire in jeu.europe.navires_au_port:
		lignes.append("%s au port de %s (E)" % [navire.nom(), Europe.port()])
	_navires.text = "\n".join(lignes)
	_bloc_navires.visible = not lignes.is_empty()
	mini_carte.actualiser()


func _details_unite(u: Unite) -> String:
	var lignes := PackedStringArray()
	lignes.append("Mouvements : %s" % u.texte_mouvements())
	if u.type == "pionnier":
		lignes.append("Outils : %d" % u.outils)
	if u.est_navire():
		var noms := PackedStringArray()
		for p in u.cargaison:
			noms.append(p.nom())
		for cale in u.marchandises:
			noms.append("%d %s" % [cale["quantite"], String(cale["bien"]).to_lower()])
		lignes.append("Cales (%d/%d) : %s" % [u.capacite() - u.places_libres(), u.capacite(),
				", ".join(noms) if not noms.is_empty() else "vides"])
	if u.fortifie:
		lignes.append("Fortifiée")
	if u.travail != "":
		lignes.append("Au travail : encore %d tour%s" % [u.tours_travail, "s" if u.tours_travail > 1 else ""])
	if not u.chemin.is_empty():
		lignes.append("En route : %d case%s" % [u.chemin.size(), "s" if u.chemin.size() > 1 else ""])
	return "\n".join(lignes)


## La souris passe sur une case de la carte : on décrit ce qu'on y sait.
func survoler(case: Vector2i) -> void:
	if jeu == null:
		return
	var carte := jeu.carte
	if not carte.dans_la_carte(case.x, case.y) or not jeu.brouillard.est_explore(case):
		_case_texte.text = "Terres inconnues"
		return
	var lignes := PackedStringArray()
	var nom: String = Regles.TERRAINS[carte.terrain_en(case.x, case.y)]["nom"]
	if carte.foret_en(case.x, case.y):
		nom += " boisée"
	match carte.relief_en(case.x, case.y):
		1: nom += ", collines"
		2: nom += ", montagnes"
	lignes.append(nom)
	match carte.fleuve_en(case.x, case.y):
		1: lignes.append("Rivière : on y circule vite, et la case produit plus.")
		2: lignes.append("Grand fleuve : on y circule vite, et la case produit plus.")
	var amenagements := PackedStringArray()
	if carte.route_en(case.x, case.y):
		amenagements.append("route")
	if carte.laboure_en(case.x, case.y):
		amenagements.append("labours")
	if not amenagements.is_empty():
		lignes.append("Aménagée : " + ", ".join(amenagements))
	var r := carte.ressource_en(case.x, case.y)
	if r > 0:
		lignes.append("Ressource : %s" % Regles.RESSOURCES[r]["nom"])
	var rendement := Regles.rendement_case(carte, case.x, case.y)
	var produits := PackedStringArray()
	for bien in rendement:
		produits.append("%d %s" % [rendement[bien], String(bien).to_lower()])
	if not produits.is_empty():
		lignes.append(", ".join(produits))
	# Qui est là ?
	if jeu.sites_fondation and case in jeu.sites_fondation.sites:
		lignes.append("Bon endroit pour fonder une colonie%s (B, avec un colon)." % (
				" — le meilleur des environs" if jeu.sites_fondation.sites[0] == case else ""))
	var c := jeu.colonie_quelconque_en(case)
	if c:
		lignes.append("Colonie : %s" % c.nom)
		for a in c.alertes:
			lignes.append("! " + String(a[1]))
	var village := jeu.amerindiens.village_en(case)
	if village:
		lignes.append(village.titre())
	else:
		var proprietaire := jeu.amerindiens.proprietaire_terre(case)
		if proprietaire:
			lignes.append("Terres des %s" % proprietaire.nom_tribu())
	_case_texte.text = "\n".join(lignes)
