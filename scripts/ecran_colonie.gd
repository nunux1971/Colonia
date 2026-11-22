## L'ÉCRAN DE COLONIE : les terres autour, les bâtiments, l'entrepôt, la construction.
##
## On y GLISSE-DÉPOSE les colons d'un poste à l'autre, comme dans l'original :
##   - sur une case : il y travaille (cliquer ensuite sur la case change le bien produit) ;
##   - dans un bâtiment : il y fabrique (charpentier, forgeron…) ;
##   - sur « Sortir de la colonie » : il redevient une unité sur la carte.
##
## L'interface est construite ENTIÈREMENT PAR LE CODE (pas de scène .tscn) : c'est plus
## long à écrire qu'avec l'éditeur visuel, mais on voit exactement quels nœuds Control
## sont créés et comment ils s'emboîtent. À chaque changement, on jette tout et on
## reconstruit (fonction rafraichir) : simple et sans risque d'oubli.
##
## Les règles (qui produit quoi, qui a le droit d'aller où) ne sont PAS ici : elles sont
## dans colonie.gd. Cet écran ne fait qu'afficher et transmettre les demandes du joueur.
class_name EcranColonie
extends Control

## Signaux : l'écran PRÉVIENT le jeu, sans savoir ce que le jeu fera ensuite.
signal ferme
signal habitant_sorti(colonie: Colonie)

const TAILLE_CASE := 96        # une tuile de 32 px affichée ×3
const TAILLE_JETON := 48
const ENCRE := Color(0.24, 0.14, 0.06)          # couleur du texte sur parchemin
const PARCHEMIN := Color(0.87, 0.79, 0.60)
const BOIS := Color(0.30, 0.19, 0.10)
const VERT := Color(0.12, 0.45, 0.12)
const ROUGE := Color(0.65, 0.12, 0.08)

var colonie: Colonie
var carte: DonneesCarte
var brouillard: Brouillard
var occupees: Dictionary
var texture_carte: Texture2D

var _icones: Texture2D
var _sprites_unites: Texture2D
var _sprites_colonies: Texture2D
var _contenu: Control = null
var _texte_message := ""


func _init() -> void:
	# Occupe tout l'écran, et arrête les clics : la carte dessous ne les reçoit pas.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	# Fond de l'écran : un aplat couleur bois qui suit la taille de la fenêtre.
	var fond := ColorRect.new()
	fond.color = BOIS
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	_icones = load("res://assets/tuiles/marchandises.png")
	_sprites_unites = load("res://assets/tuiles/unites.png")
	_sprites_colonies = load("res://assets/tuiles/colonies.png")


## Ouvre l'écran sur une colonie. « occupees_ » : cases exploitées par les autres colonies.
func ouvrir(c: Colonie, carte_: DonneesCarte, brouillard_: Brouillard, occupees_: Dictionary,
		texture_carte_: Texture2D) -> void:
	colonie = c
	carte = carte_
	brouillard = brouillard_
	occupees = occupees_
	texture_carte = texture_carte_
	_texte_message = "Glissez les colons vers une case ou un bâtiment. Cliquez sur une case exploitée pour changer de production."
	visible = true
	rafraichir()


func fermer() -> void:
	visible = false
	ferme.emit()


## Échap ou Entrée ferment l'écran.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed \
			and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		fermer()




# ================================================================== actions du joueur
# Appelées par les zones de dépôt (classes internes en bas du fichier).

func deposer_sur_case(h: Habitant, d: Vector2i) -> void:
	_apres(colonie.affecter_case(h, d, carte, brouillard, occupees))


func deposer_dans_batiment(h: Habitant, cle: String) -> void:
	_apres(colonie.affecter_batiment(h, cle))


func faire_sortir(h: Habitant) -> void:
	if colonie.population() <= 1:
		_apres("Le dernier colon ne peut pas abandonner la colonie.")
		return
	colonie.habitants.erase(h)
	habitant_sorti.emit(colonie)
	_apres("Un colon quitte la colonie : il vous attend sur la carte.")


func clic_case(d: Vector2i) -> void:
	var h := colonie.habitant_sur(d)
	if h:
		colonie.changer_bien(h, carte)
		_apres("")


## Après chaque action : on affiche le message éventuel et on reconstruit l'écran.
## call_deferred : la reconstruction a lieu juste APRÈS l'événement en cours. On ne peut
## pas détruire tout de suite la zone qui est justement en train de recevoir le dépôt.
func _apres(message: String) -> void:
	if message != "":
		_texte_message = message
	colonie.queue_redraw()        # la population a pu changer sur la carte
	rafraichir.call_deferred()


# ================================================================== construction de l'interface

func rafraichir() -> void:
	if _contenu:
		_contenu.queue_free()
	var r := colonie.rapport(carte)

	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 16)
	add_child(marge)
	_contenu = marge

	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 12)
	marge.add_child(pile)

	pile.add_child(_entete())

	var milieu := HBoxContainer.new()
	milieu.add_theme_constant_override("separation", 16)
	milieu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pile.add_child(milieu)
	milieu.add_child(_colonne_gauche(r))
	milieu.add_child(_batiments(r))

	pile.add_child(_entrepot(r))

	var message := _label(_texte_message, 15, Color(1, 0.93, 0.7))
	pile.add_child(message)


func _entete() -> Control:
	var ligne := HBoxContainer.new()
	var pop := colonie.population()
	var titre := _label("%s   ·   %d habitant%s   ·   fondée au tour %d" % [colonie.nom, pop,
			"s" if pop > 1 else "", colonie.tour_fondation + 1], 22, Color(0.95, 0.85, 0.6))
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(titre)
	var bouton := Button.new()
	bouton.text = "Retour à la carte (Échap)"
	# Connexion d'un signal à une fonction : quand on clique, fermer() est appelée.
	bouton.pressed.connect(fermer)
	ligne.add_child(bouton)
	return ligne


# ------------------------------------------------------------------ terres et construction

func _colonne_gauche(r: Dictionary) -> Control:
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 12)

	# Les 9 cases : la colonie au centre, ses 8 voisines autour.
	var terres := _panneau("Terres", colonne)
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 2)
	grille.add_theme_constant_override("v_separation", 2)
	terres.add_child(grille)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			grille.add_child(_case(Vector2i(dx, dy), r))

	# Construction en cours.
	var chantier := _panneau("Construction", colonne)
	var possibles := colonie.projets_possibles()
	if colonie.projet == "":
		chantier.add_child(_label("Tout est construit !", 14))
	else:
		var p: Dictionary = Regles.PROJETS[colonie.projet]
		var choix := OptionButton.new()
		for i in possibles.size():
			choix.add_item(Regles.PROJETS[possibles[i]]["nom"], i)
		choix.selected = possibles.find(colonie.projet)
		# Une fonction anonyme (« lambda ») : appelée quand on choisit un autre projet.
		choix.item_selected.connect(func(i: int) -> void:
			colonie.projet = possibles[i]
			_apres(""))
		chantier.add_child(choix)
		var barre := ProgressBar.new()
		barre.max_value = p["marteaux"]
		barre.value = colonie.marteaux
		barre.show_percentage = false
		barre.custom_minimum_size = Vector2(0, 14)
		chantier.add_child(barre)
		var besoin := "%d / %d marteaux  (+%d par tour)" % [colonie.marteaux, p["marteaux"], r["prod"]["Marteaux"]]
		if p["outils"] > 0:
			besoin += ",  %d outils" % p["outils"]
		chantier.add_child(_label(besoin, 13))
		var desc := _label(p["desc"], 12)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(TAILLE_CASE * 3, 0)
		chantier.add_child(desc)
		if r["prod"]["Marteaux"] == 0:
			chantier.add_child(_label("Mettez un colon à la charpenterie (il faut du bois).", 12, ROUGE))

	# Zone de sortie.
	var sortie := ZoneSortie.new()
	sortie.ecran = self
	sortie.add_theme_stylebox_override("panel", _style(Color(0.55, 0.42, 0.28)))
	sortie.add_child(_label("⇦  Glissez un colon ici pour qu'il quitte la colonie", 13))
	colonne.add_child(sortie)
	return colonne


## Une des 9 cases de la grille des terres.
func _case(d: Vector2i, r: Dictionary) -> Control:
	var zone := ZoneCase.new()
	zone.ecran = self
	zone.d = d
	zone.custom_minimum_size = Vector2(TAILLE_CASE, TAILLE_CASE)
	var c: Vector2i = colonie.case + d

	if not carte.dans_la_carte(c.x, c.y) or not brouillard.est_explore(c):
		zone.add_child(_rect_couleur(Color.BLACK))
		zone.tooltip_text = "Case inconnue"
		return zone

	# La tuile de la carte : un morceau (AtlasTexture) de la grande texture de la carte.
	var morceau := AtlasTexture.new()
	morceau.atlas = texture_carte
	morceau.region = Rect2(c.x * RenduCarte.TAILLE, c.y * RenduCarte.TAILLE, RenduCarte.TAILLE, RenduCarte.TAILLE)
	zone.add_child(_image(morceau, TAILLE_CASE, TextureRect.STRETCH_SCALE))

	var rendement := Regles.rendement_case(carte, c.x, c.y)
	var details := PackedStringArray()
	for bien in rendement:
		details.append("%d %s" % [rendement[bien], bien.to_lower()])
	var nom_terrain: String = Regles.TERRAINS[carte.terrain_en(c.x, c.y)]["nom"]
	zone.tooltip_text = "%s : %s" % [nom_terrain, ", ".join(details) if not details.is_empty() else "rien"]

	if d == Vector2i.ZERO:
		# Le centre : la colonie elle-même, qui produit toute seule.
		_dessiner_colonie(zone)
		var prod := HBoxContainer.new()
		for bien in colonie.rendement_centre(carte):
			prod.add_child(_icone(bien, 16))
			prod.add_child(_label(str(colonie.rendement_centre(carte)[bien]), 12, Color.WHITE, true))
		prod.position = Vector2(4, TAILLE_CASE - 20)
		prod.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(prod)
		zone.tooltip_text = "Centre de la colonie : il produit sans travailleur."
		return zone

	var h := colonie.habitant_sur(d)
	if h:
		var jeton := _jeton(h, zone)
		jeton.position = Vector2((TAILLE_CASE - TAILLE_JETON) / 2.0, 6)
		zone.add_child(jeton)
		var info: Array = r["cases"].get(d, [h.bien, 0])
		var prod := HBoxContainer.new()
		prod.add_child(_icone(info[0], 16))
		prod.add_child(_label(str(info[1]), 13, Color.WHITE, true))
		prod.position = Vector2(4, TAILLE_CASE - 22)
		prod.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(prod)
	else:
		var refus := colonie.statut_case(d, carte, brouillard, occupees)
		if refus != "":
			# Case indisponible : assombrie, avec la raison dans l'infobulle.
			var voile := _rect_couleur(Color(0, 0, 0, 0.55))
			zone.add_child(voile)
			zone.tooltip_text += "\n(%s)" % refus
	return zone


## Les maisons de la colonie au centre de la grille (murs, puis toits teintés).
func _dessiner_colonie(zone: Control) -> void:
	var colonne := 0 if colonie.population() < 4 else 1
	for ligne in 2:
		var morceau := AtlasTexture.new()
		morceau.atlas = _sprites_colonies
		morceau.region = Rect2(colonne * 32, ligne * 32, 32, 32)
		var img := _image(morceau, TAILLE_CASE, TextureRect.STRETCH_SCALE)
		if ligne == 1:
			img.modulate = colonie.couleur_nation
		zone.add_child(img)


# ------------------------------------------------------------------ bâtiments

func _batiments(r: Dictionary) -> Control:
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", _style(PARCHEMIN))
	panneau.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pile := VBoxContainer.new()
	panneau.add_child(pile)
	pile.add_child(_label("Bâtiments", 18))
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 10)
	grille.add_theme_constant_override("v_separation", 10)
	pile.add_child(grille)
	for cle in Regles.ORDRE_BATIMENTS:
		grille.add_child(_batiment(cle, r))
	return panneau


func _batiment(cle: String, r: Dictionary) -> Control:
	var b: Dictionary = Regles.BATIMENTS[cle]
	var zone := ZoneBatiment.new()
	zone.ecran = self
	zone.cle = cle
	zone.add_theme_stylebox_override("panel", _style(Color(0.78, 0.68, 0.48)))
	zone.custom_minimum_size = Vector2(250, 0)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(pile)

	var titre := HBoxContainer.new()
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titre.add_child(_label(b["nom"], 15))
	if b["entree"] != "":
		titre.add_child(_label("  ", 12))
		titre.add_child(_icone(b["entree"], 16))
		titre.add_child(_label("→", 14))
	titre.add_child(_icone(b["sortie"], 16))
	pile.add_child(titre)

	if not colonie.batiment_disponible(cle):
		zone.modulate = Color(1, 1, 1, 0.5)
		pile.add_child(_label("À construire : %s" % Regles.PROJETS[b["requis"]]["nom"], 12))
		return zone

	# Les places : un jeton par travailleur, un emplacement vide sinon.
	var places := HBoxContainer.new()
	places.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var occupants := colonie.dans_batiment(cle)
	for i in Regles.PLACES_PAR_BATIMENT:
		if i < occupants.size():
			places.add_child(_jeton(occupants[i], zone))
		else:
			var vide := _rect_couleur(Color(0, 0, 0, 0.12))
			vide.custom_minimum_size = Vector2(TAILLE_JETON, TAILLE_JETON)
			places.add_child(vide)
	pile.add_child(places)

	var reel: int = r["batiments"][cle][0]
	var possible: int = r["batiments"][cle][1]
	var texte := "%d %s par tour" % [reel, String(b["sortie"]).to_lower()]
	var couleur := ENCRE
	if reel < possible:
		texte += "  (manque de %s)" % String(b["entree"]).to_lower()
		couleur = ROUGE
	pile.add_child(_label(texte, 12, couleur))
	return zone


# ------------------------------------------------------------------ entrepôt

func _entrepot(r: Dictionary) -> Control:
	var pile := _panneau("Entrepôt  (capacité : %d par marchandise)" % colonie.capacite(), null)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 6)
	pile.add_child(ligne)
	for bien in Regles.MARCHANDISES:
		var case_bien := VBoxContainer.new()
		case_bien.custom_minimum_size = Vector2(56, 0)
		case_bien.tooltip_text = bien
		case_bien.mouse_filter = Control.MOUSE_FILTER_PASS
		var icone := _icone(bien, 32)
		icone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		case_bien.add_child(icone)
		var stock: int = colonie.entrepot[bien]
		var lab := _label(str(stock), 14, ROUGE if bien != "Nourriture" and stock >= colonie.capacite() else ENCRE)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		case_bien.add_child(lab)
		var net: int = r["net"][bien]
		var lab_net := _label("%+d" % net if net != 0 else "", 12, VERT if net > 0 else ROUGE)
		lab_net.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		case_bien.add_child(lab_net)
		ligne.add_child(case_bien)

	var nourriture: int = r["net"]["Nourriture"]
	var croissance := "Nourriture : %d / %d pour un nouveau colon (%+d par tour)" % [
			colonie.entrepot["Nourriture"], Regles.NOURRITURE_CROISSANCE, nourriture]
	if nourriture > 0:
		var tours := ceili(float(Regles.NOURRITURE_CROISSANCE - colonie.entrepot["Nourriture"]) / nourriture)
		croissance += "  →  naissance dans %d tour%s" % [tours, "s" if tours > 1 else ""]
	elif nourriture < 0:
		croissance += "  →  attention, les réserves baissent !"
	pile.add_child(_label(croissance, 13, ROUGE if nourriture < 0 else ENCRE))
	# _panneau(…, null) n'a pas ajouté le panneau : on renvoie son parent (le PanelContainer).
	return pile.get_parent()


# ------------------------------------------------------------------ petits outils

## Un panneau « parchemin » avec un titre. Renvoie la boîte intérieure où ajouter le contenu.
func _panneau(titre: String, parent: Control) -> VBoxContainer:
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", _style(PARCHEMIN))
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 6)
	panneau.add_child(pile)
	pile.add_child(_label(titre, 18))
	if parent:
		parent.add_child(panneau)
	return pile


## Un style de cadre : fond uni, bordure brune, marges intérieures.
func _style(fond: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = Color(0.30, 0.18, 0.08)
	s.set_border_width_all(3)
	s.set_content_margin_all(8)
	return s


func _label(texte: String, taille: int, couleur := ENCRE, contour := false) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	if contour:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _image(texture: Texture2D, taille: int, mode := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # la taille est fixée par nous, pas par l'image
	t.stretch_mode = mode
	t.custom_minimum_size = Vector2(taille, taille)
	t.size = Vector2(taille, taille)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _icone(bien: String, taille: int) -> TextureRect:
	var morceau := AtlasTexture.new()
	morceau.atlas = _icones
	morceau.region = Rect2(Regles.indice_icone(bien) * 16, 0, 16, 16)
	return _image(morceau, taille)


func _rect_couleur(couleur: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = couleur
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Le jeton d'un habitant, qu'on peut faire glisser. « zone » : la zone qui le contient,
## à qui il transmet les dépôts faits sur lui.
func _jeton(h: Habitant, zone: Control) -> Jeton:
	var morceau := AtlasTexture.new()
	morceau.atlas = _sprites_unites
	morceau.region = Rect2(Unite.TYPES[h.type]["image"] * 32, 0, 32, 32)
	var j := Jeton.new()
	j.texture = morceau
	j.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	j.stretch_mode = TextureRect.STRETCH_SCALE
	j.custom_minimum_size = Vector2(TAILLE_JETON, TAILLE_JETON)
	j.size = Vector2(TAILLE_JETON, TAILLE_JETON)
	j.habitant = h
	j.zone = zone
	# PASS : le jeton reçoit la souris (glisser, infobulle) PUIS la transmet à sa zone (clic).
	j.mouse_filter = Control.MOUSE_FILTER_PASS
	j.tooltip_text = "%s : faites-le glisser vers un autre poste" % h.nom()
	return j


# ================================================================== classes internes
# Le GLISSER-DÉPOSER de Godot repose sur trois fonctions virtuelles des Control :
#   _get_drag_data(position)       → appelée sur ce qu'on commence à faire glisser ;
#                                     renvoie les « données » transportées.
#   _can_drop_data(position, data) → appelée sur ce qu'on survole : accepte-t-on ?
#   _drop_data(position, data)     → appelée quand on lâche sur une zone qui accepte.

## Un habitant qu'on peut faire glisser.
class Jeton extends TextureRect:
	var habitant: Habitant
	var zone: Control

	func _get_drag_data(_position: Vector2) -> Variant:
		# L'aperçu qui suit la souris pendant le glissement.
		var apercu := TextureRect.new()
		apercu.texture = texture
		apercu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		apercu.stretch_mode = TextureRect.STRETCH_SCALE
		apercu.size = size
		apercu.modulate = Color(1, 1, 1, 0.8)
		set_drag_preview(apercu)
		return {"habitant": habitant}

	# Si on lâche un colon SUR un autre colon, on transmet à la zone qui le contient.
	func _can_drop_data(position: Vector2, data: Variant) -> bool:
		return zone != null and zone._can_drop_data(position, data)

	func _drop_data(position: Vector2, data: Variant) -> void:
		zone._drop_data(position, data)


## Une case de terre autour de la colonie.
class ZoneCase extends Control:
	var ecran: EcranColonie
	var d: Vector2i

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("habitant") and d != Vector2i.ZERO

	func _drop_data(_position: Vector2, data: Variant) -> void:
		ecran.deposer_sur_case(data["habitant"], d)

	# Un simple clic (sans glisser) sur une case exploitée change le bien produit.
	# On réagit au RELÂCHEMENT du bouton, et seulement si aucun glissement n'est en cours :
	# sinon, commencer à faire glisser un colon changerait aussi sa production.
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and not get_viewport().gui_is_dragging():
			ecran.clic_case(d)


## Un bâtiment.
class ZoneBatiment extends PanelContainer:
	var ecran: EcranColonie
	var cle: String

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("habitant")

	func _drop_data(_position: Vector2, data: Variant) -> void:
		ecran.deposer_dans_batiment(data["habitant"], cle)


## La zone « quitter la colonie ».
class ZoneSortie extends PanelContainer:
	var ecran: EcranColonie

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("habitant")

	func _drop_data(_position: Vector2, data: Variant) -> void:
		ecran.faire_sortir(data["habitant"])
