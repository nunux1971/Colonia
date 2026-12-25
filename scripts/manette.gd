## LA MANETTE ET L'ÉCRAN TACTILE (pour le Steam Deck, entre autres).
##
## Ce nœud est chargé une fois pour toutes au démarrage (un « autoload », déclaré dans
## project.godot sous le nom « Manette ») : il travaille sur l'écran de titre comme
## pendant la partie. Le principe : la manette fait semblant d'être une souris et un
## clavier. Le stick gauche déplace un curseur, A clique, les autres boutons « tapent »
## les touches du jeu (Entrée, Espace, B…). Ainsi tout le jeu, écrit pour la souris et le
## clavier, se joue aussi à la manette, sans rien changer ailleurs.
##
##   Stick gauche : le curseur — sur la carte, il saute de CASE en CASE (L3 : curseur libre,
##                  pour atteindre les menus et le panneau ; L3 encore : retour aux cases)
##   Stick droit : déplacer la carte
##   A ou R2 : clic (dans les écrans, maintenu + stick : faire glisser ; sur la carte, A ne
##             fait jamais glisser une unité)      L2 : clic droit
##   Y bref : passer (Espace)   Y MAINTENU : la ROUE DES ORDRES (voir roue_ordres.gd) — sur
##            la carte, ceux de l'unité ; dans la colonie et au port d'Europe, ceux de
##            l'écran (placer un colon, charger, vendre, acheter…), qui ouvrent des LISTES
##   Dans une liste (fenetre_liste.gd) : croix ou stick = monter / descendre, A = choisir,
##            B = revenir. Plus besoin de glisser-déposer.
##   Dans TOUTE fenêtre (annonce, question, achat…) : croix ou stick = passer d'un bouton à
##            l'autre (un cadre doré le montre ; gauche / droite règlent un curseur), A = ce
##            bouton, B = annuler (comme Échap). Dans un MENU (clic droit, barre du haut) :
##            croix = monter / descendre, A = choisir, B = refermer.
##   B : Échap (fermer, annuler)         X : fonder / entrer (touche B)
##   Start : fin du tour (Entrée) ; au port d'Europe : faire partir le navire
##   Select : aide (H)                   Croix : déplacer l'unité (flèches)
##   LB / RB : zoom arrière / avant      R3 : centrer sur l'unité (C)
##
## L'ÉCRAN TACTILE : un toucher = un clic, glisser le doigt = faire glisser, et un APPUI
## LONG (une demi-seconde sans bouger) = un clic droit (ordres, menus).
##
## Les événements « inventés » passent par Input.parse_input_event : le jeu les reçoit
## exactement comme s'ils venaient d'une vraie souris ou d'un vrai clavier. Leurs
## positions sont en pixels de la FENÊTRE (avant la mise à l'échelle de l'image).
extends Node

const ZONE_MORTE := 0.2           # en dessous, le stick est considéré au repos
const VITESSE_CURSEUR := 1100.0   # pixels par seconde, stick à fond
const VITESSE_CARTE := 900.0
const APPUI_LONG := 0.55          # secondes
const Y_MAINTENU := 0.25          # au-delà, Y ouvre la roue des ordres (en deçà : passer)
const PREMIER_PAS := 0.28         # curseur de case : délai avant de répéter le pas…
const PAS_SUIVANTS := 0.11        # … puis un pas toutes les 0,11 s, stick tenu
## Le « numéro d'appareil » de nos événements inventés : on les reconnaît ainsi, pour ne
## pas les prendre pour une vraie souris.
const APPAREIL_INVENTE := 4242

## Vrai dès qu'on touche la manette ; faux dès qu'on se sert de la vraie souris. Le jeu
## s'en sert pour nommer les boutons plutôt que les touches dans ses aides.
var mode_manette := false
## Le curseur de la manette, en pixels de la fenêtre.
var _curseur := Vector2.ZERO
var _clic_tenu := false           # A (ou R2) enfoncé : un glisser est peut-être en cours
var _gachettes := {JOY_AXIS_TRIGGER_LEFT: false, JOY_AXIS_TRIGGER_RIGHT: false}
## Le doigt posé sur l'écran : départ, durée, et ce qu'il est devenu.
var _doigt := {}
var _dessin: Control              # la flèche du curseur, dessinée par-dessus tout
## La roue des ordres (Y maintenu) et le moment où Y a été enfoncé (-1 : relâché).
var _roue: RoueOrdres
var _y_depuis := -1.0
## Sur la carte, le curseur saute de case en case (L3 bascule vers le curseur libre).
var mode_case := true
var _case := Vector2i(-1, -1)     # la case visée
var _prochain_pas := 0.0          # quand le stick tenu fera le pas suivant
var _stick_au_repos := true
var _unite_suivie: Unite = null   # une nouvelle unité active : le curseur la rejoint
## Les fenêtres et menus du jeu (repérés à leur création), pour les piloter à la manette.
var _fenetres: Array[Window] = []
var _fenetre_suivie: Window = null # la fenêtre dont on parcourt les boutons…
var _focus := -1                   # … le rang du bouton visé…
var _vise: Control = null          # … et le bouton lui-même (s'il disparaît, on revise)
var _cadre_focus := Rect2()        # le cadre doré autour du bouton visé (pixels de l'image)
## Le bouton visé est aussi teinté de doré : les fenêtres sont dessinées PAR-DESSUS toutes
## les couches, le cadre seul y serait caché.
var _surligne: Control = null
const DORE_VISE := Color(1.35, 1.15, 0.55)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.emulate_mouse_from_touch = tactile_systeme()
	# Les fenêtres de Godot réagissent d'elles-mêmes à la manette (A = valider…) : avec
	# nos clics inventés, un bouton serait activé deux fois. On retire donc la manette
	# des actions « ui_ » : elle passe uniquement par ce fichier.
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			for e in InputMap.action_get_events(action):
				if e is InputEventJoypadButton or e is InputEventJoypadMotion:
					InputMap.action_erase_event(action, e)
	# La flèche du curseur (le système ne l'affiche pas toujours quand on le déplace
	# par programme, en mode Jeu du Steam Deck par exemple).
	var couche := CanvasLayer.new()
	couche.layer = 100
	add_child(couche)
	_dessin = Control.new()
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dessin.draw.connect(_dessiner_curseur)
	get_tree().node_added.connect(_sur_noeud_ajoute)
	_roue = RoueOrdres.new()
	couche.add_child(_roue)
	couche.add_child(_dessin)


# ------------------------------------------------------------------ événements

## Les boutons et les gâchettes ne sont PAS lus ici, mais à chaque image dans _process
## (voir _lire_boutons) : quand une fenêtre est ouverte (une annonce, une question…),
## Godot lui envoie les événements de la manette directement, et ils n'arrivaient jamais
## jusqu'ici — A ne fermait pas la fenêtre. L'état des boutons, lui, est toujours à jour.
func _input(event: InputEvent) -> void:
	_noter_entree(event)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	elif tactile_systeme() and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		pass                               # Godot change lui-même le doigt en souris
	elif event is InputEventScreenTouch:
		_toucher(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_glisser_doigt(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != APPAREIL_INVENTE and mode_manette:
		mode_manette = false               # la vraie souris reprend la main
		_dessin.queue_redraw()


## L'ÉCRAN TACTILE, deux façons (menu Vue) :
## - « jeu » (d'ordinaire) : ce fichier change le doigt en souris, avec l'appui long pour
##   le clic droit ;
## - « système » : Godot fait la conversion lui-même (toucher = clic, glisser = glisser),
##   sans appui long. Un recours si le doigt ne répond pas sur une machine (Steam Deck…).
static func tactile_systeme() -> bool:
	return bool(ThemeJeu.reglage("tactile_systeme", false))


func basculer_tactile() -> bool:
	var oui := not tactile_systeme()
	ThemeJeu.enregistrer_reglage("tactile_systeme", oui)
	Input.emulate_mouse_from_touch = oui
	return oui


## Pour comprendre l'écran tactile sur une autre machine (le Steam Deck…) : les 40
## premiers touchers et clics de la partie sont notés dans le journal (logs/godot.log),
## avec leur sorte et leur appareil. On voit ainsi si le système envoie de vrais touchers,
## ou s'il les change déjà en souris.
var _entrees_notees := 0


func _noter_entree(e: InputEvent) -> void:
	if _entrees_notees >= 40:
		return
	if e is InputEventScreenTouch:
		print("[tactile] toucher %s doigt %d en %s" % ["posé" if e.pressed else "levé", e.index, e.position])
	elif e is InputEventMouseButton and e.device != APPAREIL_INVENTE:
		print("[tactile] souris bouton %d %s en %s (appareil %d)" % [e.button_index,
				"appuyé" if e.pressed else "relâché", e.position, e.device])
	else:
		return
	_entrees_notees += 1
	if _entrees_notees == 1:
		print("[tactile] système d'affichage : %s, écran tactile annoncé : %s" % [
				DisplayServer.get_name(), DisplayServer.is_touchscreen_available()])


func _bouton(bouton: int, presse: bool) -> void:
	_passer_en_manette()
	# Une liste de choix est ouverte (fenetre_liste.gd) : la croix monte et descend, A
	# choisit, B revient en arrière. Les autres boutons attendent.
	if is_instance_valid(FenetreListe.active) and FenetreListe.active.visible:
		var liste := FenetreListe.active
		if presse:
			match bouton:
				JOY_BUTTON_A:
					liste.valider()
				JOY_BUTTON_B:
					liste.fermer()
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
					liste.deplacer(-1)
				JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT:
					liste.deplacer(1)
		_y_depuis = -1.0
		return
	# Une fenêtre ou un menu est ouvert : la manette le pilote (voir _commander_fenetre).
	var fenetre := _fenetre_ouverte()
	if fenetre != null and not _roue.visible:
		if presse:
			_commander_fenetre(fenetre, bouton)
		_y_depuis = -1.0
		return
	# La roue est ouverte : A ou Y relâché valident, B referme, le reste attend.
	if _roue.visible:
		if (bouton == JOY_BUTTON_A and presse) or (bouton == JOY_BUTTON_Y and not presse):
			_y_depuis = -1.0
			_roue.valider()
		elif bouton == JOY_BUTTON_B and presse:
			_roue.fermer()
		return
	match bouton:
		JOY_BUTTON_A:
			_clic_gauche(presse)
		JOY_BUTTON_B:
			_touche(KEY_ESCAPE, presse)
		JOY_BUTTON_X:
			_touche(KEY_B, presse)
		JOY_BUTTON_Y:
			# Bref : passer (Espace). Maintenu : la roue s'ouvre (voir _process).
			if presse:
				_y_depuis = _maintenant()
			elif _y_depuis >= 0.0:
				_y_depuis = -1.0
				_touche(KEY_SPACE, true)
				_touche(KEY_SPACE, false)
		JOY_BUTTON_START:
			_touche(KEY_ENTER, presse)
		JOY_BUTTON_BACK:
			_touche(KEY_H, presse)
		JOY_BUTTON_LEFT_SHOULDER:
			_touche(KEY_X, presse)
		JOY_BUTTON_RIGHT_SHOULDER:
			_touche(KEY_Z, presse)
		JOY_BUTTON_LEFT_STICK:
			if presse:
				mode_case = not mode_case
				var jeu := _jeu()
				if jeu:
					jeu.afficher_message("Curseur : %s." % ("case par case (L3 : curseur libre)" if mode_case \
							else "libre, pour les menus et le panneau (L3 : retour aux cases)"))
				_case = Vector2i(-1, -1)
		JOY_BUTTON_RIGHT_STICK:
			_touche(KEY_C, presse)
		JOY_BUTTON_DPAD_UP:
			_touche(KEY_UP, presse)
		JOY_BUTTON_DPAD_DOWN:
			_touche(KEY_DOWN, presse)
		JOY_BUTTON_DPAD_LEFT:
			_touche(KEY_LEFT, presse)
		JOY_BUTTON_DPAD_RIGHT:
			_touche(KEY_RIGHT, presse)


func _passer_en_manette() -> void:
	if not mode_manette:
		mode_manette = true
		_curseur = _souris_fenetre()
		_dessin.queue_redraw()
		# La première fois : un conseil qui présente les boutons (s'il y a une partie).
		var jeu := _jeu()
		if jeu:
			jeu.conseils.montrer("manette_roue")


# ------------------------------------------------------------------ chaque image

## Les boutons suivis (tous ceux dont le jeu se sert).
const BOUTONS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START,
		JOY_BUTTON_BACK, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_STICK,
		JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT,
		JOY_BUTTON_DPAD_RIGHT]
var _enfonces := {}                # bouton → enfoncé à l'image précédente ?


## La manette branchée (la première), ou 0.
func _appareil() -> int:
	var branchees := Input.get_connected_joypads()
	return branchees[0] if not branchees.is_empty() else 0


## Chaque image : un bouton qui vient d'être enfoncé ou relâché est traité (_bouton), et
## les gâchettes font le clic (R2) et le clic droit (L2).
func _lire_boutons(appareil: int) -> void:
	for b in BOUTONS:
		var enfonce := Input.is_joy_button_pressed(appareil, b)
		if enfonce != _enfonces.get(b, false):
			_enfonces[b] = enfonce
			_bouton(b, enfonce)
	for axe in _gachettes:
		var appuyee: bool = Input.get_joy_axis(appareil, axe) > 0.5
		if appuyee != _gachettes[axe]:
			_gachettes[axe] = appuyee
			_passer_en_manette()
			if axe == JOY_AXIS_TRIGGER_RIGHT:
				# (R2 fait comme A : dans une fenêtre, le bouton visé.)
				_bouton(JOY_BUTTON_A, appuyee)
			elif appuyee:
				_clic_droit()


func _process(delta: float) -> void:
	var appareil := _appareil()
	_lire_boutons(appareil)
	var stick := Vector2(Input.get_joy_axis(appareil, JOY_AXIS_LEFT_X), Input.get_joy_axis(appareil, JOY_AXIS_LEFT_Y))
	var jeu := _jeu()
	# --- Y maintenu : la roue des ordres s'ouvre (seulement sur la carte libre)
	if _y_depuis >= 0.0 and not _roue.visible and _maintenant() - _y_depuis > Y_MAINTENU:
		_y_depuis = -1.0
		_ouvrir_roue(jeu)
	# --- la roue ouverte : le stick pointe un ordre (le curseur ne bouge pas)
	if _roue.visible:
		_roue.choisir(stick)
		return
	# --- une liste de choix ouverte : le stick monte et descend (comme la croix)
	if is_instance_valid(FenetreListe.active) and FenetreListe.active.visible:
		if absf(stick.y) > 0.5:
			if _stick_au_repos or _maintenant() >= _prochain_pas:
				FenetreListe.active.deplacer(1 if stick.y > 0 else -1)
				_prochain_pas = _maintenant() + (PREMIER_PAS if _stick_au_repos else PAS_SUIVANTS)
				_stick_au_repos = false
		elif stick.length() < ZONE_MORTE:
			_stick_au_repos = true
		return
	# --- une fenêtre ou un menu ouvert : le stick fait comme la croix
	var fenetre := _fenetre_ouverte() if mode_manette else null
	if fenetre != null:
		if stick.length() > 0.5:
			if _stick_au_repos or _maintenant() >= _prochain_pas:
				var bouton := JOY_BUTTON_DPAD_DOWN
				if absf(stick.x) > absf(stick.y):
					bouton = JOY_BUTTON_DPAD_RIGHT if stick.x > 0 else JOY_BUTTON_DPAD_LEFT
				elif stick.y < 0:
					bouton = JOY_BUTTON_DPAD_UP
				_commander_fenetre(fenetre, bouton)
				_prochain_pas = _maintenant() + (PREMIER_PAS if _stick_au_repos else PAS_SUIVANTS)
				_stick_au_repos = false
		elif stick.length() < ZONE_MORTE:
			_stick_au_repos = true
		_actualiser_cadre(fenetre)
		return
	if _cadre_focus.has_area():
		_cadre_focus = Rect2()
		_dessin.queue_redraw()
	_surligner(null)
	# --- sur la carte, en mode « case » : le curseur saute de case en case
	if mode_case and mode_manette and jeu and jeu.carte_libre() and not jeu.ecran_colonie.visible:
		_curseur_de_case(jeu, stick)
	# --- ailleurs, le stick gauche déplace la flèche librement (plus on pousse, plus vite)
	elif stick.length() > ZONE_MORTE:
		_passer_en_manette()
		var force := (stick.length() - ZONE_MORTE) / (1.0 - ZONE_MORTE)
		var taille := Vector2(get_window().size)
		_curseur = (_curseur + stick.normalized() * force * force * VITESSE_CURSEUR * delta).clamp(
				Vector2.ZERO, taille - Vector2.ONE)
		Input.warp_mouse(_curseur)
		var m := InputEventMouseMotion.new()
		m.position = _curseur
		m.global_position = _curseur
		if _clic_tenu:
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
		_inventer(m)
		_dessin.queue_redraw()
	# --- le stick droit déplace la carte (quand aucun écran ne la cache)
	var droit := Vector2(Input.get_joy_axis(appareil, JOY_AXIS_RIGHT_X), Input.get_joy_axis(appareil, JOY_AXIS_RIGHT_Y))
	if droit.length() > ZONE_MORTE:
		if jeu and jeu.carte_libre():
			jeu.camera.position += droit * VITESSE_CARTE * delta / jeu.camera.zoom.x
			jeu.camera.limiter()
			# Le curseur de case reste à sa place sur l'écran : c'est la case sous lui qui change.
			if mode_case:
				_case = jeu.case_sous_souris()
	# --- un doigt immobile assez longtemps : c'est un clic droit
	if not _doigt.is_empty() and not _doigt["glisse"] and not _doigt["long"] \
			and Time.get_ticks_msec() - _doigt["debut"] > APPUI_LONG * 1000:
		_doigt["long"] = true
		_curseur = _doigt["depart"]
		_clic_droit()


## Le CURSEUR DE CASE : un pas d'une case par poussée du stick (8 directions), puis des
## pas répétés tant qu'on le tient. Le curseur se pose au centre de la case : tout le reste
## du jeu (clic, infobulles, panneau) le voit comme la souris. La carte suit le curseur.
func _curseur_de_case(jeu: Jeu, stick: Vector2) -> void:
	# Une nouvelle unité active : le curseur la rejoint.
	if jeu.unite_active != _unite_suivie:
		_unite_suivie = jeu.unite_active
		if _unite_suivie and not _unite_suivie.est_a_bord():
			_case = _unite_suivie.case
	if _case == Vector2i(-1, -1):
		_case = jeu.case_sous_souris()
	if stick.length() > 0.5:
		_passer_en_manette()
		var maintenant := _maintenant()
		if _stick_au_repos or maintenant >= _prochain_pas:
			# 8 directions : on arrondit l'angle au huitième de tour.
			var angle := snappedf(stick.angle(), PI / 4.0)
			var pas := Vector2i(roundi(cos(angle)), roundi(sin(angle)))
			var cible := _case + pas
			if jeu.carte.dans_la_carte(cible.x, cible.y):
				_case = cible
			_prochain_pas = maintenant + (PREMIER_PAS if _stick_au_repos else PAS_SUIVANTS)
			_stick_au_repos = false
	elif stick.length() < ZONE_MORTE:
		_stick_au_repos = true
	# La carte suit : la case visée reste à distance des bords de l'écran.
	var monde := (Vector2(_case) + Vector2(0.5, 0.5)) * RenduCarte.TAILLE
	var ecran := jeu.vers_ecran(monde)
	var vue := jeu.get_viewport_rect().size
	var marge := Vector2(160, 120)
	if ecran.x < marge.x or ecran.y < marge.y or ecran.x > vue.x - 340 - marge.x or ecran.y > vue.y - marge.y:
		jeu.camera.position = monde
		jeu.camera.limiter()
		jeu.camera.force_update_scroll()
		ecran = jeu.vers_ecran(monde)
	var fenetre := _vers_fenetre(ecran)
	if fenetre.distance_to(_curseur) > 0.5:
		_curseur = fenetre
		Input.warp_mouse(_curseur)
		var m := InputEventMouseMotion.new()
		m.position = _curseur
		m.global_position = _curseur
		_inventer(m)
		_dessin.queue_redraw()


# ------------------------------------------------------------------ fenêtres et menus

func _sur_noeud_ajoute(n: Node) -> void:
	if (n is AcceptDialog and not n is FenetreListe) or n is PopupMenu:
		_fenetres.append(n)


## Ce que la manette commande à la croix : la fenêtre (ou le menu) au premier plan — la
## dernière créée qui est visible —, sinon, hors partie, l'écran titre et ses boutons.
func _fenetre_ouverte() -> Node:
	for i in range(_fenetres.size() - 1, -1, -1):
		var w := _fenetres[i]
		if not is_instance_valid(w):
			_fenetres.remove_at(i)
		elif w.visible:
			return w
	var scene := get_tree().current_scene
	if scene is Control and not scene is Jeu:
		return scene
	return null


## Les commandes d'une fenêtre, dans l'ordre : son contenu (boutons, cases à cocher,
## curseurs), puis les boutons du bas (OK, Annuler…).
func _controles(w: Node) -> Array[Control]:
	var liste: Array[Control] = []
	_chercher_controles(w, liste)
	return liste


func _chercher_controles(n: Node, liste: Array[Control]) -> void:
	for enfant in n.get_children(true):
		if enfant is Window:
			continue
		if enfant is Control and not (enfant as Control).is_visible_in_tree():
			continue
		if (enfant is BaseButton and not (enfant as BaseButton).disabled) \
				or (enfant is Range and not enfant is ScrollBar and not enfant is ProgressBar):
			liste.append(enfant)
		else:
			_chercher_controles(enfant, liste)


## Un bouton de la croix (ou du stick), A ou B, dans une fenêtre ou un menu.
func _commander_fenetre(w: Node, bouton: int) -> void:
	if w is PopupMenu:
		var menu := w as PopupMenu
		match bouton:
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
				_menu_deplacer(menu, -1)
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT:
				_menu_deplacer(menu, 1)
			JOY_BUTTON_A:
				var i := menu.get_focused_item()
				if i >= 0 and not menu.is_item_disabled(i) and not menu.is_item_separator(i):
					var id := menu.get_item_id(i)
					menu.id_pressed.emit(id)
					menu.index_pressed.emit(i)
					menu.hide()
			JOY_BUTTON_B:
				menu.hide()
		return
	var controles := _controles(w)
	_focus = controles.find(_vise) if is_instance_valid(_vise) else -1
	if w != _fenetre_suivie or _focus < 0:
		_fenetre_suivie = w
		_focus = _focus_de_depart(w, controles)
	if controles.is_empty():
		if bouton in [JOY_BUTTON_A, JOY_BUTTON_B]:
			_annuler_fenetre(w)
		return
	var vise: Control = controles[_focus]
	match bouton:
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			var sens := 1 if bouton == JOY_BUTTON_DPAD_RIGHT else -1
			if vise is Range:
				var r := vise as Range
				r.value += sens * (r.step if r.step > 0 else 1.0)
			else:
				_focus = wrapi(_focus + sens, 0, controles.size())
		JOY_BUTTON_DPAD_UP:
			_focus = wrapi(_focus - 1, 0, controles.size())
		JOY_BUTTON_DPAD_DOWN:
			_focus = wrapi(_focus + 1, 0, controles.size())
		JOY_BUTTON_A:
			if vise is BaseButton:
				var b := vise as BaseButton
				if b.toggle_mode:
					# Une case à cocher bascule ; un choix d'un groupe (nation…) se coche.
					b.button_pressed = true if b.button_group else not b.button_pressed
				b.pressed.emit()
			_vise = null                # la fenêtre a pu changer (ou se fermer) : on revise
			_fenetre_suivie = null
			return
		JOY_BUTTON_B:
			_annuler_fenetre(w)
			return
	if _focus >= 0 and _focus < controles.size():
		_vise = controles[_focus]
		_vise.grab_focus()
		_actualiser_cadre(w)


## Le bouton visé à l'ouverture : le premier du contenu s'il y en a (un achat, un choix),
## sinon « OK ».
func _focus_de_depart(w: Node, controles: Array[Control]) -> int:
	if controles.is_empty():
		return -1
	if w is AcceptDialog:
		var ok := (w as AcceptDialog).get_ok_button()
		var cancel: Button = (w as ConfirmationDialog).get_cancel_button() if w is ConfirmationDialog else null
		for i in controles.size():
			if controles[i] != ok and controles[i] != cancel and controles[i].get_parent() != ok.get_parent():
				return i
		var i_ok := controles.find(ok)
		if i_ok >= 0:
			return i_ok
	return 0


## B : comme Échap (la fenêtre se ferme, et dit qu'on a annulé).
func _annuler_fenetre(w: Node) -> void:
	if w is Window:
		(w as Window).hide()
		if w is AcceptDialog:
			(w as AcceptDialog).canceled.emit()
	else:
		_touche(KEY_ESCAPE, true)
		_touche(KEY_ESCAPE, false)


## Le cadre doré autour du bouton visé (dessiné par-dessus tout, avec le curseur).
func _actualiser_cadre(w: Node) -> void:
	var cadre := Rect2()
	if w is PopupMenu:
		# Un menu qui s'ouvre : sa première ligne est déjà visée (A la choisit).
		if (w as PopupMenu).get_focused_item() < 0:
			_menu_deplacer(w as PopupMenu, 1)
	else:
		var controles := _controles(w)
		_focus = controles.find(_vise) if is_instance_valid(_vise) else -1
		if w != _fenetre_suivie or _focus < 0:
			_fenetre_suivie = w
			_focus = _focus_de_depart(w, controles)
			if _focus >= 0:
				_vise = controles[_focus]
				_vise.grab_focus()
		if _focus >= 0 and _focus < controles.size():
			_surligner(controles[_focus])
			cadre = controles[_focus].get_global_rect()
			if w is Window:
				cadre.position += Vector2((w as Window).position)
	if cadre != _cadre_focus:
		_cadre_focus = cadre
		_dessin.queue_redraw()


## Teinte le bouton visé (et rend sa couleur au précédent).
func _surligner(c: Control) -> void:
	if c == _surligne:
		return
	if is_instance_valid(_surligne):
		_surligne.modulate = Color.WHITE
	_surligne = c
	if c != null:
		c.modulate = DORE_VISE


## Dans un menu : la ligne suivante (ou précédente) qu'on peut choisir.
func _menu_deplacer(menu: PopupMenu, sens: int) -> void:
	var n := menu.item_count
	if n == 0:
		return
	var i := menu.get_focused_item()
	for essai in n:
		i = wrapi(i + sens, 0, n)
		if not menu.is_item_separator(i) and not menu.is_item_disabled(i):
			menu.set_focused_item(i)
			return


## La roue des ordres de l'écran ouvert : la colonie, le port d'Europe, ou la carte.
## (Rien si une fenêtre — question, annonce — est ouverte par-dessus.)
func _ouvrir_roue(jeu: Jeu) -> void:
	if jeu == null:
		return
	var ordres: Array = []
	var titre := ""
	if jeu.ecran_colonie.visible:
		if _fenetre_par_dessus(jeu.ecran_colonie):
			return
		ordres = jeu.ecran_colonie.ordres_roue()
		titre = jeu.ecran_colonie.colonie.nom
	elif jeu.ecran_europe.visible:
		if _fenetre_par_dessus(jeu.ecran_europe):
			return
		ordres = jeu.ecran_europe.ordres_roue()
		titre = "Port d'Europe"
	elif jeu.carte_libre():
		ordres = jeu.ordres_roue()
		titre = jeu.unite_active.nom() if jeu.unite_active else "Ordres"
	if not ordres.is_empty():
		_roue.ouvrir(ordres, titre)


func _fenetre_par_dessus(ecran: Node) -> bool:
	for enfant in ecran.get_children():
		if enfant is Window and enfant.visible:
			return true
	return false


## La partie en cours (la scène courante, ou — dans les tests — son enfant), ou null.
func _jeu() -> Jeu:
	var scene := get_tree().current_scene
	if scene is Jeu:
		return scene
	if scene != null:
		for enfant in scene.get_children():
			if enfant is Jeu:
				return enfant
	return null


func _maintenant() -> float:
	return Time.get_ticks_msec() / 1000.0


# ------------------------------------------------------------------ l'écran tactile

## (Godot sait transformer seul le toucher en souris, mais sans appui long : cette
## conversion est coupée dans project.godot, et faite ici.)
func _toucher(e: InputEventScreenTouch) -> void:
	# Un seul doigt compte : le PREMIER posé. (0.28.2) On ne peut pas se fier à son numéro :
	# sur le Steam Deck, chaque nouveau toucher reçoit un numéro de plus (1, 2, 3…), et le
	# jeu, qui n'écoutait que le doigt n° 0, ignorait tout.
	if e.pressed:
		# Un deuxième doigt pendant que le premier est posé : ignoré. (Sauf si le premier est
		# posé depuis plus de 5 secondes sans bouger : on a sans doute manqué son départ.)
		if not _doigt.is_empty() and e.index != _doigt["index"] \
				and (_doigt["glisse"] or Time.get_ticks_msec() - _doigt["debut"] < 5000):
			return
	elif _doigt.is_empty() or e.index != _doigt["index"]:
		return
	var ici := _vers_fenetre(e.position)
	if mode_manette:
		mode_manette = false
		_dessin.queue_redraw()
	if e.pressed:
		_doigt = {"depart": ici, "debut": Time.get_ticks_msec(), "glisse": false, "long": false, "index": e.index}
		_curseur = ici
		Input.warp_mouse(ici)
		var m := InputEventMouseMotion.new()
		m.position = ici
		m.global_position = ici
		_inventer(m)
		return
	if _doigt.is_empty():
		return
	_curseur = ici
	if _doigt["glisse"]:
		_clic_gauche(false)                # fin du glisser : on lâche
	elif not _doigt["long"]:
		_clic_gauche(true)                 # un toucher bref : un clic
		_clic_gauche(false)
	_doigt = {}


func _glisser_doigt(e: InputEventScreenDrag) -> void:
	if _doigt.is_empty() or e.index != _doigt["index"] or _doigt["long"]:
		return
	var ici := _vers_fenetre(e.position)
	if not _doigt["glisse"]:
		if ici.distance_to(_doigt["depart"]) < 12:
			return                         # le doigt tremble : ce n'est pas encore un glisser
		_doigt["glisse"] = true
		_curseur = _doigt["depart"]
		_clic_gauche(true)                 # on « appuie » là où le doigt s'est posé
	_curseur = ici
	Input.warp_mouse(ici)
	var m := InputEventMouseMotion.new()
	m.position = ici
	m.global_position = ici
	m.relative = e.relative
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	_inventer(m)


# ------------------------------------------------------------------ événements inventés

func _clic_gauche(presse: bool) -> void:
	_clic_tenu = presse
	_bouton_souris(MOUSE_BUTTON_LEFT, presse)


func _clic_droit() -> void:
	_bouton_souris(MOUSE_BUTTON_RIGHT, true)
	_bouton_souris(MOUSE_BUTTON_RIGHT, false)


func _bouton_souris(bouton: MouseButton, presse: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = bouton
	e.pressed = presse
	e.position = _curseur
	e.global_position = _curseur
	if presse and bouton == MOUSE_BUTTON_LEFT:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	elif presse:
		e.button_mask = MOUSE_BUTTON_MASK_RIGHT
	_inventer(e)


func _touche(code: Key, presse: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = presse
	_inventer(e)


func _inventer(e: InputEvent) -> void:
	e.device = APPAREIL_INVENTE
	Input.parse_input_event(e)


# ------------------------------------------------------------------ positions

## La souris, en pixels de la fenêtre.
func _souris_fenetre() -> Vector2:
	return Vector2(DisplayServer.mouse_get_position() - get_window().position)


## Une position de l'image (après mise à l'échelle) → en pixels de la fenêtre.
func _vers_fenetre(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _dessiner_curseur() -> void:
	if not mode_manette:
		return
	if _cadre_focus.has_area():
		_dessin.draw_rect(_cadre_focus.grow(3.0), Color(1, 0.85, 0.3), false, 3.0)
	# La flèche est dessinée dans l'image (mise à l'échelle) : on y ramène le curseur.
	var p := get_viewport().get_final_transform().affine_inverse() * _curseur
	var fleche := PackedVector2Array([p, p + Vector2(0, 22), p + Vector2(6, 17), p + Vector2(10, 26),
			p + Vector2(14, 24), p + Vector2(10, 15), p + Vector2(17, 15)])
	_dessin.draw_colored_polygon(fleche, Color.WHITE)
	fleche.append(p)
	_dessin.draw_polyline(fleche, Color.BLACK, 2.0)


# ------------------------------------------------------------------ pour les aides

## Les aides (conseils, objectifs, « Que faire ? ») parlent des touches du clavier. À la
## manette, on les remplace par les boutons : « B : fonder » devient « X : fonder ».
## [motif (expression régulière), remplacement]
const TRADUCTIONS := [
	["les flèches du clavier", "la croix directionnelle"],
	["Flèches ou glisser", "Croix ou glisser"],
	["\\btouche B\\b", "bouton X"], ["\\bsur B\\b", "sur X"], ["\\bB : ", "X : "],
	["\\btouche P\\b", "roue (Y) → Labourer"], ["\\bP ou L : ", "roue (Y) → Labourer : "], ["\\bP : ", "roue (Y) → Labourer : "],
	["\\btouche R\\b", "roue (Y) → Route"], ["\\bR : ", "roue (Y) → Route : "], ["\\(R : ", "(roue (Y) → Route : "],
	["\\bF : se fortifier", "roue (Y) → Fortifier"], ["appuie sur F\\b", "maintiens Y et choisis « Fortifier »"],
	["\\(F\\)", "(roue (Y) → Fortifier)"], ["\\bEntrée", "Start"],
	["\\bEspace\\b", "Y"], ["\\bW : plus tard", "roue (Y) : plus tard"],
	["\\(Échap : annuler\\)", "(B : annuler)"], ["puis cliquez", "puis A"],
	["\\bClic droit\\b", "L2"], ["\\bclic droit\\b", "L2"], ["\\(Échap\\)", "(bouton B)"],
	["\\bH : ", "Select : "],
]
var _expressions := []


func traduire(texte: String) -> String:
	if not mode_manette:
		return texte
	if _expressions.is_empty():
		for t in TRADUCTIONS:
			var r := RegEx.new()
			r.compile(t[0])
			_expressions.append([r, t[1]])
	for e in _expressions:
		texte = (e[0] as RegEx).sub(texte, e[1], true)
	return texte


## Le nom à montrer pour une touche du jeu : le bouton de la manette si on joue à la
## manette (« B » devient « X », « Entrée » devient « Start »…), la touche sinon.
func touche(clavier: String) -> String:
	if not mode_manette:
		return clavier
	return {"B": "X", "Entrée": "Start", "Espace": "Y", "P": "roue (Y)", "R": "roue (Y)", "H": "Select",
			"P ou L": "roue (Y)", "Échap": "B", "C": "R3", "G": "roue (Y)", "F": "roue (Y)", "S": "roue (Y)",
			"V": "roue (Y)", "E": "roue (Y)"}.get(clavier, clavier)
