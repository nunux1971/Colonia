## L'ÉCRAN D'EUROPE : le port de La Rochelle.
##
## On y fait, par glisser-déposer :
##   - VENDRE : une cale d'un navire vers le marché (en bas) ;
##   - ACHETER : une marchandise du marché vers un navire (100 à la fois) ;
##   - EMBARQUER : une unité des quais vers un navire ; DÉBARQUER : un passager vers les quais.
## Et avec des boutons : recruter un colon, renvoyer un navire vers le Nouveau Monde.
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

func vendre(navire: Unite, i: int) -> void:
	Sons.jouer("or")
	_apres(europe.vendre(navire, i))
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


func acheter(navire: Unite, bien: String) -> void:
	_apres(europe.acheter(navire, bien))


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
	europe.partir_pour_amerique(navire)
	_apres("%s quitte %s pour le Nouveau Monde (%d tours)." % [navire.nom(), Europe.port(), Europe.duree_traversee()])


# ------------------------------------------------------------------ règles de dépôt

## Un navire accepte un achat (du marché) ou une unité des quais.
func _accepte_navire(data: Dictionary) -> bool:
	return data.has("achat") or (data.has("unite") and data["unite"] in europe.quais)


func _depot_navire(data: Dictionary, navire: Unite) -> void:
	if data.has("achat"):
		acheter(navire, data["achat"])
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
	vendre(data["navire"], data["cale"])


# ================================================================== construction de l'interface

func rafraichir() -> void:
	var pile := _nouveau_contenu()
	pile.add_child(_entete("Europe — port de %s   ·   Trésor : %d pièces d'or   ·   Impôt : %d %%"
			% [Europe.port(), europe.tresor, europe.impot], "Retour au Nouveau Monde (Échap)"))

	var milieu := HBoxContainer.new()
	milieu.add_theme_constant_override("separation", 16)
	milieu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pile.add_child(milieu)

	# À gauche : les navires au port, et ceux en mer.
	var gauche := VBoxContainer.new()
	gauche.add_theme_constant_override("separation", 12)
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	milieu.add_child(gauche)
	gauche.add_child(_navires())
	gauche.add_child(_en_mer())

	# À droite : les quais et le recrutement.
	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", 12)
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	milieu.add_child(droite)
	droite.add_child(_quais())
	droite.add_child(_recrutement())
	droite.add_child(_arsenal())

	pile.add_child(_marche())
	pile.add_child(_label(_texte_message, 15, Color(1, 0.93, 0.7)))


func _navires() -> Control:
	var pile := _panneau("Navires au port", null)
	if europe.navires_au_port.is_empty():
		pile.add_child(_label("Aucun navire au port. En haute mer, la touche V fait voile vers l'Europe.", 13))
		return pile.get_parent()
	for navire in europe.navires_au_port:
		var zone := _zone_panneau(PARCHEMIN_FONCE, _accepte_navire, _depot_navire.bind(navire))
		var contenu := VBoxContainer.new()
		contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(contenu)
		var titre := HBoxContainer.new()
		titre.add_child(_image(Unite.sprite(navire.type, navire.specialite), TAILLE_JETON, TextureRect.STRETCH_SCALE))
		titre.add_child(_label("%s  (%d / %d cales)" % [navire.nom(), navire.capacite() - navire.places_libres(),
				navire.capacite()], 15))
		var bouton := Button.new()
		bouton.text = "Partir pour le Nouveau Monde"
		bouton.pressed.connect(faire_partir.bind(navire))
		titre.add_child(bouton)
		contenu.add_child(titre)
		var cales := HBoxContainer.new()
		cales.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for p in navire.cargaison:
			cales.add_child(_jeton_unite(p, zone, "%s : glissez-le vers les quais pour qu'il débarque" % p.nom()))
		for i in navire.marchandises.size():
			var cale: Dictionary = navire.marchandises[i]
			cales.add_child(_glissable(cale["bien"], str(cale["quantite"]), {"cale": i, "navire": navire},
					"%d %s : glissez vers le marché pour vendre (%d pièces l'unité)"
					% [cale["quantite"], String(cale["bien"]).to_lower(), europe.prix_vente(cale["bien"])]))
		for i in navire.places_libres():
			cales.add_child(_place_vide())
		contenu.add_child(cales)
		pile.add_child(zone)
	return pile.get_parent()


## Les navires en pleine traversée, dessinés sur une bande de mer.
func _en_mer() -> Control:
	var pile := _panneau("En mer", null)
	if europe.voyages.is_empty():
		pile.add_child(_label("Aucun navire en mer.", 13))
		return pile.get_parent()
	# Une bande bleue (PanelContainer avec un fond « mer ») qui contient les navires.
	var mer := PanelContainer.new()
	# La mer : un simple fond bleu uni (StyleBoxFlat), bordé de bleu sombre.
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.22, 0.55)
	style.border_color = Color(0.05, 0.10, 0.30)
	style.set_border_width_all(3)
	style.set_content_margin_all(8)
	mer.add_theme_stylebox_override("panel", style)
	pile.add_child(mer)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 24)
	mer.add_child(rangee)
	for v in europe.voyages:
		var navire: Unite = v["navire"]
		var vers_europe: bool = v["vers"] == "europe"
		var tours: int = v["tours"]
		var carte_navire := VBoxContainer.new()
		var image := _image(Unite.sprite(navire.type, navire.specialite), TAILLE_JETON, TextureRect.STRETCH_SCALE)
		# flip_h retourne l'image : le navire « regarde » dans le sens de sa route.
		# Le sprite a la proue (l'avant) à gauche, vers le Nouveau Monde, à l'ouest ;
		# on le retourne quand il va vers l'Europe, à l'est (à droite).
		image.flip_h = vers_europe
		image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		carte_navire.add_child(image)
		var fleche := "→ Europe" if vers_europe else "← Nouveau Monde"
		var texte := _label("%s\n%s\nencore %d tour%s" % [navire.nom(), fleche, tours, "s" if tours > 1 else ""],
				12, Color.WHITE, true)
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		carte_navire.add_child(texte)
		rangee.add_child(carte_navire)
	return pile.get_parent()


func _quais() -> Control:
	var zone := _zone_panneau(PARCHEMIN, _accepte_quais, _depot_quais)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(pile)
	pile.add_child(_label("Sur les quais", 18))
	var rangee := HBoxContainer.new()
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.custom_minimum_size = Vector2(0, TAILLE_JETON)
	for u in europe.quais:
		rangee.add_child(_jeton_unite(u, zone, "%s : glissez-le sur un navire pour l'embarquer" % u.nom()))
	pile.add_child(rangee)
	if europe.quais.is_empty():
		pile.add_child(_label("Personne n'attend. Recrutez des colons ci-dessous.", 12))
	return zone


## L'arsenal et le chantier naval : un bouton par achat possible.
func _arsenal() -> Control:
	var pile := _panneau("Arsenal et chantier naval", null)
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 12)
	grille.add_theme_constant_override("v_separation", 6)
	pile.add_child(grille)
	for type in ["artillerie"] + Europe.NAVIRES_A_VENDRE.keys():
		var prix := europe.prix_achat_unite(type)
		var ligne := HBoxContainer.new()
		ligne.add_child(_image(Unite.sprite(type, ""), 32, TextureRect.STRETCH_SCALE))
		var bouton := Button.new()
		bouton.text = "%s  %d" % [Unite.TYPES[type]["nom"], prix]
		bouton.tooltip_text = _description_achat(type)
		bouton.disabled = europe.tresor < prix
		bouton.pressed.connect(_acheter.bind(type))
		ligne.add_child(bouton)
		grille.add_child(ligne)
	return pile.get_parent()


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


func _recrutement() -> Control:
	var pile := _panneau("Recruter des colons  (%d pièces d'or)" % europe.prix_recrutement(), null)
	pile.add_child(_label("Ces candidats sont prêts à partir pour le Nouveau Monde :", 13))
	pile.add_child(_label("Croix : %d / %d  (l'un d'eux partira gratuitement, poussé par les persécutions religieuses)"
			% [europe.croix, europe.seuil_croix()], 13))
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 12)
	pile.add_child(rangee)
	for i in europe.candidats.size():
		# Le rôle et la spécialité de la future recrue (un pionnier avec ses outils, etc.).
		var r := Europe.recrue(europe.candidats[i])
		var carte := VBoxContainer.new()
		var image := _image(Unite.sprite(r[0], r[1]), TAILLE_JETON, TextureRect.STRETCH_SCALE)
		image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		carte.add_child(image)
		var bouton := Button.new()
		bouton.text = Unite.nom_de(r[0], r[1])
		bouton.disabled = europe.tresor < europe.prix_recrutement()
		bouton.pressed.connect(recruter.bind(i))
		carte.add_child(bouton)
		rangee.add_child(carte)
	return pile.get_parent()


func _marche() -> Control:
	var zone := _zone_panneau(PARCHEMIN, _accepte_marche, _depot_marche)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(pile)
	pile.add_child(_label("Marché  (prix de vente / prix d'achat, à l'unité)", 18))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 6)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(ligne)
	for bien in Regles.MARCHANDISES:
		if bien in europe.boycotts:
			# Boycotté : on ne peut pas le faire glisser (données vides), et c'est écrit en rouge.
			ligne.add_child(_glissable(bien, "boycott", {}, "%s est boycotté." % bien, ROUGE))
			continue
		ligne.add_child(_glissable(bien, "%d / %d" % [europe.prix_vente(bien), europe.prix_achat(bien)],
				{"achat": bien},
				"%s : vente %d, achat %d. Glissez vers un navire pour acheter 100." % [bien,
				europe.prix_vente(bien), europe.prix_achat(bien)]))
	# Un bouton par boycott, pour payer les arriérés.
	if not europe.boycotts.is_empty():
		var boutons := HBoxContainer.new()
		for bien in europe.boycotts:
			var b := Button.new()
			b.text = "Lever le boycott de %s (%d or)" % [bien.to_lower(), europe.prix_levee_boycott(bien)]
			b.pressed.connect(lever_boycott.bind(bien))
			boutons.add_child(b)
		pile.add_child(boutons)
	return zone
