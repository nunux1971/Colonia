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

const TAILLE_CASE := 160       # une tuile de 32 px affichée ×5
## L'écran est un tableau de taille fixe, comme dans l'original (centré dans la fenêtre) :
##   ┌ en-tête : nom, date, or ───────────────────────────────────────────────┐
##   │ la VILLE : les bâtiments sur le sable    │ les TERRES (3 × 3) sur bois   │
##   │ (et le chantier)                         │ (nourriture, défense)         │
##   ├ aux PORTES ───────┬ le PORT ─────────────┬ la PRODUCTION ───────────────┤
##   └ l'ENTREPÔT : une case par marchandise ──────────────────────────────────┘
const LARGEUR := 1600
const HAUTEUR := 1000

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
## Fournies par le jeu : le prix pour ACHEVER le chantier en payant, et l'achat lui-même
## (prix_chantier.call(colonie) → or ; acheter_chantier.call(colonie) → message).
var prix_chantier := Callable()
## Fournie par le jeu : activer une unité (on ferme l'écran, elle devient l'unité active).
var activer_unite := Callable()
var acheter_chantier := Callable()
## Jeu.vente_douane(bien, n, vendre) : la somme d'une vente par la douane (et la vente).
var vente_douane := Callable()
## Une unité mise en sentinelle aux portes : le jeu la fait monter à bord d'un navire au
## port, s'il y en a un avec de la place (Jeu.embarquer_sentinelles_en).
var sentinelle_posee := Callable()
## L'onglet affiché dans le cadre du bas à droite, comme les trois boutons de l'original :
## "production" (la maison), "unites" (le mousquet), "construction" (le marteau).
var _onglet := "production"



## Ouvre l'écran sur une colonie. « occupees_ » : cases exploitées par les autres colonies.
func ouvrir(c: Colonie, carte_: DonneesCarte, brouillard_: Brouillard, occupees_: Dictionary,
		texture_carte_: Texture2D, unites_dehors: Callable, navires_au_port: Callable) -> void:
	colonie = c
	_avant_placement.clear()         # (« annuler » ne vaut que pour la colonie ouverte)
	carte = carte_
	brouillard = brouillard_
	occupees = occupees_
	texture_carte = texture_carte_
	_unites_dehors = unites_dehors
	_navires_au_port = navires_au_port
	_texte_message = "Glissez les colons vers une case ou un bâtiment. Cliquez sur une case exploitée pour changer de production."
	# Les nouvelles de la colonie ce tour-ci, s'il y en a : on les voit en entrant.
	var nouvelles := c.nouvelles.duplicate()
	if not nouvelles.is_empty():
		_texte_message = "Ce tour-ci : " + "   ·   ".join(nouvelles)
	visible = true
	rafraichir()
	# Et une fenêtre, pour ne pas les manquer : une seule fois (on les oublie ensuite).
	if not nouvelles.is_empty():
		c.nouvelles.clear()
		var fenetre := AcceptDialog.new()
		fenetre.title = "Nouvelles de %s" % c.nom
		fenetre.dialog_text = "\n".join(nouvelles)
		fenetre.ok_button_text = "Bien"
		fenetre.confirmed.connect(fenetre.queue_free)
		fenetre.canceled.connect(fenetre.queue_free)
		add_child(fenetre)
		fenetre.popup_centered()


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


## Clic droit sur un colon au travail (case ou bâtiment) : le faire sortir, ou lui faire
## oublier sa spécialité sans avoir à le sortir de la colonie.
func _menu_habitant(h: Habitant) -> void:
	var menu := PopupMenu.new()
	menu.add_separator(h.nom())
	menu.add_item("Sortir aux portes…", 0)
	var savoir: bool = h.specialite not in ["", "serviteur", "criminel", "converti"] \
			and Regles.SPECIALITES.has(h.specialite)
	if savoir:
		menu.add_item("Oublier sa spécialité  →  colon libre", 1)
	menu.id_pressed.connect(func(id: int) -> void:
		if id == 0:
			faire_sortir(h)
		else:
			_oublier_habitant(h))
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


func _oublier_habitant(h: Habitant) -> void:
	# Un maître d'école sans savoir n'enseigne plus rien : on le retire d'abord de l'école.
	if h.poste == "batiment" and h.batiment == "ecole":
		_apres("Retirez d'abord ce maître de l'école.")
		return
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Oublier sa spécialité ?"
	fenetre.dialog_text = "%s redeviendra un simple colon libre.\nSon savoir sera perdu : c'est définitif." % h.nom()
	fenetre.ok_button_text = "Oui, colon libre"
	fenetre.cancel_button_text = "Annuler"
	fenetre.confirmed.connect(func() -> void:
		var avant := h.nom()
		h.specialite = ""
		colonie.queue_redraw()
		_apres("%s est maintenant un colon libre." % avant))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


# ------------------------------------------------------------------ aide (infobulles)

## Où un spécialiste donne le meilleur de lui-même (« » : nulle part en particulier).
func _meilleur_poste(specialite: String) -> String:
	match specialite:
		"fermier":
			return "Expert : sur une case de terre, il donne +2 de nourriture (prairie, plaine, labourée si possible)."
		"pecheur":
			return "Expert : sur une case d'eau, il donne +2 de nourriture (il faut des docks)."
		"converti":
			return "Converti : +1 aux champs, à la pêche, aux fourrures et aux plantations. Plutôt sur une case."
		"serviteur":
			return "Serviteur : bon aux champs, moins bon dans un atelier (2/3)."
		"criminel":
			return "Petit criminel : à mettre aux champs ; dans un atelier, il ne produit qu'un tiers."
		"pionnier":
			return "Expert : défriche, laboure et trace les routes deux fois plus vite. Il travaille sur la carte."
		"eclaireur":
			return "Expert : tire le meilleur des rumeurs et des ruines, parle aux chefs amérindiens."
		"veteran", "continental":
			return "Soldat d'élite : armé et fortifié, il défend la colonie."
	for bien in Regles.METIERS_CASES:
		if Regles.METIERS_CASES[bien] == specialite:
			return "Expert : sur une case qui produit du %s, il en donne le double." % String(bien).to_lower()
	for cle in Regles.METIERS_BATIMENTS:
		if Regles.METIERS_BATIMENTS[cle] == specialite:
			return "Expert : dans le bâtiment « %s », il produit le double." % colonie.nom_batiment(cle)
	return ""


## L'infobulle d'une unité aux portes : ce qu'elle est, et tout ce qu'on peut en faire.
func _aide_portes(u: Unite) -> String:
	var l := PackedStringArray()
	var titre := u.nom()
	if u.type == "pionnier":
		titre += " (%d outils)" % u.outils
	if u.texte_ordres() != "":
		titre += " — %s" % u.texte_ordres()      # fortifié, en sentinelle… (0.18.0)
	l.append(titre)
	var poste := _meilleur_poste(u.specialite)
	if poste != "":
		l.append(poste)
	l.append("")
	l.append("• Glissez-le sur une case ou un bâtiment : il entre dans la colonie et y travaille.")
	if (_navires_au_port.call() as Array).any(func(n: Unite) -> bool: return n.est_navire()):
		l.append("• Glissez-le sur un navire au port : il embarque.")
	var equipement := PackedStringArray()
	if u.type in ["colon", "eclaireur"]:
		equipement.append("armer (%d mousquets)" % Colonie.EQUIPEMENT_SOLDAT)
	if u.type in ["colon", "soldat"]:
		equipement.append("monter à cheval (%d chevaux)" % Colonie.EQUIPEMENT_DRAGON)
	if u.type == "colon" or (u.type == "pionnier" and u.outils < Colonie.OUTILS_PIONNIER_MAX):
		equipement.append("prendre des outils (%d à %d)" % [Colonie.OUTILS_PIONNIER_MIN, Colonie.OUTILS_PIONNIER_MAX])
	if u.type in ["soldat", "dragon", "eclaireur", "pionnier"]:
		equipement.append("rendre son équipement")
	if u.peut_oublier_specialite():
		equipement.append("oublier sa spécialité")
	if not equipement.is_empty():
		l.append("• Clic : " + ", ".join(equipement) + ".")
		l.append("  (ou glissez des mousquets, chevaux ou outils de l'entrepôt sur lui)")
	l.append("• Clic droit : ses ordres (fortifier, sentinelle, activer…).")
	match u.type:
		"pionnier":
			l.append("• Sur la carte : P ou L pour défricher ou labourer, R pour une route (%d outils par travail)." \
					% Unite.OUTILS_PAR_TRAVAIL)
		"eclaireur":
			l.append("• Sur la carte : visitez villages et ruines ; clic droit → exploration automatique.")
		"soldat", "dragon":
			l.append("• Fortifié (F) dans la colonie, il la défend ; sinon, il peut attaquer.")
	return "\n".join(l)


## L'infobulle d'un habitant (sur une case ou dans un bâtiment).
func _aide_habitant(h: Habitant) -> String:
	var l := PackedStringArray()
	l.append(h.nom())
	var poste := _meilleur_poste(h.specialite)
	if poste != "":
		l.append(poste)
	l.append("")
	if h.poste == "case":
		l.append("• Clic : changer ce qu'il produit sur cette case (nourriture, bois…).")
	l.append("• Glissez-le sur une autre case ou un autre bâtiment : il change de travail.")
	l.append("• Glissez-le sur les portes (en bas) pour qu'il sorte, équipé ou non.")
	l.append("• Clic droit : le faire sortir%s." % (", oublier sa spécialité" if h.specialite not in
			["", "serviteur", "criminel", "converti"] and Regles.SPECIALITES.has(h.specialite) else ""))
	return "\n".join(l)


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
## Équipée autrement, l'unité perd ses ordres (fortifiée, sentinelle…) : on le dit.
func equiper(u: Unite, bien: String) -> void:
	var ordres := u.texte_ordres()
	_apres(colonie.equiper(u, bien) + _ordres_perdus(u, ordres))


## Le bout de message « elle n'est plus fortifiée » après un changement d'équipement.
func _ordres_perdus(u: Unite, avant: String) -> String:
	if avant == "" or u.texte_ordres() == avant:
		return ""
	return " Ses ordres (%s) sont annulés." % avant


## Le menu d'une unité aux portes : ce qu'on peut lui donner (si l'entrepôt en a assez)
## ou lui reprendre. Les choix impossibles sont grisés, avec ce qui manque.
func _menu_equipement(u: Unite) -> void:
	var menu := PopupMenu.new()
	var actions: Array[Callable] = []
	var stock := colonie.entrepot
	var choix := _choix_equipement(u)
	if choix.is_empty():
		return
	menu.add_separator(u.nom())
	for c in choix:
		var texte: String = c[0]
		if not c[1]:
			texte += "   (en stock : %d)" % stock[c[3]]
		menu.add_item(texte, actions.size())
		menu.set_item_disabled(menu.item_count - 1, not c[1])
		actions.append(c[2])
	menu.id_pressed.connect(func(id: int) -> void:
		actions[id].call())
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


## Ce qu'on peut faire de l'équipement d'une unité aux portes :
## [texte, possible ?, action, marchandise manquante (pour le message)].
func _choix_equipement(u: Unite) -> Array:
	var stock := colonie.entrepot
	var choix := []
	if u.type in ["colon", "eclaireur"]:
		choix.append(["Armer : %d mousquets  →  %s" % [Colonie.EQUIPEMENT_SOLDAT, "soldat" if u.type == "colon" else "dragon"],
				stock["Mousquets"] >= Colonie.EQUIPEMENT_SOLDAT, equiper.bind(u, "Mousquets"), "Mousquets"])
	if u.type in ["colon", "soldat"]:
		choix.append(["Monter à cheval : %d chevaux  →  %s" % [Colonie.EQUIPEMENT_DRAGON, "éclaireur" if u.type == "colon" else "dragon"],
				stock["Chevaux"] >= Colonie.EQUIPEMENT_DRAGON, equiper.bind(u, "Chevaux"), "Chevaux"])
	if u.type == "colon" or (u.type == "pionnier" and u.outils < Colonie.OUTILS_PIONNIER_MAX):
		choix.append(["Prendre des outils  →  pionnier",
				stock["Outils"] >= (Colonie.OUTILS_PIONNIER_MIN if u.type == "colon" else 1), equiper.bind(u, "Outils"), "Outils"])
	if u.type in ["soldat", "dragon"]:
		choix.append(["Rendre les mousquets", true, _desequiper.bind(u, "Mousquets"), ""])
	if u.type in ["dragon", "eclaireur"]:
		choix.append(["Rendre les chevaux", true, _desequiper.bind(u, "Chevaux"), ""])
	if u.type == "pionnier":
		choix.append(["Rendre les outils (%d)" % u.outils, true, _desequiper.bind(u, "Outils"), ""])
	if u.peut_oublier_specialite():
		choix.append(["Oublier sa spécialité  →  colon libre", true, _confirmer_retrograder.bind(u), ""])
	return choix


## Clic droit sur une unité (aux portes, dans l'onglet « unités », ou un navire au port) :
## ses ORDRES. « Activer » ferme l'écran et en fait l'unité active sur la carte.
func _menu_ordres(u: Unite) -> void:
	var menu := PopupMenu.new()
	var etat := u.texte_ordres()
	menu.add_separator(u.nom() + ("  (%s)" % etat if etat != "" else ""))
	var actions: Array[Callable] = []
	var ajouter := func(texte: String, action: Callable) -> void:
		menu.add_item(texte, actions.size())
		actions.append(action)
	if activer_unite.is_valid():
		ajouter.call("Activer", func() -> void:
			fermer()
			activer_unite.call(u))
	if not u.fortifie:
		ajouter.call("Fortifier", func() -> void:
			u.annuler_ordres()
			u.fortifie = true
			_apres("%s se fortifie." % u.nom()))
	if not u.sentinelle:
		ajouter.call("Sentinelle", func() -> void:
			u.annuler_ordres()
			u.sentinelle = true
			var montes := ""
			if sentinelle_posee.is_valid():
				montes = sentinelle_posee.call(u.case, false)
			_apres(montes if montes != "" else "%s monte la garde (sentinelle)." % u.nom()))
	if u.fortifie or u.sentinelle or not u.chemin.is_empty() or u.travail != "" or u.vers_europe:
		ajouter.call("Annuler les ordres", func() -> void:
			u.annuler_ordres()
			_apres("%s n'a plus d'ordres." % u.nom()))
	menu.id_pressed.connect(func(id: int) -> void:
		actions[id].call())
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


## Rétrograder un spécialiste en colon libre : on demande confirmation (c'est définitif).
func _confirmer_retrograder(u: Unite) -> void:
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Oublier sa spécialité ?"
	fenetre.dialog_text = "%s redeviendra un simple colon libre.\nSon savoir sera perdu : c'est définitif." % u.nom()
	fenetre.ok_button_text = "Oui, colon libre"
	fenetre.cancel_button_text = "Annuler"
	fenetre.confirmed.connect(func() -> void:
		var avant := u.nom()
		u.oublier_specialite()
		_apres("%s est maintenant un %s." % [avant, u.nom().to_lower()]))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


func _desequiper(u: Unite, quoi: String) -> void:
	var ordres := u.texte_ordres()
	_apres(colonie.desequiper(u, quoi) + _ordres_perdus(u, ordres))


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
	navire.annuler_ordres()        # on s'en occupe : il n'est plus fortifié ni en sentinelle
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
	# Comme dans l'original, charger un navire ou un chariot annule ses ordres (fortifié,
	# sentinelle…) : on le prépare à partir.
	navire.annuler_ordres()
	_apres("%d %s chargés à bord." % [charge, bien.to_lower()])


func decharger(navire: Unite, i: int, quantite := -1) -> void:
	var cale: Dictionary = navire.marchandises[i]
	var bien: String = cale["bien"]
	var n: int = cale["quantite"] if quantite < 0 else mini(quantite, cale["quantite"])
	var place := colonie.capacite() - int(colonie.entrepot[bien])
	var douane: bool = "douane" in colonie.construits
	var vendue_par_douane: bool = douane and not bien in colonie.douane_exclus
	# Pas assez de place (la nourriture n'a pas de limite) : le surplus serait perdu en fin
	# de tour. Sauf si la douane vend déjà cette marchandise : elle écoulera le surplus.
	if bien != "Nourriture" and n > place and not vendue_par_douane:
		_trop_plein(navire, i, n, maxi(0, place), douane)
		return
	_decharger_vraiment(navire, i, n)


## La question quand l'entrepôt ne peut pas tout prendre : décharger ce qui tient, tout
## décharger (le surplus sera perdu), ou — s'il y a une douane — vendre le surplus.
func _trop_plein(navire: Unite, i: int, n: int, place: int, douane: bool) -> void:
	var bien: String = navire.marchandises[i]["bien"]
	var surplus := n - place
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Entrepôt plein"
	fenetre.dialog_text = "L'entrepôt ne peut prendre que %d %s de plus (capacité %d).\nSi vous déchargez les %d, %d seront PERDUS en fin de tour." % [
			place, bien.to_lower(), colonie.capacite(), n, surplus]
	fenetre.ok_button_text = "Tout décharger (%d perdus)" % surplus
	fenetre.cancel_button_text = "Annuler"
	fenetre.confirmed.connect(func() -> void: _decharger_vraiment(navire, i, n))
	if place > 0:
		fenetre.add_button("Décharger %d seulement" % place, false, "place")
	var gain := -1
	if douane and vente_douane.is_valid():
		gain = vente_douane.call(bien, surplus, false)
		if gain >= 0:
			var texte := "Décharger %d, la douane vend %d (%d or)" % [place, surplus, gain] if place > 0 \
					else "La douane vend les %d (%d or)" % [surplus, gain]
			fenetre.add_button(texte, false, "vendre")
	fenetre.custom_action.connect(func(action: StringName) -> void:
		fenetre.hide()
		if action == "place":
			_decharger_vraiment(navire, i, place)
		elif action == "vendre":
			# La douane vend le surplus tout de suite, directement depuis la cale.
			var cale: Dictionary = navire.marchandises[i]
			cale["quantite"] -= surplus
			vente_douane.call(bien, surplus, true)
			if cale["quantite"] <= 0:
				navire.marchandises.remove_at(i)
				_apres("La douane vend %d %s : %d or." % [surplus, bien.to_lower(), gain])
			else:
				_decharger_vraiment(navire, i, place)
				_apres("%d %s déchargés, et la douane en vend %d : %d or." % [place, bien.to_lower(), surplus, gain])
		fenetre.queue_free())
	fenetre.canceled.connect(fenetre.queue_free)
	fenetre.confirmed.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


func _decharger_vraiment(navire: Unite, i: int, n: int) -> void:
	var cale: Dictionary = navire.marchandises[i]
	cale["quantite"] -= n
	if cale["quantite"] <= 0:
		navire.marchandises.remove_at(i)
	colonie.entrepot[cale["bien"]] += n
	navire.annuler_ordres()
	navire.queue_redraw()
	_apres("%d %s déchargés à l'entrepôt." % [n, String(cale["bien"]).to_lower()])


## Transborde une cale d'un transport à l'autre (chariot → navire, navire → chariot…),
## sans passer par l'entrepôt. « quantite » < 0 : tout ce qui tient.
func transborder(depuis: Unite, i: int, vers: Unite, quantite := -1) -> void:
	var cale: Dictionary = depuis.marchandises[i]
	var bien: String = cale["bien"]
	var voulu: int = cale["quantite"] if quantite < 0 else mini(quantite, cale["quantite"])
	var charge := vers.charger(bien, voulu)
	if charge <= 0:
		_apres("Plus de place à bord de %s." % vers.nom().to_lower())
		return
	cale["quantite"] -= charge
	if cale["quantite"] <= 0:
		depuis.marchandises.remove_at(i)
	depuis.annuler_ordres()
	vers.annuler_ordres()
	depuis.queue_redraw()
	_apres("%d %s passent de %s à %s." % [charge, bien.to_lower(), depuis.nom().to_lower(), vers.nom().to_lower()])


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


## Pour l'éclairage pendant un glisser : une case où ce colon pourrait vraiment aller.
func _case_utilisable(data: Dictionary, d: Vector2i) -> bool:
	if not _accepte_case(data, d):
		return false
	var c: Vector2i = colonie.case + d
	if colonie.statut_case(d, carte, brouillard, occupees) != "" and not terres_indiennes.has(c):
		return false
	var deja := colonie.habitant_sur(d)
	return deja == null or deja == data.get("habitant")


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


## Un navire accepte une marchandise du stock (chargement), une unité aux portes
## (embarquement), ou une cale d'un AUTRE transport au port (transbordement direct,
## chariot ↔ navire, sans passer par l'entrepôt).
func _accepte_navire(data: Dictionary) -> bool:
	if data.has("bien") or data.has("cale"):
		return true
	return data.has("unite") and not data["unite"].est_a_bord() and not data["unite"].est_navire()


func _depot_navire(data: Dictionary, navire: Unite) -> void:
	if data.has("cale"):
		var depuis: Unite = data["navire"]
		if depuis == navire:
			return                     # lâchée sur son propre transport : rien à faire
		var i: int = data["cale"]
		var cale: Dictionary = depuis.marchandises[i]
		if choisir_quantite(data):
			demander_quantite("Transborder : %s" % cale["bien"], mini(cale["quantite"], navire.place_pour(cale["bien"])),
					func(n: int) -> void: transborder(depuis, i, navire, n))
		else:
			transborder(depuis, i, navire)
		return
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
	var tableau := _nouveau_tableau()
	# Le bandeau fait 50 de haut : le bouton « Retour » (avec le cadre du thème) en a besoin.
	_placer(tableau, _en_tete_colonie(), Rect2(0, 0, LARGEUR, 50))

	# La VILLE, comme dans l'original : chaque bâtiment a sa place sur le sable ; là où
	# rien n'est encore construit pousse un bosquet (voir _ville).
	_ville(tableau, r)

	# Les TERRES : la grille des 9 cases sur le bois, et ce qu'il faut savoir dessous.
	_placer(tableau, _terres(r), Rect2(1065, 62, 3 * TAILLE_CASE, 3 * TAILLE_CASE))
	_placer(tableau, _infos_colonie(r), Rect2(1030, 550, 550, 130))

	# En bas : les portes, le port, la production.
	_placer(tableau, _portes(), Rect2(0, 686, 560, 214))
	_placer(tableau, _port(), Rect2(566, 686, 524, 214))
	_placer(tableau, _panneau_droite(r), Rect2(1096, 686, 504, 214))
	var message := _label(_texte_message, 15, Color(1, 0.93, 0.7), true)
	message.clip_text = true
	_placer(tableau, message, Rect2(10, 902, LARGEUR - 20, 26))
	_placer(tableau, _entrepot(r), Rect2(0, 930, LARGEUR, 70))


## Jette l'ancien tableau et en pose un neuf, centré dans la fenêtre (le fond de bois de
## l'écran reste visible autour, et sous les terres).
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
	return tableau


## Pose un élément à une place fixe du tableau.
func _placer(tableau: Control, element: Control, place: Rect2) -> void:
	element.position = place.position
	element.custom_minimum_size = place.size
	element.size = place.size
	tableau.add_child(element)


## Un fond de paysage (ciel et prairie, ou ciel et mer) pour les cadres du bas.
func _style_paysage(fichier: String) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = load(ThemeJeu.DOSSIER + fichier)
	st.set_content_margin_all(8)
	return st


## Une pastille noire avec un nombre et une icône, comme les chiffres de production de
## l'original (« 44 [cloche] »). « couleur » : rouge quand ça manque.
func _pastille(texte: String, bien: String, couleur := Color.WHITE) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.02, 0.02, 0.92)
	st.border_color = Color(0.85, 0.82, 0.74, 0.9)      # un fin liseré clair, comme l'original
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 6
	st.content_margin_right = 4
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 3)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ligne)
	ligne.add_child(_label(texte, 18, couleur))
	if bien != "":
		var icone := _icone(bien, 24)
		icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(icone)
	return p


func _en_tete_colonie() -> Control:
	var panneau := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.22, 0.13, 0.07)
	st.border_color = Color(0.1, 0.06, 0.03)
	st.border_width_bottom = 3
	st.set_content_margin_all(4)
	panneau.add_theme_stylebox_override("panel", st)
	var pop := colonie.population()
	var texte := "%s   ·   %d habitant%s" % [colonie.nom, pop, "s" if pop > 1 else ""]
	if infos_jeu.is_valid():
		texte += "   ·   " + String(infos_jeu.call())
	# Une ligne en petits caractères (18) : en 27, le titre et le bouton débordaient du bandeau.
	var ligne := HBoxContainer.new()
	var titre := _label(texte, 18, DORE)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(titre)
	var bouton := Button.new()
	bouton.text = "Retour à la carte (Échap)"
	bouton.add_theme_font_size_override("font_size", ThemeJeu.TAILLE)
	bouton.pressed.connect(fermer)
	ligne.add_child(bouton)
	panneau.add_child(ligne)
	return panneau


## La liste des constructions qui ne sont pas des ateliers : en encre foncée celles qui
## sont bâties, en pâle celles qui restent à faire (l'infobulle dit à quoi elles servent).
func _autres_constructions() -> Control:
	var cadre := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.95, 0.88, 0.7, 0.55)
	st.border_color = Color(0.45, 0.32, 0.18, 0.8)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(8)
	cadre.add_theme_stylebox_override("panel", st)
	# À gauche la liste des autres constructions ; à droite, le dessin de la DOUANE, sur
	# lequel on clique pour la régler (pâle tant qu'elle n'est pas construite).
	var deux := HBoxContainer.new()
	deux.add_theme_constant_override("separation", 8)
	cadre.add_child(deux)
	var pile := VBoxContainer.new()
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deux.add_child(pile)
	deux.add_child(_dessin_douane())
	pile.add_child(_label("Autres constructions", 15))
	var ateliers := {}
	for niveaux in Regles.NIVEAUX.values():
		for n in niveaux:
			ateliers[n[0]] = true
	var liste := HFlowContainer.new()
	liste.add_theme_constant_override("h_separation", 14)
	liste.add_theme_constant_override("v_separation", 2)
	pile.add_child(liste)
	for cle in Regles.ORDRE_PROJETS:
		var p: Dictionary = Regles.PROJETS[cle]
		if ateliers.has(cle) or p.has("unite") or cle == "douane":
			continue                           # (la douane a son dessin, à droite)
		# Loin de l'eau : ni docks, ni cale sèche, ni chantier naval dans la liste.
		if cle in ["docks", "cale_seche", "chantier_naval"] and not colonie.est_cotiere(carte):
			continue
		var bati: bool = cle in colonie.construits
		var nom := _label(p["nom"], 14, ENCRE if bati else Color(0.35, 0.28, 0.2, 0.45))
		nom.mouse_filter = Control.MOUSE_FILTER_STOP
		nom.tooltip_text = "%s%s\n%s" % [p["nom"], "" if bati else " (pas encore construit)", p.get("desc", "")]
		liste.add_child(nom)
	return cadre


## Le dessin de la douane (douane.png), avec son nom. Construite : en couleurs, et un clic
## ouvre son réglage. Pas encore construite : pâle, l'infobulle dit ce qu'elle fera.
func _dessin_douane() -> Control:
	var p: Dictionary = Regles.PROJETS["douane"]
	var bati: bool = "douane" in colonie.construits
	var boite := VBoxContainer.new()
	boite.custom_minimum_size = Vector2(144, 0)
	boite.mouse_filter = Control.MOUSE_FILTER_STOP
	boite.tooltip_text = "Douane%s\n%s%s" % ["" if bati else " (pas encore construite)", p.get("desc", ""),
			"\nClic : choisir ce qu'elle vend." if bati else ""]
	var image := _image(load(ThemeJeu.DOSSIER + "douane.png") as Texture2D, 144, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	image.custom_minimum_size = Vector2(144, 72)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.modulate = Color.WHITE if bati else Color(1, 1, 1, 0.3)
	boite.add_child(image)
	var nom := _label("Douane", 15, ENCRE if bati else Color(0.35, 0.28, 0.2, 0.45))
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(nom)
	if bati:
		boite.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		boite.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_regler_douane())
	return boite


# ------------------------------------------------------------------ terres, construction, portes

## Les 9 cases : la colonie au centre, ses 8 voisines autour.
func _terres(r: Dictionary) -> Control:
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 0)
	grille.add_theme_constant_override("v_separation", 0)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			grille.add_child(_case(Vector2i(dx, dy), r))
	return grille


## Sous les terres : la croissance, la défense, la capacité de l'entrepôt.
func _infos_colonie(r: Dictionary) -> Control:
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 2)
	var nourriture: int = r["net"]["Nourriture"]
	var croissance := "Nourriture : %d / %d  (%+d par tour)" % [
			colonie.entrepot["Nourriture"], colonie.nourriture_croissance(), nourriture]
	if nourriture > 0:
		var tours := ceili(float(colonie.nourriture_croissance() - colonie.entrepot["Nourriture"]) / nourriture)
		croissance += "\nUn nouveau colon dans %d tour%s." % [maxi(1, tours), "s" if tours > 1 else ""]
	elif nourriture < 0:
		croissance += "\nAttention, les réserves baissent !"
	pile.add_child(_label(croissance, 15, Color(1, 0.6, 0.5) if nourriture < 0 else DORE, true))
	var soldats := 0
	for u in _unites_dehors.call():
		if u.est_militaire():
			soldats += 1
	var fort := Habitats.fort_de(colonie.construits)
	pile.add_child(_label("Défense : %s, %d soldat%s." % [
			fort if fort != "" else "aucune fortification", soldats, "s" if soldats > 1 else ""], 15, DORE, true))
	pile.add_child(_label("Entrepôt : %d par marchandise." % colonie.capacite(), 15, DORE, true))
	return pile


## Une des 9 cases de la grille des terres.
func _case(d: Vector2i, r: Dictionary) -> Control:
	# Les fonctions passées à la zone sont des « lambdas » (fonctions anonymes) :
	# elles se souviennent de « d », la case concernée.
	# bind(d) « attache » la case d à la fonction : la zone appellera par exemple
	# _accepte_case(data, d) et deposer_sur_case(data, d).
	var zone := _zone_libre(_accepte_case.bind(d), deposer_sur_case.bind(d), clic_case.bind(d))
	(zone as ZoneLibre).eclairable = _case_utilisable.bind(d)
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
	match carte.fleuve_en(c.x, c.y):
		1: zone.tooltip_text += "\nRivière : +1 nourriture et +1 aux autres productions."
		2: zone.tooltip_text += "\nGrand fleuve : +2 nourriture et +1 aux autres productions."
	if carte.foret_en(c.x, c.y):
		zone.tooltip_text += "\nForêt : du bois et des fourrures. Un pionnier peut la défricher pour cultiver."
	if carte.ressource_en(c.x, c.y) > 0:
		zone.tooltip_text += ("\nRessource : %s (sous la forêt : un pionnier doit défricher pour la cultiver)."
				if carte.ressource_sous_foret(c.x, c.y) else "\nRessource : %s (production doublée).") \
				% Regles.RESSOURCES[carte.ressource_en(c.x, c.y)]["nom"]
		if Regles.RESSOURCES[carte.ressource_en(c.x, c.y)]["bien"] == "Argent":
			zone.tooltip_text += "\nLe filon s'épuise : encore %d tours d'exploitation." % carte.reserve_filon(c.x, c.y)
	if d != Vector2i.ZERO and colonie.habitant_sur(d) == null:
		zone.tooltip_text += "\nGlissez un colon ici pour qu'il travaille cette case."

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
		var produits := PackedStringArray()
		for bien in centre:
			produits.append("%d %s" % [centre[bien], String(bien).to_lower()])
		zone.tooltip_text = ("Centre de la colonie : il produit tout seul, sans travailleur (%s).\n" +
				"Labourer cette case (pionnier) augmente la nourriture.") % ", ".join(produits)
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

		var jeton := _jeton(Unite.sprite(h.type, h.specialite), {"habitant": h}, zone, _aide_habitant(h))
		jeton.position = Vector2((TAILLE_CASE - TAILLE_JETON) / 2.0, 4)
		jeton.clic_droit = _menu_habitant.bind(h)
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
				Habitats.fort_de(colonie.construits), Rect2(8, 8, 144, 144)))
	zone.add_child(dessin)


## Aux portes : les unités présentes sur la case de la colonie, hors des murs.
func _portes() -> Control:
	var portes := _zone_panneau(Color(0.62, 0.50, 0.34), _accepte_portes, _depot_portes)
	portes.add_theme_stylebox_override("panel", _style_paysage("paysage.png"))
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portes.add_child(pile)
	# Le titre, et l'esprit de liberté (comme le « 100 % (11) » de l'original).
	var rebelles := colonie.population() * colonie.soutien() / 100
	# Le bonus de liberté, bien visible : +1 à 50 % de rebelles, +2 à 100 % (par travailleur).
	var bonus := colonie.bonus_liberte()
	var texte_bonus := ""
	if bonus > 0:
		texte_bonus = "   ·   Bonus : +%d par travailleur" % bonus
	elif bonus < 0:
		texte_bonus = "   ·   Tories : %d par travailleur" % bonus
	pile.add_child(_label("Aux portes   ·   Liberté : %d %%  (%d rebelle%s, %d tor%s)%s" % [colonie.soutien(),
			rebelles, "s" if rebelles > 1 else "", colonie.tories(), "ies" if colonie.tories() > 1 else "y", texte_bonus],
			15, DORE if bonus > 0 else (Color(1, 0.6, 0.5) if bonus < 0 else Color.WHITE), true))
	# HFlowContainer : comme une HBox, mais qui passe à la ligne quand la place manque
	# (comme les mots d'un paragraphe). Une foule aux portes n'élargit donc pas l'écran.
	var rangee := HFlowContainer.new()
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.custom_minimum_size = Vector2(0, TAILLE_JETON)
	for u in _unites_dehors.call():
		# Navires, chariots et canons ne deviennent pas des habitants : pas aux portes.
		if u.est_navire() or u.type in ["chariot", "artillerie", "tresor"]:
			continue
		var j := _jeton_unite(u, portes, _aide_portes(u))
		# Le jeton accepte lui-même les marchandises : c'est ainsi qu'on équipe une unité.
		j.accepte = _accepte_bien
		j.recoit = _depot_equipement.bind(u)
		# Un clic : le menu d'équipement (armer, monter à cheval, prendre des outils…).
		j.clic = _menu_equipement.bind(u)
		# Un clic droit : ses ordres (activer, fortifier, sentinelle…).
		j.clic_droit = _menu_ordres.bind(u)
		rangee.add_child(j)
	pile.add_child(rangee)
	# Le mode d'emploi passe dans l'infobulle (souris immobile sur la zone) : ça fait gagner
	# de la place à l'écran.
	portes.tooltip_text = ("Glissez une unité vers une case ou un bâtiment pour qu'elle s'installe,\n"
			+ "un habitant ici pour qu'il sorte.\nGlissez des mousquets, chevaux ou outils du stock "
			+ "sur une unité pour l'équiper.")
	return portes


# ------------------------------------------------------------------ bâtiments

static var _planche_batiments: Texture2D


func _dessins_batiments() -> Texture2D:
	if _planche_batiments == null:
		_planche_batiments = load(ThemeJeu.DOSSIER + "batiments.png")
	return _planche_batiments


## ------------------------------------------------------------------ la ville libre

## Où se trouve chaque chose dans la ville (repère du tableau ; le sable commence à y = 50).
## Trois rangées ; les pieds des ouvriers tombent sur les rues (voir generer_ville.py).
const PLACES_ATELIERS := {
	# (De petits décalages, pour que la ville ne fasse pas « grille ».)
	"hotel": Vector2(8, 52), "chapelle": Vector2(216, 64), "ecole": Vector2(420, 56), "charp": Vector2(632, 62),
	"forge": Vector2(16, 226), "armu": Vector2(212, 218), "distil": Vector2(426, 228), "tabagie": Vector2(634, 220),
	"tisser": Vector2(8, 392), "pellet": Vector2(220, 384),
}
## Les autres constructions, dessinées sans ouvriers : [place, taille].
const PLACE_PRESSE := Rect2(842, 66, 164, 82)
const PLACE_ENTREPOT := Rect2(842, 231, 164, 82)
const PLACE_ENCLOS := Rect2(426, 396, 192, 96)
const PLACE_DOUANE := Rect2(634, 396, 192, 96)
const PLACE_DOCKS := Rect2(842, 396, 164, 82)
const PLACE_DEFENSE := Rect2(0, 596, 1010, 80)

static var _planches_ville := {}


## Une planche de dessins de la ville (chargée une fois).
func _planche_ville(fichier: String) -> Texture2D:
	if not _planches_ville.has(fichier):
		_planches_ville[fichier] = load(ThemeJeu.DOSSIER + fichier)
	return _planches_ville[fichier]


## Le n-ième dessin d'une planche (des dessins de 192 × 96 côte à côte).
func _morceau(fichier: String, n: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = _planche_ville(fichier)
	t.region = Rect2(n * 192, 0, 192, 96)
	return t


## Un des trois bosquets (on varie selon l'emplacement).
func _bosquet(n: int) -> AtlasTexture:
	return _morceau("ville_bosquets.png", posmod(n, 3))


## Toute la ville : le sable et ses rues, les passants, les ateliers, puis les autres
## constructions dessinées à leur place (un bosquet tant qu'elles n'existent pas).
func _ville(tableau: Control, r: Dictionary) -> void:
	var sol := TextureRect.new()
	sol.texture = load(ThemeJeu.DOSSIER + "sol_ville_libre.png")
	sol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placer(tableau, sol, Rect2(0, 50, 1010, 630))
	# Des passants dans les rues, posés AVANT les bâtiments (donc dessous).
	var passants := Passants.new()
	passants.nombre = clampi(colonie.population(), 1, 8)
	_placer(tableau, passants, Rect2(0, 50, 1010, 630))
	# Le mur de défense (ou une haie) ferme le bas de la ville.
	var niveau_defense := {"": 0, "palissade": 1, "fort": 2, "forteresse": 3}[Habitats.fort_de(colonie.construits)] as int
	var mur := TextureRect.new()
	var bande := AtlasTexture.new()
	bande.atlas = _planche_ville("ville_defense.png")
	bande.region = Rect2(0, niveau_defense * 80, 1010, 80)
	mur.texture = bande
	mur.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mur.mouse_filter = Control.MOUSE_FILTER_STOP
	mur.tooltip_text = ["Pas de défense : construisez une palissade (défense ×2).", "Palissade : défense ×2.",
			"Fort : défense ×2,5.", "Forteresse : défense ×3."][niveau_defense]
	_placer(tableau, mur, PLACE_DEFENSE)
	# Les ateliers, avec leurs ouvriers.
	for cle in PLACES_ATELIERS:
		_placer(tableau, _batiment(cle, r), Rect2(PLACES_ATELIERS[cle], Vector2(200, 150)))
	# La presse (puis le journal).
	var presse := 2 if "journal" in colonie.construits else (1 if "imprimerie" in colonie.construits else 0)
	_decor(tableau, PLACE_PRESSE, _morceau("ville_presse.png", presse - 1) if presse > 0 else _bosquet(1),
			["Emplacement : presse à imprimer (+50 % de cloches).", "Presse à imprimer : +50 % de cloches.",
			"Journal : +100 % de cloches en tout."][presse])
	# L'entrepôt (puis l'entrepôt agrandi).
	var depot := 2 if "entrepot_agrandi" in colonie.construits else (1 if "entrepot" in colonie.construits else 0)
	_decor(tableau, PLACE_ENTREPOT, _morceau("ville_entrepot.png", depot - 1) if depot > 0 else _bosquet(2),
			"%s : %d par marchandise." % [["Pas d'entrepôt", "Entrepôt", "Entrepôt agrandi"][depot], colonie.capacite()])
	# L'enclos : avec des chevaux dès qu'il y en a, et leur nombre dans une pastille.
	var chevaux: int = colonie.entrepot["Chevaux"]
	var enclos := _decor(tableau, PLACE_ENCLOS, _morceau("ville_enclos.png", 1 if chevaux > 0 else 0),
			"Enclos : %d cheva%s. Le troupeau grandit quand la colonie a de la nourriture en trop (à partir de 2)." % [
			chevaux, "ux" if chevaux > 1 else "l"])
	if chevaux > 0:
		var badge := _pastille(str(chevaux), "Chevaux")
		badge.position = Vector2(4, 4)
		enclos.add_child(badge)
	# La douane : un clic la règle.
	var douane := _decor(tableau, PLACE_DOUANE, load(ThemeJeu.DOSSIER + "douane.png") as Texture2D
			if "douane" in colonie.construits else _bosquet(0), "")
	douane.tooltip_text = "Douane\n%s\nClic : choisir ce qu'elle vend." % Regles.PROJETS["douane"].get("desc", "") \
			if "douane" in colonie.construits else "Emplacement : douane (vend le surplus en Europe, même sans navire)."
	if "douane" in colonie.construits:
		douane.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		douane.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_regler_douane())
	# Les docks, au bord de l'eau (seulement pour une colonie côtière).
	if colonie.est_cotiere(carte):
		var quai := 3 if "chantier_naval" in colonie.construits else (2 if "cale_seche" in colonie.construits \
				else (1 if "docks" in colonie.construits else 0))
		_decor(tableau, PLACE_DOCKS, _morceau("ville_docks.png", quai - 1) if quai > 0 else _bosquet(2),
				["Emplacement : docks (pour pêcher).", "Docks : on peut pêcher.", "Cale sèche : on y répare les navires.",
				"Chantier naval : on y construit des navires."][quai])
	else:
		_decor(tableau, PLACE_DOCKS, _bosquet(0), "Loin de l'eau : pas de docks ici.")


## Un dessin posé dans la ville, avec son infobulle. Renvoie le nœud (pour y ajouter).
func _decor(tableau: Control, place: Rect2, texture: Texture2D, infobulle: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t.tooltip_text = infobulle
	_placer(tableau, t, place)
	return t


## Un bâtiment de la ville, comme dans l'original : son illustration posée sur le sable,
## ses ouvriers devant, sa production dans une pastille noire en haut à gauche. Son nom
## est écrit dessous ; le détail est dans l'infobulle.
func _batiment(cle: String, r: Dictionary) -> Control:
	var b: Dictionary = Regles.BATIMENTS[cle]
	var zone := _zone_libre(_accepte_colon, deposer_dans_batiment.bind(cle))
	var image := TextureRect.new()
	var dessin := AtlasTexture.new()
	dessin.atlas = _dessins_batiments()
	var colonne := clampi(colonie.niveau_batiment(cle), 1, 3) - 1
	dessin.region = Rect2(colonne * 192, Regles.ORDRE_BATIMENTS.find(cle) * 96, 192, 96)
	image.texture = dessin
	image.position = Vector2(4, 0)
	image.size = Vector2(192, 96)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(image)

	if not colonie.batiment_disponible(cle):
		# Pas encore bâti : un bosquet pousse à sa place (comme dans l'original). Le nom
		# et ce qu'il faut construire sont dans l'infobulle.
		image.texture = _bosquet(Regles.ORDRE_BATIMENTS.find(cle))
		zone.tooltip_text = "Emplacement : %s\nÀ construire : %s." % [colonie.nom_batiment(cle),
				colonie.construction_requise(cle)]
		return zone
	# Ce qui bouge : la fumée des cheminées, les roues à aubes (voir anim_atelier.gd).
	var anim := AnimAtelier.pour(cle, colonie.niveau_batiment(cle))
	if anim:
		anim.position = Vector2.ZERO
		anim.size = Vector2(200, 100)
		zone.add_child(anim)

	# Les ouvriers, devant le bâtiment ; une place libre est à peine marquée.
	var occupants := colonie.dans_batiment(cle)
	for i in colonie.places_batiment(cle):
		# Les ouvriers se tiennent devant le bâtiment, les pieds sur la rue.
		var place := Vector2(10 + i * 60, 82)
		if i < occupants.size():
			var h := occupants[i]
			var j := _jeton(Unite.sprite(h.type, h.specialite), {"habitant": h}, zone, _aide_habitant(h))
			j.position = place
			j.clic_droit = _menu_habitant.bind(h)
			zone.add_child(j)
		else:
			# Un simple ColorRect, SANS ancres : _place_vide() en pose qui l'étirent sur
			# tout le bâtiment (c'était la grande bande sombre).
			var vide := ColorRect.new()
			vide.color = Color(0.3, 0.2, 0.1, 0.10)
			vide.position = place + Vector2(14, 50)
			vide.size = Vector2(36, 8)
			vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
			zone.add_child(vide)

	if cle == "ecole":
		var lignes := PackedStringArray()
		for maitre in occupants:
			var inactif := colonie.raison_maitre_inactif(maitre)
			if inactif != "":
				lignes.append("%s %s" % [maitre.nom(), inactif])      # (0.18.1) il n'enseigne rien
			else:
				lignes.append("%s : %d / %d tours" % [maitre.nom(), mini(maitre.enseignement, Regles.DUREE_ENSEIGNEMENT),
						Regles.DUREE_ENSEIGNEMENT])
		zone.tooltip_text = (colonie.nom_batiment(cle) + "\nGlissez ici un expert : il formera les colons de la colonie\n" +
				"(criminel → serviteur → colon libre → expert), un élève tous les %d tours.\n" +
				"École : fermier, pêcheur, bûcheron, mineur, charpentier.\nCollège : planteurs, trappeur, mineur d'argent, artisans, éclaireur, pionnier, vétéran.\n" +
				"Université : tous les savoirs, y compris homme d'État et prédicateur.\n\n%s") % [
				Regles.DUREE_ENSEIGNEMENT, "\n".join(lignes) if not lignes.is_empty() else "Aucun maître."]
		return zone

	var reel: int = r["batiments"][cle][0]
	var possible: int = r["batiments"][cle][1]
	var detail := "%d %s par tour" % [reel, String(b["sortie"]).to_lower()]
	if b["sortie"] != "" and reel == 0 and occupants.is_empty():
		# Personne n'y travaille : une pastille pâle, juste pour montrer ce qu'on y produit.
		var pale := _pastille("–", b["sortie"])
		pale.modulate = Color(1, 1, 1, 0.45)
		pale.position = Vector2(4, 4)
		zone.add_child(pale)
	if b["sortie"] != "" and (reel > 0 or not occupants.is_empty()):
		var badge: PanelContainer
		if reel < possible:
			badge = _pastille("%d/%d" % [reel, possible], b["sortie"], Color(1, 0.45, 0.4))
			detail += " sur %d possibles : il manque du %s." % [possible, String(b["entree"]).to_lower()]
		else:
			badge = _pastille(str(reel), b["sortie"])
		badge.position = Vector2(4, 4)
		zone.add_child(badge)
	if b["entree"] != "":
		detail += "\n(Transforme : %s → %s.)" % [String(b["entree"]).to_lower(), String(b["sortie"]).to_lower()]
	zone.tooltip_text = "%s\n%s\nGlissez un colon ici pour qu'il y travaille." % [colonie.nom_batiment(cle), detail]
	return zone


# ------------------------------------------------------------------ port

## Les navires sur la case de la colonie, avec leurs cales.
## Le véhicule (navire ou chariot) choisi au port : c'est lui qu'on charge.
var _choisi_port: Unite = null


## Le port, comme dans l'original : les navires et chariots alignés sur le quai (un clic
## en choisit un, encadré de blanc) ; dessous, la rangée de ses cales. Les cales libres
## sont noires avec une flèche ; les places que le véhicule n'a pas sont des caisses
## (une caravelle : 2 cales et 4 caisses ; une frégate : 4 cales et 2 caisses).
func _port() -> Control:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", _style_paysage("paysage_mer.png"))
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 2)
	cadre.add_child(pile)
	var navires: Array = _navires_au_port.call()
	if navires.is_empty():
		pile.add_child(_label("Au port", 15, Color.WHITE, true))
		pile.add_child(_label("Aucun navire ni chariot.\nAmenez-en un sur la case de la colonie\npour charger des marchandises.",
				15, Color.WHITE, true))
		return cadre
	if not _choisi_port in navires:
		_choisi_port = navires[0]
	var choisi := _choisi_port
	var etat := choisi.texte_ordres()
	pile.add_child(_label("Charger : %s   (%d / %d)%s" % [choisi.nom(), choisi.capacite() - choisi.places_libres(),
			choisi.capacite(), "   · " + etat if etat != "" else ""], 15, Color.WHITE, true))
	# Les véhicules sur le quai.
	var quai := HBoxContainer.new()
	quai.add_theme_constant_override("separation", 6)
	pile.add_child(quai)
	for navire in navires:
		var place := _zone_panneau(PARCHEMIN, _accepte_navire, _depot_navire.bind(navire))
		var cadre_choix := StyleBoxFlat.new()
		cadre_choix.bg_color = Color(1, 1, 1, 0.18 if navire == choisi else 0.0)
		cadre_choix.border_color = Color(1, 1, 1, 0.95 if navire == choisi else 0.0)
		cadre_choix.set_border_width_all(2)
		place.add_theme_stylebox_override("panel", cadre_choix)
		# Pas de données à glisser : on ne fait pas glisser un navire dans un bâtiment !
		var j := _jeton(Unite.sprite(navire.type, navire.specialite), {}, place,
				"%s%s\nClic : le charger.  Clic droit : ses ordres.  On peut aussi lâcher une marchandise dessus."
				% [navire.nom(), "  (%s)" % navire.texte_ordres() if navire.texte_ordres() != "" else ""])
		j.clic = func() -> void:
			_choisi_port = navire
			rafraichir()
		j.clic_droit = _menu_ordres.bind(navire)
		place.add_child(j)
		quai.add_child(place)
	# Le quai de bois sous les véhicules.
	var planches := _rect_couleur(Color(0.42, 0.28, 0.16))
	planches.custom_minimum_size = Vector2(0, 6)
	pile.add_child(planches)
	# La rangée des cales du véhicule choisi.
	var cales_zone := _zone_panneau(PARCHEMIN, _accepte_navire, _depot_navire.bind(choisi))
	cales_zone.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	cales_zone.clic_droit = _menu_ordres.bind(choisi)
	var cales := HBoxContainer.new()
	cales.add_theme_constant_override("separation", 2)
	cales.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cales_zone.add_child(cales)
	var libre := load(ThemeJeu.DOSSIER + "cale_libre.png") as Texture2D
	var caisse := load(ThemeJeu.DOSSIER + "caisse.png") as Texture2D
	for p in choisi.cargaison:
		cales.add_child(_cale_pleine(_jeton_unite(p, cales_zone,
				"%s : glissez-le vers les portes pour qu'il débarque" % p.nom()), libre))
	for i in choisi.marchandises.size():
		var cale: Dictionary = choisi.marchandises[i]
		cales.add_child(_cale_pleine(_glissable(cale["bien"], str(cale["quantite"]), {"cale": i, "navire": choisi},
				"%d %s : glissez vers l'entrepôt pour décharger" % [cale["quantite"], String(cale["bien"]).to_lower()],
				Color.WHITE), libre))
	for i in choisi.places_libres():
		cales.add_child(_image(libre, TAILLE_JETON, TextureRect.STRETCH_SCALE))
	for i in maxi(0, 6 - choisi.capacite()):
		cales.add_child(_image(caisse, TAILLE_JETON, TextureRect.STRETCH_SCALE))
	pile.add_child(cales_zone)
	return cadre


## La fenêtre de la DOUANE : une case à cocher par marchandise (cochée = vendue) et la
## quantité à garder dans l'entrepôt. Les changements s'appliquent dès qu'on clique.
func _regler_douane() -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = "Douane de %s" % colonie.nom
	fenetre.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 8)
	var aide := Label.new()
	aide.text = "Chaque tour, la douane vend en Europe, même sans navire,\nce qui dépasse la quantité gardée. Cochez ce qu'elle vend :"
	pile.add_child(aide)
	var grille := GridContainer.new()
	grille.columns = 4
	grille.add_theme_constant_override("h_separation", 18)
	for bien in Regles.MARCHANDISES:
		var case_a_cocher := CheckBox.new()
		case_a_cocher.text = bien
		case_a_cocher.button_pressed = not bien in colonie.douane_exclus
		case_a_cocher.toggled.connect(func(vendre: bool) -> void:
			if vendre:
				colonie.douane_exclus.erase(bien)
			elif not bien in colonie.douane_exclus:
				colonie.douane_exclus.append(bien))
		grille.add_child(case_a_cocher)
	pile.add_child(grille)
	var ligne := HBoxContainer.new()
	var texte := Label.new()
	texte.text = "Garder dans l'entrepôt : "
	ligne.add_child(texte)
	var garder := SpinBox.new()
	garder.min_value = 0
	garder.max_value = colonie.capacite()
	garder.step = 10
	garder.value = colonie.douane_garder
	garder.value_changed.connect(func(v: float) -> void: colonie.douane_garder = int(v))
	ligne.add_child(garder)
	pile.add_child(ligne)
	fenetre.add_child(pile)
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## Une cale occupée : le fond noir de la cale, et dessus ce qu'elle contient.
func _cale_pleine(contenu: Control, fond: Texture2D) -> Control:
	var case := Control.new()
	case.custom_minimum_size = Vector2(TAILLE_JETON, TAILLE_JETON)
	case.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := _image(fond, TAILLE_JETON, TextureRect.STRETCH_SCALE)
	image.modulate = Color(0.55, 0.55, 0.55)      # la flèche s'efface sous la marchandise
	case.add_child(image)
	contenu.position = Vector2(0, 0)
	contenu.size = Vector2(TAILLE_JETON, TAILLE_JETON)
	if contenu is BoxContainer:
		(contenu as BoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER   # centré dans la cale
	case.add_child(contenu)
	return case


# ------------------------------------------------------------------ entrepôt

## L'entrepôt : une case bleue par marchandise, comme dans l'original. C'est une zone de
## dépôt (on y décharge les cales) ; chaque marchandise se glisse vers un navire ou une unité.
func _entrepot(_r: Dictionary) -> Control:
	var zone := _zone_panneau(PARCHEMIN, _accepte_cale, _depot_entrepot)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.16, 0.24, 0.56)
	st.border_color = Color(0.06, 0.08, 0.2)
	st.border_width_top = 3
	st.set_content_margin_all(3)
	zone.add_theme_stylebox_override("panel", st)
	zone.tooltip_text = "L'entrepôt (capacité : %d par marchandise). Glissez une cale ici pour la décharger." % colonie.capacite()
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 3)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(ligne)
	# Chaque marchandise a son CASIER de planches peintes en bleu, comme l'entrepôt de
	# l'original ; ce que la DOUANE vend toute seule est peint en vert, bien visible.
	var case_bleue := _style_casier(Color8(64, 96, 178))
	var case_douane := _style_casier(Color8(54, 132, 76))
	var douane: bool = "douane" in colonie.construits
	for bien in Regles.MARCHANDISES:
		var fond := PanelContainer.new()
		var vendue: bool = douane and not bien in colonie.douane_exclus
		fond.add_theme_stylebox_override("panel", case_douane if vendue else case_bleue)
		fond.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stock: int = colonie.entrepot[bien]
		var plein: bool = bien != "Nourriture" and stock >= colonie.capacite()
		var info := "%s : %d. Glissez vers un navire ou un chariot pour charger" % [bien, stock]
		if vendue:
			info = "%s : %d. VENDU par la douane au-delà de %d.\nGlissez vers un navire pour charger" % [
					bien, stock, colonie.douane_garder]
		if bien in ["Mousquets", "Outils", "Chevaux"]:
			info += ", ou sur une unité aux portes pour l'équiper"
		if bien == "Nourriture":
			info += ".\nÀ %d de nourriture, un nouveau colon naît. Sous zéro : famine." % colonie.nourriture_croissance()
		elif plein:
			info += ".\nPLEIN : au-delà de %d, le surplus est perdu en fin de tour." % colonie.capacite()
		else:
			info += ".\nCapacité : %d (au-delà, perdu en fin de tour)." % colonie.capacite()
		# Jaune quand c'est plein (le surplus sera perdu), comme dans l'original.
		fond.add_child(_glissable(bien, str(stock), {"bien": bien} if stock > 0 else {}, info,
				Color(1, 0.85, 0.3) if plein else Color.WHITE))
		ligne.add_child(fond)
	return zone


static var _casiers := {}


## Le style d'un casier de l'entrepôt (0.24.0) : des planches peintes avec leurs joints,
## un cadre en biseau (lumière en haut à gauche), un clou à chaque coin. Dessiné ici, en
## petits pixels doublés, plutôt que dans un fichier : une seule fonction pour les deux
## couleurs.
static func _style_casier(peinture: Color) -> StyleBoxTexture:
	if not _casiers.has(peinture):
		var t := 32
		var im := Image.create_empty(t, t, false, Image.FORMAT_RGB8)
		for y in t:
			var f := 0.48 if y % 5 == 0 else (0.62 if int(y / 5.0) % 2 else 0.68)
			for x in t:
				var g := f * (0.92 if (x * 7 + y * 13) % 23 == 0 else 1.0)   # le veinage
				im.set_pixel(x, y, peinture * g)
		for k in t:
			for e in 3:
				im.set_pixel(k, e, peinture * 0.95)
				im.set_pixel(e, k, peinture * 0.95)
				im.set_pixel(k, t - 1 - e, peinture * 0.55)
				im.set_pixel(t - 1 - e, k, peinture * 0.55)
		for k in t:
			im.set_pixel(k, 0, peinture.lightened(0.35))
			im.set_pixel(0, k, peinture.lightened(0.35))
			im.set_pixel(k, t - 1, peinture * 0.4)
			im.set_pixel(t - 1, k, peinture * 0.4)
		for k in range(3, t - 3):
			im.set_pixel(k, 3, peinture * 0.4)          # l'ombre du cadre sur les planches
			im.set_pixel(3, k, peinture * 0.45)
		for c in [Vector2i(1, 1), Vector2i(t - 2, 1), Vector2i(1, t - 2), Vector2i(t - 2, t - 2)]:
			im.set_pixelv(c, Color8(200, 200, 206))     # les clous
		for i in 4:
			im.set_pixel([0, t - 1, 0, t - 1][i], [0, 0, t - 1, t - 1][i], peinture * 0.75)
		im.resize(t * 2, t * 2, Image.INTERPOLATE_NEAREST)
		var st := StyleBoxTexture.new()
		st.texture = ImageTexture.create_from_image(im)
		st.set_texture_margin_all(6)
		st.set_content_margin_all(3)
		_casiers[peinture] = st
	return _casiers[peinture]


# ------------------------------------------------------------------ le cadre à trois onglets

## Le cadre du bas à droite, comme dans l'original : le contenu à gauche, et trois boutons
## à droite pour choisir ce qu'on y voit (production, unités présentes, construction).
func _panneau_droite(r: Dictionary) -> Control:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", _style_paysage("paysage.png"))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 6)
	cadre.add_child(ligne)
	var contenu: Control
	match _onglet:
		"unites":
			contenu = _vue_unites()
		"construction":
			contenu = _vue_construction(r)
		_:
			contenu = _vue_production(r)
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenu.custom_minimum_size.x = 0
	ligne.add_child(contenu)
	var boutons := VBoxContainer.new()
	boutons.add_theme_constant_override("separation", 4)
	ligne.add_child(boutons)
	var maison := AtlasTexture.new()
	maison.atlas = _dessins_batiments()
	maison.region = Rect2(40, Regles.ORDRE_BATIMENTS.find("charp") * 96 + 30, 96, 66)
	for b in [["production", maison, "Production de la colonie"],
			["unites", _texture_icone("Mousquets"), "Unités présentes"],
			["construction", _texture_icone("Marteaux"), "Construction"]]:
		var bouton := Button.new()
		bouton.icon = b[1]
		bouton.expand_icon = true
		bouton.custom_minimum_size = Vector2(58, 58)
		bouton.toggle_mode = true
		bouton.button_pressed = _onglet == b[0]
		bouton.tooltip_text = b[2]
		var cle: String = b[0]
		bouton.pressed.connect(func() -> void:
			_onglet = cle
			_apres(""))
		boutons.add_child(bouton)
	# « Placer au mieux » : la colonie répartit ses colons toute seule (clic droit : annuler).
	var auto := Button.new()
	auto.icon = Unite.sprite("colon", "fermier")
	auto.expand_icon = true
	auto.custom_minimum_size = Vector2(58, 58)
	auto.focus_mode = Control.FOCUS_NONE
	auto.tooltip_text = "Placer au mieux : les colons se répartissent tout seuls\n(experts à leur métier, assez de nourriture, du bois et des marteaux pour le chantier, des cloches)."
	if not _avant_placement.is_empty():
		auto.tooltip_text += "\nClic droit : revenir à la répartition d'avant."
	auto.pressed.connect(_placer_au_mieux)
	auto.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			_annuler_placement())
	boutons.add_child(auto)
	return cadre


## La répartition d'avant « Placer au mieux », pour pouvoir y revenir :
## [habitant, poste, dx, dy, bien, bâtiment]…
var _avant_placement: Array = []


func _placer_au_mieux() -> void:
	_avant_placement.clear()
	for h in colonie.habitants:
		_avant_placement.append([h, h.poste, h.dx, h.dy, h.bien, h.batiment])
	var interdites := occupees.duplicate()
	interdites.merge(terres_indiennes)
	_apres(colonie.placer_au_mieux(carte, brouillard, interdites) + "  (Clic droit sur le bouton : annuler.)")


func _annuler_placement() -> void:
	if _avant_placement.is_empty():
		return
	for e in _avant_placement:
		var h: Habitant = e[0]
		if h in colonie.habitants:
			h.poste = e[1]
			h.dx = e[2]
			h.dy = e[3]
			h.bien = e[4]
			h.batiment = e[5]
	_avant_placement.clear()
	_apres("Retour à la répartition d'avant.")


## Le titre d'un onglet, en blanc cerné de noir (lisible sur le ciel).
func _titre_onglet(texte: String) -> Label:
	return _texte_onglet(texte, Color.WHITE)


## Un texte d'onglet qui revient à la ligne : sans ça, une longue phrase élargirait le
## cadre et pousserait les trois boutons hors de l'écran.
func _texte_onglet(texte: String, couleur: Color) -> Label:
	var l := _label(texte, 15, couleur, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Une barre noire dont la longueur suit la quantité, avec le nombre à gauche et l'icône
## au bout (les barres de production de l'original). Rouge si la quantité baisse.
func _barre_production(n: int, bien: String, largeur_max: float) -> Control:
	var largeur := clampf(76.0 + absi(n) * 6.0, 76.0, largeur_max)
	var c := Control.new()
	c.custom_minimum_size = Vector2(largeur, 30)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = "%s : %+d par tour" % [bien, n]
	var icone := _texture_icone(bien)
	var texte := "%+d" % n if bien in Regles.MARCHANDISES else str(n)
	var couleur := Color.WHITE if n >= 0 else Color(1, 0.45, 0.4)
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(0, 2, c.size.x - 14, 26), Color(0.03, 0.02, 0.02, 0.9))
		c.draw_circle(Vector2(c.size.x - 14, 15), 13, Color(0.03, 0.02, 0.02, 0.9))
		c.draw_string(ThemeJeu.charger_police(), Vector2(6, 22), texte, HORIZONTAL_ALIGNMENT_LEFT, -1,
				ThemeJeu.TAILLE, couleur)
		c.draw_texture_rect(icone, Rect2(c.size.x - 30, 0, 30, 30), false))
	return c


## Onglet « production » : une barre par marchandise produite ou consommée, puis les
## marteaux, cloches et croix, et l'humeur des colons.
func _vue_production(r: Dictionary) -> Control:
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 4)
	pile.add_child(_titre_onglet("Production par tour"))
	var barres := HFlowContainer.new()
	barres.add_theme_constant_override("h_separation", 6)
	barres.add_theme_constant_override("v_separation", 4)
	pile.add_child(barres)
	for bien in Regles.MARCHANDISES:
		var net: int = r["net"][bien]
		if net != 0:
			barres.add_child(_barre_production(net, bien, 340))
	for bien in Regles.PRODUITS_SPECIAUX:
		var n: int = r["prod"][bien]
		if n > 0:
			barres.add_child(_barre_production(n, bien, 340))
	if colonie.bonus_liberte() > 0:
		pile.add_child(_texte_onglet("Fils de la Liberté : +%d par travailleur." % colonie.bonus_liberte(), DORE))
	elif colonie.bonus_liberte() < 0:
		pile.add_child(_texte_onglet("Trop de tories : %d par travailleur !" % colonie.bonus_liberte(), Color(1, 0.55, 0.45)))
	# La satisfaction (impôt colonial, liberté, tories) : voir Gouvernement.
	var s: int = r.get("satisfaction", 0)
	if s != 0:
		pile.add_child(_texte_onglet("Satisfaction %+d : production %+d %% (sauf nourriture)%s." % [s, s * 10,
				"  ·  risque de grève !" if s <= -3 else ""], DORE if s > 0 else Color(1, 0.55, 0.45)))
	if colonie.greve != "":
		pile.add_child(_texte_onglet("GRÈVE : %s ne produit rien ce tour." % colonie.nom_batiment(colonie.greve),
				Color(1, 0.55, 0.45)))
	return pile


## Onglet « unités présentes » : toutes les unités sur la case de la colonie (soldats,
## canons, chariots compris). Un clic fortifie l'unité, ou la sort de ses retranchements.
func _vue_unites() -> Control:
	var pile := VBoxContainer.new()
	pile.add_child(_titre_onglet("Unités présentes   (clic : fortifier)"))
	var rangee := HFlowContainer.new()
	rangee.add_theme_constant_override("h_separation", 2)
	rangee.add_theme_constant_override("v_separation", 2)
	pile.add_child(rangee)
	var aucune := true
	for u in _unites_dehors.call():
		if u.est_navire():
			continue
		aucune = false
		var j := _jeton_unite(u, null, "%s%s : cliquez pour %s" % [u.nom(), " (fortifié)" if u.fortifie else "",
				"le faire sortir de ses retranchements" if u.fortifie else "le fortifier"])
		j.clic = func() -> void:
			u.fortifie = not u.fortifie
			u.sentinelle = false
			u.queue_redraw()
			_apres("%s %s." % [u.nom(), "se fortifie" if u.fortifie else "quitte ses retranchements"])
		j.clic_droit = _menu_ordres.bind(u)
		# (Le fanion « F », « S »… est posé par _jeton_unite, ici comme aux portes.)
		rangee.add_child(j)
	if aucune:
		pile.add_child(_texte_onglet("Aucune unité sur la case de la colonie.", Color.WHITE))
	return pile


## Onglet « construction » : le projet en cours, les marteaux réunis (une rangée de
## marteaux qui se remplit), les outils nécessaires, et deux boutons : CHANGER de projet,
## ou l'ACHETER (le payer pour l'achever au prochain tour).
func _vue_construction(r: Dictionary) -> Control:
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 4)
	var possibles := colonie.projets_possibles(carte)
	if colonie.projet == "" or not Regles.PROJETS.has(colonie.projet):
		pile.add_child(_titre_onglet("Construction"))
		if possibles.is_empty():
			pile.add_child(_texte_onglet("Tout est construit !", Color.WHITE))
			return pile
		# (0.28.0) Après une construction, le chantier s'arrête : on choisit la suite ici.
		pile.add_child(_texte_onglet("Aucune construction en cours (%d marteaux en réserve)." % colonie.marteaux,
				Color(1, 0.85, 0.3)))
		var choisir := MenuButton.new()
		choisir.text = "Choisir une construction"
		choisir.flat = false
		for i in possibles.size():
			choisir.get_popup().add_item(Regles.PROJETS[possibles[i]]["nom"], i)
		choisir.get_popup().id_pressed.connect(func(i: int) -> void:
			colonie.projet = possibles[i]
			_apres("Nouveau chantier : %s." % Regles.PROJETS[possibles[i]]["nom"]))
		pile.add_child(choisir)
		return pile
	var p: Dictionary = Regles.PROJETS[colonie.projet]
	pile.add_child(_titre_onglet("En construction : %s" % p["nom"]))
	var boutons := HBoxContainer.new()
	boutons.add_theme_constant_override("separation", 8)
	pile.add_child(boutons)
	var changer := MenuButton.new()
	changer.text = "Changer"
	changer.flat = false
	for i in possibles.size():
		changer.get_popup().add_item(Regles.PROJETS[possibles[i]]["nom"], i)
	changer.get_popup().id_pressed.connect(func(i: int) -> void:
		colonie.projet = possibles[i]
		_apres("Le chantier passe à : %s." % Regles.PROJETS[possibles[i]]["nom"]))
	boutons.add_child(changer)
	if prix_chantier.is_valid():
		var prix: int = prix_chantier.call(colonie)
		var acheter := Button.new()
		acheter.text = "Acheter (%d or)" % prix
		acheter.disabled = prix <= 0
		acheter.tooltip_text = "Payer les ouvriers et les outils qui manquent : le chantier sera achevé au prochain tour."
		acheter.pressed.connect(func() -> void:
			_apres(acheter_chantier.call(colonie)))
		boutons.add_child(acheter)
	# La rangée de marteaux, qui se remplit avec le chantier.
	var part := clampf(float(colonie.marteaux) / maxi(1, p["marteaux"]), 0.0, 1.0)
	var marteau := _texture_icone("Marteaux")
	var barre := Control.new()
	barre.custom_minimum_size = Vector2(0, 34)
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barre.draw.connect(func() -> void:
		barre.draw_rect(Rect2(Vector2.ZERO, barre.size), Color(0.03, 0.02, 0.02, 0.85))
		var n := int((barre.size.x - 8) / 14.0 * part)
		for i in n:
			barre.draw_texture_rect(marteau, Rect2(4 + i * 14, 2, 30, 30), false))
	pile.add_child(barre)
	var besoin := "%d / %d marteaux (+%d par tour)" % [colonie.marteaux, p["marteaux"], r["prod"]["Marteaux"]]
	if p["outils"] > 0:
		besoin += ", nécessite %d outils" % p["outils"]
	pile.add_child(_texte_onglet(besoin, Color.WHITE))
	if r["prod"]["Marteaux"] == 0:
		pile.add_child(_texte_onglet("Mettez un colon à la charpenterie (il faut du bois).", Color(1, 0.6, 0.5)))
	pile.tooltip_text = p["desc"]
	return pile


# ================================================================== sans glisser (manette)
# Tout ce qui se fait ici en glissant se fait aussi par LISTES (voir fenetre_liste.gd) :
# la roue des ordres (Y maintenu à la manette) propose « Placer un colon… », « Charger /
# décharger… », « Placer au mieux »… Chaque liste se rouvre après un choix, pour enchaîner.

const DIRECTIONS := {
	Vector2i(-1, -1): "nord-ouest", Vector2i(0, -1): "nord", Vector2i(1, -1): "nord-est",
	Vector2i(-1, 0): "ouest", Vector2i(1, 0): "est",
	Vector2i(-1, 1): "sud-ouest", Vector2i(0, 1): "sud", Vector2i(1, 1): "sud-est",
}


## Les ordres de la roue, dans l'écran de colonie.
func ordres_roue() -> Array:
	var ordres: Array = [
		["Placer un colon…", liste_colons],
		["Charger / décharger…", liste_transports],
		["Équiper une unité…", liste_portes],
		["Placer au mieux", _placer_au_mieux],
	]
	if not _avant_placement.is_empty():
		ordres.append(["Annuler le placement", _annuler_placement])
	ordres.append(["Changer une production…", liste_productions])
	ordres.append(["Chantier…", liste_chantier])
	if "douane" in colonie.construits:
		ordres.append(["Régler la douane…", _regler_douane])
	ordres.append(["Fermer la colonie", fermer])
	return ordres


## Le CHANTIER : changer de construction, ou l'acheter.
func liste_chantier() -> void:
	var options := []
	if colonie.projet != "" and Regles.PROJETS.has(colonie.projet) and prix_chantier.is_valid():
		var prix: int = prix_chantier.call(colonie)
		var acheter := Callable()
		if prix > 0:
			acheter = func() -> void: _apres(acheter_chantier.call(colonie))
		options.append(["Acheter « %s » (%d or) : fini au prochain tour" % [Regles.PROJETS[colonie.projet]["nom"], prix],
				acheter])
	for cle in colonie.projets_possibles(carte):
		var p: Dictionary = Regles.PROJETS[cle]
		var texte := "%s   (%d marteaux%s)" % [p["nom"], p["marteaux"], ", %d outils" % p["outils"] if p["outils"] > 0 else ""]
		if cle == colonie.projet:
			texte += "   — en cours"
		options.append([texte, func() -> void:
			colonie.projet = cle
			_apres("Le chantier passe à : %s." % p["nom"]), p.get("desc", "")])
	FenetreListe.ouvrir(self, "Chantier — %s   (%d marteaux)" % [colonie.nom, colonie.marteaux],
			"Choisissez la prochaine construction.", options)


## Les colons aux champs : un choix fait passer la case au bien suivant (comme un clic).
func liste_productions() -> void:
	var r := colonie.rapport(carte)
	var options := []
	for h in colonie.habitants:
		if h.poste != "case":
			continue
		var d := Vector2i(h.dx, h.dy)
		var c: Vector2i = colonie.case + d
		var biens := Regles.rendement_case(carte, c.x, c.y).keys()
		var p: Array = r["cases"].get(d, [h.bien, 0])
		var texte := "Case %s : %d %s" % [_nom_case(d), p[1], String(p[0]).to_lower()]
		if biens.size() > 1:
			texte += "   →  passer à : %s" % String(biens[(biens.find(h.bien) + 1) % biens.size()]).to_lower()
			options.append([texte, func() -> void:
				clic_case(d)
				liste_productions.call_deferred()])
		else:
			options.append([texte + "   (rien d'autre ici)", Callable()])
	FenetreListe.ouvrir(self, "Changer une production — %s" % colonie.nom, "", options)


## Les unités qui attendent aux portes et peuvent devenir habitants.
func _aux_portes() -> Array[Unite]:
	var liste: Array[Unite] = []
	for u in _unites_dehors.call():
		if not u.est_navire() and not u.type in ["chariot", "artillerie", "tresor"]:
			liste.append(u)
	return liste


## Le nom d'une case vue de la colonie : « nord-est, forêt de conifères ».
func _nom_case(d: Vector2i) -> String:
	var c: Vector2i = colonie.case + d
	var t: String = carte.terrain_en(c.x, c.y)
	var nom: String = Regles.TERRAINS[t]["nom"] if Regles.TERRAINS.has(t) else t
	if carte.foret_en(c.x, c.y):
		nom = "forêt (%s)" % nom.to_lower()
	return "%s, %s" % [DIRECTIONS.get(d, "?"), nom.to_lower()]


## 1. Choisir un colon (habitant, ou unité aux portes).
func liste_colons() -> void:
	var r := colonie.rapport(carte)
	var options := []
	for h in colonie.habitants:
		var ou := "sans emploi"
		if h.poste == "case":
			var p: Array = r["cases"].get(Vector2i(h.dx, h.dy), [h.bien, 0])
			ou = "%d %s, case %s" % [p[1], String(p[0]).to_lower(), DIRECTIONS.get(Vector2i(h.dx, h.dy), "?")]
		elif h.poste == "batiment":
			ou = colonie.nom_batiment(h.batiment)
		options.append(["%s   —   %s" % [h.nom(), ou], liste_postes.bind(h)])
	for u in _aux_portes():
		options.append(["%s   —   aux portes" % u.nom(), liste_postes.bind(u)])
	FenetreListe.ouvrir(self, "Placer un colon — %s" % colonie.nom,
			"Choisissez un colon : la liste suivante propose ses postes, du plus utile au moins utile.", options)


## 2. Les postes possibles pour ce colon (« qui » : un Habitant, ou une Unite aux portes),
## avec ce qu'il y produirait VRAIMENT (le calcul du rapport de la colonie, essayé poste
## par poste, puis tout est remis comme avant).
func liste_postes(qui: Variant) -> void:
	var h: Habitant
	var essai := false                 # une unité aux portes : un habitant d'essai
	if qui is Unite:
		h = Habitant.new((qui as Unite).specialite)
		colonie.habitants.append(h)
		essai = true
	else:
		h = qui
	var sauve := [h.poste, h.dx, h.dy, h.bien, h.batiment]
	var donnees := {"unite": qui} if essai else {"habitant": qui}
	var choix := []                    # [production, texte, action]
	# Les cases autour de la colonie
	for d in Colonie.VOISINES:
		var c: Vector2i = colonie.case + d
		if terres_indiennes.has(c):
			if brouillard.est_explore(c) and not occupees.has(c):
				choix.append([-1, "Case %s : terres des %s (à acheter ou prendre)" % [_nom_case(d), terres_indiennes[c]],
						_puis_colons.bind(deposer_sur_case.bind(donnees, d))])
			continue
		if colonie.statut_case(d, carte, brouillard, occupees) != "":
			continue
		var autre := colonie.habitant_sur(d)
		if autre != null and autre != h:
			continue
		var bien := Regles.meilleur_bien(Regles.rendement_case(carte, c.x, c.y))
		h.affecter_case(d.x, d.y, bien)
		var n: int = colonie.rapport(carte)["cases"].get(d, [bien, 0])[1]
		var ici := " (son poste actuel)" if sauve[0] == "case" and Vector2i(sauve[1], sauve[2]) == d else ""
		choix.append([n, "Case %s : +%d %s%s" % [_nom_case(d), n, bien.to_lower(), ici],
				_puis_colons.bind(deposer_sur_case.bind(donnees, d))])
	# Les bâtiments : ce que le colon y ajoute à la production.
	h.poste = ""
	var base: Dictionary = colonie.rapport(carte)["batiments"]
	for cle in Regles.ORDRE_BATIMENTS:
		if not colonie.batiment_disponible(cle):
			continue
		if colonie.dans_batiment(cle).size() >= colonie.places_batiment(cle):
			continue
		var ici := " (son poste actuel)" if sauve[0] == "batiment" and sauve[4] == cle else ""
		if cle == "ecole":
			if Regles.NIVEAU_SAVOIR.has(h.specialite) and Regles.NIVEAU_SAVOIR[h.specialite] <= colonie.niveau_batiment("ecole"):
				choix.append([0, "%s : enseigner son métier%s" % [colonie.nom_batiment(cle), ici],
						_puis_colons.bind(deposer_dans_batiment.bind(donnees, cle))])
			continue
		h.affecter_batiment(cle)
		var apres: Array = colonie.rapport(carte)["batiments"][cle]
		h.poste = ""
		var gain: int = apres[1] - base[cle][1]
		var reel: int = apres[0] - base[cle][0]
		var b: Dictionary = Regles.BATIMENTS[cle]
		var texte := "%s : +%d %s" % [colonie.nom_batiment(cle), gain, String(b["sortie"]).to_lower()]
		if b["entree"] != "" and reel < gain:
			texte += "  (manque de %s : %d seulement)" % [String(b["entree"]).to_lower(), reel]
		choix.append([reel, texte + ici, _puis_colons.bind(deposer_dans_batiment.bind(donnees, cle))])
	# Tout remettre comme avant.
	h.poste = sauve[0]
	h.dx = sauve[1]
	h.dy = sauve[2]
	h.bien = sauve[3]
	h.batiment = sauve[4]
	if essai:
		colonie.habitants.erase(h)
	choix.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var options := []
	for c in choix:
		options.append([c[1], c[2]])
	if essai:
		var u: Unite = qui
		if not _choix_equipement(u).is_empty():
			options.append(["Équiper…", liste_equipement.bind(u)])
		for t in _navires_au_port.call():
			if t.est_navire() and t.places_libres() > 0:
				options.append(["Embarquer sur %s" % t.nom().to_lower(), embarquer_au_port.bind(t, u)])
	else:
		options.append(["Sortir aux portes…", faire_sortir.bind(qui)])
	var nom: String = (qui as Unite).nom() if essai else (qui as Habitant).nom()
	FenetreListe.ouvrir(self, "Où placer : %s" % nom, "Production par tour, du plus utile au moins utile.", options)


## Après avoir placé un colon : on rouvre la liste des colons, pour enchaîner.
func _puis_colons(action: Callable) -> void:
	action.call()
	_rouvrir_colons.call_deferred()


## (Sauf si l'action a ouvert une question : des terres à acheter, par exemple.)
func _rouvrir_colons() -> void:
	if not visible or FenetreListe.active != null:
		return
	for enfant in get_children():
		if enfant is Window and enfant.visible:
			return
	liste_colons()


## Les unités aux portes, pour les équiper.
func liste_portes() -> void:
	var options := []
	for u in _aux_portes():
		var ordres := u.texte_ordres()
		options.append([u.nom() + ("  (%s)" % ordres if ordres != "" else ""), liste_equipement.bind(u)])
	FenetreListe.ouvrir(self, "Équiper une unité", "Les unités qui attendent aux portes.", options)


func liste_equipement(u: Unite) -> void:
	var options := []
	for c in _choix_equipement(u):
		var texte: String = c[0]
		if not c[1]:
			texte += "   (en stock : %d)" % colonie.entrepot[c[3]]
		options.append([texte, c[2] if c[1] else Callable()])
	FenetreListe.ouvrir(self, "Équiper : %s" % u.nom(), "", options)


## Les navires et chariots au port : on en choisit un (directement s'il est seul).
func liste_transports() -> void:
	var transports: Array = _navires_au_port.call()
	if transports.is_empty():
		_apres("Aucun navire ni chariot dans la colonie.")
		return
	if transports.size() == 1:
		liste_cargaison(transports[0])
		return
	var options := []
	for t in transports:
		options.append(["%s   (%d / %d)" % [t.nom(), t.capacite() - t.places_libres(), t.capacite()], liste_cargaison.bind(t)])
	FenetreListe.ouvrir(self, "Charger / décharger", "Quel transport ?", options)


## Ce qu'on peut charger sur ce transport, et ce qu'on peut en décharger. Chaque choix fait
## le travail (comme un glisser : une cale de 100, ou tout ce qui reste) et rouvre la liste.
func liste_cargaison(t: Unite) -> void:
	var encore := func(action: Callable) -> Callable:
		return func() -> void:
			action.call()
			if visible:
				liste_cargaison.call_deferred(t)
	var options := []
	for i in t.marchandises.size():
		var cale: Dictionary = t.marchandises[i]
		options.append(["Décharger %d %s" % [cale["quantite"], String(cale["bien"]).to_lower()],
				encore.call(decharger.bind(t, i))])
	for p in t.cargaison:
		options.append(["Débarquer : %s" % p.nom(), encore.call(debarquer_au_port.bind(p))])
	for bien in Regles.MARCHANDISES:
		var stock: int = colonie.entrepot[bien]
		if stock <= 0:
			continue
		var n := mini(stock, mini(Europe.CALE, t.place_pour(bien)))
		options.append(["Charger %d %s   (en stock : %d)" % [n, bien.to_lower(), stock],
				encore.call(charger_navire.bind(t, bien)) if n > 0 else Callable()])
	if t.est_navire():
		for u in _aux_portes():
			options.append(["Embarquer : %s" % u.nom(),
					encore.call(embarquer_au_port.bind(t, u)) if t.places_libres() > 0 else Callable()])
	FenetreListe.ouvrir(self, "%s   (%d / %d)" % [t.nom(), t.capacite() - t.places_libres(), t.capacite()],
			"Chaque choix charge ou décharge une cale, puis la liste revient.", options)
