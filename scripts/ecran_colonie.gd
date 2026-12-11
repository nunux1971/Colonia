## L'ÉCRAN DE COLONIE : les terres autour, les bâtiments, l'entrepôt, la construction,
## les unités aux portes et les navires au port.
##
## Tout se fait par GLISSER-DÉPOSER, comme dans l'original :
##   - un colon vers une case (il y travaille ; un clic sur la case change le bien produit)
##     ou vers un bâtiment (il y fabrique) ;
##   - un habitant vers les PORTES : il sort de la colonie et redevient une unité ;
##   - une unité des portes vers une case ou un bâtiment : elle s'installe ;
##   - des mousquets, chevaux ou outils du stock SUR une unité aux portes : il l'équipe
##     (soldat, dragon, éclaireur, pionnier) ;
##   - une marchandise du stock vers un NAVIRE au port : elle est chargée (100 au plus) ;
##     une cale du navire vers l'ENTREPÔT : elle est déchargée ;
##   - une unité des portes vers un navire : elle embarque ; un passager vers les portes : il débarque.
##
## Les outils d'affichage communs (panneaux, jetons, zones de dépôt) viennent de la classe
## de base EcranBase (ecran_base.gd). Les RÈGLES sont dans colonie.gd : cet écran ne fait
## qu'afficher et transmettre les demandes du joueur.
class_name EcranColonie
extends EcranBase

signal habitant_sorti(colonie: Colonie, specialite: String)
signal colonie_abandonnee(colonie: Colonie)   # son dernier colon l'a quittée
signal unite_integree(unite: Unite)     # une unité de la carte est devenue habitant
## Un colon est déposé sur une case qui appartient à un village amérindien : c'est le jeu
## qui demande au joueur s'il veut acheter ou prendre la case (voir Jeu._negocier_terre).
signal terre_demandee(colonie: Colonie, d: Vector2i, habitant: Habitant)

const TAILLE_CASE := 96        # une tuile de 32 px affichée ×3

var colonie: Colonie
var carte: DonneesCarte
var brouillard: Brouillard
var occupees: Dictionary
## Les terres amérindiennes : { case: "Iroquois", … }. Le jeu les remplit avant ouvrir().
var terres_indiennes := {}
var texture_carte: Texture2D
## Fonctions (Callable) fournies par le jeu, appelées à chaque rafraîchissement :
## l'écran a toujours la liste à jour, sans avoir besoin de connaître le jeu.
var _unites_dehors: Callable      # unités sur la case de la colonie (aux portes)
var _navires_au_port: Callable    # navires sur la case de la colonie



## Ouvre l'écran sur une colonie. « occupees_ » : cases exploitées par les autres colonies.
func ouvrir(c: Colonie, carte_: DonneesCarte, brouillard_: Brouillard, occupees_: Dictionary,
		texture_carte_: Texture2D, unites_dehors: Callable, navires_au_port: Callable) -> void:
	colonie = c
	carte = carte_
	brouillard = brouillard_
	occupees = occupees_
	texture_carte = texture_carte_
	_unites_dehors = unites_dehors
	_navires_au_port = navires_au_port
	_texte_message = "Glissez les colons vers une case ou un bâtiment. Cliquez sur une case exploitée pour changer de production."
	visible = true
	rafraichir()


# ================================================================== actions du joueur

## « donnees » vient du glisser-déposer : {"habitant": …} ou {"unite": …}.
func deposer_sur_case(donnees: Dictionary, d: Vector2i) -> void:
	var h := _habitant_depuis(donnees)
	if h == null:
		return
	var c: Vector2i = colonie.case + d
	if terres_indiennes.has(c):
		_apres("Ces terres appartiennent aux %s." % terres_indiennes[c])
		terre_demandee.emit(colonie, d, h)
		return
	var erreur := colonie.affecter_case(h, d, carte, brouillard, occupees)
	_apres(erreur if erreur != "" else _texte_message)


## Le jeu nous prévient que la case a été achetée (ou prise) : le colon peut s'y installer.
func terre_liberee(d: Vector2i, h: Habitant) -> void:
	var c: Vector2i = colonie.case + d
	terres_indiennes.erase(c)
	occupees.erase(c)
	if not visible:
		return
	var erreur := colonie.affecter_case(h, d, carte, brouillard, occupees)
	_apres(erreur if erreur != "" else "%s s'installe sur ses nouvelles terres." % h.nom())


func deposer_dans_batiment(donnees: Dictionary, cle: String) -> void:
	var h := _habitant_depuis(donnees)
	if h:
		var erreur := colonie.affecter_batiment(h, cle)
		_apres(erreur if erreur != "" else _texte_message)


## Un habitant qu'on dépose aux portes : comme dans l'original, un menu demande ce qu'il
## devient en sortant (tel quel, ou équipé avec ce qu'il y a dans l'entrepôt).
func faire_sortir(h: Habitant) -> void:
	# Comme dans l'original : une colonie fortifiée (palissade ou mieux) ne peut pas tomber
	# sous 3 habitants. On ne peut donc pas non plus l'abandonner.
	if Habitats.fort_de(colonie.construits) != "" and colonie.population() <= 3:
		_apres("Avec une palissade, la colonie doit garder au moins 3 habitants.")
		return
	if colonie.population() <= 1:
		# Le dernier colon : sortir, c'est abandonner la colonie. On demande confirmation.
		var fenetre := ConfirmationDialog.new()
		fenetre.title = "Abandonner %s ?" % colonie.nom
		fenetre.dialog_text = ("C'est le dernier colon de %s. S'il part, la colonie est abandonnée :\n"
				+ "ses bâtiments et les marchandises de l'entrepôt seront perdus\n"
				+ "(chargez-les d'abord sur un navire ou un chariot si vous voulez les garder).") % colonie.nom
		fenetre.ok_button_text = "Abandonner la colonie"
		fenetre.cancel_button_text = "Rester"
		fenetre.confirmed.connect(_menu_sortie.bind(h, true))
		fenetre.confirmed.connect(fenetre.queue_free)
		fenetre.canceled.connect(fenetre.queue_free)
		add_child(fenetre)
		fenetre.popup_centered()
		return
	_menu_sortie(h, false)


## Le menu « que devient-il en sortant ? ». abandon : c'est le dernier colon.
func _menu_sortie(h: Habitant, abandon: bool) -> void:
	var stock: Dictionary = colonie.entrepot
	var outils := mini(Colonie.OUTILS_PIONNIER_MAX, stock["Outils"])
	var mousquets: bool = stock["Mousquets"] >= Colonie.EQUIPEMENT_SOLDAT
	var chevaux: bool = stock["Chevaux"] >= Colonie.EQUIPEMENT_DRAGON
	# Un PopupMenu : une petite fenêtre avec une liste de choix (comme un menu clic droit).
	var menu := PopupMenu.new()
	menu.add_item("%s, sans équipement" % h.nom(), 0)
	menu.add_item("Pionnier  (%d outils)" % maxi(outils, Colonie.OUTILS_PIONNIER_MIN), 1)
	menu.set_item_disabled(1, outils < Colonie.OUTILS_PIONNIER_MIN)
	menu.add_item("Soldat  (%d mousquets)" % Colonie.EQUIPEMENT_SOLDAT, 2)
	menu.set_item_disabled(2, not mousquets)
	menu.add_item("Éclaireur  (%d chevaux)" % Colonie.EQUIPEMENT_DRAGON, 3)
	menu.set_item_disabled(3, not chevaux)
	menu.add_item("Dragon  (%d mousquets, %d chevaux)" % [Colonie.EQUIPEMENT_SOLDAT, Colonie.EQUIPEMENT_DRAGON], 4)
	menu.set_item_disabled(4, not (mousquets and chevaux))
	menu.add_separator()
	menu.add_item("Annuler : il reste dans la colonie", 9)
	menu.id_pressed.connect(_sortir_comme.bind(h, abandon))
	# Fermé sans choix (Échap, clic à côté) : on le détruit, rien ne change.
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


## Le choix fait dans le menu de sortie.
func _sortir_comme(choix: int, h: Habitant, abandon := false) -> void:
	if choix == 9 or not h in colonie.habitants:
		return
	var avant: Array = _unites_dehors.call()
	var sortie := colonie.faire_sortir(h)
	# Le jeu crée l'unité aussitôt (le signal est traité immédiatement) : on la retrouve
	# en comparant les unités aux portes avant et après.
	habitant_sorti.emit(colonie, sortie["specialite"])
	var nouvelle: Unite = null
	for u in _unites_dehors.call():
		if not u in avant:
			nouvelle = u
	var message: String = "%s sort de la colonie." % h.nom()
	if nouvelle != null:
		match choix:
			1:
				message = colonie.equiper(nouvelle, "Outils")
			2:
				message = colonie.equiper(nouvelle, "Mousquets")
			3:
				message = colonie.equiper(nouvelle, "Chevaux")
			4:
				colonie.equiper(nouvelle, "Mousquets")
				message = colonie.equiper(nouvelle, "Chevaux")
		nouvelle.queue_redraw()
	if choix in [2, 4]:
		Sons.jouer("mousquets")
	if abandon:
		colonie_abandonnee.emit(colonie)     # le jeu retire la colonie de la carte
		fermer()
		return
	_apres(message)


## Des marchandises glissées depuis le stock SUR une unité aux portes.
func equiper(u: Unite, bien: String) -> void:
	_apres(colonie.equiper(u, bien))


func clic_case(d: Vector2i) -> void:
	var h := colonie.habitant_sur(d)
	if h:
		colonie.changer_bien(h, carte)
		_apres("")


## Si on dépose une UNITÉ (venue des portes ou d'un navire), elle entre d'abord dans la
## colonie. Renvoie l'habitant à placer, ou null si c'est impossible.
func _habitant_depuis(donnees: Dictionary) -> Habitant:
	if donnees.has("habitant"):
		return donnees["habitant"]
	var u: Unite = donnees["unite"]
	if u.est_navire():
		return null
	if u.est_a_bord():                   # un passager descend d'abord du navire
		var navire := u.transporteur
		navire.cargaison.erase(u)
		u.transporteur = null
		navire.queue_redraw()
	var depot := colonie.accueillir(u, carte, brouillard, occupees)
	_texte_message = "%s entre dans la colonie. %s" % [u.nom(), depot]
	unite_integree.emit(u)     # le jeu retire l'unité de la carte
	return colonie.habitants.back()


func debarquer_au_port(u: Unite) -> void:
	var navire := u.transporteur
	navire.debarquer(u, colonie.case)
	_apres("%s débarque : il attend aux portes." % u.nom())


func embarquer_au_port(navire: Unite, u: Unite) -> void:
	if not navire.est_navire():
		_apres("Un chariot ne transporte que des marchandises.")
		return
	if navire.places_libres() <= 0:
		_apres("Plus de place à bord de %s." % navire.nom().to_lower())
		return
	if u.type == "tresor" and navire.type != "galion":
		_apres("Seul un galion peut transporter un trésor.")
		return
	navire.embarquer(u)
	_apres("%s monte à bord de %s." % [u.nom(), navire.nom().to_lower()])


func charger_navire(navire: Unite, bien: String, quantite := -1) -> void:
	var n := mini(Europe.CALE, colonie.entrepot[bien]) if quantite < 0 else mini(quantite, colonie.entrepot[bien])
	if n <= 0:
		_apres("Il n'y a pas de %s à charger." % bien.to_lower())
		return
	var charge := navire.charger(bien, n)
	if charge <= 0:
		_apres("Plus de place dans les cales.")
		return
	colonie.entrepot[bien] -= charge
	_apres("%d %s chargés à bord." % [charge, bien.to_lower()])


func decharger(navire: Unite, i: int, quantite := -1) -> void:
	var cale: Dictionary = navire.marchandises[i]
	var n: int = cale["quantite"] if quantite < 0 else mini(quantite, cale["quantite"])
	cale["quantite"] -= n
	if cale["quantite"] <= 0:
		navire.marchandises.remove_at(i)
	colonie.entrepot[cale["bien"]] += n
	navire.queue_redraw()
	_apres("%d %s déchargés à l'entrepôt." % [n, String(cale["bien"]).to_lower()])


## Après chaque action, la colonie se redessine aussi sur la carte (population…).
func _apres(message: String) -> void:
	colonie.queue_redraw()
	super._apres(message)     # « super » : la version de la classe de base (EcranBase)


# ================================================================== règles de dépôt
# Chaque zone reçoit une fonction « accepte » (ce dépôt est-il permis ?) et une fonction
# « recoit » (que faire ?). Les données glissées sont décrites dans ecran_base.gd.

func _accepte_colon(data: Dictionary) -> bool:
	return data.has("habitant") or (data.has("unite") and not data["unite"].est_navire())


func _accepte_case(data: Dictionary, d: Vector2i) -> bool:
	return d != Vector2i.ZERO and _accepte_colon(data)


func _accepte_bien(data: Dictionary) -> bool:
	return data.has("bien")


func _accepte_cale(data: Dictionary) -> bool:
	return data.has("cale")


## Les portes acceptent un habitant (il sort) ou un passager d'un navire au port (il débarque).
func _accepte_portes(data: Dictionary) -> bool:
	return data.has("habitant") or (data.has("unite") and data["unite"].est_a_bord())


func _depot_portes(data: Dictionary) -> void:
	if data.has("habitant"):
		faire_sortir(data["habitant"])
	else:
		debarquer_au_port(data["unite"])


func _depot_equipement(data: Dictionary, u: Unite) -> void:
	equiper(u, data["bien"])


## Un navire accepte une marchandise du stock (chargement) ou une unité aux portes (embarquement).
func _accepte_navire(data: Dictionary) -> bool:
	if data.has("bien"):
		return true
	return data.has("unite") and not data["unite"].est_a_bord() and not data["unite"].est_navire()


func _depot_navire(data: Dictionary, navire: Unite) -> void:
	if data.has("bien"):
		var bien: String = data["bien"]
		if choisir_quantite(data):
			# Avec MAJ : on choisit combien charger (au plus ce qui tient à bord).
			var maxi_charge := mini(colonie.entrepot[bien], navire.place_pour(bien))
			demander_quantite("Charger : %s" % bien, maxi_charge, func(n: int) -> void: charger_navire(navire, bien, n))
		else:
			charger_navire(navire, bien)
	else:
		embarquer_au_port(navire, data["unite"])


func _depot_entrepot(data: Dictionary) -> void:
	var navire: Unite = data["navire"]
	var i: int = data["cale"]
	if choisir_quantite(data):
		var cale: Dictionary = navire.marchandises[i]
		demander_quantite("Décharger : %s" % cale["bien"], cale["quantite"],
				func(n: int) -> void: decharger(navire, i, n))
	else:
		decharger(navire, i)


# ================================================================== construction de l'interface

func rafraichir() -> void:
	var r := colonie.rapport(carte)
	var pile := _nouveau_contenu()
	var pop := colonie.population()
	pile.add_child(_entete("%s   ·   %d habitant%s   ·   soutien à l'indépendance : %d %%" % [colonie.nom, pop,
			"s" if pop > 1 else "", colonie.soutien()], "Retour à la carte (Échap)"))
	if colonie.bonus_liberte() > 0:
		pile.add_child(_label("Les Fils de la Liberté travaillent avec ardeur : +%d par travailleur." % colonie.bonus_liberte(),
				13, DORE))
	elif colonie.bonus_liberte() < 0:
		pile.add_child(_label(("Trop de tories (%d fidèles au roi) : ils traînent les pieds, %d par travailleur. " +
				"Il faut des cloches (hôtel de ville) !") % [colonie.tories(), colonie.bonus_liberte()],
				13, Color(0.85, 0.35, 0.25)))

	# La disposition, comme dans l'original :
	#   ┌ terres ───┐ ┌ bâtiments (5 colonnes) ─────────────────┐
	#   │           │ │                                          │
	#   ├ chantier ─┤ ├ aux portes ───────┐ ┌ navires ───────────┤
	#   └───────────┘ └───────────────────┘ └────────────────────┘
	#   ┌ entrepôt ──────────────────────────────────────────────┐
	var milieu := HBoxContainer.new()
	milieu.add_theme_constant_override("separation", 10)
	pile.add_child(milieu)
	milieu.add_child(_colonne_gauche(r))
	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", 10)
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.add_child(_batiments(r))
	# Les portes et le port côte à côte : chacun prend la moitié de la largeur
	# (SIZE_EXPAND_FILL sur les deux : l'HBox partage l'espace restant à parts égales).
	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 10)
	bas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var portes := _portes()
	portes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bas.add_child(portes)
	var port := _port()
	port.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bas.add_child(port)
	droite.add_child(bas)
	milieu.add_child(droite)

	pile.add_child(_entrepot(r))
	pile.add_child(_label(_texte_message, 15, Color(1, 0.93, 0.7)))


# ------------------------------------------------------------------ terres, construction, portes

func _colonne_gauche(r: Dictionary) -> Control:
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 8)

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

	var chantier := _chantier(r)
	chantier.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(chantier)
	return colonne


## Une des 9 cases de la grille des terres.
func _case(d: Vector2i, r: Dictionary) -> Control:
	# Les fonctions passées à la zone sont des « lambdas » (fonctions anonymes) :
	# elles se souviennent de « d », la case concernée.
	# bind(d) « attache » la case d à la fonction : la zone appellera par exemple
	# _accepte_case(data, d) et deposer_sur_case(data, d).
	var zone := _zone_libre(_accepte_case.bind(d), deposer_sur_case.bind(d), clic_case.bind(d))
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
		var centre := colonie.rendement_centre(carte)
		var prod := HBoxContainer.new()
		for bien in centre:
			prod.add_child(_icone(bien, 16))
			prod.add_child(_label(str(centre[bien]), 12, Color.WHITE, true))
		prod.position = Vector2(4, TAILLE_CASE - 20)
		prod.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(prod)
		zone.tooltip_text = "Centre de la colonie : il produit sans travailleur."
		return zone

	var h := colonie.habitant_sur(d)
	if h:
		# Une pastille claire et arrondie derrière le colon, pour qu'il ressorte sur le terrain.
		var pastille := Panel.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.98, 0.93, 0.78, 0.6)
		style.border_color = Color(0.2, 0.12, 0.05, 0.8)
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		pastille.add_theme_stylebox_override("panel", style)
		pastille.position = Vector2(12, 2)
		pastille.size = Vector2(TAILLE_CASE - 24, TAILLE_JETON + 6)
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(pastille)

		var jeton := _jeton(Unite.sprite(h.type, h.specialite), {"habitant": h}, zone,
				"%s : faites-le glisser vers un autre poste" % h.nom())
		jeton.position = Vector2((TAILLE_CASE - TAILLE_JETON) / 2.0, 4)
		zone.add_child(jeton)

		# La production, sur un bandeau sombre en bas de la case.
		var bandeau := ColorRect.new()
		bandeau.color = Color(0, 0, 0, 0.55)
		bandeau.position = Vector2(0, TAILLE_CASE - 22)
		bandeau.size = Vector2(TAILLE_CASE, 22)
		bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(bandeau)
		var info: Array = r["cases"].get(d, [h.bien, 0])
		var prod := HBoxContainer.new()
		prod.add_child(_icone(info[0], 16))
		prod.add_child(_label("%d %s" % [info[1], String(info[0]).to_lower()], 12, Color.WHITE, true))
		prod.position = Vector2(4, TAILLE_CASE - 21)
		prod.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(prod)
	else:
		var refus := colonie.statut_case(d, carte, brouillard, occupees)
		if terres_indiennes.has(c):
			# Terres indiennes : un voile rouge, et la marche à suivre dans l'infobulle.
			zone.add_child(_rect_couleur(Color(0.45, 0.12, 0.05, 0.4)))
			zone.tooltip_text += "\n(terres des %s : glissez un colon ici pour les acheter ou les prendre)" \
					% terres_indiennes[c]
		elif refus != "":
			# Case indisponible : assombrie, avec la raison dans l'infobulle.
			zone.add_child(_rect_couleur(Color(0, 0, 0, 0.55)))
			zone.tooltip_text += "\n(%s)" % refus
	return zone


## Les maisons de la colonie au centre de la grille (murs, puis toits teintés).
func _dessiner_colonie(zone: Control) -> void:
	# Un Control vide posé par-dessus la case : son signal « draw » nous laisse dessiner
	# dedans avec les mêmes fonctions que sur la carte (le dessin de 48 px, agrandi ×2).
	var dessin := Control.new()
	dessin.set_anchors_preset(Control.PRESET_FULL_RECT)
	dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dessin.draw.connect(func() -> void:
		Habitats.dessiner(dessin, Habitats.colonne_colonie(colonie.population()), colonie.couleur_nation,
				Habitats.fort_de(colonie.construits), Rect2(0, 0, TAILLE_CASE, TAILLE_CASE)))
	zone.add_child(dessin)


## Construction en cours.
func _chantier(r: Dictionary) -> Control:
	var chantier := _panneau("Construction", null)
	var possibles := colonie.projets_possibles(carte)
	if colonie.projet == "":
		chantier.add_child(_label("Tout est construit !", 14))
		return chantier.get_parent()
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
	chantier.add_child(_texte(p["desc"], 12, TAILLE_CASE * 3))
	if r["prod"]["Marteaux"] == 0:
		chantier.add_child(_label("Mettez un colon à la charpenterie (il faut du bois).", 12, ROUGE))
	# _panneau(…, null) n'a pas ajouté le panneau : on renvoie son parent (le PanelContainer).
	return chantier.get_parent()


## Aux portes : les unités présentes sur la case de la colonie, hors des murs.
func _portes() -> Control:
	var portes := _zone_panneau(Color(0.62, 0.50, 0.34), _accepte_portes, _depot_portes)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portes.add_child(pile)
	pile.add_child(_label("Aux portes de la colonie", 16))
	# HFlowContainer : comme une HBox, mais qui passe à la ligne quand la place manque
	# (comme les mots d'un paragraphe). Une foule aux portes n'élargit donc pas l'écran.
	var rangee := HFlowContainer.new()
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.custom_minimum_size = Vector2(0, TAILLE_JETON)
	for u in _unites_dehors.call():
		# Navires, chariots et canons ne deviennent pas des habitants : pas aux portes.
		if u.est_navire() or u.type in ["chariot", "artillerie", "tresor"]:
			continue
		var j := _jeton_unite(u, portes, "%s : glissez-le vers un poste pour qu'il s'installe" % u.nom())
		# Le jeton accepte lui-même les marchandises : c'est ainsi qu'on équipe une unité.
		j.accepte = _accepte_bien
		j.recoit = _depot_equipement.bind(u)
		rangee.add_child(j)
	pile.add_child(rangee)
	# Le mode d'emploi passe dans l'infobulle (souris immobile sur la zone) : ça fait gagner
	# de la place à l'écran.
	portes.tooltip_text = ("Glissez une unité vers une case ou un bâtiment pour qu'elle s'installe,\n"
			+ "un habitant ici pour qu'il sorte.\nGlissez des mousquets, chevaux ou outils du stock "
			+ "sur une unité pour l'équiper.")
	return portes


# ------------------------------------------------------------------ bâtiments

func _batiments(r: Dictionary) -> Control:
	var pile := _panneau("Bâtiments", null)
	var grille := GridContainer.new()
	# Autant de colonnes que la largeur le permet : chaque bâtiment prend environ 250 pixels
	# (3 places de 64, plus les cadres), et la colonne de gauche (terres, chantier) et les marges
	# environ 480.
	# En 1600 de large, ça fait 4 colonnes ; sur un écran plus large, 5.
	grille.columns = clampi(int((get_viewport_rect().size.x - 480) / 240), 3, 5)
	grille.add_theme_constant_override("h_separation", 10)
	grille.add_theme_constant_override("v_separation", 10)
	pile.add_child(grille)
	for cle in Regles.ORDRE_BATIMENTS:
		grille.add_child(_batiment(cle, r))
	return pile.get_parent()


static var _planche_batiments: Texture2D


func _dessins_batiments() -> Texture2D:
	if _planche_batiments == null:
		_planche_batiments = load(ThemeJeu.DOSSIER + "batiments.png")
	return _planche_batiments


func _batiment(cle: String, r: Dictionary) -> Control:
	var b: Dictionary = Regles.BATIMENTS[cle]
	var zone := _zone_panneau(PARCHEMIN_FONCE, _accepte_colon, deposer_dans_batiment.bind(cle))
	zone.custom_minimum_size = Vector2(3 * TAILLE_JETON + 30, 0)
	# Les 5 colonnes se partagent la largeur de l'écran.
	zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# En fond, l'illustration du bâtiment (outils/generer_batiments.py), à son niveau :
	# comme dans l'original, les ouvriers se tiennent devant. Un PanelContainer superpose
	# ses enfants : l'image d'abord (derrière), la pile de contenu ensuite (devant).
	var image := TextureRect.new()
	var dessin := AtlasTexture.new()
	dessin.atlas = _dessins_batiments()
	var colonne := clampi(colonie.niveau_batiment(cle), 1, 3) - 1
	dessin.region = Rect2(colonne * 192, Regles.ORDRE_BATIMENTS.find(cle) * 96, 192, 96)
	image.texture = dessin
	image.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(image)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(pile)

	# Le titre seul sur sa ligne (les noms longs comme « Comptoir de fourrures » tiennent
	# ainsi dans une colonne étroite) ; ce que fait le bâtiment est montré plus bas.
	pile.add_child(_label(colonie.nom_batiment(cle), 15))

	if not colonie.batiment_disponible(cle):
		zone.modulate = Color(1, 1, 1, 0.5)
		pile.add_child(_texte("À construire : %s" % colonie.construction_requise(cle), 12, 3 * TAILLE_JETON))
		return zone

	# Les places : un jeton par travailleur, un emplacement vide sinon.
	var places := HBoxContainer.new()
	places.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var occupants := colonie.dans_batiment(cle)
	for i in colonie.places_batiment(cle):
		if i < occupants.size():
			var h := occupants[i]
			places.add_child(_jeton(Unite.sprite(h.type, h.specialite), {"habitant": h}, zone,
					"%s : faites-le glisser vers un autre poste" % h.nom()))
		else:
			places.add_child(_place_vide())
	pile.add_child(places)

	if cle == "ecole":
		# L'école ne produit rien : on montre où en est chaque maître.
		zone.tooltip_text = ("Glissez ici un expert : il formera les colons de la colonie\n" +
				"(criminel → serviteur → colon libre → expert), un élève tous les %d tours.\n" +
				"École : métiers simples. Collège : artisans, éclaireur, pionnier, vétéran.\n" +
				"Université : tous les savoirs, y compris homme d'État et prédicateur.") % Regles.DUREE_ENSEIGNEMENT
		for maitre in occupants:
			pile.add_child(_texte("%s : %d / %d tours" % [maitre.nom(), maitre.enseignement, Regles.DUREE_ENSEIGNEMENT],
					12, 3 * TAILLE_JETON))
		if occupants.is_empty():
			pile.add_child(_label("Aucun maître.", 12))
		return zone

	var reel: int = r["batiments"][cle][0]
	var possible: int = r["batiments"][cle][1]
	# La production en une ligne compacte : [entrée] → [sortie] 6   (ou 4/6 en rouge quand
	# la matière première manque) ; le détail est dans l'infobulle.
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if b["entree"] != "":
		ligne.add_child(_icone(b["entree"], 18))
		ligne.add_child(_label("→", 14))
	if b["sortie"] != "":
		ligne.add_child(_icone(b["sortie"], 18))
	var detail := "%d %s par tour" % [reel, String(b["sortie"]).to_lower()]
	if reel < possible:
		ligne.add_child(_label(" %d/%d" % [reel, possible], 13, ROUGE))
		detail += " sur %d possibles : il manque du %s." % [possible, String(b["entree"]).to_lower()]
	else:
		ligne.add_child(_label(" %d" % reel, 13))
	pile.add_child(ligne)
	zone.tooltip_text = "%s\nGlissez un colon ici pour qu'il y travaille." % detail
	return zone


# ------------------------------------------------------------------ port

## Les navires sur la case de la colonie, avec leurs cales.
func _port() -> Control:
	var pile := _panneau("Navires et chariots", null)
	var navires: Array = _navires_au_port.call()
	if navires.is_empty():
		pile.add_child(_texte("Aucun navire ni chariot ici. Amenez-en un sur la case de la colonie pour charger des marchandises.",
				12, 3 * TAILLE_JETON))
		return pile.get_parent()
	var rangee := HFlowContainer.new()
	rangee.add_theme_constant_override("h_separation", 10)
	rangee.add_theme_constant_override("v_separation", 10)
	pile.add_child(rangee)
	for navire in navires:
		rangee.add_child(_carte_navire(navire))
	return pile.get_parent()


func _carte_navire(navire: Unite) -> Control:
	var zone := _zone_panneau(PARCHEMIN_FONCE, _accepte_navire, _depot_navire.bind(navire))
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(pile)
	pile.add_child(_label("%s  (%d / %d cales)" % [navire.nom(), navire.capacite() - navire.places_libres(),
			navire.capacite()], 15))
	var cales := HBoxContainer.new()
	cales.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in navire.cargaison:
		cales.add_child(_jeton_unite(p, zone, "%s : glissez-le vers les portes pour qu'il débarque" % p.nom()))
	for i in navire.marchandises.size():
		var cale: Dictionary = navire.marchandises[i]
		cales.add_child(_glissable(cale["bien"], str(cale["quantite"]), {"cale": i, "navire": navire},
				"%d %s : glissez vers l'entrepôt pour décharger" % [cale["quantite"], String(cale["bien"]).to_lower()]))
	for i in navire.places_libres():
		cales.add_child(_place_vide())
	pile.add_child(cales)
	return zone


# ------------------------------------------------------------------ entrepôt

func _entrepot(r: Dictionary) -> Control:
	# L'entrepôt est une zone de dépôt : on y décharge les cales des navires.
	var zone := _zone_panneau(PARCHEMIN, _accepte_cale, _depot_entrepot)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(pile)
	pile.add_child(_label("Entrepôt  (capacité : %d par marchandise)" % colonie.capacite(), 18))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 6)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(ligne)
	for bien in Regles.MARCHANDISES:
		var stock: int = colonie.entrepot[bien]
		# « bien » vient d'un tableau sans type : on précise que le résultat est un booléen.
		var plein: bool = bien != "Nourriture" and stock >= colonie.capacite()
		var info := "%s : glissez vers un navire pour charger" % bien
		if bien in ["Mousquets", "Outils", "Chevaux"]:
			info += ", ou sur une unité aux portes pour l'équiper"
		var case_bien := _glissable(bien, str(stock), {"bien": bien} if stock > 0 else {}, info,
				ROUGE if plein else ENCRE)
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
	return zone
