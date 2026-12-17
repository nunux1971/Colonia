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


## Entrée (Start à la manette) : le navire choisi part pour le Nouveau Monde. Sans navire
## au port, Entrée ferme l'écran, comme Échap (voir EcranBase).
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and _navire_choisi in europe.navires_au_port:
		get_viewport().set_input_as_handled()
		faire_partir(_navire_choisi)
		return
	super(event)


func rafraichir() -> void:
	if not _navire_choisi in europe.navires_au_port:
		_navire_choisi = europe.navires_au_port[0] if not europe.navires_au_port.is_empty() else null
	var tableau := _nouveau_tableau()
	_poser(tableau, _en_tete(), Rect2(0, 0, LARGEUR, 44))
	# Comme dans l'original, le port est une SCÈNE : les trois bâtiments du quai sont les
	# boutons, les colons attendent sur le quai, les navires accostent devant, et ceux en
	# traversée voguent sur la mer, à gauche (voir generer_port.py pour le décor).
	_batiments_du_quai(tableau)
	_poser(tableau, _mer("Vers le Nouveau Monde", "amerique"), Rect2(16, 420, 780, 170))
	_poser(tableau, _mer("En route vers l'Europe", "europe"), Rect2(16, 610, 780, 170))
	_poser(tableau, _quais(), Rect2(830, 520, 760, 96))
	_poser(tableau, _navires_accostes(), Rect2(830, 664, 760, 118))
	_poser(tableau, _cales_du_navire(), Rect2(830, 786, 760, 104))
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


## ------------------------------------------------------------------ la scène du port

## Les trois bâtiments du quai, dessinés dans le décor : une zone cliquable sur chacun, et
## une plaque avec son nom. [titre, place à l'écran, fenêtre à ouvrir, infobulle].
func _batiments_du_quai(tableau: Control) -> void:
	# [titre, zone cliquable, fenêtre, infobulle, place de la plaque (au-dessus du toit)]
	for b in [["Taverne · recruter", Rect2(862, 462, 166, 78), _fenetre_recrutement,
				"La taverne : recrutez parmi les candidats qui veulent partir.", Vector2(846, 410)],
			["Arsenal · acheter", Rect2(1030, 470, 244, 70), _fenetre_arsenal,
				"L'arsenal : achetez des navires, de l'artillerie.", Vector2(1066, 448)],
			["Académie · former", Rect2(1308, 404, 264, 136), _fenetre_formation,
				"L'académie : faites former des experts (fermier, forgeron, homme d'État…).", Vector2(1352, 360)]]:
		var zone := Control.new()
		zone.mouse_filter = Control.MOUSE_FILTER_STOP
		zone.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		zone.tooltip_text = b[3] + "\nClic : ouvrir."
		var action: Callable = b[2]
		zone.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				action.call())
		_poser(tableau, zone, b[1])
		# La plaque : un petit panneau de bois au-dessus du bâtiment.
		var plaque := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.36, 0.22, 0.12, 0.92)
		st.border_color = Color(0.85, 0.7, 0.4)
		st.set_border_width_all(2)
		st.set_corner_radius_all(4)
		st.content_margin_left = 8
		st.content_margin_right = 8
		plaque.add_theme_stylebox_override("panel", st)
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque.add_child(_label(b[0], 15, Color(1, 0.92, 0.7)))
		var ou: Vector2 = b[4]
		_poser(tableau, plaque, Rect2(ou, Vector2(0, 26)))


## La mer, à gauche : les navires qui traversent, à leur place sur la route (plus ils
## approchent du but, plus ils avancent). Le dessin a la proue à droite : on le retourne
## pour ceux qui filent vers l'ouest. La bande « Vers le Nouveau Monde » est aussi une
## zone de dépôt : y lâcher un navire du port le fait partir.
func _mer(titre: String, vers: String) -> Control:
	var zone: Control
	if vers == "amerique":
		zone = _zone_panneau(PARCHEMIN, func(data: Dictionary) -> bool:
				return data.has("unite") and data["unite"] in europe.navires_au_port,
				func(data: Dictionary) -> void: faire_partir(data["unite"]))
		zone.add_theme_stylebox_override("panel", StyleBoxEmpty.new())    # la mer elle-même, sans cadre
		zone.tooltip_text = "Glissez ici un navire du port pour le faire partir vers le Nouveau Monde."
	else:
		zone = PanelContainer.new()
		zone.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var t := _titre_cadre(("◄  " if vers == "amerique" else "") + titre + ("  ►" if vers == "europe" else ""))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plan := Control.new()
	plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(t)
	plan.custom_minimum_size = Vector2(760, 120)
	pile.add_child(plan)
	zone.add_child(pile)
	var duree := maxi(1, Europe.duree_traversee())
	var rang := 0
	# Les navires qui en sont au même point de la traversée voguent en escadre, côte à
	# côte (avant, ils étaient dessinés l'un sur l'autre) ; « 3 tours » s'écrit une fois.
	var escadres := {}                 # tours restants → nombre de navires déjà placés
	for v in europe.voyages:
		if v["vers"] != vers:
			continue
		var navire: Unite = v["navire"]
		var tours: int = v["tours"]
		var avance := clampf(1.0 - float(tours) / duree, 0.0, 1.0)
		var x := 640.0 - avance * 600.0 if vers == "amerique" else 20.0 + avance * 600.0
		var k: int = escadres.get(tours, 0)
		escadres[tours] = k + 1
		# Chaque navire de l'escadre, un peu plus loin derrière le précédent (en restant
		# dans la mer dessinée).
		var decale := x + (k * 70.0 if vers == "amerique" else -k * 70.0)
		if decale < 0.0 or decale > 680.0:
			decale = x + (-k * 70.0 if vers == "amerique" else k * 70.0)
		var image := _image(Unite.sprite(navire.type, navire.specialite), 96, TextureRect.STRETCH_SCALE)
		image.flip_h = vers == "amerique"
		image.position = Vector2(clampf(decale, 0.0, 680.0), (k % 2) * 10.0)
		image.tooltip_text = "%s : encore %d tour%s." % [navire.nom(), tours, "s" if tours > 1 else ""]
		image.mouse_filter = Control.MOUSE_FILTER_PASS
		plan.add_child(image)
		if k == 0:
			var texte := _label("%d tour%s" % [tours, "s" if tours > 1 else ""], 13, Color.WHITE, true)
			texte.position = Vector2(x + 20, 100)
			plan.add_child(texte)
		rang += 1
	if rang == 0:
		var vide := _label("Aucun navire." if vers == "europe" else "Aucun navire — glissez-en un ici pour le faire partir.",
				13, Color(1, 1, 1, 0.8), true)
		vide.position = Vector2(20, 40)
		plan.add_child(vide)
	return zone


## Les navires accostés au quai, en grand. Un clic en choisit un (encadré de blanc) :
## c'est lui qu'on charge, dans la rangée de cales en dessous. On peut aussi lâcher sur
## un navire une marchandise du marché, ou une unité des quais. Clic droit : tout décharger.
func _navires_accostes() -> Control:
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 10)
	if europe.navires_au_port.is_empty():
		var vide := _titre_cadre("Aucun navire au port.  (En haute mer, la touche V fait voile vers l'Europe.)")
		rangee.add_child(vide)
		return rangee
	for navire in europe.navires_au_port:
		var zone := _zone_panneau(PARCHEMIN_FONCE, _accepte_navire, _depot_navire.bind(navire))
		zone.add_theme_stylebox_override("panel", _verre(0.3 if navire == _navire_choisi else 0.0))
		if navire != _navire_choisi:
			var st := _verre(0.0)
			st.border_color = Color(1, 1, 1, 0.0)
			zone.add_theme_stylebox_override("panel", st)
		zone.clic_droit = tout_decharger.bind(navire)
		var j := _jeton(Unite.sprite(navire.type, navire.specialite), {"unite": navire}, zone,
				Manette.traduire("%s\nClic : le charger.  Clic droit : tout décharger.\nPour le faire partir : Entrée, le bouton « Partir pour le Nouveau Monde », ou glissez-le sur la mer, à gauche." % navire.nom()))
		j.custom_minimum_size = Vector2(96, 96)
		j.size = Vector2(96, 96)
		j.clic = func() -> void:
			_navire_choisi = navire
			_apres("")
		zone.add_child(j)
		rangee.add_child(zone)
	return rangee


## Les cales du navire choisi, comme au port de la colonie : les cales libres noires à
## flèche, les places que le navire n'a pas en caisses ; et le bouton du départ.
func _cales_du_navire() -> Control:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", _verre(0.15))
	var choisi := _navire_choisi
	if choisi == null:
		return cadre
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 2)
	cadre.add_child(pile)
	var haut := HBoxContainer.new()
	haut.add_child(_titre_cadre("Charger : %s   (%d / %d)" % [choisi.nom(), choisi.capacite() - choisi.places_libres(),
			choisi.capacite()]))
	var ressort := Control.new()
	ressort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	haut.add_child(ressort)
	var bouton := Button.new()
	bouton.text = "Partir pour le Nouveau Monde  (%s)" % Manette.touche("Entrée")
	bouton.pressed.connect(faire_partir.bind(choisi))
	haut.add_child(bouton)
	pile.add_child(haut)
	var cales_zone := _zone_panneau(PARCHEMIN, _accepte_navire, _depot_navire.bind(choisi))
	cales_zone.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	cales_zone.clic_droit = tout_decharger.bind(choisi)
	var cales := HBoxContainer.new()
	cales.add_theme_constant_override("separation", 2)
	cales.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cales_zone.add_child(cales)
	var libre := load(ThemeJeu.DOSSIER + "cale_libre.png") as Texture2D
	var caisse := load(ThemeJeu.DOSSIER + "caisse.png") as Texture2D
	for p in choisi.cargaison:
		cales.add_child(_cale(_jeton_unite(p, cales_zone, "%s : glissez-le vers le quai pour qu'il débarque" % p.nom()), libre))
	for i in choisi.marchandises.size():
		var cale: Dictionary = choisi.marchandises[i]
		cales.add_child(_cale(_glissable(cale["bien"], str(cale["quantite"]), {"cale": i, "navire": choisi},
				"%d %s : glissez vers le marché pour vendre (%d pièces l'unité)"
				% [cale["quantite"], String(cale["bien"]).to_lower(), europe.prix_vente(cale["bien"])], Color.WHITE), libre))
	for i in choisi.places_libres():
		cales.add_child(_image(libre, 64, TextureRect.STRETCH_SCALE))
	for i in maxi(0, 6 - choisi.capacite()):
		cales.add_child(_image(caisse, 64, TextureRect.STRETCH_SCALE))
	pile.add_child(cales_zone)
	return cadre


## Une cale occupée : le fond noir (assombri), et dessus ce qu'elle contient.
func _cale(contenu: Control, fond: Texture2D) -> Control:
	var case := Control.new()
	case.custom_minimum_size = Vector2(64, 64)
	case.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := _image(fond, 64, TextureRect.STRETCH_SCALE)
	image.modulate = Color(0.55, 0.55, 0.55)
	case.add_child(image)
	contenu.position = Vector2.ZERO
	contenu.size = Vector2(64, 64)
	if contenu is BoxContainer:
		(contenu as BoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	case.add_child(contenu)
	return case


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
	bouton.text = "Partir pour le Nouveau Monde  (%s)" % Manette.touche("Entrée")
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
	# (Sur la scène du port, les colons se tiennent sur le quai : le titre ne s'affiche
	# que quand il n'y a personne.)
	if europe.quais.is_empty():
		pile.add_child(_titre_cadre("Quai vide : les colons recrutés ou formés attendent ici."))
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


# ================================================================== sans glisser (manette)
# Tout ce qui se fait ici en glissant se fait aussi par LISTES (voir fenetre_liste.gd) :
# la roue des ordres (Y maintenu à la manette) propose de vendre, d'acheter, d'embarquer…
# Chaque liste se rouvre après un choix, pour enchaîner.

## Les ordres de la roue, au port d'Europe.
func ordres_roue() -> Array:
	var ordres: Array = []
	var n := _navire_choisi
	if n != null and n in europe.navires_au_port:
		ordres.append(["Vendre la cargaison…", liste_vente])
		ordres.append(["Acheter des marchandises…", liste_achat])
		ordres.append(["Embarquer / débarquer…", liste_passagers])
		if europe.navires_au_port.size() > 1:
			ordres.append(["Choisir le navire…", liste_navires])
		ordres.append(["Partir pour le Nouveau Monde", faire_partir.bind(n)])
	ordres.append(["Recruter (taverne)…", liste_recrues])
	ordres.append(["Former un spécialiste…", liste_formation])
	ordres.append(["Arsenal et chantier naval…", _fenetre_arsenal])
	ordres.append(["Fermer le port", fermer])
	return ordres


## Après un choix : l'écran se met à jour, puis la même liste revient.
func _encore(action: Callable, liste: Callable) -> Callable:
	return func() -> void:
		action.call()
		if visible:
			liste.call_deferred()


func _titre_navire() -> String:
	var n := _navire_choisi
	return "%s   (%d / %d)   ·   Trésor : %d or" % [n.nom(), n.capacite() - n.places_libres(), n.capacite(), europe.tresor]


func liste_navires() -> void:
	var options := []
	for navire in europe.navires_au_port:
		options.append(["%s   (%d / %d)" % [navire.nom(), navire.capacite() - navire.places_libres(), navire.capacite()],
				func() -> void:
					_navire_choisi = navire
					_apres("%s : c'est lui qu'on charge." % navire.nom())])
	FenetreListe.ouvrir(self, "Choisir le navire", "", options)


func liste_vente() -> void:
	var n := _navire_choisi
	if n == null:
		return
	var options := []
	for i in n.marchandises.size():
		var cale: Dictionary = n.marchandises[i]
		var bien: String = cale["bien"]
		var q: int = cale["quantite"]
		if bien in europe.boycotts:
			options.append(["%d %s : boycotté (impossible de vendre)" % [q, bien.to_lower()], Callable()])
		else:
			var brut: int = q * europe.prix_vente(bien)
			options.append(["Vendre %d %s   (%d l'unité, environ %d or après l'impôt)" % [q, bien.to_lower(),
					europe.prix_vente(bien), brut - brut * europe.impot / 100], _encore(vendre.bind(n, i), liste_vente)])
	if n.marchandises.is_empty():
		options.append(["(les cales sont vides)", Callable()])
	FenetreListe.ouvrir(self, "Vendre — " + _titre_navire(), "", options)


func liste_achat() -> void:
	var n := _navire_choisi
	if n == null:
		return
	var options := []
	for bien in Regles.MARCHANDISES:
		var prix := europe.prix_achat(bien)
		var q := mini(Europe.CALE, mini(n.place_pour(bien), europe.tresor / maxi(1, prix)))
		var texte := "Acheter %d %s   (%d l'unité : %d or)" % [q, bien.to_lower(), prix, q * prix]
		if bien in europe.boycotts:
			options.append(["%s : boycotté" % bien, Callable()])
		elif q <= 0:
			options.append(["%s   (%d l'unité : %s)" % [bien, prix, "plus de place" if n.place_pour(bien) <= 0 else "pas assez d'or"],
					Callable()])
		else:
			options.append([texte, _encore(acheter.bind(n, bien, q), liste_achat)])
	FenetreListe.ouvrir(self, "Acheter — " + _titre_navire(), "", options)


func liste_passagers() -> void:
	var n := _navire_choisi
	if n == null:
		return
	var options := []
	for p in n.cargaison:
		options.append(["Débarquer sur les quais : %s" % p.nom(), _encore(debarquer_sur_quais.bind(p), liste_passagers)])
	for u in europe.quais:
		options.append(["Embarquer : %s" % u.nom(),
				_encore(embarquer.bind(n, u), liste_passagers) if n.places_libres() > 0 else Callable()])
	if options.is_empty():
		options.append(["(personne à bord ni sur les quais)", Callable()])
	FenetreListe.ouvrir(self, "Passagers — " + _titre_navire(), "", options)


func liste_recrues() -> void:
	var options := []
	for i in europe.candidats.size():
		var r := Europe.recrue(europe.candidats[i])
		var prix := europe.prix_recrutement()
		options.append(["Recruter : %s   (%d or)" % [Unite.nom_de(r[0], r[1]), prix],
				_encore(recruter.bind(i), liste_recrues) if europe.tresor >= prix else Callable()])
	FenetreListe.ouvrir(self, "Taverne   ·   Trésor : %d or" % europe.tresor,
			"Le colon recruté attend sur les quais (Embarquer / débarquer… pour le faire monter).", options)


func _former(spe: String) -> void:
	_apres(europe.former(spe, _fabrique))
	Sons.jouer("cloche")


func liste_formation() -> void:
	var options := []
	for spe in Europe.FORMATION:
		var r := Europe.recrue(spe)
		var prix: int = Europe.FORMATION[spe]
		var former := Callable()
		if europe.tresor >= prix:
			former = _encore(_former.bind(spe), liste_formation)
		options.append(["Former : %s   (%d or)" % [Unite.nom_de(r[0], r[1]), prix], former])
	FenetreListe.ouvrir(self, "Former un spécialiste   ·   Trésor : %d or" % europe.tresor, "", options)

