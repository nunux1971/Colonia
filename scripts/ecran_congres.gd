## L'ÉCRAN DU CONGRÈS CONTINENTAL, en deux vues comme dans l'original :
##
##   - les ACTIVITÉS DU CONGRÈS (touche K) : sur une gravure sépia, les cloches réunies pour
##     le candidat, le sentiment rebelle et tory, l'armée que le roi tient prête (réguliers,
##     cavaliers, canons, vaisseaux), et la liste des pères fondateurs ;
##   - la SALLE DU CONGRÈS : les pères fondateurs en pied, réunis dans la salle. Elle s'ouvre
##     d'elle-même quand un nouveau père rejoint le Congrès (il est mis en lumière).
##
## Les dessins viennent de outils/generer_congres.py (salle_congres.png, peres.png,
## congres_fond.png). Les règles restent dans congres.gd et independance.gd.
class_name EcranCongres
extends EcranBase

const LARGEUR := 1200
const HAUTEUR := 750
## L'ordre des personnages dans peres.png (5 par rangée, 40 × 64 chacun).
const ORDRE_PORTRAITS := ["smith", "stuyvesant", "minuit", "dewitt", "fugger", "jefferson", "paine",
		"bolivar", "franklin", "washington", "revere", "cortes", "drake", "jones", "penn", "brewster",
		"pocahontas", "desoto", "hudson", "lasalle", "magellan", "coronado", "brebeuf", "sepulveda", "lascasas"]
const JAUNE := Color(1, 0.9, 0.5)

var jeu: Jeu
## "activites" ou "salle".
var _vue := "activites"
## Le père qui vient d'arriver (mis en lumière dans la salle), ou "".
var _nouveau := ""
static var _planche_peres: Texture2D


func _init() -> void:
	super()
	# Pas de planches de bois ici : un fond sombre, le tableau est centré dessus.
	get_child(0).visible = false
	var sombre := ColorRect.new()
	sombre.color = Color(0.05, 0.04, 0.04, 0.92)
	sombre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sombre)
	move_child(sombre, 0)


func ouvrir_activites() -> void:
	_vue = "activites"
	_nouveau = ""
	visible = true
	rafraichir()


func ouvrir_salle(nouveau := "") -> void:
	_vue = "salle"
	_nouveau = nouveau
	visible = true
	if nouveau != "":
		Sons.jouer("fanfare")
	rafraichir()


func rafraichir() -> void:
	if _contenu:
		_contenu.queue_free()
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_contenu = centre
	var tableau := Control.new()
	tableau.custom_minimum_size = Vector2(LARGEUR, HAUTEUR)
	centre.add_child(tableau)
	# Le cadre doré, posé AUTOUR du tableau (24 pixels de chaque côté), sans fond :
	# draw_center = false ne dessine que le bord. Il ne capte pas la souris.
	var dore := Panel.new()
	var style := ThemeJeu.style_cadre_dore()
	style.draw_center = false
	dore.add_theme_stylebox_override("panel", style)
	dore.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dore.position = Vector2(-24, -24)
	dore.size = Vector2(LARGEUR + 48, HAUTEUR + 48)
	tableau.add_child(dore)
	if _vue == "salle":
		_salle(tableau)
	else:
		_activites(tableau)


# ================================================================== outils

func _poser(tableau: Control, element: Control, position_: Vector2, taille := Vector2.ZERO) -> void:
	element.position = position_
	if taille != Vector2.ZERO:
		element.custom_minimum_size = taille
		element.size = taille
	tableau.add_child(element)


func _fond(tableau: Control, fichier: String, teinte := Color.WHITE) -> void:
	var fond := TextureRect.new()
	fond.texture = load(ThemeJeu.DOSSIER + fichier)
	fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fond.stretch_mode = TextureRect.STRETCH_SCALE
	fond.modulate = teinte
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poser(tableau, fond, Vector2.ZERO, Vector2(LARGEUR, HAUTEUR))


func _titre(texte: String, taille := 27) -> Label:
	var l := _label(texte, taille, JAUNE, true)
	return l


## Les boutons en bas à droite : [texte, fonction].
func _boutons(tableau: Control, boutons: Array) -> void:
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 12)
	for b in boutons:
		var bouton := Button.new()
		bouton.text = b[0]
		bouton.pressed.connect(b[1])
		ligne.add_child(bouton)
	ligne.alignment = BoxContainer.ALIGNMENT_END
	_poser(tableau, ligne, Vector2(20, HAUTEUR - 56), Vector2(LARGEUR - 40, 44))


## Le portrait en pied d'un père fondateur (une région de peres.png).
static func portrait(cle: String) -> AtlasTexture:
	if _planche_peres == null:
		_planche_peres = load(ThemeJeu.DOSSIER + "peres.png")
	var i := maxi(0, ORDRE_PORTRAITS.find(cle))
	var morceau := AtlasTexture.new()
	morceau.atlas = _planche_peres
	morceau.region = Rect2((i % 5) * 40, (i / 5) * 64, 40, 64)
	return morceau


## Une barre noire où l'on dessine soi-même (une « lambda » branchée sur le signal draw).
func _barre(largeur: float, hauteur: float, dessiner: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(largeur, hauteur)
	c.size = Vector2(largeur, hauteur)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.03, 0.02, 0.02, 0.92))
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.5, 0.45, 0.4), false, 2.0)
		dessiner.call(c))
	return c


## Un nombre blanc dans un cartouche noir, en haut à gauche d'une barre.
func _nombre(c: Control, texte: String) -> void:
	var police := ThemeJeu.charger_police()
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, ThemeJeu.TAILLE).x
	c.draw_rect(Rect2(4, 4, largeur + 10, c.size.y - 8), Color.BLACK)
	c.draw_string(police, Vector2(9, c.size.y / 2 + 7), texte, HORIZONTAL_ALIGNMENT_LEFT, -1,
			ThemeJeu.TAILLE, Color.WHITE)


# ================================================================== les activités

## Un texte à l'encre brune, sur le parchemin de l'écran des activités.
func _encre(texte: String, taille := 18) -> Label:
	return _label(texte, taille, ENCRE)


func _activites(tableau: Control) -> void:
	# Un parchemin uni (le texte s'y lit bien), et la gravure de la Cloche de la Liberté
	# posée comme une illustration encadrée, en haut à droite (avant, elle était en fond
	# sous tout le texte, qui devenait illisible).
	var papier := ColorRect.new()
	papier.color = Color(0.90, 0.83, 0.66)
	papier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poser(tableau, papier, Vector2.ZERO, Vector2(LARGEUR, HAUTEUR))
	var cadre_gravure := PanelContainer.new()
	cadre_gravure.add_theme_stylebox_override("panel", ThemeJeu.style_cadre(8))
	var gravure := TextureRect.new()
	gravure.texture = load(ThemeJeu.DOSSIER + "congres_fond.png")
	gravure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gravure.stretch_mode = TextureRect.STRETCH_SCALE
	gravure.custom_minimum_size = Vector2(400, 250)
	cadre_gravure.add_child(gravure)
	_poser(tableau, cadre_gravure, Vector2(LARGEUR - 450, 70))
	var titre := _label("ACTIVITÉS DU CONGRÈS CONTINENTAL", 27, ENCRE)
	ThemeJeu.en_titre(titre)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_poser(tableau, titre, Vector2(0, 14), Vector2(LARGEUR, 44))
	var largeur_gauche := LARGEUR - 60 - 470
	var congres := jeu.congres

	# 1. Les cloches réunies pour le candidat : une rangée de cloches qui se remplit.
	var texte_cloches := "Aucun candidat : choisissez qui le Congrès doit convaincre." if not jeu.colonies.is_empty() \
			else "Fondez une colonie : les cloches de son hôtel de ville réuniront le Congrès."
	var part := 0.0
	if congres.candidat != "":
		texte_cloches = "Candidat : %s   —   %d / %d cloches" % [Congres.PERES[congres.candidat]["nom"],
				congres.cloches, congres.cout()]
		part = clampf(float(congres.cloches) / congres.cout(), 0.0, 1.0)
	var t_cloches := _encre(texte_cloches)
	t_cloches.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_poser(tableau, t_cloches, Vector2(30, 76), Vector2(largeur_gauche, 0))
	var icone := _texture_icone("Cloches")
	_poser(tableau, _barre(largeur_gauche, 44, func(c: Control) -> void:
		var n := int((c.size.x - 16) / 22.0 * part)
		for i in n:
			c.draw_texture_rect(icone, Rect2(8 + i * 22, 6, 32, 32), false)
		_nombre(c, str(congres.cloches))), Vector2(30, 106))

	# 2. Le sentiment rebelle et tory : la barre aux couleurs de la nation, le reste gris.
	var soutien := jeu.independance.soutien_global()
	var population := 0
	for col in jeu.colonies:
		population += col.population()
	var rebelles := population * soutien / 100
	_poser(tableau, _encre("Sentiment rebelle : %d %%      Sentiment tory : %d %%" % [soutien, 100 - soutien]),
			Vector2(30, 176))
	var couleur: Color = jeu.couleur_joueur
	_poser(tableau, _barre(largeur_gauche, 44, func(c: Control) -> void:
		var plein := (c.size.x - 8) * soutien / 100.0
		c.draw_rect(Rect2(4, 6, plein, c.size.y - 12), couleur)
		c.draw_rect(Rect2(4, 6, plein, 4), couleur.lightened(0.35))
		c.draw_rect(Rect2(4 + plein, 6, c.size.x - 8 - plein, c.size.y - 12), Color(0.35, 0.33, 0.3))
		_nombre(c, "%d rebelle%s" % [rebelles, "s" if rebelles > 1 else ""])), Vector2(30, 206))

	# 3. L'armée du roi : une barre par arme, plus longue quand il y en a plus.
	var indep := jeu.independance
	var en_guerre := indep.etat == "guerre"
	_poser(tableau, _encre("Armée royale encore en Europe :" if en_guerre else "Corps expéditionnaire royal :"),
			Vector2(30, 278))
	var forces := [["soldat", "royal", indep.armee["soldat"], Color(0.75, 0.1, 0.08)],
			["dragon", "royal", indep.armee["dragon"], Color(0.92, 0.9, 0.86)],
			["artillerie", "", indep.armee["artillerie"], Color(0.45, 0.4, 0.34)],
			["vaisseau", "", indep.vaisseaux, Color(0.45, 0.28, 0.12)]]
	var plus_grand := 1
	for f in forces:
		plus_grand = maxi(plus_grand, f[2])
	var x := 30.0
	for f in forces:
		# f est un tableau sans type : on précise le type de ce qu'on en tire.
		var largeur: float = 80.0 + 70.0 * f[2] / plus_grand     # 4 barres tiennent à gauche
		var dessin: AtlasTexture = Unite.sprite(f[0], f[1])
		var nombre: int = f[2]
		var teinte: Color = f[3]
		_poser(tableau, _barre(largeur, 48, func(c: Control) -> void:
			c.draw_rect(Rect2(4, 8, c.size.x - 52, c.size.y - 16), teinte)
			c.draw_rect(Rect2(4, 8, c.size.x - 52, 4), teinte.lightened(0.3))
			c.draw_texture_rect_region(dessin.atlas, Rect2(c.size.x - 46, 2, 44, 44), dessin.region)
			_nombre(c, str(nombre))), Vector2(x, 308))
		x += largeur + 14
	if en_guerre:
		_poser(tableau, _encre(indep.texte_intervention()), Vector2(30, 364))

	# 4. Les pères fondateurs du Congrès, sur quatre colonnes.
	# Un filet sépare le haut (les forces en présence) du bas (le Congrès).
	var filet := ColorRect.new()
	filet.color = Color(0.55, 0.4, 0.25)
	_poser(tableau, filet, Vector2(30, 388), Vector2(LARGEUR - 60, 2))
	_poser(tableau, _encre("Pères fondateurs (%d / %d) :" % [congres.membres.size(), Congres.PERES.size()]),
			Vector2(30, 398))
	# Chaque père : son petit portrait en pied (celui de la salle, réduit), et son nom à
	# côté. Cinq colonnes : les 25 pères tiennent sur cinq rangées.
	var grille := GridContainer.new()
	grille.columns = 5
	grille.add_theme_constant_override("h_separation", 8)
	grille.add_theme_constant_override("v_separation", 2)
	for cle in congres.membres:
		var carte := HBoxContainer.new()
		carte.custom_minimum_size = Vector2(218, 50)
		carte.add_theme_constant_override("separation", 6)
		carte.mouse_filter = Control.MOUSE_FILTER_STOP
		carte.tooltip_text = "%s (%s) : %s" % [Congres.PERES[cle]["nom"], String(Congres.PERES[cle]["domaine"]).to_lower(),
				Congres.PERES[cle]["effet"]]
		var image := TextureRect.new()
		image.texture = portrait(cle)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(32, 50)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(image)
		var nom := _encre(Congres.PERES[cle]["nom"], 15)
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(nom)
		grille.add_child(carte)
	if congres.membres.is_empty():
		grille.add_child(_encre("Aucun pour l'instant."))
	_poser(tableau, grille, Vector2(30, 430))

	var boutons := [["La salle du Congrès", ouvrir_salle.bind("")]]
	# (Il faut au moins une colonie : sans cloches, pas de Congrès.)
	if congres.candidat == "" and not jeu.colonies.is_empty() and not congres.candidats_possibles().is_empty():
		# En refermant l'écran, le jeu propose le choix (voir Jeu._sur_congres_ferme).
		boutons.append(["Choisir un candidat", fermer])
	boutons.append(["OK", fermer])
	_boutons(tableau, boutons)


# ================================================================== la salle

func _salle(tableau: Control) -> void:
	_fond(tableau, "salle_congres.png")
	var membres: Array = jeu.congres.membres
	# Les personnages sont affichés ×4 (160 × 256), debout sur le dallage, serrés comme
	# sur la photo de groupe de l'original. Jusqu'à 8, une seule rangée ; au-delà, deux :
	# les premiers venus au fond, les suivants devant.
	var rangees := [membres] if membres.size() <= 8 else [membres.slice(0, (membres.size() + 1) / 2),
			membres.slice((membres.size() + 1) / 2)]
	var pieds := [700.0] if rangees.size() == 1 else [585.0, 715.0]
	for r in rangees.size():
		var rangee: Array = rangees[r]
		var pas: float = minf(130.0, (LARGEUR - 200.0) / maxi(1, rangee.size() - 1))
		var depart: float = (LARGEUR - (rangee.size() - 1) * pas - 160) / 2.0
		for i in rangee.size():
			var cle: String = rangee[i]
			var place := Vector2(depart + i * pas, pieds[r] - 256)
			if cle == _nouveau:
				# Le nouveau venu : un halo doré, aplati, sous ses pieds.
				var halo := Control.new()
				halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
				halo.draw.connect(func() -> void:
					halo.draw_set_transform(Vector2(80, 248), 0.0, Vector2(1.0, 0.3))
					halo.draw_circle(Vector2.ZERO, 80, Color(1, 0.85, 0.3, 0.35))
					halo.draw_circle(Vector2.ZERO, 55, Color(1, 0.9, 0.45, 0.45)))
				_poser(tableau, halo, place, Vector2(160, 256))
			var image := TextureRect.new()
			image.texture = portrait(cle)
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_SCALE
			image.tooltip_text = "%s : %s" % [Congres.PERES[cle]["nom"], Congres.PERES[cle]["effet"]]
			_poser(tableau, image, place, Vector2(160, 256))

	# Le bandeau du haut : l'arrivée du nouveau père, ou le nom de la salle.
	var bandeau := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.07, 0.05, 0.85)
	st.set_content_margin_all(10)
	bandeau.add_theme_stylebox_override("panel", st)
	var pile := VBoxContainer.new()
	bandeau.add_child(pile)
	if _nouveau != "":
		var p: Dictionary = Congres.PERES[_nouveau]
		var t := _titre("%s rejoint le Congrès continental !" % p["nom"])
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(t)
		var effet := _label(p["effet"], 18, Color.WHITE, true)
		effet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		effet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pile.add_child(effet)
	else:
		var t := _titre("La salle du Congrès   ·   %d père%s fondateur%s" % [membres.size(),
				"s" if membres.size() > 1 else "", "s" if membres.size() > 1 else ""])
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(t)
		if membres.is_empty():
			var vide := _label("La salle est encore vide : les cloches de vos colonies y attireront les grands hommes.",
					18, Color.WHITE, true)
			vide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pile.add_child(vide)
	_poser(tableau, bandeau, Vector2(0, 0), Vector2(LARGEUR, 0))
	_boutons(tableau, [["Activités du Congrès", ouvrir_activites], ["OK", fermer]])
