## Une FENÊTRE DE CHOIX : une liste de gros boutons, l'un sous l'autre. C'est ainsi que la
## colonie et le port d'Europe se jouent sans glisser-déposer (à la manette surtout, mais
## la souris s'en sert aussi : un clic sur un bouton).
##
## À la manette (voir manette.gd) : la croix ou le stick montent et descendent dans la
## liste, A choisit, B revient en arrière. Un choix peut ouvrir une autre liste (choisir un
## colon, puis son poste) : B referme seulement la dernière.
##
##   FenetreListe.ouvrir(parent, "Titre", "Une phrase d'aide", [
##       ["Texte du bouton", action (Callable), "détail facultatif (infobulle)"],
##       ["Un choix impossible", Callable(), "pourquoi"],    # grisé
##   ])
class_name FenetreListe
extends AcceptDialog

## La liste ouverte en dernier (celle que la manette commande), ou null.
static var active: FenetreListe = null

var _boutons: Array[Button] = []
var _index := -1
var _defile: ScrollContainer
## La liste qui était active avant celle-ci (on y revient en la refermant).
var _precedente: FenetreListe = null


static func ouvrir(parent: Node, titre_fenetre: String, intro: String, options: Array) -> FenetreListe:
	var f := FenetreListe.new()
	f.title = titre_fenetre
	f.ok_button_text = "Retour  (%s)" % Manette.touche("Échap")
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 8)
	if intro != "":
		var aide := Label.new()
		aide.text = intro
		aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		aide.custom_minimum_size.x = 640
		pile.add_child(aide)
	f._defile = ScrollContainer.new()
	f._defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 4)
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f._defile.add_child(liste)
	pile.add_child(f._defile)
	for o in options:
		var b := Button.new()
		b.text = o[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(640, 44)
		b.add_theme_font_size_override("font_size", 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if o.size() > 2 and String(o[2]) != "":
			b.tooltip_text = o[2]
		var action: Callable = o[1]
		if action.is_valid():
			b.pressed.connect(f._choisir.bind(action))
		else:
			b.disabled = true
		var numero := f._boutons.size()
		b.focus_entered.connect(func() -> void: f._index = numero)
		liste.add_child(b)
		f._boutons.append(b)
	if options.is_empty():
		var vide := Label.new()
		vide.text = "(rien à proposer ici)"
		liste.add_child(vide)
	f.add_child(pile)
	f.confirmed.connect(f.fermer)
	f.canceled.connect(f.fermer)
	parent.add_child(f)
	f._defile.custom_minimum_size = Vector2(660, mini(520, 48 * maxi(1, options.size()) + 8))
	f._precedente = active
	active = f
	f.popup_centered()
	f._aller_a.call_deferred(f._premier_possible())
	return f


## Le premier bouton qu'on peut choisir (-1 : aucun).
func _premier_possible() -> int:
	for i in _boutons.size():
		if not _boutons[i].disabled:
			return i
	return -1


## Manette : monter (-1) ou descendre (+1) dans la liste, en sautant les choix grisés.
func deplacer(sens: int) -> void:
	if _boutons.is_empty():
		return
	var i := _index
	for essai in _boutons.size():
		i = wrapi(i + sens, 0, _boutons.size())
		if not _boutons[i].disabled:
			_aller_a(i)
			return


func _aller_a(i: int) -> void:
	if i < 0 or i >= _boutons.size() or not is_instance_valid(_boutons[i]):
		return
	_index = i
	_boutons[i].grab_focus()
	_defile.ensure_control_visible(_boutons[i])


## Manette : A choisit le bouton en surbrillance.
func valider() -> void:
	if _index >= 0 and _index < _boutons.size() and not _boutons[_index].disabled:
		_boutons[_index].pressed.emit()


func _choisir(action: Callable) -> void:
	fermer()
	action.call_deferred()        # une fois la fenêtre refermée (elle peut en ouvrir une autre)


func fermer() -> void:
	if active == self:
		active = _precedente if is_instance_valid(_precedente) else null
	hide()
	queue_free()
