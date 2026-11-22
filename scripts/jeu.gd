## Script principal de la scène jeu.tscn : il charge et dessine la carte, crée les
## unités, gère le clavier et la souris, et fait avancer les tours.
##
## Organisation de la scène (voir l'onglet « Scène » dans l'éditeur) :
##   Jeu (Node2D, ce script)
##   ├── Carte (Sprite2D)            → l'image de la carte
##   ├── Colonies (Node2D)           → contient les colonies (créées par le code)
##   ├── Unites (Node2D)             → contient les unités (créées par le code)
##   ├── Brouillard (Sprite2D)       → brouillard.gd + shader, par-dessus le reste
##   ├── Camera (Camera2D)           → camera_carte.gd
##   └── Interface (CanvasLayer)     → ce qui reste fixe à l'écran
##       ├── Infos (Label)           → année, unité active, mouvements
##       ├── Message (Label)         → dernier message (« Terre en vue ! »…)
##       └── Aide (Label)            → rappel des commandes
##   (+ une couche ajoutée par le code pour l'écran de colonie, voir _ready)
##
## L'ordre des enfants compte : ils sont dessinés de haut en bas, donc le brouillard
## (après Carte et Unites) passe par-dessus.
extends Node2D

## Fichier de la carte à charger (modifiable dans l'inspecteur).
@export_file("*.json") var fichier_carte := "res://data/carte_test.json"
## Couleur de la nation du joueur (bleu de France).
@export var couleur_joueur := Color8(40, 78, 190)

## Touches de déplacement → direction. Le pavé numérique permet les diagonales ;
## Début / Pg préc. / Fin / Pg suiv. aussi (pavé numérique verrouillage désactivé).
const DIRECTIONS_TOUCHES := {
	KEY_UP: Vector2i(0, -1), KEY_DOWN: Vector2i(0, 1), KEY_LEFT: Vector2i(-1, 0), KEY_RIGHT: Vector2i(1, 0),
	KEY_KP_8: Vector2i(0, -1), KEY_KP_2: Vector2i(0, 1), KEY_KP_4: Vector2i(-1, 0), KEY_KP_6: Vector2i(1, 0),
	KEY_KP_7: Vector2i(-1, -1), KEY_KP_9: Vector2i(1, -1), KEY_KP_1: Vector2i(-1, 1), KEY_KP_3: Vector2i(1, 1),
	KEY_HOME: Vector2i(-1, -1), KEY_PAGEUP: Vector2i(1, -1), KEY_END: Vector2i(-1, 1), KEY_PAGEDOWN: Vector2i(1, 1),
}

# « @onready » : la variable est remplie au moment où le nœud est prêt,
# donc quand ses enfants existent. « $Carte » = le nœud enfant nommé Carte.
@onready var carte_sprite: Sprite2D = $Carte
@onready var conteneur_colonies: Node2D = $Colonies
@onready var conteneur_unites: Node2D = $Unites
@onready var brouillard: Brouillard = $Brouillard
@onready var camera: Camera2D = $Camera
@onready var label_infos: Label = $Interface/Infos
@onready var label_message: Label = $Interface/Message

var carte: DonneesCarte
var rendu: RenduCarte              # gardé pour redessiner des cases en cours de partie
var image_carte: Image             # les pixels de la carte…
var texture_carte: ImageTexture    # … et leur copie dans la carte graphique
var unites: Array[Unite] = []
var colonies: Array[Colonie] = []
var ecran_colonie: EcranColonie
var ecran_europe: EcranEurope
## L'Europe : trésor, marché, quais, navires en mer (voir europe.gd).
var europe := Europe.new()
var unite_active: Unite = null
var tour := 0
## Glisser-déposer d'une unité sur la carte : case de départ, ou (-1, -1) si aucun.
var _glisse_depuis := Vector2i(-1, -1)
## Le trajet affiché en pointillés pendant le glisser (voir la classe Trajet en bas).
var trajet: Trajet


## _ready est appelé une fois, quand la scène est chargée et que tous les nœuds existent.
func _ready() -> void:
	carte = DonneesCarte.charger(fichier_carte)
	if carte == null:
		return

	# --- la carte
	var debut := Time.get_ticks_msec()
	rendu = RenduCarte.new()
	image_carte = rendu.dessiner(carte)
	# Une Image est en mémoire « normale » ; une Texture est envoyée à la carte graphique.
	texture_carte = ImageTexture.create_from_image(image_carte)
	carte_sprite.texture = texture_carte
	print("Carte dessinée en %d ms" % (Time.get_ticks_msec() - debut))

	# --- le brouillard
	brouillard.initialiser(carte.largeur, carte.hauteur, RenduCarte.TAILLE)

	# --- la caméra
	camera.taille_carte = Vector2(image_carte.get_size())

	# --- le trajet en pointillés, dessiné au-dessus de tout le reste de la carte
	trajet = Trajet.new()
	trajet.z_index = 20
	add_child(trajet)

	# --- l'écran de colonie, sur sa propre couche (CanvasLayer) au-dessus de tout le reste
	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	ecran_colonie = EcranColonie.new()
	couche.add_child(ecran_colonie)
	# On écoute ses signaux : il nous prévient quand un colon sort, ou quand il se ferme.
	ecran_colonie.habitant_sorti.connect(_sur_habitant_sorti)
	ecran_colonie.ferme.connect(_sur_ecran_ferme)
	ecran_colonie.unite_integree.connect(retirer_unite)
	ecran_europe = EcranEurope.new()
	couche.add_child(ecran_europe)
	ecran_europe.ferme.connect(_sur_ecran_ferme)

	# --- les premières unités : la caravelle, avec un soldat et un pionnier à bord
	var caravelle := creer_unite("caravelle", carte.depart)
	# Comme dans l'original : le soldat du départ est un VÉTÉRAN (habit bleu).
	caravelle.embarquer(creer_unite("soldat", carte.depart, "veteran"))
	# Comme dans l'original : le pionnier du départ est un pionnier EXPERT.
	caravelle.embarquer(creer_unite("pionnier", carte.depart, "pionnier"))
	selectionner(caravelle)
	camera.position = caravelle.position + Vector2(RenduCarte.TAILLE, RenduCarte.TAILLE) / 2.0
	camera.limiter()
	afficher_message("%d : votre caravelle aperçoit les côtes du Nouveau Monde. Dirigez-la vers la terre pour débarquer." % annee())


# ------------------------------------------------------------------ unités

func creer_unite(type: String, case: Vector2i, specialite := "") -> Unite:
	var u := Unite.new(type, case, couleur_joueur, specialite)
	conteneur_unites.add_child(u)   # l'unité entre dans la scène : elle sera affichée
	unites.append(u)
	brouillard.reveler(case, u.portee_vue())
	return u


func selectionner(u: Unite) -> void:
	if unite_active:
		unite_active.selectionnee = false
		unite_active.z_index = 0
	unite_active = u
	if u:
		u.selectionnee = true
		# z_index : ordre d'affichage. L'unité active passe devant les autres de sa case.
		u.z_index = 1
		camera.suivre(u.position)
	actualiser_visibilite()
	mettre_a_jour_infos()


## Les unités qui se trouvent dans une colonie sont « à l'intérieur » : on ne les
## dessine pas, sauf l'unité active (comme dans l'original). Celles à bord d'un navire
## restent toujours cachées.
func actualiser_visibilite() -> void:
	for u in unites:
		if u.est_a_bord():
			u.visible = false
		else:
			u.visible = u == unite_active or colonie_en(u.case) == null


## Première unité qui peut encore bouger ce tour-ci (ou null s'il n'y en a plus).
## Les unités à bord d'un navire ne comptent pas : elles attendent le débarquement.
func unite_suivante() -> Unite:
	for u in unites:
		if u.mouvements_restants > 0 and not u.est_a_bord() and u.travail == "" and u.chemin.is_empty():
			return u
	return null


## Un navire du joueur sur cette case, avec de la place à bord (ou null).
func navire_avec_place(case: Vector2i) -> Unite:
	for u in unites:
		if u.case == case and u.est_navire() and u.places_libres() > 0:
			return u
	return null


## Les unités visibles (pas à bord) sur une case.
func unites_en(case: Vector2i) -> Array[Unite]:
	var liste: Array[Unite] = []
	for u in unites:
		if u.case == case and not u.est_a_bord():
			liste.append(u)
	return liste


## Touches de direction : l'unité active avance d'une case (et oublie son « aller à »).
func deplacer_unite_active(direction: Vector2i) -> void:
	if unite_active == null:
		return
	unite_active.chemin.clear()
	unite_active.vers_europe = false
	deplacer_unite(unite_active, direction, true)


## Essaie de déplacer une unité d'une case dans la direction donnée. Renvoie true si
## l'unité a bougé. « manuel » : ordre du joueur (sinon : trajet automatique « aller à »).
func deplacer_unite(u: Unite, direction: Vector2i, manuel: bool) -> bool:
	if u == null or u.mouvements_restants <= 0:
		return false
	var depart := u.case
	var cible := u.case + direction
	if not carte.dans_la_carte(cible.x, cible.y):
		return false
	# Un navire qui « avance » vers la terre : il entre au port si c'est une de nos colonies
	# (on continue alors comme un déplacement normal), sinon ses passagers débarquent.
	if u.est_navire() and not carte.est_eau(cible.x, cible.y) and colonie_en(cible) == null:
		if u.cargaison.is_empty():
			afficher_message("Un navire ne peut pas aller sur la terre ferme.")
			return false
		debarquer_tout(u, cible)
		return true
	# Une unité terrestre qui « avance » vers l'eau : elle monte à bord, s'il y a un navire.
	if not u.est_navire() and carte.est_eau(cible.x, cible.y):
		var navire := navire_avec_place(cible)
		if navire:
			navire.embarquer(u)
			afficher_message("%s monte à bord." % u.nom())
			selectionner(unite_suivante())
			return true
		afficher_message("Vos hommes ne savent pas marcher sur l'eau !")
		return false

	# Avant de révéler : y a-t-il autour de la cible une terre qu'on n'a jamais vue ?
	var nouvelle_terre := _terre_inconnue_autour(cible, u.portee_vue())
	u.deplacer_vers(cible, cout_deplacement(u, u.case, cible))
	brouillard.reveler(cible, u.portee_vue())
	camera.suivre(Vector2(cible * RenduCarte.TAILLE) + Vector2(RenduCarte.TAILLE, RenduCarte.TAILLE) / 2.0)
	if nouvelle_terre and u.est_navire():
		afficher_message("Terre en vue !")
	if u.est_navire() and colonie_en(cible):
		afficher_message("%s entre dans le port de %s. Ouvrez la colonie pour charger ou décharger."
				% [u.nom(), colonie_en(cible).nom])
	elif u.est_navire() and carte.terrain_en(cible.x, cible.y) == "haute_mer" \
			and carte.terrain_en(depart.x, depart.y) != "haute_mer":
		afficher_message("Haute mer : touche V pour faire voile vers l'Europe.")
		# Comme dans l'original, on propose de partir en entrant en haute mer.
		if manuel:
			_proposer_europe(u)

	# Plus de mouvements : on passe automatiquement à l'unité suivante.
	if manuel and u.mouvements_restants <= 0:
		selectionner(unite_suivante())
	actualiser_visibilite()
	mettre_a_jour_infos()
	return true


## Fenêtre « Faire voile vers l'Europe ? » (ConfirmationDialog : deux boutons).
func _proposer_europe(navire: Unite) -> void:
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Haute mer"
	fenetre.dialog_text = "%s a atteint la haute mer.\nFaire voile vers %s ? (traversée : %d tours)" % [
			navire.nom(), Europe.PORT, Europe.DUREE_TRAVERSEE]
	fenetre.ok_button_text = "Cap sur l'Europe"
	fenetre.cancel_button_text = "Rester ici"
	fenetre.confirmed.connect(partir_vers_europe.bind(navire))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## Combien coûte l'entrée sur la case « vers », en tiers de point (Unite.MP = 3 = une case).
## Mêmes règles que la version Python : la route divise le coût par trois.
func cout_deplacement(u: Unite, depuis: Vector2i, vers: Vector2i) -> int:
	if u.est_navire():
		return Unite.MP
	if carte.route_en(depuis.x, depuis.y) and carte.route_en(vers.x, vers.y):
		return 1
	if colonie_en(vers):
		return Unite.MP
	if carte.relief_en(vers.x, vers.y) == 2:
		return 3 * Unite.MP
	if carte.relief_en(vers.x, vers.y) == 1 or carte.foret_en(vers.x, vers.y):
		return 2 * Unite.MP
	if carte.terrain_en(vers.x, vers.y) in ["marais", "marecage"]:
		return 2 * Unite.MP
	return Unite.MP


## Tous les passagers d'un navire descendent sur la case « cible ».
func debarquer_tout(navire: Unite, cible: Vector2i) -> void:
	# duplicate() : on parcourt une COPIE de la liste, car debarquer() retire
	# les passagers de navire.cargaison pendant qu'on la parcourt.
	var passagers := navire.cargaison.duplicate()
	for p in passagers:
		navire.debarquer(p, cible)
		brouillard.reveler(cible, p.portee_vue())
	afficher_message("Vos hommes débarquent sur le rivage !")
	# Comme dans la version Python, on sélectionne le premier passager débarqué
	# (il a déjà joué, mais on voit ainsi où il se trouve).
	selectionner(passagers[0])
	camera.suivre(Vector2(cible * RenduCarte.TAILLE))


func _terre_inconnue_autour(centre: Vector2i, rayon: int) -> bool:
	for y in range(centre.y - rayon, centre.y + rayon + 1):
		for x in range(centre.x - rayon, centre.x + rayon + 1):
			if carte.dans_la_carte(x, y) and not carte.est_eau(x, y) \
					and not brouillard.est_explore(Vector2i(x, y)):
				return true
	return false


# ------------------------------------------------------------------ colonies

func colonie_en(case: Vector2i) -> Colonie:
	for c in colonies:
		if c.case == case:
			return c
	return null


## Les cases exploitées par les AUTRES colonies que « sauf » (centres et cases travaillées),
## avec le nom de la colonie qui les occupe : { Vector2i: "Port-Royal", … }
func cases_occupees(sauf: Colonie) -> Dictionary:
	var prises := {}
	for c in colonies:
		if c == sauf:
			continue
		prises[c.case] = c.nom
		for h in c.habitants:
			if h.poste == "case":
				prises[c.case + Vector2i(h.dx, h.dy)] = c.nom
	return prises


func ouvrir_colonie(c: Colonie) -> void:
	# Le dernier argument est une fonction anonyme : l'écran l'appellera pour connaître,
	# à tout moment, les unités qui attendent aux portes (sur la case de la colonie).
	ecran_colonie.ouvrir(c, carte, brouillard, cases_occupees(c), texture_carte,
			unites_en.bind(c.case), navires_en.bind(c.case))


## Les navires du joueur sur une case (au port d'une colonie, par exemple).
func navires_en(case: Vector2i) -> Array[Unite]:
	var liste: Array[Unite] = []
	for u in unites:
		if u.case == case and u.est_navire():
			liste.append(u)
	return liste


# ------------------------------------------------------------------ aller à

## Cases de nos colonies (un navire peut y entrer).
func cases_des_colonies() -> Array[Vector2i]:
	var liste: Array[Vector2i] = []
	for c in colonies:
		liste.append(c.case)
	return liste


## Calcule le chemin d'une unité vers une case (vide s'il n'y en a pas).
func calculer_chemin(u: Unite, cible: Vector2i) -> Array[Vector2i]:
	return Itineraire.chemin(carte, u.est_navire(), cases_des_colonies(), u.case, cible)


## Donne à une unité l'ordre d'aller sur une case ; « europe » : en arrivant (en haute mer),
## le navire fera voile vers l'Europe.
func donner_destination(u: Unite, cible: Vector2i, europe_ensuite := false) -> void:
	var parcours := calculer_chemin(u, cible)
	if parcours.is_empty():
		afficher_message("%s ne trouve aucun chemin jusque-là." % u.nom())
		return
	u.chemin = parcours
	u.vers_europe = europe_ensuite
	afficher_message("%s se met en route (%d case%s)." % [u.nom(), parcours.size(), "s" if parcours.size() > 1 else ""])
	avancer_sur_chemin(u)
	if u == unite_active and (u.mouvements_restants <= 0 or not u.chemin.is_empty()):
		selectionner(unite_suivante())


## Fait avancer une unité sur son chemin tant qu'elle a des mouvements.
## Appelée quand on donne l'ordre, puis au début de chaque tour.
func avancer_sur_chemin(u: Unite) -> void:
	while u.mouvements_restants > 0 and not u.chemin.is_empty():
		var suivante: Vector2i = u.chemin[0]
		var direction := suivante - u.case
		if absi(direction.x) > 1 or absi(direction.y) > 1 or not deplacer_unite(u, direction, false):
			u.chemin.clear()        # chemin bloqué : l'unité s'arrête et attend des ordres
			afficher_message("%s ne peut pas continuer sa route." % u.nom())
			break
		u.chemin.pop_front()
	if u.chemin.is_empty() and u.vers_europe:
		u.vers_europe = false
		partir_vers_europe(u)


## Touche G : menu des destinations (colonies ; et l'Europe pour un navire).
func ouvrir_menu_destinations() -> void:
	var u := unite_active
	if u == null or u.est_a_bord():
		return
	var menu := PopupMenu.new()
	var destinations: Array = []      # pour chaque ligne du menu : une case, ou "europe"
	for c in colonies:
		if c.case == u.case:
			continue
		# Un navire ne peut aller que dans une colonie au bord de l'eau.
		if u.est_navire() and calculer_chemin(u, c.case).is_empty():
			continue
		menu.add_item(c.nom, destinations.size())
		destinations.append(c.case)
	if u.est_navire():
		menu.add_item("Europe (%s)" % Europe.PORT, destinations.size())
		destinations.append("europe")
	if destinations.is_empty():
		afficher_message("Aucune destination possible pour %s." % u.nom())
		menu.queue_free()
		return
	# id_pressed renvoie le numéro de la ligne choisie ; bind ajoute l'unité et la liste.
	menu.id_pressed.connect(_sur_destination_choisie.bind(u, destinations))
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup_centered()


func _sur_destination_choisie(id: int, u: Unite, destinations: Array) -> void:
	var choix = destinations[id]
	if choix is String:     # l'Europe
		if carte.terrain_en(u.case.x, u.case.y) == "haute_mer":
			partir_vers_europe(u)
			return
		var haute_mer := Itineraire.haute_mer_la_plus_proche(carte, u.case)
		if haute_mer == Vector2i(-1, -1):
			afficher_message("Aucune haute mer accessible d'ici.")
			return
		donner_destination(u, haute_mer, true)
	else:
		donner_destination(u, choix)


# ------------------------------------------------------------------ Europe

func ouvrir_europe() -> void:
	ecran_europe.ouvrir(europe, fabriquer_unite)


## Crée une unité HORS de la carte (recrue en Europe) : elle n'entre pas dans la scène.
func fabriquer_unite(type: String, specialite: String) -> Unite:
	return Unite.new(type, Vector2i.ZERO, couleur_joueur, specialite)


## Touche V : un navire en haute mer fait voile vers l'Europe, avec tout son chargement.
## Sans argument, c'est l'unité active ; sinon le navire donné (fenêtre, « aller à »).
func partir_vers_europe(navire: Unite = null) -> void:
	if navire == null:
		navire = unite_active
	if navire == null or not navire.est_navire() or not navire in unites:
		return
	if carte.terrain_en(navire.case.x, navire.case.y) != "haute_mer":
		afficher_message("Il faut être en haute mer (le bleu le plus sombre) pour partir vers l'Europe.")
		return
	navire.case_depart_europe = navire.case
	# Le navire et ses passagers quittent la carte : on les retire de la scène et de la
	# liste des unités, sans les détruire (ils reviendront).
	for u in [navire] + navire.cargaison:
		unites.erase(u)
		conteneur_unites.remove_child(u)
	navire.selectionnee = false
	navire.chemin.clear()
	navire.vers_europe = false
	if unite_active == navire:
		unite_active = null
	europe.partir_pour_europe(navire)
	afficher_message("%s fait voile vers %s (%d tours)." % [navire.nom(), Europe.PORT, Europe.DUREE_TRAVERSEE])
	selectionner(unite_suivante())


## Un navire revient d'Europe : il réapparaît là où il était parti (ou en haute mer à l'est).
func remettre_sur_carte(navire: Unite) -> void:
	var case := navire.case_depart_europe
	if not carte.dans_la_carte(case.x, case.y) or not carte.est_eau(case.x, case.y):
		case = _case_haute_mer_a_l_est()
	navire.case = case
	navire.position = Vector2(case * RenduCarte.TAILLE)
	navire.nouveau_tour()
	conteneur_unites.add_child(navire)
	unites.append(navire)
	for p in navire.cargaison:
		p.case = case
		p.position = navire.position
		p.visible = false
		conteneur_unites.add_child(p)
		unites.append(p)
	brouillard.reveler(case, navire.portee_vue())


func _case_haute_mer_a_l_est() -> Vector2i:
	for x in range(carte.largeur - 1, 0, -1):
		for y in [carte.hauteur / 2, carte.hauteur / 2 - 5, carte.hauteur / 2 + 5]:
			if carte.terrain_en(x, y) == "haute_mer":
				return Vector2i(x, y)
	return Vector2i(carte.largeur - 1, carte.hauteur / 2)


func _sur_habitant_sorti(c: Colonie, specialite: String) -> void:
	var u := creer_unite("colon", c.case, specialite)
	u.mouvements_restants = 0     # il sort de la colonie : il pourra bouger au prochain tour
	u.queue_redraw()


func _sur_ecran_ferme() -> void:
	selectionner(unite_suivante() if unite_active == null else unite_active)


## Peut-on fonder une colonie là où se trouve l'unité ?
## Renvoie un message d'erreur, ou une chaîne vide si c'est possible.
## (Mêmes règles que la version Python.)
func raison_refus_fondation(u: Unite) -> String:
	if u.est_navire():
		return "Un navire ne peut pas fonder de colonie."
	if u.est_a_bord():
		return "Débarquez d'abord."
	if carte.terrain_en(u.case.x, u.case.y) == "arctique":
		return "Impossible de fonder une colonie sur la banquise."
	if carte.relief_en(u.case.x, u.case.y) == 2:
		return "Impossible de fonder une colonie dans les montagnes."
	for c in colonies:
		# Distance « de roi » (comme aux échecs) : le plus grand des deux écarts.
		var distance := maxi(absi(c.case.x - u.case.x), absi(c.case.y - u.case.y))
		if distance == 1:
			return "Trop près de %s : éloignez-vous d'au moins une case." % c.nom
	return ""


## Touche B : fonder une colonie, ou rejoindre celle qui est sur la case.
func fonder_colonie() -> void:
	var u := unite_active
	if u == null:
		return
	var refus := raison_refus_fondation(u)
	if refus != "":
		afficher_message(refus)
		return

	var existante := colonie_en(u.case)
	if existante:
		var depot := existante.accueillir(u, carte, brouillard, cases_occupees(existante))
		afficher_message("%s s'installe à %s. %s" % [u.nom(), existante.nom, depot])
		retirer_unite(u)
		return

	# Nom suivant dans la liste (avec un numéro si on a fait le tour de la liste).
	var n := colonies.size()
	var nom: String = Colonie.NOMS[n % Colonie.NOMS.size()]
	if n >= Colonie.NOMS.size():
		nom += " %d" % (n / Colonie.NOMS.size() + 1)

	var c := Colonie.new(nom, u.case, couleur_joueur, tour)
	conteneur_colonies.add_child(c)
	colonies.append(c)
	c.accueillir(u, carte, brouillard, cases_occupees(c))
	retirer_unite(u)

	# La case est défrichée si elle était boisée, et une colonie compte comme une route.
	carte.retirer_foret(c.case.x, c.case.y)
	carte.poser_route(c.case.x, c.case.y)
	redessiner_case(c.case)
	# Une colonie voit plus loin qu'une unité.
	brouillard.reveler(c.case, 2)

	afficher_message("Fondation de %s en %d !" % [nom, annee()])
	_annoncer("Fondation de %s" % nom,
			"Les colons dressent une palissade et bâtissent leurs premières maisons.\n%s est née !\n\nCliquez sur la colonie pour la gérer." % nom)
	mettre_a_jour_infos()


## Une unité quitte la carte (installée dans une colonie, détruite…).
func retirer_unite(u: Unite) -> void:
	unites.erase(u)
	if unite_active == u:
		unite_active = null
	u.queue_free()     # le nœud sera supprimé proprement à la fin de l'image en cours
	selectionner(unite_suivante())


## Petite fenêtre d'annonce avec un bouton OK (AcceptDialog est fourni par Godot).
func _annoncer(titre: String, texte: String) -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = titre
	fenetre.dialog_text = texte
	fenetre.ok_button_text = "Vive la colonie !"
	# Quand on la ferme, on la détruit (sinon elle resterait cachée en mémoire).
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


# ------------------------------------------------------------------ travaux des pionniers

## Redessine une case de la carte (et ses voisines) après un aménagement.
func redessiner_case(case: Vector2i) -> void:
	rendu.redessiner_zone(image_carte, carte, Rect2i(case, Vector2i.ONE))
	texture_carte.update(image_carte)


## Touches P (labourer, ou défricher si c'est une forêt) et R (route).
func commencer_travail(route: bool) -> void:
	var u := unite_active
	if u == null or u.type != "pionnier" or u.est_a_bord():
		afficher_message("Seul un pionnier à terre peut aménager le terrain.")
		return
	if u.outils < Unite.OUTILS_PAR_TRAVAIL:
		afficher_message("Il ne reste que %d outils : il en faut %d par travail." % [u.outils, Unite.OUTILS_PAR_TRAVAIL])
		return
	var x := u.case.x
	var y := u.case.y
	var travail := ""
	var tours := 0
	if route:
		if carte.route_en(x, y):
			afficher_message("Il y a déjà une route ici.")
			return
		if carte.terrain_en(x, y) == "arctique":
			afficher_message("Impossible de tracer une route sur la banquise.")
			return
		travail = "route"
		tours = Regles.DUREE_TRAVAUX["route"]
		if carte.foret_en(x, y) or carte.relief_en(x, y) == 1:
			tours += 2
		elif carte.relief_en(x, y) == 2:
			tours += 3
	elif carte.foret_en(x, y):
		travail = "defricher"
		tours = Regles.DUREE_TRAVAUX["defricher"]
	elif carte.terrain_en(x, y) == "arctique" or carte.relief_en(x, y) == 2:
		afficher_message("Ce terrain ne peut pas être labouré.")
		return
	elif carte.laboure_en(x, y):
		afficher_message("Cette terre est déjà labourée.")
		return
	else:
		travail = "labourer"
		tours = Regles.DUREE_TRAVAUX["labourer"]

	# Le pionnier expert travaille deux fois plus vite (arrondi au-dessus).
	if u.est_expert_pionnier():
		tours = ceili(tours / 2.0)
	u.travail = travail
	u.tours_travail = tours
	u.mouvements_restants = 0
	u.queue_redraw()
	var quoi: String = {"route": "trace une route", "defricher": "défriche la forêt",
			"labourer": "laboure la terre"}[travail]
	afficher_message("%s %s (%d tour%s)." % [u.nom(), quoi, tours, "s" if tours > 1 else ""])
	selectionner(unite_suivante())


## Fin de tour pour un pionnier au travail. Renvoie un message si le travail est fini.
func avancer_travail(u: Unite) -> String:
	u.mouvements_restants = 0
	u.tours_travail -= 1
	if u.tours_travail > 0:
		return ""
	var x := u.case.x
	var y := u.case.y
	var message := ""
	match u.travail:
		"route":
			carte.poser_route(x, y)
			message = "Une route a été tracée."
		"defricher":
			carte.retirer_foret(x, y)
			message = "Forêt défrichée."
			# Le bois coupé profite à une colonie voisine.
			for c in colonies:
				if maxi(absi(c.case.x - x), absi(c.case.y - y)) <= 1:
					c.entrepot["Bois"] += 20
					message = "Forêt défrichée : %s reçoit 20 bois." % c.nom
					break
		"labourer":
			carte.labourer(x, y)
			message = "Une terre a été labourée."
	u.travail = ""
	u.outils -= Unite.OUTILS_PAR_TRAVAIL
	if u.outils <= 0:
		u.outils = 0
		u.changer_type("colon")
		message += " Le pionnier n'a plus d'outils : il redevient colon."
	u.queue_redraw()
	redessiner_case(u.case)
	return message


# ------------------------------------------------------------------ tours

## Les années passent comme dans l'original : une par tour au début.
func annee() -> int:
	return 1492 + tour


func fin_du_tour() -> void:
	# Les colonies produisent, grandissent, construisent…
	var nouvelles := PackedStringArray()
	for c in colonies:
		var bilan := c.tour(carte)
		for texte in bilan["evenements"]:
			nouvelles.append(texte)
		for i in bilan["naissances"]:
			creer_unite("colon", c.case)
	# Les navires en mer avancent ; ceux qui reviennent d'Europe réapparaissent.
	var traversees := europe.avancer_voyages()
	for navire in traversees["amerique"]:
		remettre_sur_carte(navire)
	for texte in traversees["messages"]:
		nouvelles.append(texte)
	tour += 1
	for u in unites:
		u.nouveau_tour()
		# Les pionniers au travail avancent (et ne bougent pas).
		if u.travail != "":
			var fini := avancer_travail(u)
			if fini != "":
				nouvelles.append(fini)
	# Les unités qui ont un « aller à » poursuivent leur route.
	# (duplicate : un navire qui part pour l'Europe quitte la liste pendant qu'on la parcourt.)
	for u in unites.duplicate():
		if not u.chemin.is_empty():
			avancer_sur_chemin(u)
	selectionner(unite_suivante())
	nouvelles.insert(0, "Nous sommes en %d." % annee())
	afficher_message("   ·   ".join(nouvelles))


# ------------------------------------------------------------------ entrées

## Clavier et souris. _unhandled_input ne reçoit que ce que l'interface n'a pas utilisé.
func _unhandled_input(event: InputEvent) -> void:
	# Pendant que l'écran de colonie est ouvert, la carte ne réagit pas.
	if (ecran_colonie and ecran_colonie.visible) or (ecran_europe and ecran_europe.visible):
		return
	# --- clavier (event.echo = touche maintenue enfoncée : on l'ignore)
	if event is InputEventKey and event.pressed and not event.echo:
		if DIRECTIONS_TOUCHES.has(event.keycode):
			deplacer_unite_active(DIRECTIONS_TOUCHES[event.keycode])
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			fin_du_tour()
		elif event.keycode == KEY_SPACE and unite_active:
			# Espace : l'unité ne bouge plus ce tour-ci.
			unite_active.mouvements_restants = 0
			unite_active.queue_redraw()
			selectionner(unite_suivante())
		elif event.keycode == KEY_B:
			fonder_colonie()
		elif event.keycode == KEY_V:
			partir_vers_europe()
		elif event.keycode == KEY_G:
			ouvrir_menu_destinations()
		elif event.keycode == KEY_E:
			ouvrir_europe()
		elif event.keycode in [KEY_P, KEY_L]:
			commencer_travail(false)
		elif event.keycode == KEY_R:
			commencer_travail(true)
		elif event.keycode == KEY_C and unite_active:
			camera.position = unite_active.position
			camera.limiter()
		get_viewport().set_input_as_handled()   # la touche est « consommée »

	# --- souris, bouton gauche :
	#   - appuyer sur l'unité active, glisser, relâcher ailleurs → « aller à » ;
	#   - simple clic → sélectionner une unité ou ouvrir une colonie.
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var case := case_sous_souris()
		if event.pressed:
			if unite_active and case == unite_active.case and not unite_active.est_a_bord():
				_glisse_depuis = case          # on commence peut-être un glisser
			else:
				clic_sur_case(case)
		elif _glisse_depuis != Vector2i(-1, -1):
			var depart := _glisse_depuis
			_glisse_depuis = Vector2i(-1, -1)
			trajet.effacer()
			if case != depart:
				donner_destination(unite_active, case)
			else:
				clic_sur_case(case)
	elif event is InputEventMouseMotion and _glisse_depuis != Vector2i(-1, -1):
		# Pendant le glisser : on affiche le trajet jusqu'à la case survolée.
		var case := case_sous_souris()
		if case != trajet.cible:
			trajet.cible = case
			if case == _glisse_depuis:
				trajet.cases.clear()
				trajet.queue_redraw()
			else:
				trajet.cases = calculer_chemin(unite_active, case)


## La case de la carte sous le pointeur de la souris.
func case_sous_souris() -> Vector2i:
	# get_global_mouse_position : position de la souris en coordonnées de carte (zoom compris).
	return Vector2i((get_global_mouse_position() / RenduCarte.TAILLE).floor())


func clic_sur_case(case: Vector2i) -> void:
	# Un clic sur une colonie ouvre son écran.
	var c := colonie_en(case)
	if c:
		ouvrir_colonie(c)
		return
	var ici := unites_en(case)
	if ici.is_empty():
		return
	# Plusieurs unités sur la case : chaque clic passe à la suivante.
	var i := ici.find(unite_active)     # -1 si l'unité active n'est pas ici
	selectionner(ici[(i + 1) % ici.size()])


# ------------------------------------------------------------------ interface

func mettre_a_jour_infos() -> void:
	var texte := "%d   ·   Tour %d   ·   Trésor : %d   ·   Colonies : %d" % [annee(), tour + 1,
			europe.tresor, colonies.size()]
	if unite_active:
		texte += "   ·   %s : mouvements %s" % [unite_active.nom(), unite_active.texte_mouvements()]
		if unite_active.type == "pionnier":
			texte += "   ·   %d outils" % unite_active.outils
		if not unite_active.chemin.is_empty():
			texte += "   ·   en route (%d case%s)" % [unite_active.chemin.size(),
					"s" if unite_active.chemin.size() > 1 else ""]
		if unite_active.travail != "":
			texte += "   ·   au travail (encore %d tour%s)" % [unite_active.tours_travail,
					"s" if unite_active.tours_travail > 1 else ""]
		if unite_active.est_navire():
			var noms := PackedStringArray()
			for p in unite_active.cargaison:
				noms.append(p.nom())
			for cale in unite_active.marchandises:
				noms.append("%d %s" % [cale["quantite"], String(cale["bien"]).to_lower()])
			texte += "   ·   Cales (%d/%d) : %s" % [unite_active.capacite() - unite_active.places_libres(),
					unite_active.capacite(), ", ".join(noms) if not noms.is_empty() else "vides"]
	else:
		texte += "   ·   Toutes les unités ont joué : Entrée pour finir le tour"
	# Rappel des navires hors de la carte (en mer, ou au port de La Rochelle).
	for v in europe.voyages:
		texte += "\nEn mer : %s → %s (encore %d tour%s)" % [v["navire"].nom(),
				"Europe" if v["vers"] == "europe" else "Nouveau Monde", v["tours"], "s" if v["tours"] > 1 else ""]
	for navire in europe.navires_au_port:
		texte += "\n%s attend au port de %s (touche E)" % [navire.nom(), Europe.PORT]
	label_infos.text = texte


func afficher_message(texte: String) -> void:
	label_message.text = texte


## Le trajet prévu, dessiné en pointillés pendant qu'on fait glisser une unité.
## Une classe interne : elle n'est utilisée que dans ce fichier.
class Trajet extends Node2D:
	var cible := Vector2i(-1, -1)
	## Les cases du trajet. Le « setter » redessine à chaque changement.
	var cases: Array[Vector2i] = []:
		set(valeur):
			cases = valeur
			queue_redraw()

	func effacer() -> void:
		cases.clear()
		cible = Vector2i(-1, -1)
		queue_redraw()

	func _draw() -> void:
		var demi := RenduCarte.TAILLE / 2.0
		for i in cases.size():
			var centre := Vector2(cases[i] * RenduCarte.TAILLE) + Vector2(demi, demi)
			var rayon := 5.0 if i == cases.size() - 1 else 3.0     # plus gros à l'arrivée
			draw_circle(centre, rayon + 1.5, Color.BLACK)
			draw_circle(centre, rayon, Color(1, 0.9, 0.4))
