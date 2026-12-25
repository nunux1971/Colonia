## Script principal de la scène jeu.tscn : il charge et dessine la carte, crée les
## unités, gère le clavier et la souris, et fait avancer les tours.
##
## Organisation de la scène (voir l'onglet « Scène » dans l'éditeur) :
##   Jeu (Node2D, ce script)
##   ├── Carte (Sprite2D)            → l'image de la carte
##   ├── Colonies (Node2D)           → contient les colonies (créées par le code)
##   ├── Villages (Node2D)           → les villages amérindiens (créés par le code)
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
class_name Jeu      # nom de classe : rivaux.gd peut ainsi garder une référence typée vers le jeu
extends Node2D

## La carte d'une nouvelle partie est GÉNÉRÉE (GenerateurCarte). Réglages dans l'inspecteur :
## « graine » 0 = une carte au hasard à chaque partie ; un autre nombre = toujours la même.
@export var graine := 0
@export var taille_carte := Vector2i(80, 60)
## Ou bien : charger une carte toute faite (laisser vide pour générer).
@export_file("*.json") var fichier_carte := ""
## Couleur de la nation du joueur (prise dans Regles.NATIONS au démarrage).
var couleur_joueur := Color8(40, 78, 190)

## Le texte de l'aide (touche H).
const AIDE := """Débutant ? Menu Colonizopédie → « Premiers pas » : le jeu expliqué pas à pas.

MANETTE (Steam Deck…) : Y MAINTENU = la roue des ordres de l'unité (stick : choisir,
relâcher : valider), Y bref = passer. Stick gauche = curseur, case par case sur la carte
(L3 : curseur libre pour les menus) : le trajet de l'unité s'affiche, A ou R2 l'y envoie
(sur une colonie : l'ouvrir ; sur une autre unité : la choisir). L2 = clic droit, B = Échap, X = fonder,
Start = fin du tour (au port d'Europe : faire partir le navire), Select = aide,
croix = déplacer l'unité, stick droit = carte, LB / RB = zoom, R3 = centrer sur l'unité.
Dans une colonie ou au port d'Europe, Y maintenu ouvre la roue de l'écran (placer un colon,
charger, vendre, acheter…) : des listes, sans glisser (croix : choisir, A : valider, B : retour).
Dans toute fenêtre ou tout menu : la croix passe d'un bouton à l'autre (le bouton visé est
doré ; gauche / droite règlent un curseur), A appuie, B annule. Sur la carte, la roue donne
aussi accès aux menus du haut (rapports, partie, Colonizopédie…).
ÉCRAN TACTILE : toucher = clic, glisser le doigt = faire glisser, appui long = clic droit.

Flèches / pavé numérique : déplacer l'unité active
Espace : passer   ·   Entrée : fin du tour (s'il reste des unités à jouer, le jeu demande)   ·   C : centrer
B : fonder une colonie (ou y entrer)
F : fortifier (un navire : au port)   ·   S : sentinelle
T : route commerciale (chariot ou navire)   ·   W : attendre   ·   Maj+D : disperser
Z / X : zoom avant / arrière   ·   la barre de menus en haut donne accès aux rapports
P : labourer / défricher   ·   R : route
G : aller à (aussi : glisser l'unité active avec la souris)
V : vers l'Europe   ·   E : écran de l'Europe
D : diplomatie   ·   I : affaires indiennes   ·   K : Congrès   ·   J : bilan (score)
O : impôt colonial (léger : colons heureux ; lourd : des cloches pour l'indépendance)
F2 : écran de titre (nouvelle partie)   ·   F5 / F9 : sauver / charger   ·   F11 : plein écran
M : musique oui / non   ·   N : bruitages oui / non   ·   Tab : réduire / rouvrir l'objectif
Clic : choisir une unité, ouvrir une colonie
Molette : zoom   ·   Clic droit maintenu : faire glisser la carte   ·   Clic droit : ordres des unités
Mini-carte : cliquer pour s'y rendre"""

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
@onready var conteneur_villages: Node2D = $Villages
@onready var conteneur_unites: Node2D = $Unites
@onready var brouillard: Brouillard = $Brouillard
@onready var camera: CameraCarte = $Camera
@onready var couche_interface: CanvasLayer = $Interface

## L'interface, construite dans _ready : le panneau en bois à droite, la bande des messages.
var panneau: PanneauLateral
var bande_message: PanelContainer
var label_message: Label

## Partie à reconstruire au prochain démarrage de la scène (touche F9 : on relance la
## scène). « static » : la variable appartient à la classe, elle survit au rechargement.
static var partie_a_charger := {}
## Les choix faits sur l'écran de titre pour une NOUVELLE partie :
## { "nation", "difficulte", "carte" ("reelle", "variee" ou "inconnue"), "taille" (Vector2i),
##   "graine" } (vide = réglages de l'inspecteur).
static var parametres := {}

var carte: DonneesCarte
var rendu: RenduCarte              # gardé pour redessiner des cases en cours de partie
var image_carte: Image             # les pixels de la carte…
var texture_carte: ImageTexture    # … et leur copie dans la carte graphique
var unites: Array[Unite] = []
var colonies: Array[Colonie] = []
## Les unités et colonies des nations rivales (gérées par l'IA, voir rivaux.gd).
var unites_rivales: Array[Unite] = []
var colonies_rivales: Array[Colonie] = []
var rivaux: Rivaux
## Les villages amérindiens et leur humeur (voir amerindiens.gd).
var amerindiens: Amerindiens
## Le soutien à l'indépendance, la déclaration et la guerre contre le roi.
var independance: Independance
## Le Congrès continental et ses pères fondateurs.
var congres: Congres
## L'impôt colonial et la satisfaction des colonies (voir gouvernement.gd).
var gouvernement: Gouvernement
## La barre de menus du haut (la roue de la manette en propose les choix en listes).
var menu_jeu: MenuJeu
var routes_commerciales: RoutesCommerciales
## Les ruines à explorer (rumeurs de trésors).
var rumeurs: Rumeurs
## Les bruitages et la musique.
var sons: Sons
var ecran_colonie: EcranColonie
var ecran_europe: EcranEurope
## Le Congrès continental : ses activités (K) et la salle des pères fondateurs.
var ecran_congres: EcranCongres
## L'Europe : trésor, marché, quais, navires en mer (voir europe.gd).
var europe := Europe.new()
var unite_active: Unite = null
var tour := 0
## Glisser-déposer d'une unité sur la carte : case de départ, ou (-1, -1) si aucun.
var _glisse_depuis := Vector2i(-1, -1)
## « Aller à… » choisi dans la roue des ordres : le prochain clic (A) donne la destination.
var viser_destination := false
## La question « Finir le tour quand même ? », quand elle est ouverte.
var _question_fin_du_tour: ConfirmationDialog = null
## Le trajet affiché en pointillés pendant le glisser (voir la classe Trajet en bas).
var trajet: Trajet
## Les bons endroits pour fonder, éclairés pour les débutants (voir sites_fondation.gd).
var sites_fondation: SitesFondation
## La graine de la carte de cette partie (0 si elle vient d'un fichier ou d'une sauvegarde).
var graine_partie := 0


## _ready est appelé une fois, quand la scène est chargée et que tous les nœuds existent.
## L'aide contextuelle : les conseils de votre secrétaire (voir conseils.gd).
var conseils := Conseils.new(self)
## Les objectifs guidés (voir objectifs.gd) et leur cadre, en haut à gauche de la carte.
var objectifs := Objectifs.new(self)
## Une partie d'initiation (bouton « Apprendre à jouer ») : ce qui ne sert pas encore
## l'objectif en cours est refusé, avec une explication (voir _pas_encore).
var initiation := false
var _cadre_objectif: Objectifs.Cadre


func _ready() -> void:
	# Partie sauvegardée à reprendre, ou nouvelle partie ?
	var sauvegarde := partie_a_charger
	partie_a_charger = {}
	# La nation et la difficulté : celles de la sauvegarde, ou celles choisies au titre.
	var source: Dictionary = sauvegarde if not sauvegarde.is_empty() else parametres
	Regles.joueur = source.get("nation", "france")
	Regles.difficulte = int(source.get("difficulte", 3))
	# Une sauvegarde d'avant le niveau Initiation : ses numéros de difficulté avancent d'un cran.
	if not sauvegarde.is_empty() and int(sauvegarde.get("version_difficultes", 1)) < Regles.VERSION_DIFFICULTES:
		Regles.difficulte += 1
	couleur_joueur = Regles.NATIONS[Regles.joueur]["couleur"]
	if sauvegarde.is_empty() and parametres.has("taille"):
		taille_carte = parametres["taille"]
		graine = int(parametres.get("graine", 0))
	if sauvegarde.is_empty() and fichier_carte != "":
		carte = DonneesCarte.charger(fichier_carte)
	elif sauvegarde.is_empty():
		# Une graine au hasard si on n'en a pas choisi : randi() tire un entier au hasard.
		var g := graine if graine != 0 else randi() % 1000000 + 1
		var debut_generation := Time.get_ticks_msec()
		var mode: String = parametres.get("carte", "variee")
		carte = GenerateurCarte.generer(g, taille_carte.x, taille_carte.y, Regles.joueur, mode,
				parametres.get("arrivee", null))
		print("Carte générée (graine %d) en %d ms" % [g, Time.get_ticks_msec() - debut_generation])
		# (La vraie carte des Amériques est toujours la même : pas de numéro à retenir.)
		graine_partie = 0 if mode == "reelle" else g
	else:
		carte = Sauvegarde.carte_depuis(sauvegarde["carte"])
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

	# --- les reflets sur la mer : juste au-dessus de la carte (move_child : 2e enfant),
	# donc sous les colonies, les unités et le brouillard.
	var reflets := Scintillements.new()
	reflets.carte = carte
	reflets.brouillard = brouillard
	reflets.camera = camera
	add_child(reflets)
	move_child(reflets, carte_sprite.get_index() + 1)
	# --- la carte vivante (houle, écume, ombres de nuages) : juste au-dessus de la carte,
	# sous les reflets.
	var vivante := CarteVivante.new()
	vivante.preparer(carte)
	add_child(vivante)
	move_child(vivante, carte_sprite.get_index() + 1)
	# --- les saisons : une teinte légère sur tout le monde (la carte, les unités…), mais pas
	# sur l'interface (elle est dans un CanvasLayer, que CanvasModulate ne touche pas).
	_teinte_saison = CanvasModulate.new()
	add_child(_teinte_saison)

	# --- la caméra
	camera.taille_carte = Vector2(image_carte.get_size())
	camera.marge_droite = PanneauLateral.LARGEUR

	# --- le son (avant l'interface : chaque bouton créé ensuite aura son « clic »)
	sons = Sons.new()
	add_child(sons)

	# --- l'interface : le thème (police pixel, bois, parchemin) vaut pour tout le jeu
	ThemeJeu.appliquer()
	_construire_interface()

	# --- le trajet en pointillés, dessiné au-dessus de tout le reste de la carte
	trajet = Trajet.new()
	trajet.z_index = 20
	add_child(trajet)
	sites_fondation = SitesFondation.new()
	sites_fondation.z_index = 19
	add_child(sites_fondation)
	# --- les effets d'image (essai « 2.5D », 0.19.0) : par-dessus la carte, sous l'interface
	effets = EffetsEcran.new()
	add_child(effets)

	# --- l'écran de colonie, sur sa propre couche (CanvasLayer) au-dessus de tout le reste
	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	ecran_colonie = EcranColonie.new()
	couche.add_child(ecran_colonie)
	# On écoute ses signaux : il nous prévient quand un colon sort, ou quand il se ferme.
	ecran_colonie.habitant_sorti.connect(_sur_habitant_sorti)
	ecran_colonie.colonie_abandonnee.connect(_sur_colonie_abandonnee)
	ecran_colonie.ferme.connect(_sur_ecran_ferme)
	ecran_colonie.unite_integree.connect(retirer_unite)
	ecran_colonie.terre_demandee.connect(_sur_terre_demandee)
	# L'en-tête de l'écran de colonie : la date et l'or (comme dans l'original).
	ecran_colonie.infos_jeu = func() -> String:
		return "%s   ·   Or : %d" % [date_texte(), europe.tresor]
	ecran_colonie.prix_chantier = prix_chantier
	ecran_colonie.activer_unite = func(u: Unite) -> void:
		u.annuler_ordres()
		selectionner(u)
		afficher_message("%s attend vos ordres." % u.nom())
	ecran_colonie.acheter_chantier = acheter_chantier
	ecran_colonie.vente_douane = vente_douane
	ecran_colonie.sentinelle_posee = embarquer_sentinelles_en
	ecran_europe = EcranEurope.new()
	couche.add_child(ecran_europe)
	ecran_europe.ferme.connect(_sur_ecran_ferme)
	ecran_europe.infos_jeu = date_texte
	ecran_congres = EcranCongres.new()
	ecran_congres.jeu = self
	couche.add_child(ecran_congres)
	ecran_congres.ferme.connect(_sur_congres_ferme)

	# Les Amérindiens d'abord : les rivaux évitent leurs villages en s'installant.
	amerindiens = Amerindiens.new(self)
	# --- la faune (mouettes, baleines, fumée des villages) : au-dessus des unités, sous
	# le brouillard.
	var faune := Faune.new()
	faune.carte = carte
	faune.brouillard = brouillard
	faune.camera = camera
	faune.amerindiens = amerindiens
	add_child(faune)
	move_child(faune, brouillard.get_index())
	rivaux = Rivaux.new(self)
	independance = Independance.new(self)
	congres = Congres.new(self)
	gouvernement = Gouvernement.new(self)
	routes_commerciales = RoutesCommerciales.new(self)
	rumeurs = Rumeurs.new(self)
	if sauvegarde.is_empty():
		nouvelle_partie()
	else:
		restaurer_partie(sauvegarde)
	appliquer_saison()                  # une partie reprise en automne 1650 est dorée
	# La mini-carte a besoin de tout : carte dessinée, brouillard, villages, colonies.
	panneau.preparer(self)
	mettre_a_jour_infos()
	_musique_du_moment()
	# La vue 2.5D, si le joueur l'avait allumée (réglage gardé d'une partie à l'autre).
	if ThemeJeu.reglage("vue_25d", false):
		_regler_vue_25d.call_deferred(true)


## La musique qui convient : la marche pendant la guerre d'indépendance, le thème sinon.
func _musique_du_moment() -> void:
	sons.jouer_musique("guerre" if independance.en_guerre() else "carte")


## Le panneau latéral et la bande des messages (en bas, à gauche du panneau).
func _construire_interface() -> void:
	panneau = PanneauLateral.new()
	couche_interface.add_child(panneau)
	panneau.fin_du_tour_demandee.connect(demander_fin_du_tour)
	panneau.aide_demandee.connect(afficher_aide)
	panneau.messages_demandes.connect(afficher_journal)

	bande_message = PanelContainer.new()
	bande_message.add_theme_stylebox_override("panel", ThemeJeu.style_cadre(12))
	# Ancrée en bas, sur toute la largeur de la carte visible ; elle grandit vers le HAUT
	# (GROW_DIRECTION_BEGIN) quand le message prend plusieurs lignes.
	bande_message.anchor_left = 0.0
	bande_message.anchor_right = 1.0
	bande_message.anchor_top = 1.0
	bande_message.anchor_bottom = 1.0
	bande_message.offset_left = 8
	bande_message.offset_right = -PanneauLateral.LARGEUR - 8
	bande_message.offset_bottom = -8
	bande_message.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bande_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_message = Label.new()
	label_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bande_message.add_child(label_message)
	bande_message.visible = false
	couche_interface.add_child(bande_message)

	# La barre de menus en haut (Jeu, Vue, Ordres, Rapports, Commerce, Colonizopédie).
	menu_jeu = MenuJeu.new(self)
	couche_interface.add_child(menu_jeu)
	# La fenêtre flottante de l'objectif : sur sa propre couche, AU-DESSUS des écrans de
	# colonie et d'Europe (couche 10), pour rester visible partout.
	var couche_objectif := CanvasLayer.new()
	couche_objectif.layer = 15
	add_child(couche_objectif)
	_cadre_objectif = Objectifs.Cadre.new()
	couche_objectif.add_child(_cadre_objectif)


## La ROUE DES ORDRES de la manette (bouton Y maintenu, voir roue_ordres.gd) : les ordres
## possibles pour l'unité active, puis quelques écrans utiles. [texte, action]
## Les ordres déjà écrits pour le clavier sont repris tels quels : on « tape » leur touche.
func ordres_roue() -> Array:
	var ordres: Array = []
	var touche := func(code: Key) -> Callable:
		return func() -> void:
			for presse in [true, false]:
				var e := InputEventKey.new()
				e.keycode = code
				e.physical_keycode = code
				e.pressed = presse
				Input.parse_input_event(e)
	var u := unite_active
	if u != null and not u.est_a_bord():
		if not u.est_navire() and raison_refus_fondation(u) == "":
			ordres.append(["Entrer dans la colonie" if colonie_en(u.case) else "Fonder une colonie", fonder_colonie])
		ordres.append(["Aller à…", commencer_visee])
		ordres.append(["Vers une colonie…", ouvrir_menu_destinations])
		if u.type == "pionnier":
			ordres.append(["Labourer / défricher", commencer_travail.bind(false)])
			ordres.append(["Tracer une route", commencer_travail.bind(true)])
		if u.est_navire():
			if not u.cargaison.is_empty() and not _cotes_de_debarquement(u).is_empty():
				ordres.append(["Débarquer…", liste_debarquement.bind(u)])
			ordres.append(["Vers l'Europe", partir_vers_europe_de_partout])
		if u.type == "eclaireur" and not u.explorer:
			ordres.append(["Explorer tout seul", func() -> void:
				u.annuler_ordres()
				u.explorer = true
				afficher_message("%s part explorer les terres inconnues." % u.nom())
				explorer_auto(u)
				if unite_active == u:
					selectionner(unite_suivante())])
		if u.est_navire() or u.type == "chariot":
			ordres.append(["Route commerciale…", routes_commerciales.ouvrir.bind(u)])
		if not u.est_navire() or colonie_en(u.case) != null:
			ordres.append(["Fortifier", touche.call(KEY_F)])
		ordres.append(["Sentinelle", touche.call(KEY_S)])
		if u.fortifie or u.sentinelle or u.explorer or not u.chemin.is_empty() or u.vers_europe or u.travail != "":
			ordres.append(["Annuler les ordres", func() -> void:
				u.annuler_ordres()
				_apres_ordre(u, "%s n'a plus d'ordres." % u.nom())])
		ordres.append(["Attendre", attendre])
		ordres.append(["Passer le tour", touche.call(KEY_SPACE)])
	else:
		ordres.append(["Fin du tour", demander_fin_du_tour])
	ordres.append(["Port d'Europe", ouvrir_europe])
	ordres.append(["Impôt colonial", FenetreBudget.ouvrir.bind(self)])
	ordres.append(["Menus…", menu_jeu.liste_menus])
	return ordres


## Les cases de terre voisines d'un navire où ses passagers peuvent descendre :
## [décalage, description]. (Pas une de nos colonies : le navire y entre au port.)
func _cotes_de_debarquement(navire: Unite) -> Array:
	var cotes := []
	for d in Colonie.VOISINES:
		var c: Vector2i = navire.case + d
		if not carte.dans_la_carte(c.x, c.y) or carte.est_eau(c.x, c.y) or colonie_en(c) != null:
			continue
		if colonies_rivales.any(func(r: Colonie) -> bool: return r.case == c):
			continue
		if amerindiens.village_en(c) != null:
			continue
		var t: String = carte.terrain_en(c.x, c.y)
		var nom: String = Regles.TERRAINS[t]["nom"] if Regles.TERRAINS.has(t) else t
		if carte.foret_en(c.x, c.y):
			nom = "forêt (%s)" % nom.to_lower()
		cotes.append([d, "%s : %s" % [EcranColonie.DIRECTIONS[d], nom.to_lower()]])
	return cotes


## « Débarquer… » (roue de la manette) : tous les passagers descendent sur la case de
## terre choisie (directement s'il n'y en a qu'une), comme si le navire « avançait » vers
## elle au clavier.
func liste_debarquement(navire: Unite) -> void:
	var cotes := _cotes_de_debarquement(navire)
	if cotes.size() == 1:
		deplacer_unite(navire, cotes[0][0], true)
		return
	var options := []
	for c in cotes:
		options.append(["Débarquer au %s" % c[1], func() -> void: deplacer_unite(navire, c[0], true)])
	var passagers := ", ".join(navire.cargaison.map(func(p: Unite) -> String: return p.nom().to_lower()))
	FenetreListe.ouvrir(self, "Débarquer", "À bord : %s." % passagers, options)


## « Partir pour l'Europe » (roue de la manette) : en haute mer, le navire part ; sinon il
## va d'abord jusqu'à la haute mer la plus proche, et part en y arrivant.
func partir_vers_europe_de_partout() -> void:
	var u := unite_active
	if u == null or not u.est_navire():
		return
	if independance.etat != "" or carte.terrain_en(u.case.x, u.case.y) == "haute_mer":
		partir_vers_europe(u)            # (il part, ou explique pourquoi c'est impossible)
		return
	if _pas_encore("vendre", "partir pour l'Europe"):
		return
	var proches := []
	for y in carte.hauteur:
		for x in carte.largeur:
			if carte.terrain_en(x, y) == "haute_mer":
				proches.append([maxi(absi(x - u.case.x), absi(y - u.case.y)), Vector2i(x, y)])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for p in proches.slice(0, 40):
		if not calculer_chemin(u, p[1]).is_empty():
			donner_destination(u, p[1], true)
			afficher_message("%s gagne la haute mer, puis fera voile vers %s." % [u.nom(), Europe.port()])
			return
	afficher_message("%s ne trouve aucun chemin vers la haute mer." % u.nom())


## « Aller à… » : le prochain clic (A à la manette) sur une case y envoie l'unité active.
func commencer_visee() -> void:
	if unite_active == null or unite_active.est_a_bord():
		return
	viser_destination = true
	afficher_message(Manette.traduire("Aller à : visez la case, puis cliquez (Échap : annuler)."))


## La destination choisie après « Aller à… ».
func _viser(case: Vector2i) -> void:
	viser_destination = false
	trajet.effacer()
	var u := unite_active
	if u == null or case == u.case or not carte.dans_la_carte(case.x, case.y):
		afficher_message("Aller à : annulé.")
		return
	if u.est_navire() and carte.terrain_en(case.x, case.y) == "haute_mer":
		_proposer_haute_mer(u, case)      # rester là, ou filer vers l'Europe ?
	else:
		donner_destination(u, case)


## Ordres du menu (et touche W) : l'unité active passe en fin de file ; on propose la suivante.
func attendre() -> void:
	if unite_active == null:
		return
	var u := unite_active
	unites.erase(u)
	unites.append(u)
	selectionner(unite_suivante())


## Maj+D : disperser (supprimer) l'unité active, après confirmation.
func disperser() -> void:
	var u := unite_active
	if u == null:
		return
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Disperser"
	fenetre.dialog_text = "Disperser %s ? L'unité disparaît définitivement%s." % [u.nom().to_lower(),
			" (avec ses passagers et sa cargaison)" if u.est_navire() else ""]
	fenetre.ok_button_text = "Disperser"
	fenetre.confirmed.connect(func() -> void:
		for p in u.cargaison.duplicate():
			retirer_unite(p)
		retirer_unite(u)
		afficher_message("Unité dispersée."))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## Se retirer : la partie s'arrête ici, avec le score du moment.
func se_retirer() -> void:
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Se retirer"
	fenetre.dialog_text = "Prendre votre retraite maintenant ? La partie se termine et votre score est figé."
	fenetre.ok_button_text = "Se retirer"
	fenetre.confirmed.connect(_fin_de_retraite)
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## La retraite est confirmée : le score est figé, et la partie s'arrête VRAIMENT
## (avant, le jeu continuait comme si de rien n'était). On revient à l'écran de titre,
## ou on quitte le jeu.
func _fin_de_retraite() -> void:
	var resultat := score()
	_score_final = resultat[1]
	# Le détail du score, ligne par ligne (comme le bilan de la touche J).
	var detail := PackedStringArray()
	for l in resultat[0]:
		detail.append("%s : %d" % [l[0], l[1]])
	var fenetre := AcceptDialog.new()
	fenetre.title = "Retraite"
	var rang := Pantheon.inscrire(_score_final, annee(),
			"retraite, nation libre" if independance.etat == "gagnee" else "retraite")
	fenetre.dialog_text = "Vous vous retirez en %d.\n\n%s\n\nScore final : %d points.%s\n\nMerci d'avoir joué à Colonia !" % [
			annee(), "\n".join(detail), _score_final,
			"\nVous entrez au Panthéon, à la place n° %d !" % rang if rang > 0 else ""]
	fenetre.ok_button_text = "Écran de titre"
	fenetre.add_button("Quitter le jeu", true, "quitter")
	fenetre.custom_action.connect(func(_action: StringName) -> void: get_tree().quit())
	fenetre.confirmed.connect(_nouvelle_partie_aleatoire)
	fenetre.canceled.connect(_nouvelle_partie_aleatoire)
	add_child(fenetre)
	fenetre.popup_centered()


func afficher_aide() -> void:
	_annoncer("Aide — Colonia %s" % ThemeJeu.version(), AIDE, "Fermer")


## Début d'une nouvelle partie : les rivaux s'installent, la caravelle arrive.
func nouvelle_partie() -> void:
	# --- les villages amérindiens, puis les nations rivales s'installent sur le continent
	amerindiens.generer()
	rumeurs.generer()
	rivaux.installer()

	# --- la difficulté : trésor de départ, taille de l'armée du roi
	europe.tresor = Regles.reglage("or")
	for role in independance.armee:
		independance.armee[role] = maxi(1, roundi(Independance.DEPART[role] * Regles.reglage("armee")))

	# --- la PARTIE D'INITIATION (bouton de l'écran de titre) : tous les conseils et les
	# objectifs reviennent, et un navire plus grand emporte aussi un fermier et un éclaireur.
	initiation = parametres.get("initiation", false)
	Objectifs.forces = initiation
	if initiation:
		Conseils.revoir_tout()
	# --- les premières unités : la caravelle (un navire marchand pour les Hollandais),
	# avec un soldat et un pionnier à bord
	var caravelle := creer_unite("marchand" if Regles.joueur == "hollande" or initiation else "caravelle", carte.depart)
	# Comme dans l'original : le soldat du départ est un VÉTÉRAN (habit bleu).
	caravelle.embarquer(creer_unite("soldat", carte.depart, "veteran"))
	# Comme dans l'original : le pionnier du départ est un pionnier EXPERT.
	caravelle.embarquer(creer_unite("pionnier", carte.depart, "pionnier"))
	# Au niveau le plus facile (Découvreur), un ÉCLAIREUR expert est offert. La caravelle
	# n'a que 2 places : il attend sur les quais d'Europe qu'elle revienne le chercher.
	var eclaireur_offert := Regles.reglage_ou("eclaireur", false) as bool
	if initiation:
		caravelle.embarquer(creer_unite("colon", carte.depart, "fermier"))
		caravelle.embarquer(creer_unite("eclaireur", carte.depart, "eclaireur"))
		eclaireur_offert = false              # (il est déjà à bord)
	if eclaireur_offert:
		europe.quais.append(fabriquer_unite("eclaireur", "eclaireur"))
	selectionner(caravelle)
	camera.position = caravelle.position + Vector2(RenduCarte.TAILLE, RenduCarte.TAILLE) / 2.0
	camera.limiter()
	var texte := "%d : votre %s aperçoit les côtes du Nouveau Monde. Dirigez-le vers la terre pour débarquer." \
			% [annee(), caravelle.nom().to_lower()]
	if eclaireur_offert:
		texte += "   Un éclaireur vous attend sur les quais d'Europe."
	conseils.montrer("debut")         # (il passera après l'annonce de l'arrivée)
	if initiation:
		texte = "%d : partie d'initiation. Suivez l'objectif en haut à gauche : il dit toujours quoi faire ensuite." % annee()
	if graine_partie != 0:
		# La graine permet de rejouer exactement la même carte (réglage « graine » de Jeu).
		texte += "   (Carte n° %d)" % graine_partie
	afficher_message(texte)


# ------------------------------------------------------------------ sauvegarde

## Touche F5 : on choisit l'emplacement où enregistrer la partie.
func enregistrer_partie() -> void:
	ChoixSauvegarde.ouvrir(self, "enregistrer", func(n: int) -> void:
		afficher_message(Sauvegarde.enregistrer(self, n)))


## Touche F9 : on choisit la partie à charger.
func choisir_partie_a_charger() -> void:
	if not Sauvegarde.existe_une():
		afficher_message("Aucune partie enregistrée (F5 pour enregistrer).")
		return
	ChoixSauvegarde.ouvrir(self, "charger", charger_partie)


## On relance la scène, qui reconstruira la partie enregistrée (voir _ready).
func charger_partie(emplacement: int) -> void:
	var donnees := Sauvegarde.lire(emplacement)
	if donnees.is_empty():
		afficher_message("Impossible de lire cette partie (fichier abîmé ou d'une ancienne version).")
		return
	partie_a_charger = donnees
	get_tree().reload_current_scene()


## Reconstruit une partie sauvegardée (appelée par _ready après le rechargement).
func restaurer_partie(d: Dictionary) -> void:
	tour = int(d["tour"])
	brouillard.restaurer(Marshalls.base64_to_raw(d["explore"]))
	Sauvegarde.rivaux_depuis(d["rivaux"], rivaux)
	Sauvegarde.europe_depuis(d["europe"], europe, self)
	# Une sauvegarde d'avant les rumeurs n'a pas de ruines : on en place sur les terres inconnues.
	if d.has("rumeurs"):
		for c in d["rumeurs"]:
			rumeurs.ajouter(Sauvegarde.case_depuis(c))
	else:
		rumeurs.generer()
	if d.has("congres"):
		Sauvegarde.congres_depuis(d["congres"], congres)
	# (Une sauvegarde d'avant l'impôt colonial : 10 %, tout au trésor.)
	if d.has("gouvernement"):
		Sauvegarde.gouvernement_depuis(d["gouvernement"], gouvernement)
	# Les objectifs : là où le joueur en était. (Une sauvegarde d'avant les objectifs :
	# on le rattrapera, sans récompense, une fois la partie reconstruite.)
	objectifs.courant = int(d.get("objectif", -1))
	initiation = d.get("initiation", false)
	Objectifs.forces = initiation
	if d.has("independance"):
		Sauvegarde.independance_depuis(d["independance"], independance)
	# Une sauvegarde d'avant les Amérindiens n'a pas de villages : on les crée.
	if d.has("amerindiens"):
		Sauvegarde.amerindiens_depuis(d["amerindiens"], amerindiens)
	else:
		amerindiens.generer()
	for cd in d["colonies"]:
		var c := Sauvegarde.colonie_depuis(cd, self)
		conteneur_colonies.add_child(c)
		if c.proprietaire == "":
			colonies.append(c)
		else:
			colonies_rivales.append(c)
	for ud in d["unites"]:
		var u := Sauvegarde.unite_depuis(ud, self)
		# L'unité et ses éventuels passagers entrent dans la scène et dans les listes.
		for v in [u] + u.cargaison:
			conteneur_unites.add_child(v)
			if v.proprietaire == "":
				unites.append(v)
			else:
				unites_rivales.append(v)
	camera.position = Vector2(float(d["camera"][0]), float(d["camera"][1]))
	camera.limiter()
	if objectifs.courant < 0:
		objectifs.courant = 0
		objectifs.verifier(true)
	selectionner(unite_suivante())
	afficher_message("Partie chargée : nous sommes en %d." % annee())


# ------------------------------------------------------------------ unités

func creer_unite(type: String, case: Vector2i, specialite := "") -> Unite:
	var u := Unite.new(type, case, couleur_joueur, specialite)
	conteneur_unites.add_child(u)   # l'unité entre dans la scène : elle sera affichée
	unites.append(u)
	brouillard.reveler(case, u.portee_vue())
	return u


## Une unité d'une nation rivale (elle n'entre pas dans la liste des unités du joueur).
func creer_unite_rivale(type: String, case: Vector2i, nation: String) -> Unite:
	var u := Unite.new(type, case, Regles.nation(nation)["couleur"])
	u.proprietaire = nation
	conteneur_unites.add_child(u)
	unites_rivales.append(u)
	actualiser_visibilite()
	return u


func retirer_unite_rivale(u: Unite) -> void:
	unites_rivales.erase(u)
	unites.erase(u)
	# Un navire (qui rentre en Europe, ou coule) s'éloigne en s'effaçant, au lieu de
	# disparaître d'un coup ; une unité à terre est retirée tout de suite.
	if u.est_navire() and u.is_inside_tree() and u.visible:
		u.animer_depart(u.queue_free)
	else:
		u.queue_free()


## Une colonie d'une nation rivale : la case est défrichée et compte comme une route.
func creer_colonie_rivale(nom: String, case: Vector2i, nation: String) -> Colonie:
	var c := Colonie.new(nom, case, Regles.nation(nation)["couleur"], tour)
	c.proprietaire = nation
	conteneur_colonies.add_child(c)
	c.montrer_nom(brouillard.est_explore(case))   # pas de nom lisible dans le brouillard
	colonies_rivales.append(c)
	carte.retirer_foret(case.x, case.y)
	carte.poser_route(case.x, case.y)
	redessiner_case(case)
	return c


## Une colonie, à nous ou à un rival, sur cette case (ou null).
func colonie_quelconque_en(case: Vector2i) -> Colonie:
	var c := colonie_en(case)
	if c:
		return c
	for r in colonies_rivales:
		if r.case == case:
			return r
	return null


## Une unité rivale sur cette case (ou null).
func unite_rivale_en(case: Vector2i) -> Unite:
	for u in unites_rivales:
		if u.case == case:
			return u
	return null


func selectionner(u: Unite) -> void:
	if unite_active and is_instance_valid(unite_active):
		unite_active.selectionnee = false
	# Toutes les unités repassent au niveau 0 (0.28.0) : une unité restée « devant » (un
	# navire revenu d'Europe, une unité capturée… qui n'avaient pas été désélectionnés
	# par ici) passait devant l'unité active, sur la même case.
	for n in conteneur_unites.get_children():
		if n is Unite:
			(n as Unite).z_index = 0
	unite_active = u
	if u:
		if u.type in ["pionnier", "eclaireur", "chariot", "artillerie", "tresor"]:
			conseils.montrer(u.type)
		elif u.type in ["soldat", "dragon"]:
			conseils.montrer("soldat")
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
	# Le nom d'une colonie rivale ne se lit que si sa case a été explorée.
	for c in colonies_rivales:
		c.montrer_nom(brouillard.est_explore(c.case))
	for u in unites:
		var voir := not u.est_a_bord() and (u == unite_active or colonie_en(u.case) == null)
		# Une unité qui entre dans une colonie (ou monte à bord) finit d'abord son pas à
		# l'écran : on ne la cache qu'à l'arrivée (avant, elle disparaissait une case trop tôt).
		if not voir and u.visible and u.anime():
			u.quand_arrive(actualiser_visibilite)
		else:
			u.visible = voir
	for u in unites_rivales:
		var voir_rival := colonie_quelconque_en(u.case) == null
		if not voir_rival and u.visible and u.anime():
			u.quand_arrive(actualiser_visibilite)
		else:
			u.visible = voir_rival


## Première unité qui peut encore bouger ce tour-ci (ou null s'il n'y en a plus).
## Les unités à bord d'un navire ne comptent pas : elles attendent le débarquement.
func unite_suivante() -> Unite:
	for u in unites:
		if peut_encore_jouer(u):
			return u
	return null


## Une unité qui attend nos ordres ce tour-ci : des mouvements, pas à bord, et aucun
## ordre en cours (travail, trajet, fortifiée, sentinelle, exploration, route commerciale).
func peut_encore_jouer(u: Unite) -> bool:
	return u.mouvements_restants > 0 and not u.est_a_bord() and u.travail == "" and u.chemin.is_empty() \
			and not u.fortifie and not u.sentinelle and not u.explorer and u.route.is_empty()


## La fin du tour DEMANDÉE par le joueur (Entrée, Start, le bouton, la roue). Tant qu'une
## unité peut encore jouer, le tour ne finit pas sans qu'on le confirme (0.18.1) : le jeu
## montre l'unité qui attend, et demande « Finir le tour quand même ? ». (Entrée une
## seconde fois : oui.) Sans unité en attente, le tour finit aussitôt, comme avant.
func demander_fin_du_tour() -> void:
	if is_instance_valid(_question_fin_du_tour):
		return                                  # la question est déjà posée
	var attente: Array[Unite] = []
	for u in unites:
		if peut_encore_jouer(u):
			attente.append(u)
	if attente.is_empty():
		fin_du_tour()
		return
	if unite_active == null or not unite_active in attente:
		selectionner(attente[0])
	var u := unite_active
	var ou := colonie_en(u.case)
	var fenetre := ConfirmationDialog.new()
	_question_fin_du_tour = fenetre
	fenetre.title = "Fin du tour ?"
	var autres := attente.size() - 1
	fenetre.dialog_text = "%s%s attend encore vos ordres%s.\n\nFinir le tour quand même ?" % [u.nom(),
			" (à %s)" % ou.nom if ou else "",
			"" if autres == 0 else ", et %d autre%s unité%s aussi" % [autres, "" if autres == 1 else "s", "" if autres == 1 else "s"]]
	fenetre.ok_button_text = "Finir le tour"
	fenetre.cancel_button_text = "Jouer cette unité"
	# (Deux fenêtres « exclusives » ne s'ouvrent pas ensemble : on cache celle-ci avant que
	# la fin du tour n'ouvre les siennes.)
	fenetre.confirmed.connect(func() -> void:
		fenetre.hide()
		fenetre.queue_free()
		fin_du_tour.call_deferred())
	fenetre.canceled.connect(func() -> void:
		fenetre.queue_free()
		if is_instance_valid(u) and u in unites:
			selectionner(u))
	add_child(fenetre)
	fenetre.popup_centered()


## Une unité qui nous menace : soldats et navires d'une nation en guerre avec nous, troupes
## du roi, corsaires (qui attaquent même en paix), guerriers amérindiens sur le sentier
## de la guerre.
func est_menace(u: Unite) -> bool:
	if u.proprietaire == "roi" or u.type == "corsaire":
		return true
	return rivaux.etat.has(u.proprietaire) and rivaux.etat[u.proprietaire]["posture"] == "guerre"


## L'EMBARQUEMENT DES SENTINELLES (0.28.0), comme dans l'original : dans une de nos
## colonies, une unité en sentinelle monte d'elle-même à bord d'un navire au port qui a
## de la place (un trésor : seulement sur un galion). Appelé quand un navire entre au
## port, quand on met une unité en sentinelle, et à chaque fin de tour. Renvoie le
## message (vide si personne n'est monté) ; « annoncer » : l'afficher aussi.
func embarquer_sentinelles_en(case: Vector2i, annoncer := true) -> String:
	var colonie := colonie_en(case)
	if colonie == null or colonie.proprietaire != "":
		return ""
	var navires: Array[Unite] = []
	for n in unites:
		if n.est_navire() and n.case == case and not n.est_a_bord() and not n.vers_europe:
			navires.append(n)
	if navires.is_empty():
		return ""
	var montes: Array[String] = []
	var bord := ""
	for u in unites.duplicate():
		if u.est_navire() or u.est_a_bord() or not u.sentinelle or u.case != case:
			continue
		for n in navires:
			if n.places_libres() > 0 and (u.type != "tresor" or n.type == "galion"):
				u.sentinelle = false
				n.embarquer(u)
				montes.append(u.nom())
				bord = n.nom().to_lower()
				break
	if montes.is_empty():
		return ""
	if unite_active and unite_active.est_a_bord():
		selectionner(unite_suivante())
	actualiser_visibilite()
	var texte := "%s : %s monte%s à bord (%s)." % [colonie.nom, ", ".join(montes),
			"nt" if montes.size() > 1 else "", bord if navires.size() == 1 else "navires au port"]
	if annoncer:
		afficher_message(texte)
	mettre_a_jour_infos()
	return texte


## Les sentinelles se réveillent si une menace est à côté (à 2 cases pour un navire, qui
## voit plus loin en mer). Renvoie les messages.
func _reveiller_sentinelles() -> Array[String]:
	var messages: Array[String] = []
	for u in unites:
		if not u.sentinelle or u.est_a_bord():
			continue
		var portee := 2 if u.est_navire() else 1
		var alerte := ""
		for r in unites_rivales:
			if est_menace(r) and maxi(absi(r.case.x - u.case.x), absi(r.case.y - u.case.y)) <= portee:
				alerte = r.nom().to_lower()
				break
		if alerte == "":
			for b in amerindiens.braves:
				if b.hostile and maxi(absi(b.case.x - u.case.x), absi(b.case.y - u.case.y)) <= portee:
					alerte = "un guerrier %s" % b.village.nom_tribu()
					break
		if alerte != "":
			u.sentinelle = false
			u.queue_redraw()
			messages.append("Sentinelle ! %s aperçoit %s." % [u.nom(), alerte])
	if not messages.is_empty():
		Sons.jouer("alerte")
	return messages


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
	unite_active.viser = Vector2i(-1, -1)
	unite_active.vers_europe = false
	deplacer_unite(unite_active, direction, true)
	annoncer_rencontres()


## Essaie de déplacer une unité d'une case dans la direction donnée. Renvoie true si
## l'unité a bougé. « manuel » : ordre du joueur (sinon : trajet automatique « aller à »).
func deplacer_unite(u: Unite, direction: Vector2i, manuel: bool) -> bool:
	if u == null or u.mouvements_restants <= 0:
		return false
	var depart := u.case
	var cible := u.case + direction
	if not carte.dans_la_carte(cible.x, cible.y):
		return false
	# Un village amérindien : on lui rend VISITE (jamais pendant un trajet automatique).
	var village := amerindiens.village_en(cible)
	if village:
		# (La fenêtre attend que l'unité ait fini de marcher jusqu'au village à l'écran.)
		if manuel and (u.est_navire() or u.type == "chariot"):
			u.quand_arrive(func() -> void: sur_la_carte(func() -> void: commercer(u, village)))
		elif manuel:
			u.quand_arrive(func() -> void: sur_la_carte(func() -> void: visiter_village(u, village)))
		return false
	# Un brave sur la case : en paix, il s'écarte pour laisser passer nos hommes ;
	# sur le sentier de la guerre, on l'attaque (si l'unité le peut).
	var brave := amerindiens.brave_en(cible)
	if brave and not u.est_navire():
		if not brave.hostile:
			amerindiens.ecarter_brave(brave)
		elif not manuel:
			return false
		elif Combat.puissance(self, u, true, u.case) <= 0.0:
			afficher_message("Un guerrier %s barre la route : il faut un soldat pour l'attaquer." % brave.village.nom_tribu())
			return false
		else:
			Sons.jouer("mousquets")
			var recit := amerindiens.combattre_brave(u, brave)
			afficher_message(recit)
			_annoncer("Combat", recit, "Bien")
			actualiser_visibilite()
			if unite_active == u and (u.mouvements_restants <= 0 or not u in unites):
				selectionner(unite_suivante())
			mettre_a_jour_infos()
			return true
	# Une colonie ou une unité d'une nation rivale : on l'ATTAQUE (si on le peut).
	var camp = Combat.camp_sur(self, cible)
	if camp != null and camp != "":
		if camp != "roi":
			rivaux.rencontrer(camp)
		if not manuel:
			return false                 # un trajet automatique n'attaque jamais
		if u.est_navire():
			var proie := unite_rivale_en(cible)
			# Le port d'une colonie rivale, en paix : on y commerce (avec Jan de Witt).
			var port_rival := colonie_quelconque_en(cible)
			if (proie == null or not proie.est_navire()) and port_rival != null and camp != "roi" \
					and rivaux.etat[camp]["posture"] != "guerre":
				if not Congres.a("dewitt"):
					afficher_message("Les %s refusent de commercer avec nous (il faudrait Jan de Witt au Congrès)."
							% rivaux.nom_peuple(camp))
				elif u.marchandises.is_empty():
					afficher_message("%s n'a rien à vendre à %s." % [u.nom(), port_rival.nom])
				else:
					commercer_rival(u, port_rival)
				return false
			if proie == null or not proie.est_navire():
				afficher_message("Un navire ne peut pas attaquer à terre.")
				return false
			# Combat naval : il faut un navire armé (corsaire ou frégate).
			if Regles.COMBAT_NAVAL.get(u.type, [0, 0])[0] == 0:
				afficher_message("%s n'est pas armé : seuls le corsaire et la frégate peuvent attaquer." % u.nom())
				return false
			# Un corsaire attaque sans déclarer la guerre (mais la tension monte) ;
			# une frégate, elle, est un navire du roi : attaquer en paix, c'est la guerre.
			if camp != "roi" and rivaux.etat[camp]["posture"] != "guerre":
				if u.type == "corsaire":
					rivaux.etat[camp]["tension"] = minf(100.0, rivaux.etat[camp]["tension"] + 15.0)
				else:
					_proposer_guerre(u, cible, camp)
					return false
			attaquer(u, cible)
			return true
		if Combat.puissance(self, u, true, u.case) <= 0.0:
			afficher_message("%s ne peut pas attaquer : il faut un soldat, un dragon ou un éclaireur." % u.nom())
			return false
		if camp != "roi" and rivaux.etat[camp]["posture"] != "guerre":
			_proposer_guerre(u, cible, camp)
			return false
		attaquer(u, cible)
		return true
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
		if navire and u.type == "tresor" and navire.type != "galion":
			afficher_message("Seul un galion peut transporter un trésor.")
			return false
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
	if manuel:
		Sons.jouer("vague" if u.est_navire() else "pas", -4.0)
	if not u.est_navire():
		amerindiens.verifier_contact(cible)
		_fouiller(u)
	camera.suivre(Vector2(cible * RenduCarte.TAILLE) + Vector2(RenduCarte.TAILLE, RenduCarte.TAILLE) / 2.0)
	if nouvelle_terre and u.est_navire():
		afficher_message("Terre en vue !")
	if u.est_navire() and colonie_en(cible):
		var port := colonie_en(cible)
		# Les passagers (migrants, soldats, chariots…) descendent d'eux-mêmes sur les quais
		# de la colonie ; les marchandises restent à bord (on les décharge dans la colonie).
		var passagers := u.cargaison.duplicate()
		for p in passagers:
			u.debarquer(p, cible)
		# Une fois descendus à l'écran, ils se rangent dans la colonie (cachés sur la carte).
		u.quand_arrive(actualiser_visibilite)
		var message := ""
		if passagers.is_empty():
			message = "%s entre dans le port de %s. Ouvrez la colonie pour charger ou décharger." % [u.nom(), port.nom]
		else:
			message = "%s entre dans le port de %s : %d passager%s débarque%s." % [u.nom(), port.nom,
					passagers.size(), "s" if passagers.size() > 1 else "", "nt" if passagers.size() > 1 else ""]
		# (0.28.0) Les sentinelles de la colonie montent à bord d'elles-mêmes.
		var montes := embarquer_sentinelles_en(cible, false)
		if montes != "":
			message += " " + montes
		afficher_message(message)
	if u.type == "tresor" and colonie_en(cible):
		# La question attend que le convoi soit entré dans la colonie à l'écran.
		var arrivee := colonie_en(cible)
		u.quand_arrive(func() -> void: sur_la_carte(func() -> void: _proposer_transport_tresor(u, arrivee)))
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


## Crée un convoi de trésor (cité oubliée, cité pillée…).
func creer_tresor(case: Vector2i, valeur: int) -> Unite:
	var u := creer_unite("tresor", case)
	u.valeur = valeur
	u.mouvements_restants = 0
	return u


## Un convoi de trésor arrive dans une de nos colonies. Si elle est au bord de la mer, le
## roi propose de l'emporter en Europe… contre la moitié (rien avec Cortés). Sinon (ou si
## on refuse), il faudra un galion : le trésor sera alors vendu en Europe, impôt déduit.
func _proposer_transport_tresor(u: Unite, c: Colonie) -> void:
	# La question attendait que la carte soit libre : entre-temps, le convoi a pu être
	# capturé (il passe alors au roi ou à un rival), ou la colonie prise.
	if not is_instance_valid(u) or not u in unites or not c in colonies:
		return
	if independance.etat != "":
		afficher_message("Depuis l'indépendance, le trésor reste au pays : %d pièces d'or versées au trésor." % u.valeur)
		europe.tresor += u.valeur
		retirer_unite(u)
		return
	if not c.est_cotiere(carte):
		afficher_message("Le trésor est à %s, mais il faut une colonie au bord de la mer pour l'expédier." % c.nom)
		return
	var part := 0 if Congres.a("cortes") else u.valeur / 2
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Trésor à %s" % c.nom
	fenetre.dialog_text = ("Un trésor de %d pièces d'or est arrivé à %s.\n\n" +
			"Le roi propose de le transporter en Europe%s.\n" +
			"Vous pouvez aussi attendre un galion (le trésor sera alors vendu en Europe, impôt déduit).") % [
			u.valeur, c.nom, " gratuitement (Cortés)" if part == 0 else ", mais il en garde la moitié (%d)" % part]
	fenetre.ok_button_text = "Accepter (%d or pour nous)" % (u.valeur - part)
	fenetre.cancel_button_text = "Attendre un galion"
	fenetre.confirmed.connect(func() -> void:
		if not u in unites:
			return
		europe.tresor += u.valeur - part
		Sons.jouer("or")
		afficher_message("Le trésor part pour l'Europe : %d pièces d'or rejoignent notre trésor." % (u.valeur - part))
		_annoncer("Le roi emporte le trésor", ("Les navires du roi emportent le trésor en Europe.\n\n" +
				"Valeur du trésor : %d pièces d'or\n" +
				"Part du roi : − %d\n" +
				"Pour nous : + %d pièces d'or\n\n" +
				"Notre trésor : %d pièces d'or.") % [u.valeur, part, u.valeur - part, europe.tresor], "Merci, Sire.")
		retirer_unite(u)
		mettre_a_jour_infos())
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## L'annonce d'un trésor arrivé en Europe (0.28.0) : sa valeur, la part du roi, ce que
## l'on gagne, et le nouveau total du trésor.
## La fenêtre s'ouvre tout de suite (et non sur la carte, plus tard) : l'écran du port
## d'Europe s'ouvre aussi à l'arrivée du navire, et elle passe par-dessus.
func _annoncer_tresor_vendu(navire: Unite, valeur: int, impot: int, net: int) -> void:
	Sons.jouer("or")
	var f := AcceptDialog.new()
	f.title = "Le trésor est arrivé à %s !" % Europe.port()
	f.dialog_text = ("%s a débarqué le trésor à %s, sain et sauf.\n\n" +
			"Valeur du trésor : %d pièces d'or\n" +
			"Impôt du roi (%d %%) : − %d\n" +
			"Pour nous : + %d pièces d'or\n\n" +
			"Notre trésor : %d pièces d'or.") % [navire.nom(), Europe.port(), valeur, impot, valeur - net, net,
			europe.tresor]
	f.ok_button_text = "Magnifique !"
	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	add_child(f)
	f.popup_centered()
	mettre_a_jour_infos()


## Une unité attaque la case « cible » (voir combat.gd).
func attaquer(u: Unite, cible: Vector2i) -> void:
	var proie := unite_rivale_en(cible)
	if u.est_navire() and proie != null and proie.est_navire():
		Sons.jouer("canon")
		var texte := Combat.combat_naval(self, u, proie)
		afficher_message(texte)
		_annoncer("Combat naval : victoire !" if "victoire !" in texte else "Combat naval : défaite…",
				texte, "Bien" if "victoire !" in texte else "Hélas")
	else:
		Sons.jouer("canon" if u.type == "artillerie" else "mousquets")
		var texte := Combat.combattre(self, u, cible)
		afficher_message(texte)
		# Une fenêtre dit clairement l'issue du combat (le texte contient « victoire ! »
		# ou « défaite ! », voir Combat.combattre).
		if "victoire !" in texte:
			_annoncer("Victoire !", texte, "Bien")
		elif "défaite !" in texte:
			_annoncer("Défaite…", texte, "Hélas")
	actualiser_visibilite()
	if unite_active == u and (u.mouvements_restants <= 0 or not u in unites):
		selectionner(unite_suivante())
	mettre_a_jour_infos()


## Attaquer une nation avec qui l'on est en paix : on demande confirmation.
func _proposer_guerre(u: Unite, cible: Vector2i, nation: String) -> void:
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Déclarer la guerre ?"
	fenetre.dialog_text = "Nous sommes en paix avec les %s.\nDéclarer la guerre et attaquer ?" % rivaux.nom_peuple(nation)
	fenetre.ok_button_text = "Aux armes !"
	fenetre.cancel_button_text = "Garder la paix"
	fenetre.confirmed.connect(_declarer_guerre_et_attaquer.bind(u, cible, nation))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


func _declarer_guerre_et_attaquer(u: Unite, cible: Vector2i, nation: String) -> void:
	rivaux.declarer_guerre(nation)
	attaquer(u, cible)


## Une unité change de camp (capturée). Elle garde sa spécialité (règle de l'original),
## mais perd ses armes : un militaire capturé redevient colon.
func transferer_unite(u: Unite, nouveau: String) -> void:
	if u.proprietaire == "":
		unites.erase(u)
		if unite_active == u:
			unite_active = null
	else:
		unites_rivales.erase(u)
	u.proprietaire = nouveau
	u.couleur_nation = couleur_joueur if nouveau == "" else Regles.nation(nouveau)["couleur"]
	u.mouvements_restants = 0
	u.chemin.clear()
	u.travail = ""
	u.objectif = {}
	u.fortifie = false
	# Les soldats capturés sont désarmés ; un canon, lui, reste un canon (endommagé ou non).
	if u.est_militaire() and u.type != "artillerie":
		u.changer_type("colon")
	if nouveau == "":
		unites.append(u)
	else:
		unites_rivales.append(u)
	u.queue_redraw()


## Où un de nos navires endommagés va se faire réparer : la colonie côtière la plus proche
## (de préférence une colonie avec des docks). null s'il n'y en a pas.
func port_de_reparation(case: Vector2i) -> Colonie:
	var meilleur: Colonie = null
	var meilleur_score := INF
	for c in colonies:
		var cotiere := false
		for d in Colonie.VOISINES:
			var v: Vector2i = c.case + d
			if carte.dans_la_carte(v.x, v.y) and carte.est_eau(v.x, v.y):
				cotiere = true
		if not cotiere:
			continue
		var ecart := float(maxi(absi(c.case.x - case.x), absi(c.case.y - case.y)))
		# De préférence une cale sèche, sinon des docks, sinon n'importe quel port.
		if not "cale_seche" in c.construits:
			ecart += 20.0 if "docks" in c.construits else 40.0
		if ecart < meilleur_score:
			meilleur = c
			meilleur_score = ecart
	return meilleur


## Une colonie est prise. « attaquant » entre dans la colonie et s'y fortifie.
func capturer_colonie(c: Colonie, nouveau: String, attaquant: Unite) -> void:
	if c.proprietaire == "":
		# Nous perdons la colonie : elle passe chez le rival.
		colonies.erase(c)
		colonies_rivales.append(c)
		if ecran_colonie.visible and ecran_colonie.colonie == c:
			ecran_colonie.fermer()
		_evacuer_navires(c)
	else:
		# Nous prenons la colonie.
		colonies_rivales.erase(c)
		colonies.append(c)
		brouillard.reveler(c.case, 2)
		if c.projet == "" and not c.projets_possibles(carte).is_empty():
			c.projet = c.projets_possibles(carte)[0]
	c.proprietaire = nouveau
	c.couleur_nation = couleur_joueur if nouveau == "" else Regles.nation(nouveau)["couleur"]
	c.minuteur = 0
	c.queue_redraw()
	if attaquant:
		attaquant.deplacer_vers(c.case, 0)
		attaquant.fortifie = true
	actualiser_visibilite()


## Les navires au port d'une colonie qu'on perd s'enfuient vers une case d'eau voisine
## (ou sont perdus s'il n'y en a pas).
func _evacuer_navires(c: Colonie) -> void:
	for navire in navires_en(c.case):
		var refuge := Vector2i(-1, -1)
		for d in Colonie.VOISINES:
			var v: Vector2i = c.case + d
			if carte.dans_la_carte(v.x, v.y) and carte.est_eau(v.x, v.y):
				refuge = v
				break
		if refuge == Vector2i(-1, -1):
			for p in navire.cargaison.duplicate():
				retirer_unite(p)
			retirer_unite(navire)
		else:
			navire.deplacer_vers(refuge, 0)


## Une colonie rivale disparaît (sa nation s'est retirée du Nouveau Monde).
func retirer_colonie_rivale(c: Colonie) -> void:
	colonies_rivales.erase(c)
	c.queue_free()


## Le dernier colon est sorti : la colonie disparaît (sa route reste).
func _sur_colonie_abandonnee(c: Colonie) -> void:
	colonies.erase(c)
	_evacuer_navires(c)
	c.queue_free()
	afficher_message("%s est abandonnée." % c.nom)
	actualiser_visibilite()
	mettre_a_jour_infos()


## Un navire glissé sur une case de HAUTE MER : on demande s'il doit y rester, ou
## continuer vers l'Europe. Fermer la fenêtre ne donne aucun ordre.
func _proposer_haute_mer(navire: Unite, case: Vector2i) -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = "Haute mer"
	fenetre.dialog_text = "%s se dirige vers la haute mer.\nQue doit-il faire en y arrivant ?" % navire.nom()
	fenetre.ok_button_text = "Faire voile vers l'Europe"
	fenetre.add_button("Rester en haute mer", true, "rester")
	fenetre.confirmed.connect(func() -> void: donner_destination(navire, case, true))
	fenetre.custom_action.connect(func(_action: StringName) -> void:
		donner_destination(navire, case)
		fenetre.queue_free())
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## Fenêtre « Faire voile vers l'Europe ? » (ConfirmationDialog : deux boutons).
func _proposer_europe(navire: Unite) -> void:
	if independance.etat != "":
		return
	if _pas_encore("vendre", "partir pour l'Europe"):
		return
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Haute mer"
	fenetre.dialog_text = "%s a atteint la haute mer.\nFaire voile vers %s ? (traversée : %d tours)" % [
			navire.nom(), Europe.port(), Europe.duree_traversee()]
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
	# Une route, ou un fleuve, d'une case à l'autre : trois fois plus vite.
	if (carte.route_en(depuis.x, depuis.y) or carte.fleuve_en(depuis.x, depuis.y) > 0) \
			and (carte.route_en(vers.x, vers.y) or carte.fleuve_en(vers.x, vers.y) > 0):
		return 1
	if colonie_quelconque_en(vers):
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
	if colonies.is_empty() and not passagers.is_empty():
		conseils.montrer("terre")
	amerindiens.verifier_contact(cible)
	afficher_message("Vos hommes débarquent sur le rivage !")
	if not passagers.is_empty():
		_fouiller(passagers[0])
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


# ------------------------------------------------------------------ Amérindiens

## Une unité entre dans un village amérindien : une fenêtre propose ce qu'elle peut y faire.
## Le bouton « Partir » ne coûte rien ; toute autre action termine le tour de l'unité.
func visiter_village(u: Unite, v: Village) -> void:
	conseils.montrer("village")        # (il attendra la fin de la visite)
	v.visite = true
	amerindiens.rencontrer(v.tribu)
	var texte := v.description() + "\n\n"
	# Chaque action : [texte du bouton, ce qu'il faut faire]. Le « quoi » est passé à
	# _action_village grâce à bind(), avec l'unité et le village.
	var actions := []
	match u.type:
		"eclaireur":
			if v.parle:
				texte += "Le chef vous a déjà reçu."
			else:
				texte += "Votre éclaireur demande à parler au chef."
				actions.append(["Parler au chef", _action_village.bind("parler", u, v)])
		"soldat", "dragon":
			texte += "Vos troupes se présentent en armes."
			actions.append(["Exiger un tribut", _action_village.bind("tribut", u, v)])
			actions.append(["Attaquer le village", _action_village.bind("attaquer", u, v)])
		"colon":
			# Comme dans l'original : les Amérindiens instruisent les colons libres ET les
			# serviteurs sous contrat, mais pas les criminels.
			if u.specialite == "criminel":
				texte += "Les %s refusent d'instruire un %s." % [v.nom_tribu(), u.nom().to_lower()]
			elif u.specialite == "predicateur":
				if v.mission:
					texte += "Une mission existe déjà dans ce village."
				else:
					texte += "Votre prédicateur peut fonder une mission (il restera au village)."
					actions.append(["Fonder une mission", _action_village.bind("mission", u, v)])
			elif u.specialite not in ["", "serviteur"]:
				texte += "Votre %s n'a rien à apprendre ici." % u.nom().to_lower()
			elif v.instruit:
				texte += "Ce village a déjà transmis son savoir."
			else:
				texte += "Le colon peut vivre parmi eux et devenir %s." \
						% String(Regles.SPECIALITES[v.competence]["nom"]).to_lower()
				actions.append(["Apprendre", _action_village.bind("apprendre", u, v)])
		_:
			texte += "Un colon libre ou un serviteur pourrait apprendre leur savoir ; un éclaireur, parler au chef."
	_choisir(v.titre(), texte, actions)
	mettre_a_jour_infos()


## F2 : on recharge la scène ; partie_a_charger étant vide, une nouvelle carte est générée.
func _nouvelle_partie_aleatoire() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scenes/titre.tscn")


## Une action choisie dans la fenêtre du village.
func _action_village(quoi: String, u: Unite, v: Village) -> void:
	var texte := ""
	match quoi:
		"parler":
			texte = amerindiens.parler_au_chef(u, v)
		"apprendre":
			texte = amerindiens.instruire(u, v)
		"tribut":
			texte = amerindiens.exiger_tribut(u, v)
		"attaquer":
			texte = amerindiens.attaquer(u, v)
		"mission":
			texte = amerindiens.fonder_mission(u, v)
	# L'unité a pu mourir (éclaireur tué, attaque ratée) : on vérifie qu'elle est encore là.
	if u in unites:
		u.mouvements_restants = 0
		u.chemin.clear()
		u.queue_redraw()
		if unite_active == u:
			selectionner(unite_suivante())
	afficher_message(texte)
	_annoncer(v.titre(), texte, "Bien")
	actualiser_visibilite()
	mettre_a_jour_infos()


## Un navire chargé accoste près d'un village du bord de mer : on commerce.
## La fenêtre se rouvre après chaque échange, jusqu'à ce qu'on clique « Partir ».
func commercer(navire: Unite, v: Village) -> void:
	v.visite = true
	amerindiens.rencontrer(v.tribu)
	var texte := v.description() + "\nIls vendent : %s.   Or du village : %d." % [v.produit.to_lower(), v.tresor]
	var actions := []
	# Le village paie avec SON or : sans or, pas de vente (le bouton « Vendre … (0 or) »
	# revenait à donner sans même gagner leur amitié, comme le fait « Offrir »).
	var sans_or := false
	for i in navire.marchandises.size():
		var cale: Dictionary = navire.marchandises[i]
		var bien: String = cale["bien"]
		var prix := amerindiens.offre(v, bien, cale["quantite"])
		if prix <= 0:
			sans_or = true
			continue
		actions.append(["Vendre %d %s (%d or)" % [cale["quantite"], bien.to_lower(), prix],
				_action_commerce.bind("vendre", navire, v, i)])
	if sans_or:
		texte += "\nLe village n'a pas d'or pour vous acheter quoi que ce soit : achetez-leur d'abord" \
				+ " leur production (votre or devient le leur), ou offrez en cadeau pour gagner leur amitié."
	if navire.places_libres() > 0:
		actions.append(["Acheter %d %s (%d or)" % [Europe.CALE, v.produit.to_lower(), amerindiens.prix_produit(v)],
				_action_commerce.bind("acheter", navire, v, 0)])
	if not navire.marchandises.is_empty():
		var premiere: Dictionary = navire.marchandises[0]
		actions.append(["Offrir %d %s" % [premiere["quantite"], String(premiere["bien"]).to_lower()],
				_action_commerce.bind("offrir", navire, v, 0)])
	if actions.is_empty():
		texte += "\n\nVos cales sont pleines de passagers : rien à échanger."
	_choisir("Commerce : " + v.titre(), texte, actions)


func _action_commerce(quoi: String, navire: Unite, v: Village, i: int) -> void:
	var texte := ""
	match quoi:
		"vendre":
			texte = amerindiens.vendre(navire, v, i)
			Sons.jouer("or")
		"acheter":
			texte = amerindiens.acheter(navire, v)
		"offrir":
			texte = amerindiens.offrir(navire, v, i)
	afficher_message(texte)
	mettre_a_jour_infos()
	commercer(navire, v)


## Jan de Witt : un navire vend ses marchandises dans le port d'une colonie rivale, au prix
## européen, sans impôt du roi ni boycott (et sans faire baisser les prix en Europe).
func commercer_rival(navire: Unite, c: Colonie) -> void:
	var texte := ("Les marchands de %s achètent au prix d'Europe, sans l'impôt du roi.\n" +
			"(Même les marchandises boycottées trouvent preneur ici.)") % c.nom
	var actions := []
	for i in navire.marchandises.size():
		var cale: Dictionary = navire.marchandises[i]
		var bien: String = cale["bien"]
		actions.append(["Vendre %d %s (%d or)" % [cale["quantite"], bien.to_lower(), cale["quantite"] * europe.prix_vente(bien)],
				_vente_rivale.bind(navire, c, i)])
	_choisir("Commerce : port de %s" % c.nom, texte, actions)


func _vente_rivale(navire: Unite, c: Colonie, i: int) -> void:
	var cale: Dictionary = navire.marchandises[i]
	var gain: int = cale["quantite"] * europe.prix_vente(cale["bien"])
	navire.marchandises.remove_at(i)
	navire.queue_redraw()
	europe.tresor += gain
	Sons.jouer("or")
	afficher_message("Vente à %s : %d %s pour %d pièces d'or." % [c.nom, cale["quantite"],
			String(cale["bien"]).to_lower(), gain])
	mettre_a_jour_infos()
	if not navire.marchandises.is_empty():
		commercer_rival(navire, c)


## Une case appartient à un village : on propose de l'acheter ou de la prendre.
## « ensuite » est appelé si la case devient à nous (fonder la colonie, y placer un colon…).
func _negocier_terre(case: Vector2i, ensuite: Callable) -> void:
	var v := amerindiens.proprietaire_terre(case)
	if v == null:
		ensuite.call()
		return
	var texte := "Ces terres appartiennent au %s (ils sont %s).\nVous pouvez les acheter, ou les prendre de force au risque de les fâcher." \
			% [v.titre().to_lower(), Regles.humeur(v.alarme)]
	_choisir("Terres des %s" % v.nom_tribu(), texte, [
		["Payer %d or" % v.prix_terre(), _payer_terre.bind(case, ensuite)],
		["Prendre", _prendre_terre.bind(case, ensuite)],
	])


func _payer_terre(case: Vector2i, ensuite: Callable) -> void:
	var refus := amerindiens.acheter_terre(case)
	if refus != "":
		afficher_message(refus)
		return
	afficher_message("Terres achetées.")
	ensuite.call()
	mettre_a_jour_infos()


func _prendre_terre(case: Vector2i, ensuite: Callable) -> void:
	var v := amerindiens.proprietaire_terre(case)
	amerindiens.prendre_terre(case)
	afficher_message("Vous prenez des terres aux %s : leur colère monte." % v.nom_tribu())
	ensuite.call()


## L'écran de colonie demande une case indienne pour un colon.
func _sur_terre_demandee(c: Colonie, d: Vector2i, h: Habitant) -> void:
	_negocier_terre(c.case + d, ecran_colonie.terre_liberee.bind(d, h))


## Fenêtre à plusieurs choix : un bouton par action, plus « Partir » (le bouton OK).
## « actions » : liste de [texte du bouton, Callable].
func _choisir(titre: String, texte: String, actions: Array) -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = titre
	fenetre.dialog_text = texte
	fenetre.ok_button_text = "Partir"
	for i in actions.size():
		# Le nom de l'action est son numéro dans la liste ; custom_action nous le rendra.
		fenetre.add_button(actions[i][0], false, str(i))
	fenetre.custom_action.connect(_sur_choix.bind(fenetre, actions))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


func _sur_choix(action: StringName, fenetre: AcceptDialog, actions: Array) -> void:
	fenetre.queue_free()
	var faire: Callable = actions[int(String(action))][1]
	faire.call()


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
	for c in colonies + colonies_rivales:
		if c == sauf:
			continue
		prises[c.case] = c.nom
		for h in c.habitants:
			if h.poste == "case":
				prises[c.case + Vector2i(h.dx, h.dy)] = c.nom
	# On ne cultive ni sur un village amérindien, ni sur ses terres (sans les acheter).
	# Avec Peter Minuit, les terres sont cédées au joueur : seules restent interdites les
	# cases des villages eux-mêmes (pour les colonies rivales, rien ne change).
	var terres_cedees := Congres.a("minuit") and sauf in colonies
	for v in amerindiens.villages:
		prises[v.case] = v.titre()
		if terres_cedees:
			continue
		for w in v.terres:
			prises[w] = "les %s" % v.nom_tribu()
	return prises


func ouvrir_colonie(c: Colonie) -> void:
	# Le dernier argument est une fonction anonyme : l'écran l'appellera pour connaître,
	# à tout moment, les unités qui attendent aux portes (sur la case de la colonie).
	ecran_colonie.terres_indiennes = amerindiens.terres_indiennes()
	ecran_colonie.ouvrir(c, carte, brouillard, cases_occupees(c), texture_carte,
			unites_en.bind(c.case), transports_en.bind(c.case))
	# Des unités attendent aux portes : comment les faire entrer, les équiper… (pas en même
	# temps que le conseil de la première colonie : un seul conseil à la fois).
	if Conseils.deja_vu("colonie") and unites_en(c.case).any(func(u: Unite) -> bool:
			return not u.est_navire() and not u.type in ["chariot", "artillerie", "tresor"]):
		conseils.montrer("portes", ecran_colonie)
	conseils.montrer("colonie", ecran_colonie)


## Les navires du joueur sur une case (au port d'une colonie, par exemple).
## Ce qui peut charger des marchandises dans une colonie : navires et chariots.
func transports_en(case: Vector2i) -> Array[Unite]:
	var liste: Array[Unite] = []
	for u in unites:
		if u.case == case and u.capacite() > 0:
			liste.append(u)
	return liste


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
	var bloquees: Array[Vector2i] = []
	for c in colonies_rivales:
		bloquees.append(c.case)
	for r in unites_rivales:
		bloquees.append(r.case)
	bloquees.append_array(amerindiens.cases_des_villages())
	return Itineraire.chemin(carte, u.est_navire(), cases_des_colonies(), u.case, cible, bloquees)


## Donne à une unité l'ordre d'aller sur une case ; « europe » : en arrivant (en haute mer),
## le navire fera voile vers l'Europe.
func donner_destination(u: Unite, cible: Vector2i, europe_ensuite := false) -> void:
	u.debarquer_en = Vector2i(-1, -1)
	# Un navire chargé de passagers, glissé sur la terre (hors de nos colonies) : on propose
	# de débarquer à cet endroit.
	if u.est_navire() and not u.cargaison.is_empty() and carte.dans_la_carte(cible.x, cible.y) \
			and not carte.est_eau(cible.x, cible.y) and colonie_en(cible) == null:
		_proposer_debarquement(u, cible)
		return
	# Une case VOISINE (en diagonale aussi) : on y va comme au clavier. Le calcul de trajet
	# évite les villages, les colonies et unités rivales… qui sont justement ce qu'on vise
	# quand on glisse une unité dessus (visiter, commercer, attaquer).
	var ecart := cible - u.case
	if not europe_ensuite and maxi(absi(ecart.x), absi(ecart.y)) == 1:
		if u.mouvements_restants <= 0:
			# Plus de mouvement ce tour : il ira au début du prochain.
			if _est_cible(cible):
				u.viser = cible
			else:
				u.chemin = [cible]
			afficher_message("%s n'a plus de mouvement ce tour : il ira là au prochain tour." % u.nom())
			return
		if u == unite_active:
			deplacer_unite_active(ecart)
		else:
			u.chemin.clear()
			deplacer_unite(u, ecart, true)
		if u == unite_active and u.mouvements_restants <= 0:
			selectionner(unite_suivante())
		mettre_a_jour_infos()
		return
	u.viser = Vector2i(-1, -1)
	# Un village, une colonie rivale, un ennemi plus loin : on marche jusqu'à la case
	# voisine la plus proche, et on y entrera en arrivant (visite, commerce, attaque).
	if _est_cible(cible):
		var meilleur: Array[Vector2i] = []
		for d in Colonie.VOISINES:
			var v: Vector2i = cible + d
			if not carte.dans_la_carte(v.x, v.y) or _est_cible(v):
				continue
			var essai := calculer_chemin(u, v)
			if not essai.is_empty() and (meilleur.is_empty() or essai.size() < meilleur.size()):
				meilleur = essai
		if meilleur.is_empty():
			afficher_message("%s ne trouve aucun chemin jusque-là." % u.nom())
			return
		u.chemin = meilleur
		u.viser = cible
		u.vers_europe = false
		afficher_message("%s se met en route (%d case%s)." % [u.nom(), meilleur.size() + 1, "s" if meilleur.size() > 0 else ""])
		avancer_sur_chemin(u)
		if u == unite_active and (u.mouvements_restants <= 0 or not u.chemin.is_empty()):
			selectionner(unite_suivante())
		return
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


## Le navire va sur la case d'eau la plus proche de « cible » (en nombre de cases à
## parcourir), puis ses passagers débarquent sur « cible ». On demande d'abord.
func _proposer_debarquement(navire: Unite, cible: Vector2i) -> void:
	var meilleur: Array[Vector2i] = []
	var trouve := false
	for d in Colonie.VOISINES:
		var v: Vector2i = cible + d
		if not carte.dans_la_carte(v.x, v.y) or not carte.est_eau(v.x, v.y):
			continue
		var parcours: Array[Vector2i] = []
		if v != navire.case:
			parcours = calculer_chemin(navire, v)
			if parcours.is_empty():
				continue
		if not trouve or parcours.size() < meilleur.size():
			meilleur = parcours
			trouve = true
	if not trouve:
		afficher_message("%s ne peut pas approcher de ce rivage." % navire.nom())
		return
	var passagers := PackedStringArray()
	for p in navire.cargaison:
		passagers.append(p.nom().to_lower())
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Débarquer ?"
	fenetre.dialog_text = "Faire débarquer à cet endroit : %s ?\n(%s)" % [", ".join(passagers),
			"tout de suite" if meilleur.is_empty() else "le navire y sera dans %d case%s" % [meilleur.size(),
			"s" if meilleur.size() > 1 else ""]]
	fenetre.ok_button_text = "Débarquer ici"
	fenetre.cancel_button_text = "Annuler"
	fenetre.confirmed.connect(func() -> void:
		navire.chemin = meilleur
		navire.debarquer_en = cible
		avancer_sur_chemin(navire)
		if navire == unite_active and (navire.mouvements_restants <= 0 or not navire.chemin.is_empty()):
			selectionner(unite_suivante()))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## Arrivé près du rivage choisi : les passagers descendent (si la case est libre).
func _debarquement_prevu(navire: Unite) -> void:
	var cible := navire.debarquer_en
	navire.debarquer_en = Vector2i(-1, -1)
	if navire.cargaison.is_empty() or maxi(absi(cible.x - navire.case.x), absi(cible.y - navire.case.y)) != 1:
		return
	if unite_rivale_en(cible) != null or amerindiens.village_en(cible) != null or amerindiens.brave_en(cible) != null:
		afficher_message("Le rivage choisi est occupé : vos hommes restent à bord.")
		return
	debarquer_tout(navire, cible)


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
	if u.chemin.is_empty() and u.debarquer_en != Vector2i(-1, -1):
		_debarquement_prevu(u)
	# Arrivé à côté de la case visée : on y entre (s'il reste du mouvement ; sinon, au
	# prochain tour).
	if u.chemin.is_empty() and u.viser != Vector2i(-1, -1):
		var ecart := u.viser - u.case
		if maxi(absi(ecart.x), absi(ecart.y)) != 1 or not _est_cible(u.viser):
			u.viser = Vector2i(-1, -1)          # la cible a bougé ou disparu : on s'arrête
		elif u.mouvements_restants > 0:
			u.viser = Vector2i(-1, -1)
			deplacer_unite(u, ecart, true)


## L'EXPLORATION AUTOMATIQUE : l'unité marche vers la case connue la plus proche qui
## touche la terre inconnue (ou vers des ruines qu'elle connaît, plus intéressantes
## encore), tant qu'il lui reste du mouvement. On cherche cette case par un « parcours en
## largeur » : on part de l'unité et on visite les cases par cercles de plus en plus
## grands ; la première case qui convient est donc la plus proche (en nombre de pas).
## Quand il n'y a plus rien à découvrir, l'exploration s'arrête et l'unité attend.
func explorer_auto(u: Unite) -> void:
	var essais := 0
	while u.explorer and u.mouvements_restants > 0 and essais < 4 and u in unites:
		essais += 1
		u.chemin.clear()          # on recalcule : ce qui était inconnu a pu être découvert
		var but := _but_d_exploration(u)
		if but == Vector2i(-1, -1):
			u.explorer = false
			afficher_message("%s a exploré tout ce qu'il pouvait atteindre." % u.nom())
			return
		u.chemin = calculer_chemin(u, but)
		if u.chemin.is_empty():
			continue
		avancer_sur_chemin(u)
	u.chemin.clear()


## La case vers laquelle l'éclaireur doit aller (voir explorer_auto), ou (-1, -1).
func _but_d_exploration(u: Unite) -> Vector2i:
	var interdites := {}
	for v in amerindiens.cases_des_villages():
		interdites[v] = true
	for c in colonies_rivales:
		interdites[c.case] = true
	for r in unites_rivales:
		interdites[r.case] = true
	var ruines: Dictionary = rumeurs.ruines
	var vues := {u.case: true}
	var file: Array[Vector2i] = [u.case]
	var frontiere := Vector2i(-1, -1)
	var i := 0
	while i < file.size() and i < 6000:
		var c: Vector2i = file[i]
		i += 1
		if c != u.case:
			if ruines.has(c):
				return c                       # des ruines connues : on y va d'abord
			if frontiere == Vector2i(-1, -1):
				for d in Colonie.VOISINES:
					var w: Vector2i = c + d
					if carte.dans_la_carte(w.x, w.y) and not brouillard.est_explore(w):
						frontiere = c
						break
			# On garde la frontière la plus proche, mais on regarde encore un peu plus
			# loin (100 cases) au cas où des ruines seraient juste derrière.
			if frontiere != Vector2i(-1, -1) and i > 100:
				return frontiere
		for d in Colonie.VOISINES:
			var w: Vector2i = c + d
			if vues.has(w) or not carte.dans_la_carte(w.x, w.y) or carte.est_eau(w.x, w.y):
				continue
			vues[w] = true
			if not brouillard.est_explore(w) or interdites.has(w):
				continue                       # on ne traverse que du terrain connu et libre
			file.append(w)
	return frontiere


## Une case qui est une CIBLE (on y entre pour agir, pas pour s'y installer) : un village,
## une colonie rivale, une unité rivale ou un guerrier amérindien.
func _est_cible(case: Vector2i) -> bool:
	if amerindiens.village_en(case) != null or amerindiens.brave_en(case) != null:
		return true
	var c := colonie_quelconque_en(case)
	if c != null and c.proprietaire != "":
		return true
	return unite_rivale_en(case) != null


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
		menu.add_item("Europe (%s)" % Europe.port(), destinations.size())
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
	if independance.etat != "":
		afficher_message("Depuis la déclaration d'indépendance, les ports d'Europe nous sont fermés.")
		return
	if _pas_encore("vendre", "aller en Europe"):
		return
	ecran_europe.ouvrir(europe, fabriquer_unite, _jeter_a_la_mer)
	conseils.montrer("europe", ecran_europe)


## Le registre des unités (touche U). Gardé dans une variable : c'est un RefCounted,
## qui disparaîtrait sinon dès la fin de cette fonction (et ses boutons avec lui).
var _registre: RegistreUnites


func ouvrir_registre() -> void:
	if _registre == null:
		_registre = RegistreUnites.new(self)
	_registre.ouvrir()


## Une vente par la douane, au prix de l'Europe, impôt du roi déduit. « vendre » faux :
## on ne fait que calculer la somme. Renvoie -1 si la marchandise est boycottée.
func vente_douane(bien: String, n: int, vendre: bool) -> int:
	if bien in europe.boycotts:
		return -1
	var brut := n * europe.prix_vente(bien)
	var net := brut - brut * europe.impot / 100
	if vendre:
		europe.tresor += net
		mettre_a_jour_infos()
	return net


## La DOUANE d'une colonie vend chaque tour, au prix de l'Europe (impôt déduit), ce qui
## dépasse la quantité à garder (50 par défaut). Sauf les marchandises exclues (au départ
## nourriture, outils, mousquets et chevaux, utiles sur place) et les boycottées. Le joueur
## règle tout cela d'un clic sur « Douane » dans l'écran de colonie. Renvoie un message ou "".
func _douane(c: Colonie) -> String:
	if not "douane" in c.construits:
		return ""
	var total := 0
	for bien in Regles.MARCHANDISES:
		if bien in c.douane_exclus or bien in europe.boycotts:
			continue
		var surplus: int = c.entrepot[bien] - c.douane_garder
		if surplus <= 0:
			continue
		var brut := surplus * europe.prix_vente(bien)
		total += brut - brut * europe.impot / 100
		c.entrepot[bien] -= surplus
	if total == 0:
		return ""
	europe.tresor += total
	return "La douane de %s vend le surplus : %d pièces d'or." % [c.nom, total]


## Refus de l'impôt : la colonie qui a le plus de cette marchandise la jette à la mer.
## Les esprits s'échauffent : la colonie gagne des cloches (soutien à l'indépendance).
## Renvoie le nom de la colonie ("" si aucune n'en a).
func _jeter_a_la_mer(bien: String) -> String:
	var choix: Colonie = null
	for c in colonies:
		if choix == null or c.entrepot[bien] > choix.entrepot[bien]:
			choix = c
	if choix == null:
		return ""
	choix.entrepot[bien] = 0
	choix.cloches += choix.population() * Colonie.CLOCHES_PAR_COLON / 4
	return choix.nom


## Crée une unité HORS de la carte (recrue en Europe) : elle n'entre pas dans la scène.
func fabriquer_unite(type: String, specialite: String) -> Unite:
	var u := Unite.new(type, Vector2i.ZERO, couleur_joueur, specialite)
	# Un navire neuf arrivera au large de notre point d'arrivée.
	u.case_depart_europe = carte.depart
	return u


## Touche V : un navire en haute mer fait voile vers l'Europe, avec tout son chargement.
## Sans argument, c'est l'unité active ; sinon le navire donné (fenêtre, « aller à »).
func partir_vers_europe(navire: Unite = null) -> void:
	if independance.etat != "":
		afficher_message("Depuis la déclaration d'indépendance, les ports d'Europe nous sont fermés.")
		return
	if navire == null:
		navire = unite_active
	if navire == null or not navire.est_navire() or not navire in unites:
		return
	if _pas_encore("vendre", "partir pour l'Europe"):
		return
	if carte.terrain_en(navire.case.x, navire.case.y) != "haute_mer":
		afficher_message("Il faut être en haute mer (le bleu le plus sombre) pour partir vers l'Europe.")
		return
	navire.case_depart_europe = navire.case
	# Le navire et ses passagers quittent la carte : on les retire de la liste des unités,
	# sans les détruire (ils reviendront). Les passagers (invisibles) quittent la scène
	# tout de suite ; le navire, lui, finit son trajet à l'écran puis PREND LE LARGE vers
	# l'est en s'effaçant, avant de quitter la scène (on le voit partir).
	for p in navire.cargaison:
		p.arreter_animation()
		unites.erase(p)
		conteneur_unites.remove_child(p)
	unites.erase(navire)
	navire.animer_depart(func() -> void:
		if navire.get_parent() == conteneur_unites and not navire in unites:
			conteneur_unites.remove_child(navire))
	# Filet de sécurité (0.17.1) : si l'animation de départ ne va pas à son terme (la file
	# des pas est vidée avant la fin, le nœud sort un instant de l'arbre…), son image
	# resterait sur la carte, immobile et impossible à sélectionner : une frégate FANTÔME,
	# alors que la vraie est en traversée. Après 3 s, on retire l'image quoi qu'il arrive.
	get_tree().create_timer(3.0).timeout.connect(_retirer_image_du_partant.bind(navire))
	navire.selectionnee = false
	navire.chemin.clear()
	navire.vers_europe = false
	if unite_active == navire:
		unite_active = null
	europe.partir_pour_europe(navire)
	afficher_message("%s fait voile vers %s (%d tours)." % [navire.nom(), Europe.port(), Europe.duree_traversee()])
	selectionner(unite_suivante())


## Le filet de sécurité de partir_vers_europe : le navire est parti (il n'est plus dans
## « unites ») mais son image est encore sur la carte → on l'enlève. S'il est déjà revenu
## d'Europe entre-temps, il est de nouveau dans « unites » : on n'y touche pas.
func _retirer_image_du_partant(navire: Unite) -> void:
	if not is_instance_valid(navire) or navire in unites or navire.get_parent() != conteneur_unites:
		return
	navire.arreter_animation()
	navire.modulate.a = 1.0          # (pour son retour : animer_arrivee repart de là)
	conteneur_unites.remove_child(navire)


## Un navire revient d'Europe : il réapparaît là où il était parti (ou en haute mer à l'est).
func remettre_sur_carte(navire: Unite) -> void:
	var case := navire.case_depart_europe
	if not carte.dans_la_carte(case.x, case.y) or not carte.est_eau(case.x, case.y):
		case = _case_haute_mer_a_l_est()
	# La case peut être occupée par un navire étranger (un marchand espagnol, un corsaire…) :
	# notre navire serait caché dessous. On prend alors la case d'eau libre la plus proche.
	case = _eau_libre_pres_de(case)
	# « placer » : sans animation, et en oubliant les pas d'avant le départ (sinon le
	# navire rejouerait la fin de son ancien trajet en réapparaissant).
	navire.placer(case)
	navire.nouveau_tour()
	if navire.get_parent() != conteneur_unites:
		conteneur_unites.add_child(navire)
	unites.append(navire)
	navire.animer_arrivee()             # il arrive de l'est, comme une voile à l'horizon
	for p in navire.cargaison:
		p.case = case
		p.position = navire.position
		p.visible = false
		conteneur_unites.add_child(p)
		unites.append(p)
	brouillard.reveler(case, navire.portee_vue())


## La case d'eau la plus proche de « depart » sans unité étrangère (recherche en largeur).
func _eau_libre_pres_de(depart: Vector2i) -> Vector2i:
	var vues := {depart: true}
	var a_voir: Array[Vector2i] = [depart]
	var i := 0
	while i < a_voir.size():
		var c := a_voir[i]
		i += 1
		if unite_rivale_en(c) == null:     # (les troupes du roi en font partie)
			return c
		for d in Colonie.VOISINES:
			var v: Vector2i = c + d
			if carte.dans_la_carte(v.x, v.y) and not vues.has(v) and carte.est_eau(v.x, v.y):
				vues[v] = true
				a_voir.append(v)
	return depart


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


## Le prix pour ACHEVER le chantier d'une colonie en payant (comme le bouton « Acheter »
## de l'original) : les marteaux qui manquent, et les outils qui manquent au prix d'Europe
## majoré de moitié. 0 si le chantier est déjà payé.
func prix_chantier(c: Colonie) -> int:
	if c.projet == "" or not Regles.PROJETS.has(c.projet):
		return 0
	var p: Dictionary = Regles.PROJETS[c.projet]
	var marteaux_manquants := maxi(0, int(p["marteaux"]) - c.marteaux)
	var outils_manquants := maxi(0, int(p["outils"]) - c.entrepot["Outils"])
	return marteaux_manquants * 13 + outils_manquants * europe.prix_achat("Outils") * 3 / 2


## Achète le chantier : marteaux et outils sont réunis, il s'achèvera au prochain tour.
func acheter_chantier(c: Colonie) -> String:
	var prix := prix_chantier(c)
	if prix <= 0:
		return "Le chantier est déjà payé : il s'achèvera au prochain tour."
	if europe.tresor < prix:
		return "Pas assez d'or : il faut %d pièces." % prix
	var p: Dictionary = Regles.PROJETS[c.projet]
	europe.tresor -= prix
	c.marteaux = maxi(c.marteaux, int(p["marteaux"]))
	c.entrepot["Outils"] = maxi(c.entrepot["Outils"], int(p["outils"]))
	Sons.jouer("or")
	mettre_a_jour_infos()
	return "%s est payé (%d pièces d'or) : il sera achevé au prochain tour." % [p["nom"], prix]


## Peut-on fonder une colonie là où se trouve l'unité ?
## Renvoie un message d'erreur, ou une chaîne vide si c'est possible.
## (Mêmes règles que la version Python.)
func raison_refus_fondation(u: Unite) -> String:
	if u.est_navire():
		return "Un navire ne peut pas fonder de colonie."
	if u.type in ["chariot", "artillerie", "tresor"]:
		return "Un %s ne peut ni fonder ni rejoindre une colonie." % u.nom().to_lower()
	if u.est_a_bord():
		return "Débarquez d'abord."
	return raison_refus_site(u.case)


## Ce qui interdit de fonder une colonie sur cette case (« » : rien). Sert aussi à
## éclairer les bons endroits sur la carte (voir sites_fondation.gd).
func raison_refus_site(case: Vector2i) -> String:
	if carte.terrain_en(case.x, case.y) == "arctique":
		return "Impossible de fonder une colonie sur la banquise."
	if carte.relief_en(case.x, case.y) == 2:
		return "Impossible de fonder une colonie dans les montagnes."
	for c in colonies:
		# Distance « de roi » (comme aux échecs) : le plus grand des deux écarts.
		var distance := maxi(absi(c.case.x - case.x), absi(c.case.y - case.y))
		if distance == 1:
			return "Trop près de %s : éloignez-vous d'au moins une case." % c.nom
	# La PREMIÈRE colonie doit être au bord de la mer : sans port, impossible de
	# commercer avec l'Europe ni d'accueillir les navires (il n'y aurait plus d'issue).
	if colonies.is_empty() and not existe_colonie_en(case):
		var cotiere := false
		for d in Colonie.VOISINES:
			var v: Vector2i = case + d
			if carte.dans_la_carte(v.x, v.y) and carte.est_eau(v.x, v.y):
				cotiere = true
				break
		if not cotiere:
			return "Votre première colonie doit être au bord de la mer, pour que vos navires puissent y accoster."
	var voisin := amerindiens.village_proche(case, 1)
	if voisin:
		return "Trop près du %s : éloignez-vous d'une case." % voisin.titre().to_lower()
	for c in colonies_rivales:
		if maxi(absi(c.case.x - case.x), absi(c.case.y - case.y)) < 2:
			return "Trop près de la colonie %s de %s." % [Regles.nation(c.proprietaire)["adjectif"], c.nom]
	return ""


func existe_colonie_en(case: Vector2i) -> bool:
	return colonie_en(case) != null


## Touche B : fonder une colonie, ou rejoindre celle qui est sur la case.
func fonder_colonie() -> void:
	var u := unite_active
	if u == null:
		return
	var refus := raison_refus_fondation(u)
	if refus != "":
		afficher_message(refus)
		return
	if not colonies.is_empty() and colonie_en(u.case) == null and _pas_encore("deuxieme", "fonder une autre colonie"):
		return

	var existante := colonie_en(u.case)
	if existante:
		var depot := existante.accueillir(u, carte, brouillard, cases_occupees(existante))
		afficher_message("%s s'installe à %s. %s" % [u.nom(), existante.nom, depot])
		retirer_unite(u)
		return
	# Sur des terres indiennes, il faut d'abord les acheter ou les prendre.
	_negocier_terre(u.case, _fonder_ici.bind(u))


## Le nom d'une nouvelle colonie de cette nation : le premier de sa liste qu'aucune
## colonie ne porte (à nous ou aux rivaux) ; la liste épuisée, on numérote (« Québec 2 »).
## (Avant, on prenait le nom n° « nombre de colonies » : après une colonie perdue, le
## suivant portait le nom d'une colonie qui existait encore.)
func nom_de_colonie(nation: String) -> String:
	var pris := {}
	for c in colonies + colonies_rivales:
		pris[c.nom] = true
	var noms: Array = Regles.NOMS_COLONIES[nation]
	var serie := 1
	while serie < 100:
		for n in noms:
			var nom: String = n if serie == 1 else "%s %d" % [n, serie]
			if not pris.has(nom):
				return nom
		serie += 1
	return "%s %d" % [noms[0], randi() % 10000]


## Fonde la colonie là où se trouve l'unité (les vérifications sont déjà faites).
func _fonder_ici(u: Unite) -> void:
	if not u in unites:
		return
	var nom := nom_de_colonie(Regles.joueur)

	var c := Colonie.new(nom, u.case, couleur_joueur, tour)
	conteneur_colonies.add_child(c)
	colonies.append(c)
	if colonies.size() == 1:
		Sons.jouer("fanfare")
		SceneAnimee.jouer(self, "%s est née !" % nom, "%d — La première colonie %s du Nouveau Monde." % [
				annee(), Regles.NATIONS[Regles.joueur]["adjectif"]])
	c.accueillir(u, carte, brouillard, cases_occupees(c))
	retirer_unite(u)
	# Loin de l'eau, le premier chantier ne peut pas être des docks.
	if not c.projet in c.projets_possibles(carte):
		var possibles := c.projets_possibles(carte)
		c.projet = possibles[0] if not possibles.is_empty() else ""

	# La case est défrichée si elle était boisée, et une colonie compte comme une route.
	carte.retirer_foret(c.case.x, c.case.y)
	carte.poser_route(c.case.x, c.case.y)
	redessiner_case(c.case)
	# Une colonie voit plus loin qu'une unité.
	brouillard.reveler(c.case, 2)

	afficher_message("Fondation de %s en %d !" % [nom, annee()])
	Sons.jouer("cloche")
	_annoncer("Fondation de %s" % nom,
			"Les colons défrichent la place et bâtissent leurs premières maisons.\n%s est née !\n\nCliquez sur la colonie pour la gérer." % nom)
	mettre_a_jour_infos()


## Une unité quitte la carte (installée dans une colonie, détruite…).
func retirer_unite(u: Unite) -> void:
	unites.erase(u)
	# (Des deux listes : une unité capturée entre-temps est passée chez le roi ou un rival.
	# Restée dans leur liste une fois détruite, elle faisait planter le jeu.)
	unites_rivales.erase(u)
	if unite_active == u:
		unite_active = null
	u.queue_free()     # le nœud sera supprimé proprement à la fin de l'image en cours
	selectionner(unite_suivante())


## Petite fenêtre d'annonce avec un bouton OK (AcceptDialog est fourni par Godot).
## Un chef amérindien réclame un tribut à une colonie : on accepte ou on refuse.
func _demander_exigence() -> void:
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Exigence des %s" % (amerindiens.exigence["village"] as Village).nom_tribu()
	fenetre.dialog_text = amerindiens.texte_exigence()
	fenetre.ok_button_text = "Accepter"
	fenetre.cancel_button_text = "Refuser"
	# « fait » évite de répondre deux fois (confirmed puis la fermeture de la fenêtre).
	var fait := [false]
	var repondre := func(accepte: bool) -> void:
		if fait[0]:
			return
		fait[0] = true
		var texte := amerindiens.repondre_exigence(accepte)
		if texte != "":
			afficher_message(texte)
		mettre_a_jour_infos()
		fenetre.queue_free()
	fenetre.confirmed.connect(repondre.bind(true))
	fenetre.canceled.connect(repondre.bind(false))
	add_child(fenetre)
	fenetre.popup_centered()


## Les nouvelles des colonies qui attendent que l'écran soit libre (voir _process).
var _nouvelles_en_attente: Array = []


## Chaque image : s'il y a des nouvelles en attente et que plus rien n'est ouvert (écran
## de colonie, d'Europe, du Congrès, ni aucune fenêtre d'annonce), on les montre.
## Pendant qu'un écran (colonie, Europe) est ouvert, la carte ne se met pas à jour :
## on vérifie quand même l'objectif deux fois par seconde (la fenêtre flottante suit).
var _attente_objectif := 0.0


func _process(delta: float) -> void:
	_attente_objectif -= delta
	if _attente_objectif <= 0.0:
		_attente_objectif = 0.5
		_suivre_objectifs()
	# Une fenêtre s'ouvre, un écran, une unité qui bouge : la bulle du village s'efface.
	if _bulle_village and _bulle_village.visible and not carte_libre():
		_bulle_village.hide()
	if _nouvelles_en_attente.is_empty() and _annonces_en_attente.is_empty() and _actions_carte.is_empty():
		return
	if not carte_libre():
		return
	# D'abord les questions en attente (visite d'un village…), une à la fois.
	if not _actions_carte.is_empty():
		var action: Callable = _actions_carte.pop_front()
		if action.is_valid():
			action.call()
		return
	# D'abord les annonces (combats, découvertes…), une à la fois ; puis les nouvelles.
	if not _annonces_en_attente.is_empty():
		var a: Array = _annonces_en_attente.pop_front()
		_montrer_annonce(a[0], a[1], a[2])
		return
	var lignes := _nouvelles_en_attente
	_nouvelles_en_attente = []
	_rapport_colonies(lignes)


## Vrai si l'on est sur la carte sans rien d'ouvert : ni écran (colonie, Europe,
## Congrès…), ni fenêtre (annonce, question, menu de test…).
func carte_libre() -> bool:
	if ecran_colonie.visible or ecran_europe.visible or ecran_congres.visible:
		return false
	if SceneAnimee.en_cours:             # une scène animée : les annonces attendent
		return false
	# Une unité encore en mouvement à l'écran : l'annonce attend qu'elle soit arrivée
	# (on ne raconte pas la fouille des ruines avant que l'éclaireur y soit).
	for u in unites:
		if is_instance_valid(u) and u.anime():
			return false
	for u in unites_rivales:
		if is_instance_valid(u) and u.anime():
			return false
	for enfant in get_children():
		if enfant is Window and enfant.visible:
			return false
	for enfant in couche_interface.get_children():
		if enfant is Window and enfant.visible:
			return false
	return true


## La fenêtre « Nouvelles des colonies » de fin de tour : une ligne par événement, avec
## un bouton pour ouvrir la colonie concernée. (Se désactive : menu Jeu, ou la case à cocher.)
func _rapport_colonies(lignes: Array) -> void:
	# Vues ici, sur la carte : elles ne seront pas répétées en entrant dans la colonie.
	for l in lignes:
		(l[0] as Colonie).nouvelles.clear()
	var fenetre := AcceptDialog.new()
	fenetre.title = "Nouvelles des colonies — %s" % date_texte()
	fenetre.ok_button_text = "Continuer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 6)
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.custom_minimum_size = Vector2(760, mini(480, 44 * lignes.size() + 10))
	defile.add_child(pile)
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for l in lignes:
		var c: Colonie = l[0]
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 10)
		ligne.set_meta("colonie", c)          # pour retirer ses lignes une fois visitée
		var texte := Label.new()
		texte.text = l[1]
		texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Les mauvaises nouvelles (famine, pertes, manques) en rouge.
		if "Famine" in l[1] or "famine" in l[1] or "perdus" in l[1] or "attend" in l[1] or "il faut" in l[1]:
			texte.add_theme_color_override("font_color", Color(0.75, 0.15, 0.1))
		ligne.add_child(texte)
		var voir := Button.new()
		voir.text = "Voir %s" % c.nom
		voir.pressed.connect(func() -> void:
			if not c in colonies:
				return
			# La fenêtre se cache le temps de la visite, puis REVIENT quand on ferme
			# l'écran de colonie : on ne perd pas les autres nouvelles. Seul « Continuer »
			# la ferme pour de bon.
			fenetre.hide()
			ouvrir_colonie(c)
			if not ecran_colonie.visible:          # l'écran n'a pas pu s'ouvrir
				fenetre.popup_centered()
				return
			# Visitée = traitée : toutes les lignes de cette colonie disparaissent de la
			# liste, pour voir ce qu'il reste à faire.
			for autre in pile.get_children():
				if autre.get_meta("colonie", null) == c:
					pile.remove_child(autre)
					autre.queue_free()
			ecran_colonie.visibility_changed.connect(func() -> void:
				if is_instance_valid(fenetre) and not ecran_colonie.visible:
					if pile.get_child_count() == 0:
						fenetre.queue_free()           # tout est traité : on referme
					else:
						fenetre.popup_centered(), CONNECT_ONE_SHOT))
		ligne.add_child(voir)
		pile.add_child(ligne)
	var boite := VBoxContainer.new()
	boite.add_child(defile)
	var case_a_cocher := CheckBox.new()
	case_a_cocher.text = "Afficher cette fenêtre à chaque tour"
	case_a_cocher.button_pressed = true
	case_a_cocher.toggled.connect(func(oui: bool) -> void:
		ThemeJeu.enregistrer_reglage("nouvelles_carte", oui))
	boite.add_child(case_a_cocher)
	fenetre.add_child(boite)
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## Menu Jeu : la fenêtre des nouvelles des colonies, oui ou non.
func basculer_conseils() -> void:
	var oui: bool = not Conseils.actifs()
	ThemeJeu.enregistrer_reglage("conseils", oui)
	afficher_message("Conseils : %s." % ("oui" if oui else "non"))


func revoir_conseils() -> void:
	Conseils.revoir_tout()
	afficher_message("Les conseils reviendront, chacun au bon moment.")


func basculer_rapport_colonies() -> void:
	var oui: bool = not ThemeJeu.reglage("nouvelles_carte", true)
	ThemeJeu.enregistrer_reglage("nouvelles_carte", oui)
	afficher_message("Nouvelles des colonies en fin de tour : %s." % ("oui" if oui else "non"))


func _annoncer(titre: String, texte: String, bouton := "Vive la colonie !") -> void:
	# Une annonce de la carte ne s'ouvre pas par-dessus un autre écran ou une autre
	# fenêtre : elle attend son tour (voir _process), puis s'affiche sur la carte.
	_annonces_en_attente.append([titre, texte, bouton])


## Les QUESTIONS de la carte (visiter un village, transporter un trésor…) qui attendent
## que la carte soit libre : si l'on a ouvert l'écran d'Europe entre-temps, la fenêtre
## du village ne s'ouvre pas par-dessus, elle attend le retour sur la carte.
var _actions_carte: Array[Callable] = []


## Fait « action » tout de suite si la carte est libre, sinon dès qu'elle le sera.
func sur_la_carte(action: Callable) -> void:
	if carte_libre():
		action.call()
	else:
		_actions_carte.append(action)


## Les annonces qui attendent que la carte soit libre, dans l'ordre d'arrivée.
var _annonces_en_attente: Array = []


## Ouvre vraiment une annonce (appelé par _process quand la carte est libre).
func _montrer_annonce(titre: String, texte: String, bouton: String) -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = titre
	fenetre.dialog_text = texte
	fenetre.ok_button_text = bouton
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
	if vue_25d != null and vue_25d.construite:
		vue_25d.redessiner(case)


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
	elif carte.terrain_en(x, y) == "arctique" or carte.relief_en(x, y) == 2:
		# (Vérifié AVANT la forêt : une case de montagne peut garder une marque « forêt »
		# dans les données, invisible sur la carte ; on ne la défriche ni ne la laboure.)
		afficher_message("Ce terrain ne peut pas être labouré.")
		return
	elif carte.foret_en(x, y):
		travail = "defricher"
		tours = Regles.DUREE_TRAVAUX["defricher"]
	elif carte.laboure_en(x, y):
		afficher_message("Cette terre est déjà labourée.")
		return
	else:
		travail = "labourer"
		tours = Regles.DUREE_TRAVAUX["labourer"]

	# Le pionnier expert travaille deux fois plus vite (arrondi au-dessus).
	if u.est_expert_pionnier():
		tours = ceili(tours / 2.0)
	# Défricher ou labourer, c'est s'approprier la terre : sur des terres indiennes, il faut
	# d'abord les acheter ou les prendre, comme pour un colon de la colonie. (Une route,
	# simple passage, ne la réclame pas.)
	if travail != "route" and amerindiens.proprietaire_terre(u.case) != null:
		_negocier_terre(u.case, _lancer_travail.bind(u, travail, tours))
		return
	_lancer_travail(u, travail, tours)


func _lancer_travail(u: Unite, travail: String, tours: int) -> void:
	if not u in unites:
		return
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
			# Le bois coupé profite à la colonie la plus proche, à 2 cases au plus.
			# La quantité dépend de la forêt : 10 fois ce qu'elle donnerait par tour à un
			# bûcheron (au moins 20) ; on la calcule AVANT d'abattre les arbres.
			var bois := maxi(20, 10 * int(Regles.rendement_case(carte, x, y).get("Bois", 0)))
			var cachee := carte.ressource_sous_foret(x, y)
			carte.retirer_foret(x, y)
			message = "Forêt défrichée."
			# Une surprise (0.19.0) : la terre dégagée révèle parfois une ressource précieuse.
			var trouvee := carte.decouvrir_ressource(x, y, randf(), randf())
			var surprise := ""
			if trouvee > 0:
				surprise = " Surprise : sous les arbres, on découvre %s !" % Regles.RESSOURCES[trouvee].get("un", "une ressource")
				Sons.jouer("fanfare", -6.0)
			elif cachee:
				# (0.27.0) La culture qui attendait sous les arbres est enfin cultivable.
				var un: String = Regles.RESSOURCES[carte.ressource_en(x, y)].get("un", "la ressource")
				surprise = " %s peut maintenant être cultivé%s !" % [un.left(1).to_upper() + un.substr(1),
						"e" if un.begins_with("de la") else ""]
			var proche: Colonie = null
			for c in colonies:
				var d := maxi(absi(c.case.x - x), absi(c.case.y - y))
				if d <= 2 and (proche == null or d < maxi(absi(proche.case.x - x), absi(proche.case.y - y))):
					proche = c
			if proche != null:
				proche.entrepot["Bois"] += bois
				message = "Forêt défrichée : %s reçoit %d bois." % [proche.nom, bois]
				proche.nouvelles.append("%d bois du défrichage" % bois)   # vu en entrant dans la colonie
			message += surprise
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
## La teinte de la saison (voir appliquer_saison).
var _teinte_saison: CanvasModulate
## Les effets d'image : flou de maquette, halo, couleur, vignettage (menu Vue).
var effets: EffetsEcran
## La vue 2.5D (menu Vue), créée la première fois qu'on l'allume.
var vue_25d: Vue25D


## Menu Vue : la vue 2.5D oui / non (gardé dans les réglages).
func basculer_vue_25d() -> void:
	var oui := not (vue_25d != null and vue_25d.active)
	_regler_vue_25d(oui)
	ThemeJeu.enregistrer_reglage("vue_25d", oui)
	afficher_message("Vue 2.5D : %s." % ("oui" if oui else "non"))


func _regler_vue_25d(oui: bool) -> void:
	if oui and vue_25d == null:
		vue_25d = Vue25D.new()
		vue_25d.jeu = self
		add_child(vue_25d)
	if vue_25d == null:
		return
	if oui:
		vue_25d.activer()
	else:
		vue_25d.desactiver()
	Unite.fanion_contre_la_figurine = oui
	for u in unites + unites_rivales:
		u.queue_redraw()


## Menu Vue : la qualité de la vue 2.5D (haute, moyenne, basse), avec les images par
## seconde du moment pour comparer.
func changer_qualite_25d() -> void:
	if vue_25d == null or not vue_25d.active:
		afficher_message("Qualité 2.5D : allumez d'abord la vue 2.5D (menu Vue).")
		return
	var niveau := vue_25d.qualite_suivante()
	afficher_message("Qualité 2.5D : %s. (%d images par seconde juste avant le changement.)" % [
			niveau, Engine.get_frames_per_second()])


## Où apparaît à l'écran un point de la carte (en pixels de carte), en vue normale comme
## en vue 2.5D. (Le curseur de case de la manette s'en sert.)
func vers_ecran(monde: Vector2) -> Vector2:
	if vue_25d != null and vue_25d.active:
		return vue_25d.vers_ecran(monde)
	return get_viewport().get_canvas_transform() * monde


## Après 1600, le monde se teinte selon la saison : un peu doré en automne, frais au
## printemps. Avant 1600 (un tour par an), pas de teinte.
func appliquer_saison() -> void:
	if _teinte_saison == null:
		return
	var cible := Color.WHITE
	match saison():
		"automne":
			cible = Color(1.0, 0.94, 0.84)
		"printemps":
			cible = Color(0.97, 1.0, 0.95)
	# Le changement se fait en douceur, sur une seconde et demie.
	create_tween().tween_property(_teinte_saison, "color", cible, 1.5)


## Comme dans l'original : un tour par an jusqu'en 1600, puis DEUX tours par an
## (printemps et automne) : la colonisation s'accélère, le temps ralentit.
const TOURS_AVANT_1600 := 108


func annee() -> int:
	if tour <= TOURS_AVANT_1600:
		return 1492 + tour
	return 1600 + (tour - TOURS_AVANT_1600) / 2


## "" avant 1600, puis « printemps » ou « automne ».
func saison() -> String:
	if tour <= TOURS_AVANT_1600:
		return ""
	return "printemps" if (tour - TOURS_AVANT_1600) % 2 == 0 else "automne"


## « 1550 », « printemps 1650 »…
func date_texte() -> String:
	var s := saison()
	return str(annee()) if s == "" else "%s %d" % [s.capitalize(), annee()]


func fin_du_tour() -> void:
	Sons.jouer("tour", -3.0)
	# Les colonies produisent, grandissent, construisent…
	var nouvelles := PackedStringArray()
	# Les nouvelles des colonies (naissances, constructions, élèves formés…) : elles auront
	# aussi leur fenêtre en fin de tour, pour ne pas passer inaperçues. [colonie, texte].
	var nouvelles_colonies: Array = []
	var croix_du_tour := 0
	var cloches_du_tour := 0
	for c in colonies:
		var bilan := c.tour(carte)
		for case_changee in c.cases_a_redessiner:
			redessiner_case(case_changee)
		c.cases_a_redessiner.clear()
		for texte in bilan["evenements"]:
			if "a terminé" in texte or "a fabriqué" in texte:
				Sons.jouer("marteau")
		c.nouvelles = PackedStringArray()
		for texte in bilan["evenements"]:
			nouvelles.append(texte)
			nouvelles_colonies.append([c, texte])
			c.nouvelles.append(texte)
		for i in bilan["naissances"]:
			creer_unite("colon", c.case)
		# Un chariot, un canon ou un navire sort de l'atelier de la colonie.
		if bilan["unite"] != "":
			var neuve := creer_unite(bilan["unite"], c.case)
			neuve.case_depart_europe = carte.depart
		# La douane vend le surplus en Europe.
		var douane := _douane(c)
		if douane != "":
			nouvelles.append(douane)
		croix_du_tour += bilan["croix"]
		cloches_du_tour += bilan["cloches"]
	# L'impôt colonial : une colonie très mécontente peut faire grève, ou perdre un colon.
	for texte in gouvernement.tour():
		nouvelles.append(texte)
		for c in colonies:
			if c.nom in texte:
				nouvelles_colonies.append([c, texte])
				break
	# Les cloches de toutes les colonies convainquent les pères fondateurs.
	# Pendant la guerre, elles appellent aussi une puissance étrangère à l'aide.
	var intervention := independance.ajouter_cloches(cloches_du_tour)
	if intervention != "":
		nouvelles.append(intervention)
		_annoncer("Intervention étrangère", intervention, "Vive la liberté !")
		Sons.jouer("fanfare")
	var arrivee_congres := congres.tour(cloches_du_tour)
	if arrivee_congres != "":
		nouvelles.append(arrivee_congres)
	# Les croix de toutes les colonies attirent des immigrants (voir Europe.ajouter_croix).
	# (Plus d'immigrants une fois l'indépendance proclamée : les ports d'Europe sont fermés.)
	var immigration := europe.ajouter_croix(croix_du_tour, fabriquer_unite) if independance.etat == "" else ""
	if immigration != "":
		nouvelles.append(immigration)
	# Les navires en mer avancent ; ceux qui reviennent d'Europe réapparaissent.
	var traversees := europe.avancer_voyages()
	for navire in traversees["amerique"]:
		remettre_sur_carte(navire)
	# Les navires en route commerciale font leur escale en Europe tout seuls ; les autres
	# ouvrent l'écran du port.
	var arrivee_en_europe := false
	for navire in traversees["europe"]:
		if navire.route.is_empty():
			arrivee_en_europe = true
		else:
			nouvelles.append(routes_commerciales.escale_europe(navire))
	for texte in traversees["messages"]:
		nouvelles.append(texte)
	# (0.28.0) Un trésor vendu en Europe : une fenêtre le dit clairement (avant, une ligne
	# parmi les nouvelles du tour, qu'on ne voyait pas). Le convoi quitte la partie.
	for t in traversees["tresors"]:
		var convoi: Unite = t[4]
		unites.erase(convoi)
		if is_instance_valid(convoi):
			convoi.queue_free()
		_annoncer_tresor_vendu(t[0], t[1], t[2], t[3])
	# Les nations rivales jouent.
	for texte in rivaux.tour():
		nouvelles.append(texte)
	# Les Amérindiens : cadeaux, colère, raids.
	for texte in amerindiens.tour():
		nouvelles.append(texte)
	# Un converti, un cadeau : la colonie qui les reçoit en parle dans ses nouvelles.
	for n in amerindiens.nouvelles_colonies:
		var c: Colonie = n[0]
		nouvelles_colonies.append([c, n[1]])
		c.nouvelles.append(n[1])
		if "converti" in n[1]:
			conseils.montrer("converti")
	# Le roi : renforts, puis (après la déclaration) débarquements et attaques.
	var alertes_guerre: Array[String] = []
	for texte in independance.tour(alertes_guerre):
		nouvelles.append(texte)
	# Nos forts et forteresses tirent sur les navires ennemis qui passent à côté.
	for tir in Combat.tirs_des_forts(self):
		nouvelles.append(tir[1])
		nouvelles_colonies.append(tir)
		(tir[0] as Colonie).nouvelles.append(tir[1])
		Sons.jouer("canon")
	tour += 1
	for u in unites:
		u.nouveau_tour()
		# Les pionniers au travail avancent (et ne bougent pas).
		if u.travail != "":
			var fini := avancer_travail(u)
			if fini != "":
				nouvelles.append(fini)
	# Les chariots et navires en route commerciale : escale et départ.
	for texte in routes_commerciales.tour():
		nouvelles.append(texte)
	# Les sentinelles qui voient un ennemi approcher se réveillent.
	for texte in _reveiller_sentinelles():
		nouvelles.append(texte)
	# Les sentinelles d'une colonie où un navire attend au port montent à bord.
	for c in colonies:
		var montes := embarquer_sentinelles_en(c.case, false)
		if montes != "":
			nouvelles.append(montes)
	# Les unités qui ont un « aller à » poursuivent leur route.
	# (duplicate : un navire qui part pour l'Europe quitte la liste pendant qu'on la parcourt.)
	for u in unites.duplicate():
		if u.explorer:
			explorer_auto(u)
		elif not u.chemin.is_empty() or u.viser != Vector2i(-1, -1):
			avancer_sur_chemin(u)
	selectionner(unite_suivante())
	# La sauvegarde automatique, tous les 5 tours (emplacement « automatique »), une fois
	# le tour entièrement joué : on reprendra exactement ici.
	if tour % Sauvegarde.TOURS_AUTOMATIQUE == 0:
		Sauvegarde.enregistrer(self, Sauvegarde.AUTOMATIQUE)
	appliquer_saison()
	journal.clear()          # un nouveau tour : le journal repart de zéro
	nouvelles.insert(0, "Nous sommes en %d%s." % [annee(), "" if saison() == "" else " (%s)" % saison()])
	afficher_message("   ·   ".join(nouvelles))
	# La fenêtre des nouvelles attend que la carte soit libre : pas par-dessus la salle du
	# Congrès, un combat ou une autre annonce (voir _process).
	if not nouvelles_colonies.is_empty() and ThemeJeu.reglage("nouvelles_carte", true):
		_nouvelles_en_attente = nouvelles_colonies
	annoncer_rencontres()
	annoncer_diplomatie()
	# Les conseils liés à la marche de la partie.
	for n in nouvelles:
		if "plein :" in n:
			conseils.montrer("entrepot")
		elif "amine" in n:
			conseils.montrer("famine")
		elif "rejoint le Congrès" in n:
			conseils.montrer("pere")
		elif "a terminé : École" in n:
			conseils.montrer("ecole")
	for c in colonies:
		if c.bonus_liberte() < 0:
			conseils.montrer("tories")
			break
	if not colonies.is_empty() and tour >= 6:
		conseils.montrer("impot")
	if colonies.size() >= 2:
		conseils.montrer("deux_colonies")
	if tour >= 8 and colonies.size() == 1 and colonies[0].habitants.size() >= 4:
		conseils.montrer("grandir")
	if not amerindiens.alertes.is_empty():
		conseils.montrer("raid")
	if not alertes_guerre.is_empty():
		conseils.montrer("guerre")
	if unites.size() >= 10:
		conseils.montrer("registre")
	for c in colonies:
		if c.soutien() >= 50:
			conseils.montrer("independance")
			break
	# Les raids méritent une fenêtre : on pourrait ne pas voir la ligne de message.
	if not amerindiens.alertes.is_empty():
		Sons.jouer("tambour")
		_annoncer("Raid !", "\n\n".join(amerindiens.alertes), "Aux armes !")
		amerindiens.alertes.clear()
	if not alertes_guerre.is_empty():
		Sons.jouer("tambour")
		_annoncer("Guerre d'indépendance", "\n\n".join(alertes_guerre), "Aux armes !")
	if not amerindiens.exigence.is_empty():
		_demander_exigence()
	_verifier_fin_de_guerre()
	_verifier_annee_butoir()
	if arrivee_congres != "":
		# Le nouveau père fondateur entre dans la salle du Congrès. Le choix du candidat
		# suivant viendra quand on refermera la salle (voir _sur_congres_ferme).
		ecran_congres.ouvrir_salle(congres.membres.back())
	# Pas encore de candidat, et nous avons au moins une colonie : le Congrès en cherche un
	# (dès que la carte est libre : pas par-dessus une exigence ou une autre question).
	elif congres.candidat == "" and not colonies.is_empty() and not congres.candidats_possibles().is_empty():
		sur_la_carte(func() -> void:
			if congres.candidat == "":
				ouvrir_congres())
	# Un navire vient d'arriver à La Rochelle : on ouvre directement l'écran du port.
	if arrivee_en_europe:
		Sons.jouer("port")
		ouvrir_europe()


## Fenêtre de première rencontre avec une nation rivale.
func annoncer_rencontres() -> void:
	if not rivaux.rencontres_a_annoncer.is_empty() or not amerindiens.contacts_a_annoncer.is_empty():
		Sons.jouer("tambour", -4.0)
	if not rivaux.rencontres_a_annoncer.is_empty():
		conseils.montrer("rivaux")
	while not rivaux.rencontres_a_annoncer.is_empty():
		var nation: String = rivaux.rencontres_a_annoncer.pop_front()
		var noms := PackedStringArray()
		for c in rivaux.colonies_de(nation):
			if brouillard.est_explore(c.case):
				noms.append(c.nom)
		var texte := "Vos hommes rencontrent des colons %s. Pour l'instant, nos deux couronnes sont en paix." \
				% String(Regles.nation(nation)["peuple"]).to_lower()
		if not noms.is_empty():
			texte += "\nLeurs colonies connues : %s." % ", ".join(noms)
		texte += "\n\nLa touche D ouvre le rapport diplomatique."
		_annoncer("Les %s" % Regles.nation(nation)["peuple"], texte, "Saluer")
	# Premier contact avec une tribu amérindienne.
	while not amerindiens.contacts_a_annoncer.is_empty():
		var tribu: String = amerindiens.contacts_a_annoncer.pop_front()
		var nom: String = Regles.TRIBUS[tribu]["nom"]
		var n := amerindiens.nombre_de_villages(tribu)
		var genre: String = Village.GENRES[Regles.TRIBUS[tribu]["genre"]]["nom"]
		_annoncer("Premier contact : les %s" % nom,
				("Vos hommes rencontrent les %s. Leurs chefs, curieux de ces étrangers venus de la mer, " +
				"acceptent de fumer le calumet de la paix.\n\nLes %s vivent dans %d %s%s.\n\n" +
				"Entrez dans un village avec un éclaireur pour parler au chef, avec un colon libre pour " +
				"apprendre leur savoir.\nLa touche I ouvre le rapport des affaires indiennes.")
				% [nom, nom, n, genre, "s" if n > 1 else ""], "Paix et amitié")


## Touche D : le rapport diplomatique, avec un bouton par nation rencontrée
## (déclarer la guerre, ou proposer la paix).
func ouvrir_diplomatie() -> void:
	if _pas_encore("soldat", "la diplomatie"):
		return
	var fenetre := AcceptDialog.new()
	fenetre.title = "Rapport diplomatique"
	fenetre.dialog_text = rivaux.rapport()
	fenetre.ok_button_text = "Fermer"
	for nation in Regles.nations_rivales():
		var e: Dictionary = rivaux.etat[nation]
		if not e["rencontre"] or e["elimine"]:
			continue
		# add_button(texte, à droite ?, action) : le clic émet le signal custom_action(action).
		if e["posture"] == "guerre":
			fenetre.add_button("Proposer la paix aux %s" % rivaux.nom_peuple(nation), false, "paix:" + nation)
		else:
			fenetre.add_button("Déclarer la guerre aux %s" % rivaux.nom_peuple(nation), false, "guerre:" + nation)
	# La grande décision : proclamer l'indépendance.
	if independance.etat == "":
		fenetre.dialog_text += "\n\nSoutien à l'indépendance : %d %% (il en faut %d %%).\nArmée royale : %s." % [
				independance.soutien_global(), Independance.SOUTIEN_REQUIS, independance.texte_armee()]
		fenetre.add_button("Proclamer l'indépendance", false, "independance:")
	elif independance.en_guerre():
		fenetre.dialog_text += "\n\nGUERRE D'INDÉPENDANCE. Armée royale encore en Europe : %s.\n%s" % [
				independance.texte_armee(), independance.texte_intervention()]
	fenetre.custom_action.connect(_sur_action_diplomatie.bind(fenetre))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


func _sur_action_diplomatie(action: StringName, fenetre: AcceptDialog) -> void:
	fenetre.queue_free()
	var morceaux := String(action).split(":")
	if morceaux[0] == "independance":
		_proposer_independance()
		return
	var nation := morceaux[1]
	if morceaux[0] == "guerre":
		rivaux.declarer_guerre(nation)
		afficher_message("Vous déclarez la guerre aux %s !" % rivaux.nom_peuple(nation))
	elif randf() < Combat.chance_de_paix(self, nation):
		rivaux.faire_la_paix(nation)
		_annoncer("Paix", "Les %s acceptent la paix." % rivaux.nom_peuple(nation), "Bien")
	else:
		rivaux.etat[nation]["tours_guerre"] = maxi(0, rivaux.etat[nation]["tours_guerre"] - 3)
		_annoncer("Refus", "Les %s rejettent votre proposition." % rivaux.nom_peuple(nation), "Tant pis")


## Des ruines sur la case de l'unité ? Elle les fouille, et on raconte la découverte.
func _fouiller(u: Unite) -> void:
	var recit := rumeurs.explorer(u)
	if recit != "":
		conseils.montrer("ruine")
		Sons.jouer("or" if "or !" in recit else "decouverte")
		# Les grandes découvertes ont leur scène (quand l'unité est arrivée sur les ruines).
		if "cité oubliée" in recit:
			u.quand_arrive(func() -> void: SceneAnimee.jouer(self, "Une cité oubliée !",
					"Ses ruines cachaient un trésor d'or. Ramenez le convoi au bord de la mer."))
		elif "Fontaine de Jouvence" in recit:
			u.quand_arrive(func() -> void: SceneAnimee.jouer(self, "La Fontaine de Jouvence !",
					"La nouvelle se répand en Europe : des immigrants vont partir vous rejoindre.",
					Color(0.5, 0.8, 1.0)))
		afficher_message(recit)
		if jouvence_a_choisir > 0:
			u.quand_arrive(func() -> void: sur_la_carte(choisir_jouvence))   # le choix remplace le récit
		else:
			_annoncer("Rumeurs de trésors", recit, "Bien")
		mettre_a_jour_infos()


## Immigrants offerts par la Fontaine de Jouvence, encore à choisir.
var jouvence_a_choisir := 0


## La Fontaine de Jouvence : une fenêtre propose les trois candidats d'Europe ; le joueur
## en choisit un, qui part gratuitement, et un nouveau candidat le remplace. La fenêtre
## revient jusqu'à ce que tous les immigrants soient choisis (8 à 4 selon le niveau).
func choisir_jouvence() -> void:
	if jouvence_a_choisir <= 0:
		return
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Fontaine de Jouvence"
	fenetre.dialog_text = "La nouvelle se répand en Europe ! Choisissez qui part pour %s\n(encore %d immigrant%s à choisir)." % [
			Europe.port(), jouvence_a_choisir, "s" if jouvence_a_choisir > 1 else ""]
	fenetre.get_ok_button().hide()          # pas de bouton « OK » : on choisit un candidat
	fenetre.get_cancel_button().hide()      # ni « Annuler » : le choix est obligatoire
	for i in europe.candidats.size():
		var r := Europe.recrue(europe.candidats[i])
		fenetre.add_button(Unite.nom_de(r[0], r[1]), false, str(i))
	fenetre.custom_action.connect(func(action: StringName) -> void:
		var u := europe.accueillir(int(action), fabriquer_unite)
		jouvence_a_choisir -= 1
		afficher_message("%s attend sur les quais de %s." % [u.nom(), Europe.port()])
		# (On la cache d'abord, et la suivante s'ouvre à l'image d'après : sinon Godot
		# refuse deux fenêtres « exclusives » à la fois.)
		fenetre.hide()
		fenetre.queue_free()
		choisir_jouvence.call_deferred())
	# Fermer la fenêtre (croix, Échap) : elle revient, le choix reste à faire.
	fenetre.canceled.connect(func() -> void:
		fenetre.queue_free()
		choisir_jouvence.call_deferred())
	add_child(fenetre)
	fenetre.popup_centered()


## Touche K : le Congrès continental. S'il n'a pas de candidat, on en propose un par domaine.
func ouvrir_congres() -> void:
	var texte := congres.rapport()
	var actions := []
	if congres.candidat == "":
		texte += "\n\nLe Congrès cherche un nouveau père fondateur. Les cloches de vos colonies\n" \
				+ "le convaincront de rejoindre la cause. Choisissez :\n"
		for cle in congres.candidats_possibles():
			var p: Dictionary = Congres.PERES[cle]
			texte += "\n· %s (%s) : %s" % [p["nom"], String(p["domaine"]).to_lower(), p["effet"]]
			actions.append([p["nom"], _choisir_pere.bind(cle)])
	_choisir("Congrès continental", texte, actions)


## La salle ou les activités du Congrès se ferment : s'il faut un nouveau candidat, on
## propose le choix dès que la carte est libre (pas par-dessus une autre question : Godot
## refuse deux fenêtres « exclusives » à la fois).
func _sur_congres_ferme() -> void:
	_sur_ecran_ferme()
	if congres.candidat == "" and not colonies.is_empty() and not congres.candidats_possibles().is_empty():
		sur_la_carte(func() -> void:
			if congres.candidat == "":
				ouvrir_congres())


## Touche K : les activités du Congrès (cloches, sentiment, armée du roi, pères fondateurs).
func ouvrir_activites_congres() -> void:
	if _pas_encore("cloches", "le Congrès"):
		return
	ecran_congres.ouvrir_activites()
	conseils.montrer("congres", ecran_congres)


func _choisir_pere(cle: String) -> void:
	congres.candidat = cle
	afficher_message("Le Congrès tente de convaincre %s (%d cloches)." % [Congres.PERES[cle]["nom"], congres.cout()])
	mettre_a_jour_infos()


## La dernière colonie d'une nation qui se retire : on peut l'acheter (elle devient
## nôtre, avec ses habitants et ses bâtiments) ; sinon elle est abandonnée.
func _proposer_achat_colonie(c: Colonie) -> void:
	var prix := 500 + 400 * c.population()
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Une colonie à vendre"
	fenetre.dialog_text = ("Les %s quittent le Nouveau Monde. Leur couronne nous propose leur dernière colonie,\n" +
			"%s (%d habitant%s), pour %d pièces d'or.\n\nSi nous refusons, elle sera abandonnée.") % [
			rivaux.nom_peuple(c.proprietaire), c.nom, c.population(), "s" if c.population() > 1 else "", prix]
	fenetre.ok_button_text = "Acheter (%d or)" % prix if europe.tresor >= prix else "Pas assez d'or"
	fenetre.get_ok_button().disabled = europe.tresor < prix
	fenetre.cancel_button_text = "Refuser"
	fenetre.confirmed.connect(func() -> void:
		europe.tresor -= prix
		capturer_colonie(c, "", null)
		Sons.jouer("fanfare")
		afficher_message("%s est désormais une de nos colonies." % c.nom)
		mettre_a_jour_infos())
	fenetre.canceled.connect(func() -> void:
		retirer_colonie_rivale(c)
		afficher_message("%s est abandonnée par ses habitants." % c.nom))
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## Les MERCENAIRES : quand une guerre éclate, une compagnie de soldats aguerris propose
## parfois ses services (une chance sur deux). Ils débarquent aussitôt dans notre colonie
## côtière la plus peuplée. Le prix dépend de la difficulté.
const MERCENAIRES := {"soldat": 2, "dragon": 1, "artillerie": 1}


func _proposer_mercenaires(nation: String) -> void:
	if randf() >= 0.5:
		return
	var accueil: Colonie = null
	for c in colonies:
		if c.est_cotiere(carte) and (accueil == null or c.population() > accueil.population()):
			accueil = c
	var prix := int(2000 * Regles.reglage("armee"))
	if accueil == null or europe.tresor < prix:
		return
	var fenetre := ConfirmationDialog.new()
	fenetre.title = "Des mercenaires"
	fenetre.dialog_text = ("Apprenant la guerre contre les %s, une compagnie de mercenaires offre ses services :\n" +
			"2 soldats vétérans, 1 dragon vétéran et 1 canon, pour %d pièces d'or.\n\n" +
			"Ils débarqueraient aussitôt à %s.") % [rivaux.nom_peuple(nation), prix, accueil.nom]
	fenetre.ok_button_text = "Engager (%d or)" % prix
	fenetre.cancel_button_text = "Refuser"
	fenetre.confirmed.connect(func() -> void:
		if europe.tresor < prix or not accueil in colonies:
			return
		europe.tresor -= prix
		for type in MERCENAIRES:
			for i in MERCENAIRES[type]:
				creer_unite(type, accueil.case, "veteran" if type != "artillerie" else "")
		Sons.jouer("tambour")
		afficher_message("Les mercenaires débarquent à %s." % accueil.nom)
		mettre_a_jour_infos())
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


## « Proclamer l'indépendance » : refus s'il n'y a pas assez de soutien, sinon on
## demande confirmation (c'est la décision la plus grave de la partie).
func _proposer_independance() -> void:
	var refus := independance.raison_refus()
	if refus != "":
		_annoncer("Trop tôt", refus, "Bien")
		return
	_choisir("Proclamer l'indépendance ?",
			"Le commerce avec l'Europe cessera, vos navires là-bas seront confisqués,\n" +
			"et l'armée du roi débarquera (%s).\nIl faudra la vaincre entièrement pour gagner.\n\n" % independance.texte_armee() +
			"Conseil : fortifiez d'abord vos soldats vétérans dans vos colonies (touche F) :\n" +
			"ils rejoindront l'armée continentale.",
			[["Proclamer l'indépendance !", _proclamer_independance]])


func _proclamer_independance() -> void:
	var texte := independance.declarer()
	Sons.jouer("fanfare")
	SceneAnimee.jouer(self, "Déclaration d'indépendance", "%d — Les colonies se proclament libres et indépendantes." % annee(),
			Color(0.95, 0.35, 0.3))
	_musique_du_moment()
	if ecran_europe.visible:
		ecran_europe.fermer()
	_annoncer("Déclaration d'indépendance", texte, "Aux armes !")
	for u in unites:
		u.queue_redraw()
	mettre_a_jour_infos()


## L'ANNÉE BUTOIR, comme dans l'original : en 1850, la partie se termine. Si l'indépendance
## n'est pas gagnée, le roi a tout le temps de reprendre la main… (on peut continuer à
## jouer, mais le score est figé).
const ANNEE_FIN := 1850
var _score_final := -1


## Le SCORE, détaillé : [[raison, points], …] puis le total.
func score() -> Array:
	var lignes := []
	var habitants := 0
	var experts := 0
	for c in colonies:
		for h in c.habitants:
			habitants += 1
			if not h.specialite in ["", "serviteur", "criminel", "converti"]:
				experts += 1
	lignes.append(["Colons (1 point chacun)", habitants])
	lignes.append(["Spécialistes (1 point de plus chacun)", experts])
	var soutien := independance.soutien_global()
	lignes.append(["Esprit de liberté (%d %%)" % soutien, soutien / 2])
	lignes.append(["Pères fondateurs au Congrès (5 chacun)", congres.membres.size() * 5])
	lignes.append(["Trésor (1 point pour 1 000 or)", europe.tresor / 1000])
	if independance.etat == "gagnee":
		lignes.append(["Indépendance gagnée !", 100])
		var avance := maxi(0, ANNEE_FIN - annee())
		if avance > 0 and _score_final < 0:
			lignes.append(["… et %d ans avant %d (2 par année)" % [avance, ANNEE_FIN], avance * 2])
	var total := 0
	for l in lignes:
		total += l[1]
	return [lignes, total]


## Touche J : le bilan de la partie (le score, ligne par ligne).
func ouvrir_bilan() -> void:
	var resultat := score()
	var texte := PackedStringArray()
	for l in resultat[0]:
		texte.append("%s : %d" % [l[0], l[1]])
	texte.append("")
	texte.append("TOTAL : %d points" % (resultat[1] if _score_final < 0 else _score_final))
	texte.append("")
	if _score_final >= 0:
		texte.append("La partie est terminée (score final, figé en %d)." % ANNEE_FIN)
	else:
		texte.append("Nous sommes en %d : il reste %d ans avant %d." % [annee(), ANNEE_FIN - annee(), ANNEE_FIN])
	_annoncer("Bilan de %s" % Regles.NATIONS[Regles.joueur]["nom"], "\n".join(texte), "Fermer")


func _verifier_annee_butoir() -> void:
	if _score_final >= 0 or annee() < ANNEE_FIN:
		return
	_score_final = score()[1]
	var rang := Pantheon.inscrire(_score_final, ANNEE_FIN,
			"nation libre" if independance.etat == "gagnee" else "rappelé par le roi")
	Sons.jouer("fanfare" if independance.etat == "gagnee" else "defaite")
	var texte := ""
	if independance.etat == "gagnee":
		texte = "En %d, votre nation libre prospère. Les historiens se souviendront de vous !" % ANNEE_FIN
	else:
		texte = ("En %d, les colonies n'ont toujours pas conquis leur indépendance. Le roi vous rappelle\n" +
				"en Europe : votre carrière de gouverneur s'achève ici.") % ANNEE_FIN
	_annoncer("Fin de la partie", "%s\n\nScore final : %d points (touche J pour le détail).%s\n\nVous pouvez continuer à jouer pour le plaisir." % [
			texte, _score_final, "\nVous entrez au Panthéon, à la place n° %d !" % rang if rang > 0 else ""], "Fermer")


## Victoire ou défaite dans la guerre d'indépendance : une fenêtre, une seule fois.
var _fin_annoncee := false


func _verifier_fin_de_guerre() -> void:
	if _fin_annoncee:
		return
	if independance.etat == "gagnee":
		_fin_annoncee = true
		Sons.jouer("fanfare")
		_musique_du_moment()
		SceneAnimee.jouer(self, "Vive l'indépendance !", "%d — L'armée du roi capitule. Une nation libre est née." % annee())
		var habitants := 0
		for c in colonies:
			habitants += c.population()
		_annoncer("Vive l'indépendance !",
				("%d : la dernière armée du roi capitule. Les colonies du Nouveau Monde sont désormais\n" +
				"une nation libre et souveraine !\n\nColonies : %d   ·   Habitants : %d   ·   Trésor : %d or\n\n" +
				"Vous pouvez continuer à jouer.") % [annee(), colonies.size(), habitants, europe.tresor], "Victoire !")
	elif independance.etat == "perdue":
		_fin_annoncee = true
		Sons.jouer("defaite")
		_annoncer("La révolution est écrasée",
				"Les troupes royales ont repris toutes vos colonies.\nLes chefs de la rébellion sont jugés pour trahison.\n" +
				"Le rêve d'indépendance s'éteint… pour cette fois.\n\nF2 : nouvelle partie.", "Hélas")


## Après le tour des rivaux : déclarations de guerre et propositions de paix.
func annoncer_diplomatie() -> void:
	# Une nation s'est retirée : sa dernière colonie est à vendre.
	while not rivaux.colonies_a_vendre.is_empty():
		_proposer_achat_colonie(rivaux.colonies_a_vendre.pop_front())
	# Les guerres du roi : on n'a pas le choix… mais des mercenaires proposent parfois
	# leurs services.
	while not rivaux.guerres_du_roi.is_empty():
		var nation: String = rivaux.guerres_du_roi.pop_front()
		_annoncer("Le roi déclare la guerre", ("Sa Majesté a déclaré la guerre aux %s en Europe.\n" +
				"Nos colonies sont désormais en guerre avec les leurs : fortifiez-vous !\n" +
				"(La paix viendra quand les deux couronnes le voudront.)") % rivaux.nom_peuple(nation), "Aux armes !")
		_proposer_mercenaires(nation)
	while not rivaux.guerres_a_annoncer.is_empty():
		var nation: String = rivaux.guerres_a_annoncer.pop_front()
		_annoncer("Guerre !", "Les %s vous déclarent la guerre !\nFortifiez vos colonies (touche F) et armez vos colons."
				% rivaux.nom_peuple(nation), "Aux armes !")
	while not rivaux.paix_proposees.is_empty():
		var nation: String = rivaux.paix_proposees.pop_front()
		if rivaux.etat[nation]["posture"] != "guerre":
			continue
		var fenetre := ConfirmationDialog.new()
		fenetre.title = "Proposition de paix"
		fenetre.dialog_text = "Les %s proposent de signer la paix." % rivaux.nom_peuple(nation)
		fenetre.ok_button_text = "Accepter"
		fenetre.cancel_button_text = "Refuser"
		fenetre.confirmed.connect(rivaux.faire_la_paix.bind(nation))
		fenetre.confirmed.connect(fenetre.queue_free)
		fenetre.canceled.connect(fenetre.queue_free)
		add_child(fenetre)
		fenetre.popup_centered()
	# Les exigences de tribut : payer apaise la nation, refuser l'irrite.
	while not rivaux.exigences.is_empty():
		var exigence: Dictionary = rivaux.exigences.pop_front()
		var nation: String = exigence["nation"]
		var somme: int = exigence["or"]
		if rivaux.etat[nation]["posture"] != "paix" or europe.tresor < somme:
			continue
		var fenetre := ConfirmationDialog.new()
		fenetre.title = "Exigence des %s" % rivaux.nom_peuple(nation)
		fenetre.dialog_text = ("Les %s se plaignent de vos colonies trop proches des leurs.\n"
				+ "Ils exigent %d pièces d'or en dédommagement.\n"
				+ "Payer calmera la tension ; refuser risque de mener à la guerre.") % [rivaux.nom_peuple(nation), somme]
		fenetre.ok_button_text = "Payer %d" % somme
		fenetre.cancel_button_text = "Refuser"
		fenetre.confirmed.connect(_repondre_exigence.bind(nation, somme, true))
		fenetre.canceled.connect(_repondre_exigence.bind(nation, somme, false))
		fenetre.confirmed.connect(fenetre.queue_free)
		fenetre.canceled.connect(fenetre.queue_free)
		add_child(fenetre)
		fenetre.popup_centered()


## La réponse du joueur à une exigence de tribut.
func _repondre_exigence(nation: String, somme: int, payer: bool) -> void:
	var e: Dictionary = rivaux.etat[nation]
	if payer:
		europe.tresor -= somme
		e["or"] = e.get("or", 0) + somme      # l'or passe dans leurs coffres
		e["tension"] = maxf(0.0, e["tension"] - 20.0)
		Sons.jouer("or")
	else:
		e["tension"] = minf(100.0, e["tension"] + 15.0)
	panneau.actualiser()


# ------------------------------------------------------------------ entrées

## Clavier et souris. _unhandled_input ne reçoit que ce que l'interface n'a pas utilisé.
func _unhandled_input(event: InputEvent) -> void:
	# Pendant que l'écran de colonie est ouvert, la carte ne réagit pas.
	if (ecran_colonie and ecran_colonie.visible) or (ecran_europe and ecran_europe.visible) \
			or (ecran_congres and ecran_congres.visible):
		return
	# --- la souris bouge : le panneau décrit la case survolée
	if event is InputEventMouseMotion and panneau:
		panneau.survoler(case_sous_souris())
		_survoler_village(case_sous_souris())
	elif event is InputEventMouseButton and _bulle_village:
		_bulle_village.hide()             # un clic : la bulle laisse la place
	# --- clavier (event.echo = touche maintenue enfoncée : on l'ignore)
	if event is InputEventKey and event.pressed and not event.echo and viser_destination \
			and event.keycode == KEY_ESCAPE:
		viser_destination = false
		trajet.effacer()
		afficher_message("Aller à : annulé.")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if DIRECTIONS_TOUCHES.has(event.keycode):
			deplacer_unite_active(DIRECTIONS_TOUCHES[event.keycode])
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			demander_fin_du_tour()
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
		elif event.keycode == KEY_D and event.shift_pressed:
			disperser()
		elif event.keycode == KEY_D:
			ouvrir_diplomatie()
		elif event.keycode == KEY_F2:
			_choisir("Retour au titre", "Abandonner cette partie et revenir à l'écran de titre ?\n(Pensez à sauvegarder avec F5.)",
					[["Écran de titre", _nouvelle_partie_aleatoire]])
		elif event.keycode == KEY_I:
			_annoncer("Affaires indiennes", amerindiens.rapport(), "Fermer")
		elif event.keycode == KEY_H:
			afficher_aide()
		elif event.keycode == KEY_K:
			ouvrir_activites_congres()
		elif event.keycode == KEY_M:
			afficher_message("Musique : %s." % ("oui" if sons.basculer_musique() else "non"))
		elif event.keycode == KEY_N:
			afficher_message("Bruitages : %s." % ("oui" if sons.basculer_bruitages() else "non"))
		elif event.keycode == KEY_F11:
			ThemeJeu.basculer_plein_ecran()
		elif event.keycode == KEY_F12:
			# Le menu de test (seulement quand on lance le jeu depuis Godot) : voir triche.gd.
			Triche.ouvrir(self)
		elif event.keycode == KEY_F5:
			enregistrer_partie()
		elif event.keycode == KEY_F9:
			choisir_partie_a_charger()
		elif event.keycode == KEY_F and unite_active and not unite_active.est_a_bord():
			# F : l'unité se fortifie (meilleure défense) et n'est plus proposée à chaque tour.
			# Un navire ne se fortifie qu'à quai, dans une de nos colonies.
			if unite_active.est_navire() and colonie_en(unite_active.case) == null:
				afficher_message("Un navire ne peut se fortifier qu'au port d'une de nos colonies (en mer : S, sentinelle).")
				get_viewport().set_input_as_handled()
				return
			unite_active.fortifie = true
			unite_active.sentinelle = false
			unite_active.mouvements_restants = 0
			unite_active.queue_redraw()
			afficher_message("%s se fortifie." % unite_active.nom())
			selectionner(unite_suivante())
		elif event.keycode == KEY_J:
			ouvrir_bilan()
		elif event.keycode == KEY_O:
			FenetreBudget.ouvrir(self)
		elif event.keycode == KEY_U:
			ouvrir_registre()
		elif event.keycode == KEY_W:
			attendre()
		elif event.keycode == KEY_Z:
			camera.changer_zoom(+1, get_viewport_rect().size / 2.0)
		elif event.keycode == KEY_X:
			camera.changer_zoom(-1, get_viewport_rect().size / 2.0)
		elif event.keycode == KEY_T and unite_active and not unite_active.est_a_bord():
			# T : route commerciale (chariots et navires).
			routes_commerciales.ouvrir(unite_active)
		elif event.keycode == KEY_S and unite_active and not unite_active.est_a_bord():
			# S : sentinelle. L'unité attend sans être proposée à chaque tour, et se
			# réveille quand un ennemi s'approche.
			unite_active.sentinelle = true
			unite_active.fortifie = false
			unite_active.mouvements_restants = 0
			unite_active.queue_redraw()
			afficher_message("%s monte la garde (sentinelle)." % unite_active.nom())
			embarquer_sentinelles_en(unite_active.case)
			selectionner(unite_suivante())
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
		if event.pressed and viser_destination:
			_viser(case)
		elif event.pressed and Manette.mode_manette:
			# À la manette, A ne fait jamais GLISSER une unité : le pouce gauche reste sur
			# le stick, et le moindre mouvement l'envoyait ailleurs. Avec le curseur de case
			# (0.17.1), A ENVOIE l'unité active sur la case visée (le trajet est affiché) ;
			# A sur une colonie l'ouvre, A sur une autre de nos unités la sélectionne.
			if colonie_en(case) == null and _unite_a_saisir(case) != null \
					and not (unite_active and case == unite_active.case):
				selectionner(_unite_a_saisir(case))
			elif _a_envoie_l_unite(case):
				_viser(case)
			else:
				clic_sur_case(case)
		elif event.pressed:
			if unite_active and case == unite_active.case and not unite_active.est_a_bord():
				_glisse_depuis = case          # on commence peut-être un glisser
			elif colonie_en(case) == null and _unite_a_saisir(case) != null:
				# Une de nos unités (pas l'active) : on la sélectionne ET on peut la faire
				# glisser dans le même geste.
				selectionner(_unite_a_saisir(case))
				_glisse_depuis = case
			else:
				clic_sur_case(case)
		elif _glisse_depuis != Vector2i(-1, -1):
			var depart := _glisse_depuis
			_glisse_depuis = Vector2i(-1, -1)
			trajet.effacer()
			if case != depart and unite_active.est_navire() \
					and carte.dans_la_carte(case.x, case.y) and carte.terrain_en(case.x, case.y) == "haute_mer":
				_proposer_haute_mer(unite_active, case)      # rester là, ou filer vers l'Europe ?
			elif case != depart:
				donner_destination(unite_active, case)
			else:
				clic_sur_case(case)
	# --- souris, bouton droit : appuyer-glisser fait défiler la carte (camera_carte.gd) ;
	# un simple clic (la souris n'a presque pas bougé) ouvre le menu des ordres.
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_clic_droit_depuis = event.position
		elif event.position.distance_to(_clic_droit_depuis) < 6.0:
			ouvrir_menu_ordres(case_sous_souris())
	elif event is InputEventMouseMotion and viser_destination and unite_active:
		var case := case_sous_souris()
		if case != trajet.cible:
			trajet.cible = case
			var prevu: Array[Vector2i] = []
			if case != unite_active.case:
				prevu = _trajet_prevu(unite_active, case)
			trajet.cases = prevu
	elif event is InputEventMouseMotion and Manette.mode_manette:
		# Le curseur de case de la manette : le trajet de l'unité active jusqu'à la case
		# visée s'affiche (A l'y enverra), comme pendant un glisser à la souris.
		# (En curseur libre, L3, rien ne s'affiche : A y reste un simple clic.)
		_montrer_trajet_manette(case_sous_souris())
	elif event is InputEventMouseMotion and _glisse_depuis != Vector2i(-1, -1):
		# Pendant le glisser : on affiche le trajet jusqu'à la case survolée.
		var case := case_sous_souris()
		if case != trajet.cible:
			trajet.cible = case
			if case == _glisse_depuis:
				trajet.cases.clear()
				trajet.queue_redraw()
			else:
				trajet.cases = _trajet_prevu(unite_active, case)


## À la manette, avec le curseur de case : A sur cette case y envoie-t-il l'unité active ?
## Oui, sauf sur une colonie (A l'ouvre), sur l'unité active elle-même, ou si l'unité
## active est à bord d'un navire (A fait alors un clic normal).
func _a_envoie_l_unite(case: Vector2i) -> bool:
	return Manette.mode_case and unite_active != null and unite_active in unites \
			and not unite_active.est_a_bord() and case != unite_active.case \
			and carte.dans_la_carte(case.x, case.y) and colonie_en(case) == null \
			and _unite_a_saisir(case) == null


## Le trajet affiché sous le curseur de case de la manette (effacé là où A n'envoie pas).
## (Recalculé à chaque pas du curseur : l'unité a pu bouger entre-temps, à la croix.)
func _montrer_trajet_manette(case: Vector2i) -> void:
	if not _a_envoie_l_unite(case):
		if trajet.cible != Vector2i(-1, -1) or not trajet.cases.is_empty():
			trajet.effacer()
		return
	trajet.cible = case
	trajet.cases = _trajet_prevu(unite_active, case)


## Une de nos unités sur la case, qu'on peut saisir pour la faire glisser (ou null).
func _unite_a_saisir(case: Vector2i) -> Unite:
	for u in unites_en(case):
		if not u.est_a_bord():
			return u
	return null


## Le trajet affiché pendant un glisser. Vers une CIBLE (village, ennemi…), le calcul de
## trajet normal l'évite : on montre alors le chemin jusqu'à côté, puis la cible.
func _trajet_prevu(u: Unite, case: Vector2i) -> Array[Vector2i]:
	if not _est_cible(case):
		return calculer_chemin(u, case)
	var ecart := case - u.case
	if maxi(absi(ecart.x), absi(ecart.y)) == 1:
		var direct: Array[Vector2i] = [case]
		return direct
	var meilleur: Array[Vector2i] = []
	for d in Colonie.VOISINES:
		var v: Vector2i = case + d
		if not carte.dans_la_carte(v.x, v.y) or _est_cible(v):
			continue
		var t := calculer_chemin(u, v)
		if not t.is_empty() and (meilleur.is_empty() or t.size() < meilleur.size()):
			meilleur = t
	if not meilleur.is_empty():
		meilleur.append(case)
	return meilleur


## La case de la carte sous le pointeur de la souris.
# ------------------------------------------------------------------ bulle des villages

## Une nouveauté par rapport à l'original : la souris immobile sur un village d'une tribu
## rencontrée fait apparaître une bulle — relations, enseignement, commerce, et ce qu'on
## peut y faire. (La carte n'est pas faite de « Control » : pas d'infobulle Godot toute
## prête, on dessine la nôtre.)
var _bulle_village: PanelContainer
var _bulle_texte: Label
## La case survolée en ce moment (la bulle n'apparaît qu'après un court arrêt dessus).
var _case_survolee := Vector2i(-1, -1)
const ATTENTE_BULLE := 0.45      # secondes


func _survoler_village(case: Vector2i) -> void:
	if case == _case_survolee:
		if _bulle_village and _bulle_village.visible:
			_placer_bulle()
		return
	_case_survolee = case
	if _bulle_village:
		_bulle_village.hide()
	var v := amerindiens.village_en(case)
	if v == null or not v.tribu in amerindiens.rencontrees or not brouillard.est_explore(case):
		return
	# La souris doit rester un instant sur le village (comme une infobulle ordinaire).
	get_tree().create_timer(ATTENTE_BULLE).timeout.connect(func() -> void:
		if _case_survolee == case and carte_libre() and is_instance_valid(v):
			_montrer_bulle(v))


func _montrer_bulle(v: Village) -> void:
	if _bulle_village == null:
		_bulle_village = PanelContainer.new()
		_bulle_village.add_theme_stylebox_override("panel", ThemeJeu.style_cadre(10))
		_bulle_village.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bulle_texte = Label.new()
		_bulle_texte.add_theme_color_override("font_color", ThemeJeu.ENCRE)
		_bulle_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bulle_village.add_child(_bulle_texte)
		couche_interface.add_child(_bulle_village)
	_bulle_texte.text = v.infobulle(amerindiens.prix_produit(v))
	_bulle_village.reset_size()
	_bulle_village.show()
	_placer_bulle()


## À côté de la souris, sans sortir de l'écran ni passer sous le panneau de droite.
func _placer_bulle() -> void:
	var ecran := get_viewport().get_visible_rect().size
	var souris := get_viewport().get_mouse_position()
	var taille := _bulle_village.get_combined_minimum_size()
	var p := souris + Vector2(24, 24)
	var droite := ecran.x - PanneauLateral.LARGEUR - 8
	if p.x + taille.x > droite:
		p.x = souris.x - taille.x - 16
	if p.y + taille.y > ecran.y - 8:
		p.y = ecran.y - 8 - taille.y
	_bulle_village.position = Vector2(maxf(8, p.x), maxf(8, p.y))


func case_sous_souris() -> Vector2i:
	if vue_25d != null and vue_25d.active:
		return vue_25d.case_sous(get_viewport().get_mouse_position())
	# get_global_mouse_position : position de la souris en coordonnées de carte (zoom compris).
	return Vector2i((get_global_mouse_position() / RenduCarte.TAILLE).floor())


## Où le bouton droit a été enfoncé (pour distinguer un clic d'un glisser).
var _clic_droit_depuis := Vector2(-999, -999)


## Le MENU DES ORDRES (clic droit sur une case) : pour chacune de nos unités de la case,
## y compris dans une colonie et les navires au port, on peut l'activer, la fortifier, la
## mettre en sentinelle, annuler ses ordres, gérer sa route commerciale.
func ouvrir_menu_ordres(case: Vector2i) -> void:
	var ici: Array[Unite] = []
	for u in unites:
		if u.case == case and not u.est_a_bord():
			ici.append(u)
	if ici.is_empty():
		return
	var menu := PopupMenu.new()
	# Chaque entrée du menu a un numéro (id) ; actions[id] est ce qu'elle fait.
	var actions: Array[Callable] = []
	var ajouter := func(texte: String, action: Callable) -> void:
		menu.add_item(texte, actions.size())
		actions.append(action)
	for u in ici:
		var etat := u.texte_ordres()
		menu.add_separator(u.nom() + ("  (%s)" % etat if etat != "" else ""))
		ajouter.call("Activer", func() -> void:
			u.annuler_ordres()
			selectionner(u)
			afficher_message("%s attend vos ordres." % u.nom()))
		var peut_fortifier := not u.est_navire() or colonie_en(u.case) != null
		if not u.fortifie and peut_fortifier:
			ajouter.call("Fortifier", func() -> void:
				u.annuler_ordres()
				u.fortifie = true
				u.queue_redraw()
				_apres_ordre(u, "%s se fortifie." % u.nom()))
		if not u.sentinelle:
			ajouter.call("Sentinelle", func() -> void:
				u.annuler_ordres()
				u.sentinelle = true
				u.queue_redraw()
				_apres_ordre(u, "%s monte la garde (sentinelle)." % u.nom())
				embarquer_sentinelles_en(u.case))
		if u.type == "eclaireur" and not u.explorer:
			ajouter.call("Explorer automatiquement", func() -> void:
				u.annuler_ordres()
				u.explorer = true
				afficher_message("%s part explorer les terres inconnues." % u.nom())
				explorer_auto(u)
				if unite_active == u:
					selectionner(unite_suivante()))
		if u.fortifie or u.sentinelle or u.explorer or not u.chemin.is_empty() or u.vers_europe or u.travail != "":
			ajouter.call("Annuler les ordres", func() -> void:
				u.annuler_ordres()
				_apres_ordre(u, "%s n'a plus d'ordres." % u.nom()))
		if u.peut_oublier_specialite():
			ajouter.call("Oublier sa spécialité (→ colon libre)", func() -> void:
				var fenetre := ConfirmationDialog.new()
				fenetre.title = "Oublier sa spécialité ?"
				fenetre.dialog_text = "%s redeviendra un simple colon libre.\nSon savoir sera perdu : c'est définitif." % u.nom()
				fenetre.ok_button_text = "Oui, colon libre"
				fenetre.cancel_button_text = "Annuler"
				fenetre.confirmed.connect(func() -> void:
					var avant := u.nom()
					u.oublier_specialite()
					_apres_ordre(u, "%s est maintenant un %s." % [avant, u.nom().to_lower()]))
				fenetre.confirmed.connect(fenetre.queue_free)
				fenetre.canceled.connect(fenetre.queue_free)
				add_child(fenetre)
				fenetre.popup_centered())
		if u.est_navire() or u.type == "chariot":
			if u.route.is_empty():
				ajouter.call("Route commerciale…", func() -> void:
					selectionner(u)
					routes_commerciales.ouvrir(u))
			else:
				ajouter.call("Arrêter la route commerciale", func() -> void:
					u.route = {}
					u.queue_redraw()
					_apres_ordre(u, "%s quitte sa route commerciale." % u.nom()))
	menu.id_pressed.connect(func(id: int) -> void:
		actions[id].call())
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


## Après un ordre donné depuis le menu : le message, et l'unité suivante si c'était elle.
func _apres_ordre(u: Unite, message: String) -> void:
	afficher_message(message)
	if unite_active == u and (u.fortifie or u.sentinelle):
		selectionner(unite_suivante())
	actualiser_visibilite()
	mettre_a_jour_infos()


func clic_sur_case(case: Vector2i) -> void:
	# Un clic sur une colonie ouvre son écran.
	var c := colonie_en(case)
	if c:
		ouvrir_colonie(c)
		return
	# Une colonie ou une unité rivale : on affiche simplement ce que c'est.
	if not brouillard.est_explore(case):
		return
	var village := amerindiens.village_en(case)
	if village:
		afficher_message(village.description().replace("\n", "   "))
		return
	var cr := colonie_quelconque_en(case)
	if cr:
		var guerre: bool = cr.proprietaire == "roi" or rivaux.etat[cr.proprietaire]["posture"] == "guerre"
		afficher_message("%s : colonie %s, %d habitant(s). %s" % [cr.nom, Regles.nation(cr.proprietaire)["adjectif"],
				cr.population(), "Nous sommes EN GUERRE." if guerre else "Nous sommes en paix."])
		return
	var ur := unite_rivale_en(case)
	if ur:
		afficher_message("%s %s." % [ur.nom(), Regles.nation(ur.proprietaire)["adjectif"]])
		return
	var ici := unites_en(case)
	if ici.is_empty():
		return
	# Plusieurs unités sur la case : chaque clic passe à la suivante.
	var i := ici.find(unite_active)     # -1 si l'unité active n'est pas ici
	selectionner(ici[(i + 1) % ici.size()])


# ------------------------------------------------------------------ interface

## Tout ce qui est affiché dans le panneau latéral (date, trésor, unité active…).
## « Que faire ? » : deux ou trois lignes, dans le panneau de droite, qui disent ce que
## l'unité active peut faire là où elle est, et avec quelles touches. Pour les débutants ;
## elles disparaissent si l'on coupe les conseils (menu Jeu).
func que_faire(u: Unite) -> String:
	# (À la manette, les touches deviennent des boutons : voir Manette.traduire.)
	return Manette.traduire(_que_faire(u))


func _que_faire(u: Unite) -> String:
	if u == null:
		return "Entrée : passer au tour suivant."
	var dans_colonie := colonie_en(u.case) != null
	if u.est_navire():
		if colonies.is_empty() and not u.cargaison.is_empty():
			return "Allez vers la côte, puis glissez le navire sur la terre : les colons débarquent."
		if dans_colonie:
			return "Clic sur la colonie : charger.  Haute mer (bleu foncé) : vers l'Europe."
		return "Flèches ou glisser : naviguer.  Haute mer (bleu foncé) : vers l'Europe."
	match u.type:
		"colon":
			if colonies.is_empty():
				return "B : fonder votre colonie (au bord de la mer)."
			if dans_colonie:
				return "Clic sur la colonie, puis glissez-le sur une case ou un bâtiment."
			return "Glissez-le vers une colonie, ou B : fonder une colonie ici."
		"pionnier":
			return "P : défricher ou labourer.  R : tracer une route."
		"eclaireur":
			return "Visitez villages et ruines.  Clic droit : exploration auto."
		"soldat", "dragon", "artillerie":
			return "F : se fortifier.  Glisser sur un ennemi : attaquer."
		"chariot":
			return "Chargez-le dans une colonie.  T : route commerciale."
		"tresor":
			return "Amenez-le dans une colonie au bord de la mer."
	return ""


func mettre_a_jour_infos() -> void:
	if panneau:
		panneau.actualiser()
	_suivre_objectifs()
	if sites_fondation:
		sites_fondation.calculer(self)
	# Les alertes au-dessus des colonies (famine, entrepôt plein, chantier bloqué…).
	for c in colonies:
		var en_attente := unites_en(c.case).filter(func(u: Unite) -> bool:
				return not u.est_navire() and not u.type in ["chariot", "artillerie", "tresor"] \
						and not u.fortifie and not u.sentinelle)
		c.actualiser_alertes(carte, en_attente.size())


## Vérifie l'objectif en cours ; atteint, il rapporte son or et le suivant s'affiche.
func _suivre_objectifs() -> void:
	if _cadre_objectif == null:
		return
	for o in objectifs.verifier():
		Sons.jouer("fanfare")
		var texte := "Bravo ! Objectif atteint : %s." % o[0]
		if o[1] > 0:
			texte += "\nLe roi vous récompense : %d pièces d'or." % o[1]
		if not objectifs.fini():
			texte += "\n\nProchain objectif : %s.\n%s" % [objectifs.titre(), objectifs.consigne()]
		else:
			texte += "\n\nVous avez atteint tous les objectifs. Vive la liberté !"
		_annoncer("Objectif atteint !", texte, "En avant !")
		if panneau:
			panneau.actualiser()          # le trésor a changé
	_cadre_objectif.visible = Objectifs.actifs() and not objectifs.fini()
	if _cadre_objectif.visible:
		_cadre_objectif.montrer(objectifs.courant + 1, Objectifs.LISTE.size(), objectifs.titre(),
				Manette.traduire(objectifs.consigne()), objectifs.progres())


## Partie d'initiation : cette action n'est pas encore permise ? On explique pourquoi,
## et on rappelle l'objectif en cours. « cle » : l'objectif à partir duquel elle l'est.
func _pas_encore(cle: String, action: String) -> bool:
	if not initiation or objectifs.fini():
		return false
	var i := Objectifs.index_de(cle)
	if i < 0 or objectifs.courant >= i:
		return false
	_annoncer("Pas encore !", ("Partie d'initiation : %s, ce sera pour l'objectif « %s ».\n\n" +
			"Pour l'instant : %s.\n%s") % [action, Objectifs.LISTE[i][1], objectifs.titre(),
			objectifs.consigne()], "D'accord")
	return true


func basculer_objectifs() -> void:
	var oui: bool = not Objectifs.actifs()
	Objectifs.forces = false
	ThemeJeu.enregistrer_reglage("objectifs_choix", oui)
	afficher_message("Objectifs : %s." % ("oui" if oui else "non"))
	_suivre_objectifs()


## Tab (ou le menu Jeu) : l'objectif se réduit en un petit onglet, ou se rouvre.
func reduire_objectif() -> void:
	if _cadre_objectif == null or not _cadre_objectif.visible:
		afficher_message("Pas d'objectif affiché (menu Jeu → « Objectifs oui / non »).")
		return
	_cadre_objectif.basculer()


## Le JOURNAL des messages du tour (vidé au début de chaque nouveau tour).
var journal: Array[String] = []


## Un message : il s'ajoute au journal, et le dernier s'affiche dans le panneau de droite
## (l'ancien bandeau en bas de la carte, trop envahissant, n'est plus montré).
func afficher_message(texte: String) -> void:
	if panneau == null:
		return
	if texte != "":
		# Le résumé de fin de tour réunit plusieurs nouvelles séparées par « · » :
		# chacune devient une ligne du journal.
		for morceau in texte.split("   ·   ", false):
			if journal.is_empty() or journal[-1] != morceau:
				journal.append(morceau)
		if journal.size() > 200:
			journal = journal.slice(journal.size() - 200)
	panneau.montrer_message(texte.split("   ·   ", false)[-1] if texte != "" else "", journal.size())


## La fenêtre de tous les messages du tour (clic sur le bloc des messages).
func afficher_journal() -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = "Messages — %s" % date_texte()
	fenetre.ok_button_text = "Fermer"
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.custom_minimum_size = Vector2(760, mini(520, 34 * maxi(1, journal.size()) + 10))
	var pile := VBoxContainer.new()
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(pile)
	if journal.is_empty():
		var vide := Label.new()
		vide.text = "Aucun message ce tour-ci."
		pile.add_child(vide)
	# Du plus récent au plus ancien.
	for i in range(journal.size() - 1, -1, -1):
		var l := Label.new()
		l.text = "• " + journal[i]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var m := journal[i]
		if "perdus" in m or "attend" in m or "amine" in m or "défaite" in m:
			l.add_theme_color_override("font_color", Color(0.75, 0.15, 0.1))
		pile.add_child(l)
	fenetre.add_child(defile)
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	add_child(fenetre)
	fenetre.popup_centered()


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
