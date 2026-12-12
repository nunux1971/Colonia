## L'ÉCRAN D'EUROPE : le port de La Rochelle, dessiné comme dans l'original (le ciel, la
## mer, la ville et ses tours, le ponton des quais), avec le décor port_europe.png
## (produit par outils/generer_port.py).
##
## On y fait, par glisser-déposer :
##   - VENDRE : une cale d'un navire vers le marché (en bas) ;
##   - ACHETER : une marchandise du marché vers un navire (100 à la fois) ;
##   - EMBARQUER : une unité des quais vers un navire ; DÉBARQUER : un passager vers les quais.
## Et avec des boutons : recruter un colon, renvoyer un navire vers le Nouveau Monde.
## Clic DROIT sur un navire : tout décharger (vente des cales, passagers sur les quais).
## Sur les quais : clic sur une unité = elle embarque ou elle reste ; glisser une unité
## sur une autre = changer l'ordre d'embarquement ; glisser des outils, mousquets ou
## chevaux du marché sur une unité = l'équiper. Au départ d'un navire, les unités qui
## doivent embarquer montent à bord d'elles-mêmes, dans l'ordre, tant qu'il y a de la place.
##
## Hérite d'EcranBase (outils d'affichage communs). Les règles (prix, impôt, recrutement,
## traversées) sont dans europe.gd.
class_name EcranEurope
extends EcranBase

var europe: Europe
## Fonction fournie par le jeu pour fabriquer une unité (il connaît la couleur de la nation) :
## fabrique.call(type, specialite) → Unite.
var _fabrique: Callable
## Fonction fournie par le jeu : en cas de refus de l'impôt, une colonie jette sa
## marchandise à la mer. fete.call(bien) → nom de la colonie ("" s'il n'y en a pas).
var _fete: Callable


func ouvrir(europe_: Europe, fabrique: Callable, fete: Callable) -> void:
	europe = europe_
	_fabrique = fabrique
	_fete = fete
	_texte_message = "Glissez une cale vers le marché pour vendre, une marchandise du marché vers un navire pour acheter."
	visible = true
	rafraichir()


# ================================================================== actions du joueur

func vendre(navire: Unite, i: int, quantite := -1) -> void:
	Sons.jouer("or")
	_apres(europe.vendre(navire, i, quantite))
	if not europe.hausse_proposee.is_empty():
		_demander_hausse()


## Le roi exige une hausse d'impôt. Accepter, ou refuser comme à Boston en 1773 : les colons
## jettent la marchandise à la mer, et elle est boycottée en Europe.
func _demander_hausse() -> void:
	var h := europe.hausse_proposee
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Le roi lève l'impôt"
	fenetre.dialog_text = ("Pour financer ses guerres, le roi veut porter l'impôt de %d %% à %d %%.\n\n" +
			"Si vous refusez, les colons jetteront leur %s à la mer en signe de protestation,\n" +
			"et le %s sera boycotté en Europe tant que vous n'aurez pas payé les arriérés.\n" +
			"(La colonie gagne en esprit de liberté.)") % [europe.impot, h["nouveau"],
			String(h["bien"]).to_lower(), String(h["bien"]).to_lower()]
	fenetre.ok_button_text = "Accepter"
	fenetre.cancel_button_text = "Refuser !"
	fenetre.confirmed.connect(_accepter_hausse.bind(fenetre))
	fenetre.canceled.connect(_refuser_hausse.bind(fenetre))
	add_child(fenetre)
	fenetre.popup_centered()


func _accepter_hausse(fenetre: ConfirmationDialog) -> void:
	fenetre.queue_free()
	var avant := europe.impot
	europe.impot = europe.hausse_proposee["nouveau"]
	europe.hausse_proposee = {}
	_apres("L'impôt passe de %d %% à %d %%." % [avant, europe.impot])


func _refuser_hausse(fenetre: ConfirmationDialog) -> void:
	fenetre.queue_free()
	var bien: String = europe.hausse_proposee["bien"]
	europe.hausse_proposee = {}
	europe.boycotts.append(bien)
	Sons.jouer("tambour")
	var colonie: String = _fete.call(bien)
	var texte := "Refus de l'impôt ! Le %s est boycotté en Europe." % bien.to_lower()
	if colonie != "":
		texte += " À %s, les colons jettent leur %s à la mer !" % [colonie, bien.to_lower()]
	_apres(texte)


func lever_boycott(bien: String) -> void:
	_apres(europe.lever_boycott(bien))


func acheter(navire: Unite, bien: String, quantite := -1) -> void:
	_apres(europe.acheter(navire, bien, quantite))


func embarquer(navire: Unite, u: Unite) -> void:
	if navire.places_libres() <= 0:
		_apres("Plus de place à bord.")
		return
	europe.quais.erase(u)
	navire.embarquer(u)
	_apres("%s monte à bord de %s." % [u.nom(), navire.nom().to_lower()])


func debarquer_sur_quais(u: Unite) -> void:
	var navire := u.transporteur
	navire.cargaison.erase(u)
	u.transporteur = null
	navire.queue_redraw()
	europe.quais.append(u)
	_apres("%s attend sur les quais." % u.nom())


func recruter(i: int) -> void:
	_apres(europe.recruter(i, _fabrique))


func faire_partir(navire: Unite) -> void:
	# Embarquement automatique : ceux qui attendent sur les quais (sauf ceux qu'on a
	# marqués « reste à quai »), dans l'ordre, tant qu'il reste de la place.
	var montes: Array[String] = []
	for u in europe.quais.duplicate():
		if navire.places_libres() <= 0:
			break
		if u.attend:
			continue
		europe.quais.erase(u)
		navire.embarquer(u)
		montes.append(u.nom().to_lower())
	europe.partir_pour_amerique(navire)
	Sons.jouer("port")
	var texte := "%s quitte %s pour le Nouveau Monde (%d tours)." % [navire.nom(), Europe.port(), Europe.duree_traversee()]
	if not montes.is_empty():
		texte += " À bord : %s." % ", ".join(montes)
	_apres(texte)


## Clic droit sur un navire : on vend toutes les cales (sauf les marchandises boycottées)
## et les passagers descendent sur les quais.
func tout_decharger(navire: Unite) -> void:
	var ventes := 0
	var avant := europe.tresor
	var i := 0
	while i < navire.marchandises.size():
		if navire.marchandises[i]["bien"] in europe.boycotts:
			i += 1          # invendable : elle reste à bord
			continue
		europe.vendre(navire, i)     # retire la cale i : on ne bouge pas l'indice
		ventes += 1
	var gain := europe.tresor - avant
	var descendus := navire.cargaison.size()
	for p in navire.cargaison.duplicate():
		navire.cargaison.erase(p)
		p.transporteur = null
		europe.quais.append(p)
	navire.queue_redraw()
	if ventes > 0:
		Sons.jouer("or")
	var morceaux: Array[String] = []
	if ventes > 0:
		morceaux.append("%d cale%s vendue%s pour %d pièces d'or" % [ventes, "s" if ventes > 1 else "",
				"s" if ventes > 1 else "", gain])
	if descendus > 0:
		morceaux.append("%d passager%s sur les quais" % [descendus, "s" if descendus > 1 else ""])
	if morceaux.is_empty():
		_apres("Rien à décharger.")
	else:
		_apres("%s déchargé : %s." % [navire.nom(), ", ".join(morceaux)])
	if not europe.hausse_proposee.is_empty():
		_demander_hausse()


## Clic sur une unité des quais : elle embarquera au prochain départ, ou restera à quai.
func basculer_attente(u: Unite) -> void:
	u.attend = not u.attend
	_apres("%s %s." % [u.nom(), "restera sur les quais" if u.attend else "embarquera au prochain départ"])


## Une unité des quais glissée sur une autre : elle passe juste avant elle dans la file.
func changer_ordre(u: Unite, avant: Unite) -> void:
	europe.quais.erase(u)
	europe.quais.insert(europe.quais.find(avant), u)
	_apres("")


func equiper_sur_quais(u: Unite, bien: String) -> void:
	var texte := europe.equiper(u, bien)
	if u.type != "colon":
		Sons.jouer("marteau" if bien == "Outils" else "mousquets" if bien == "Mousquets" else "pas")
	_apres(texte)


# ------------------------------------------------------------------ règles de dépôt

## Un navire accepte un achat (du marché) ou une unité des quais.
func _accepte_navire(data: Dictionary) -> bool:
	return data.has("achat") or (data.has("unite") and data["unite"] in europe.quais)


func _depot_navire(data: Dictionary, navire: Unite) -> void:
	if data.has("achat"):
		var bien: String = data["achat"]
		if choisir_quantite(data):
			# Avec MAJ : combien acheter (au plus ce qui tient à bord et ce qu'on peut payer).
			var maxi_achat := mini(navire.place_pour(bien), europe.tresor / europe.prix_achat(bien))
			demander_quantite("Acheter : %s (%d l'unité)" % [bien, europe.prix_achat(bien)], maxi_achat,
					func(n: int) -> void: acheter(navire, bien, n))
		else:
			acheter(navire, bien)
	else:
		embarquer(navire, data["unite"])


## Les quais acceptent un passager d'un navire au port.
func _accepte_quais(data: Dictionary) -> bool:
	return data.has("unite") and data["unite"].est_a_bord()


func _depot_quais(data: Dictionary) -> void:
	debarquer_sur_quais(data["unite"])


## Le marché accepte une cale (vente).
func _accepte_marche(data: Dictionary) -> bool:
	return data.has("cale")


func _depot_marche(data: Dictionary) -> void:
	var navire: Unite = data["navire"]
	var i: int = data["cale"]
	if choisir_quantite(data):
		var cale: Dictionary = navire.marchandises[i]
		demander_quantite("Vendre : %s (%d l'unité)" % [cale["bien"], europe.prix_vente(cale["bien"])],
				cale["quantite"], func(n: int) -> void: vendre(navire, i, n))
	else:
		vendre(navire, i)


# ================================================================== construction de l'interface
#
# L'écran est un TABLEAU de 1600 × 1000 pixels (le décor port_europe.png agrandi ×2), sur
# lequel on pose les éléments à des places fixes, comme dans l'original :
#
#   ┌ en-tête : port, trésor, impôt ──────────────────────────────── [Retour] ┐
#   │  ciel                                                    [Recruter]     │
#   │                                                          [Acheter]      │
#   │                                       la ville           [Former]       │
#   │ ┌ vers l'Europe ┐┌ vers le Nouveau Monde ┐┌ au port ──────┐             │
#   │ │  navires      ││  navires              ││ navires       │  les quais  │
#   │ └───────────────┘└───────────────────────┘│ cales         │  (ponton)   │
#   │                                           └───────────────┘             │
#   │ message                                                                 │
#   └ le marché : 15 marchandises ────────────────────────────────────────────┘

const LARGEUR := 1600
const HAUTEUR := 1000
## Le navire dont on voit les cales (on le choisit d'un clic parmi ceux du port).
var _navire_choisi: Unite = null


func rafraichir() -> void:
	if not _navire_choisi in europe.navires_au_port:
		_navire_choisi = europe.navires_au_port[0] if not europe.navires_au_port.is_empty() else null
	var tableau := _nouveau_tableau()
	_poser(tableau, _en_tete(), Rect2(0, 0, LARGEUR, 44))
	_poser(tableau, _boutons_droite(), Rect2(1380, 70, 200, 0))
	_poser(tableau, _cadre_voyages("En route vers l'Europe", "europe"), Rect2(16, 560, 400, 230))
	_poser(tableau, _cadre_voyages("Vers le Nouveau Monde", "amerique"), Rect2(428, 560, 400, 230))
	_poser(tableau, _cadre_port(), Rect2(840, 560, 420, 330))
	_poser(tableau, _quais(), Rect2(1272, 730, 320, 150))
	var message := _label(_texte_message, 15, Color(1, 0.96, 0.82), true)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_poser(tableau, message, Rect2(20, 892, 1240, 26))
	_poser(tableau, _marche(), Rect2(0, 920, LARGEUR, 80))


## Jette l'ancien tableau et en pose un neuf : le décor, centré dans la fenêtre.
func _nouveau_tableau() -> Control:
	if _contenu:
		_contenu.queue_free()
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_contenu = centre
	var tableau := Control.new()
	tableau.custom_minimum_size = Vector2(LARGEUR, HAUTEUR)
	centre.add_child(tableau)
	var fond := TextureRect.new()
	fond.texture = load(ThemeJeu.DOSSIER + "port_europe.png")
	fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fond.stretch_mode = TextureRect.STRETCH_SCALE
	fond.size = Vector2(LARGEUR, HAUTEUR)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tableau.add_child(fond)
	return tableau


## Pose un élément à une place fixe du tableau (une hauteur 0 = la sienne).
func _poser(tableau: Control, element: Control, place: Rect2) -> void:
	element.position = place.position
	if place.size.y > 0:
		element.custom_minimum_size = place.size
		element.size = place.size
	else:
		element.custom_minimum_size.x = place.size.x
	tableau.add_child(element)


## Un style « verre » : un cadre clair et un fond à peine voilé, pour qu'on voie la mer.
func _verre(opacite := 0.12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, opacite)
	s.border_color = Color(0.92, 0.96, 1, 0.75)
	s.set_border_width_all(2)
	s.set_content_margin_all(8)
	return s


func _bandeau() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.22, 0.13, 0.07, 0.92)
	s.border_color = Color(0.1, 0.06, 0.03)
	s.border_width_bottom = 3
	s.set_content_margin_all(6)
	return s


func _en_tete() -> Control:
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", _bandeau())
	var date := ("   ·   " + String(infos_jeu.call())) if infos_jeu.is_valid() else ""
	panneau.add_child(_entete("%s%s   ·   Trésor : %d pièces d'or   ·   Impôt : %d %%"
			% [Europe.port(), date, europe.tresor, europe.impot], "Retour au Nouveau Monde (Échap)"))
	return panneau


func _boutons_droite() -> Control:
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	for b in [["Recruter", _fenetre_recrutement], ["Acheter", _fenetre_arsenal], ["Former", _fenetre_formation]]:
		var bouton := Button.new()
		bouton.text = b[0]
		bouton.add_theme_font_size_override("font_size", ThemeJeu.GRANDE)
		bouton.pressed.connect(b[1])
		pile.add_child(bouton)
	return pile


## Un titre de cadre, en blanc cerné de noir (lisible sur le ciel comme sur la mer).
func _titre_cadre(texte: String) -> Label:
	var l := _label(texte, 18, Color(1, 0.97, 0.86), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Les navires en pleine traversée, dans un sens ou dans l'autre.
func _cadre_voyages(titre: String, vers: String) -> Control:
	# Le cadre « Vers le Nouveau Monde » est aussi une zone de dépôt : y glisser un navire
	# du port le fait partir (comme le bouton « Partir pour le Nouveau Monde »).
	var cadre: PanelContainer
	if vers == "amerique":
		cadre = _zone_panneau(PARCHEMIN, func(data: Dictionary) -> bool:
				return data.has("unite") and data["unite"] in europe.navires_au_port,
				func(data: Dictionary) -> void: faire_partir(data["unite"]))
		cadre.tooltip_text = "Glissez ici un navire du port pour le faire partir vers le Nouveau Monde."
	else:
		cadre = PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", _verre())
	var pile := VBoxContainer.new()
	cadre.add_child(pile)
	pile.add_child(_titre_cadre(titre))
	var rangee := HFlowContainer.new()
	rangee.add_theme_constant_override("h_separation", 12)
	pile.add_child(rangee)
	for v in europe.voyages:
		if v["vers"] != vers:
			continue
		var navire: Unite = v["navire"]
		var carte := VBoxContainer.new()
		var image := _image(Unite.sprite(navire.type, navire.specialite), TAILLE_JETON, TextureRect.STRETCH_SCALE)
		# Le dessin a la proue à droite : on le retourne quand il file vers l'ouest.
		image.flip_h = vers == "amerique"
		image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		carte.add_child(image)
		var tours: int = v["tours"]
		var texte := _label("%s\n%d tour%s" % [navire.nom(), tours, "s" if tours > 1 else ""], 12, Color.WHITE, true)
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		carte.add_child(texte)
		rangee.add_child(carte)
	if vers == "amerique":
		_laisser_passer(pile)
	return cadre


## Rend une branche « transparente » à la souris : le dépôt arrive alors à la zone
## qui la contient, où que l'on lâche dans le cadre.
func _laisser_passer(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for enfant in n.get_children():
		_laisser_passer(enfant)


## Les navires au port : on en choisit un d'un clic, on voit ses cales en dessous.
func _cadre_port() -> Control:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", _verre())
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 6)
	cadre.add_child(pile)
	pile.add_child(_titre_cadre("Au port de %s" % Europe.port()))
	if europe.navires_au_port.is_empty():
		var vide := _label("Aucun navire au port.\nEn haute mer, la touche V fait voile vers l'Europe.", 13, Color.WHITE, true)
		vide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(vide)
		return cadre
	# Les navires : un jeton par navire. Un clic le choisit ; on peut aussi y lâcher un achat
	# ou une unité des quais.
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 8)
	pile.add_child(rangee)
	for navire in europe.navires_au_port:
		var zone := _zone_panneau(PARCHEMIN_FONCE, _accepte_navire, _depot_navire.bind(navire))
		zone.add_theme_stylebox_override("panel", _verre(0.35 if navire == _navire_choisi else 0.0))
		zone.clic_droit = tout_decharger.bind(navire)
		var j := _jeton_unite(navire, zone, "%s\nClic : voir ses cales.\nClic droit : tout décharger." % navire.nom())
		j.clic = func() -> void:
			_navire_choisi = navire
			_apres("")
		zone.add_child(j)
		rangee.add_child(zone)
	# Les cales du navire choisi.
	var choisi := _navire_choisi
	var cales_zone := _zone_panneau(PARCHEMIN, _accepte_navire, _depot_navire.bind(choisi))
	cales_zone.clic_droit = tout_decharger.bind(choisi)
	var contenu := VBoxContainer.new()
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cales_zone.add_child(contenu)
	contenu.add_child(_label("Cales : %s  (%d / %d)" % [choisi.nom(), choisi.capacite() - choisi.places_libres(),
			choisi.capacite()], 15))
	var cales := HFlowContainer.new()
	cales.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in choisi.cargaison:
		cales.add_child(_jeton_unite(p, cales_zone, "%s : glissez-le vers les quais pour qu'il débarque" % p.nom()))
	for i in choisi.marchandises.size():
		var cale: Dictionary = choisi.marchandises[i]
		cales.add_child(_glissable(cale["bien"], str(cale["quantite"]), {"cale": i, "navire": choisi},
				"%d %s : glissez vers le marché pour vendre (%d pièces l'unité)"
				% [cale["quantite"], String(cale["bien"]).to_lower(), europe.prix_vente(cale["bien"])]))
	for i in choisi.places_libres():
		cales.add_child(_place_vide())
	contenu.add_child(cales)
	pile.add_child(cales_zone)
	var bouton := Button.new()
	bouton.text = "Partir pour le Nouveau Monde"
	bouton.pressed.connect(faire_partir.bind(choisi))
	pile.add_child(bouton)
	return cadre


## Les quais : les colons attendent sur le ponton, dans l'ordre d'embarquement.
func _quais() -> Control:
	var zone := _zone_panneau(PARCHEMIN, _accepte_quais, _depot_quais)
	zone.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	zone.tooltip_text = "Les quais : glissez ici un passager pour qu'il débarque."
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.alignment = BoxContainer.ALIGNMENT_END          # les colons « posés » sur le ponton
	zone.add_child(pile)
	var titre := _titre_cadre("Sur les quais" if not europe.quais.is_empty() else "Quais vides")
	pile.add_child(titre)
	var rangee := HFlowContainer.new()
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_theme_constant_override("h_separation", 2)
	var rang := 0
	for u in europe.quais:
		var carte := VBoxContainer.new()
		carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_theme_constant_override("separation", 0)
		var j := _jeton_unite(u, zone, ("%s\nClic : embarque ou reste à quai.\nGlisser sur un navire : embarquer.\n"
				+ "Glisser sur une autre unité : passer avant elle.\n"
				+ "Y glisser outils, mousquets ou chevaux du marché : l'équiper.") % u.nom())
		# Le jeton accepte lui-même : une autre unité des quais (changer l'ordre) ou un
		# équipement acheté au marché. (Des fonctions anonymes qui se souviennent de « u ».)
		j.accepte = func(data: Dictionary) -> bool:
			if data.has("unite"):
				return data["unite"] != u and data["unite"] in europe.quais
			return data.has("achat") and data["achat"] in ["Outils", "Mousquets", "Chevaux"]
		j.recoit = func(data: Dictionary) -> void:
			if data.has("unite"):
				changer_ordre(data["unite"], u)
			else:
				equiper_sur_quais(u, data["achat"])
		j.clic = basculer_attente.bind(u)
		var etiquette: Label
		if u.attend:
			j.modulate = Color(1, 1, 1, 0.45)
			etiquette = _label("reste", 12, Color(1, 0.55, 0.45), true)
		else:
			rang += 1
			etiquette = _label("n° %d" % rang, 12, Color(0.75, 1, 0.7), true)
		etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		carte.add_child(j)
		carte.add_child(etiquette)
		rangee.add_child(carte)
	pile.add_child(rangee)
	return zone


## Le marché : une case par marchandise (prix de vente / prix d'achat), sur fond bleu.
func _marche() -> Control:
	var zone := _zone_panneau(PARCHEMIN, _accepte_marche, _depot_marche)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.24, 0.56)
	style.border_color = Color(0.06, 0.08, 0.2)
	style.border_width_top = 3
	style.set_content_margin_all(4)
	zone.add_theme_stylebox_override("panel", style)
	zone.tooltip_text = "Le marché : glissez une cale ici pour la vendre."
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 4)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(ligne)
	var case_marche := StyleBoxFlat.new()
	case_marche.bg_color = Color(0.28, 0.40, 0.78)
	case_marche.border_color = Color(0.62, 0.74, 1.0)
	case_marche.set_border_width_all(1)
	for bien in Regles.MARCHANDISES:
		var fond := PanelContainer.new()
		fond.add_theme_stylebox_override("panel", case_marche)
		fond.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if bien in europe.boycotts:
			# Boycotté : un bouton, pour payer les arriérés et lever le boycott.
			var b := Button.new()
			b.icon = _texture_icone(bien)
			b.text = "boycott"
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_color_override("font_color", Color(1, 0.4, 0.35))
			b.tooltip_text = "%s est boycotté. Cliquez pour payer les arriérés (%d or) et lever le boycott." % [
					bien, europe.prix_levee_boycott(bien)]
			b.pressed.connect(lever_boycott.bind(bien))
			fond.add_child(b)
		else:
			fond.add_child(_glissable(bien, "%d/%d" % [europe.prix_vente(bien), europe.prix_achat(bien)],
					{"achat": bien},
					"%s : vente %d, achat %d. Glissez vers un navire pour acheter 100,\nou sur un colon des quais pour l'équiper." % [
					bien, europe.prix_vente(bien), europe.prix_achat(bien)], Color.WHITE))
		ligne.add_child(fond)
	return zone


# ------------------------------------------------------------------ fenêtres

## Une fenêtre (AcceptDialog) dont on remplit le contenu avec « remplir ». Après chaque
## action, on la remplit de nouveau (les prix et le trésor changent).
func _fenetre(titre: String, remplir: Callable) -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = titre
	fenetre.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	fenetre.add_child(pile)
	remplir.call(pile, fenetre)
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


func _vider(pile: Control) -> void:
	for enfant in pile.get_children():
		enfant.queue_free()


## Une ligne de fenêtre : le dessin de l'unité, puis un bouton.
func _ligne_achat(dessin: Texture2D, texte: String, prix: int, infobulle: String, action: Callable) -> Control:
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 10)
	ligne.add_child(_image(dessin, TAILLE_JETON, TextureRect.STRETCH_SCALE))
	var bouton := Button.new()
	bouton.text = "%s   (%d or)" % [texte, prix]
	bouton.tooltip_text = infobulle
	bouton.disabled = europe.tresor < prix
	bouton.custom_minimum_size = Vector2(420, 0)
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bouton.pressed.connect(action)
	ligne.add_child(bouton)
	return ligne


func _fenetre_recrutement() -> void:
	_fenetre("Recruter des colons", _remplir_recrutement)


func _remplir_recrutement(pile: VBoxContainer, fenetre: AcceptDialog) -> void:
	_vider(pile)
	pile.add_child(_label("Trésor : %d pièces d'or.  Ces candidats sont prêts à partir :" % europe.tresor, 15, ENCRE))
	for i in europe.candidats.size():
		var r := Europe.recrue(europe.candidats[i])
		pile.add_child(_ligne_achat(Unite.sprite(r[0], r[1]), Unite.nom_de(r[0], r[1]), europe.prix_recrutement(),
				"Il attendra sur les quais.", func() -> void:
					recruter(i)
					_remplir_recrutement.call_deferred(pile, fenetre)))
	pile.add_child(_label("Croix : %d / %d. Quand il y en a assez, l'un d'eux part gratuitement,\npoussé par les persécutions religieuses."
			% [europe.croix, europe.seuil_croix()], 13, ENCRE))


func _fenetre_arsenal() -> void:
	_fenetre("Acheter : arsenal et chantier naval", _remplir_arsenal)


func _remplir_arsenal(pile: VBoxContainer, fenetre: AcceptDialog) -> void:
	_vider(pile)
	pile.add_child(_label("Trésor : %d pièces d'or." % europe.tresor, 15, ENCRE))
	for type in ["artillerie"] + Europe.NAVIRES_A_VENDRE.keys():
		pile.add_child(_ligne_achat(Unite.sprite(type, ""), Unite.TYPES[type]["nom"], europe.prix_achat_unite(type),
				_description_achat(type), func() -> void:
					_acheter(type)
					_remplir_arsenal.call_deferred(pile, fenetre)))


func _fenetre_formation() -> void:
	_fenetre("Former un spécialiste", _remplir_formation)


func _remplir_formation(pile: VBoxContainer, fenetre: AcceptDialog) -> void:
	_vider(pile)
	pile.add_child(_label("Trésor : %d pièces d'or.  Les écoles de %s forment des spécialistes :"
			% [europe.tresor, Europe.port()], 15, ENCRE))
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 16)
	pile.add_child(grille)
	for spe in Europe.FORMATION:
		var r := Europe.recrue(spe)
		grille.add_child(_ligne_achat(Unite.sprite(r[0], r[1]), Unite.nom_de(r[0], r[1]), Europe.FORMATION[spe],
				"Il attendra sur les quais.", func() -> void:
					_apres(europe.former(spe, _fabrique))
					Sons.jouer("cloche")
					_remplir_formation.call_deferred(pile, fenetre)))


func _description_achat(type: String) -> String:
	if type == "artillerie":
		return "Canon : attaque 5, défense 3. Redoutable contre les colonies."
	var t: Dictionary = Unite.TYPES[type]
	var force: Array = Regles.COMBAT_NAVAL[type]
	var texte := "%d cales, %d cases par tour" % [t["capacite"], t["mouvements"]]
	if force[0] > 0:
		texte += ", navire armé (attaque %d)" % force[0]
	if type == "corsaire":
		texte += ".\nIl peut attaquer sans déclarer la guerre."
	return texte


func _acheter(type: String) -> void:
	Sons.jouer("marteau" if type == "artillerie" else "port")
	_apres(europe.acheter_unite(type, _fabrique))
