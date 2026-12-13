## Le REGISTRE DES UNITÉS (touche U, menu Rapports) : une nouveauté qui n'existe pas dans
## l'original. La liste de TOUTES les unités du joueur — sur la carte, aux portes d'une
## colonie, à bord d'un navire, au travail dans une colonie, en Europe ou en mer — avec
## leur lieu et leur état, un filtre par sorte d'unité, et un bouton pour y aller.
##
## « Voir » : une unité sur la carte devient l'unité active (la carte se centre sur elle) ;
## une unité dans une colonie (au travail ou aux portes) ouvre la colonie, où l'on peut
## l'équiper ; une unité en Europe ouvre l'écran d'Europe.
class_name RegistreUnites
extends RefCounted

## Les deux filtres fixes ; les autres sont fabriqués à chaque ouverture : UN filtre par
## sorte d'unité présente (« Bûcheron expert », « Chariot », « Caravelle »…), avec leur
## nombre. Ainsi les chariots sont à part des navires, les bûcherons à part des fermiers.
const TOUTES := ""
const INACTIVES := "__inactives__"

var jeu: Jeu
var _fenetre: AcceptDialog
var _grille: GridContainer
var _filtre := ""


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu


func ouvrir() -> void:
	_fenetre = AcceptDialog.new()
	_fenetre.title = "Registre des unités"
	_fenetre.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 8)
	var choix := OptionButton.new()
	var filtres := _filtres()
	for f in filtres:
		choix.add_item(f[0])
	var deja := filtres.map(func(f): return f[1]).find(_filtre)
	if deja < 0:
		_filtre = TOUTES
		deja = 0
	choix.selected = deja
	choix.item_selected.connect(func(i: int) -> void:
		_filtre = filtres[i][1]
		_remplir())
	pile.add_child(choix)
	var defile := ScrollContainer.new()
	defile.custom_minimum_size = Vector2(900, 480)
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grille = GridContainer.new()
	_grille.columns = 4
	_grille.add_theme_constant_override("h_separation", 16)
	_grille.add_theme_constant_override("v_separation", 4)
	_grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(_grille)
	pile.add_child(defile)
	_fenetre.add_child(pile)
	_fenetre.confirmed.connect(_fenetre.queue_free)
	_fenetre.canceled.connect(_fenetre.queue_free)
	jeu.add_child(_fenetre)
	_remplir()
	_fenetre.popup_centered()


## Les filtres : [texte affiché, valeur]. Toutes, inactives, puis chaque sorte (A → Z).
func _filtres() -> Array:
	var lignes := _lignes()
	var compte := {}
	var inactives := 0
	for l in lignes:
		compte[l[3]] = compte.get(l[3], 0) + 1
		if l[5]:
			inactives += 1
	var filtres := [["Toutes les unités (%d)" % lignes.size(), TOUTES],
			["Unités qui ne font rien (%d)" % inactives, INACTIVES]]
	var sortes := compte.keys()
	sortes.sort()
	for sorte in sortes:
		filtres.append(["%s (%d)" % [sorte, compte[sorte]], sorte])
	return filtres


## Chaque ligne : [nom, lieu, état, sorte (pour le filtre), action « Voir », inactive ?].
## La sorte, c'est le nom de l'unité (« Bûcheron expert », « Chariot »…).
func _lignes() -> Array:
	var lignes := []
	for u in jeu.unites:
		var lieu := ""
		var voir: Callable
		if u.est_a_bord():
			lieu = "à bord : %s" % u.transporteur.nom().to_lower()
			voir = _voir_sur_carte.bind(u.transporteur)
		else:
			var c := jeu.colonie_en(u.case)
			lieu = "aux portes de %s" % c.nom if c else "case %d, %d" % [u.case.x, u.case.y]
			voir = _ouvrir_colonie.bind(c) if c else _voir_sur_carte.bind(u)
		var etat := u.texte_ordres()
		# « Ne fait rien » : sur la carte (pas à bord), sans aucun ordre ni travail.
		var inactive := etat == "" and not u.est_a_bord()
		if etat == "":
			etat = "mouvements : %s" % u.texte_mouvements() if u.mouvements_restants > 0 else "a joué"
		if u.est_navire() or u.type == "chariot":
			var charge := u.capacite() - u.places_libres()
			etat += "   · %d / %d cales" % [charge, u.capacite()]
		lignes.append([u.nom(), lieu, etat, u.nom(), voir, inactive])
	for c in jeu.colonies:
		for h in c.habitants:
			var poste := "au travail"
			if h.poste == "batiment":
				poste = c.nom_batiment(h.batiment).to_lower()
			elif h.poste == "case":
				poste = "aux champs : %s" % String(h.bien).to_lower()
			lignes.append([h.nom(), c.nom, poste, h.nom(), _ouvrir_colonie.bind(c), false])
	for u in jeu.europe.quais:
		lignes.append([u.nom(), "quais d'Europe", "attend un navire", u.nom(), jeu.ouvrir_europe, false])
	for u in jeu.europe.navires_au_port:
		lignes.append([u.nom(), "port d'Europe", "%d / %d cales" % [u.capacite() - u.places_libres(), u.capacite()],
				u.nom(), jeu.ouvrir_europe, false])
	for v in jeu.europe.voyages:
		var navire: Unite = v["navire"]
		lignes.append([navire.nom(), "en mer", "vers %s : %d tour%s" % ["l'Europe" if v["vers"] == "europe" else "le Nouveau Monde",
				v["tours"], "s" if int(v["tours"]) > 1 else ""], navire.nom(), Callable(), false])
	return lignes


func _remplir() -> void:
	for enfant in _grille.get_children():
		enfant.queue_free()
	for titre in ["Unité", "Lieu", "État", ""]:
		var l := Label.new()
		l.text = titre
		l.add_theme_color_override("font_color", Color(0.45, 0.25, 0.1))
		_grille.add_child(l)
	var n := 0
	for ligne in _lignes():
		if _filtre == INACTIVES and not ligne[5]:
			continue
		if _filtre != TOUTES and _filtre != INACTIVES and ligne[3] != _filtre:
			continue
		n += 1
		for k in 3:
			var l := Label.new()
			l.text = ligne[k]
			l.custom_minimum_size.x = [230, 280, 270][k]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_grille.add_child(l)
		var action: Callable = ligne[4]
		if action.is_valid():
			var voir := Button.new()
			voir.text = "Voir"
			voir.pressed.connect(func() -> void:
				_fenetre.queue_free()
				action.call())
			_grille.add_child(voir)
		else:
			_grille.add_child(Control.new())
	_fenetre.title = "Registre des unités — %d" % n


func _voir_sur_carte(u: Unite) -> void:
	if not u in jeu.unites:
		return
	jeu.selectionner(u)
	jeu.camera.position = u.position


func _ouvrir_colonie(c: Colonie) -> void:
	if c in jeu.colonies:
		jeu.ouvrir_colonie(c)
