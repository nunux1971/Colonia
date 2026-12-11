## La fenêtre des PARTIES ENREGISTRÉES : on y choisit l'emplacement où enregistrer (F5),
## ou la partie à charger (F9, et l'écran de titre).
##
## Une ligne par emplacement : « 3.  France · Printemps 1650 · 4 colonies, 37 habitants ·
## 14165 or   (le 2026-12-11 22:40) », avec un bouton pour l'effacer. L'emplacement
## « automatique » (le n° 0) n'apparaît que pour charger : le jeu l'écrit tout seul.
##
## Utilisation :  ChoixSauvegarde.ouvrir(parent, "enregistrer", func(n): …)
## (« action » reçoit le numéro de l'emplacement choisi.)
class_name ChoixSauvegarde
extends RefCounted


static func ouvrir(parent: Node, mode: String, action: Callable) -> void:
	var fenetre := AcceptDialog.new()
	fenetre.title = "Enregistrer la partie" if mode == "enregistrer" else "Charger une partie"
	fenetre.ok_button_text = "Annuler"
	fenetre.confirmed.connect(fenetre.queue_free)
	fenetre.canceled.connect(fenetre.queue_free)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 6)
	fenetre.add_child(pile)
	_remplir(pile, fenetre, mode, action)
	parent.add_child(fenetre)
	fenetre.popup_centered()


static func _remplir(pile: VBoxContainer, fenetre: AcceptDialog, mode: String, action: Callable) -> void:
	for enfant in pile.get_children():
		enfant.queue_free()
	var intro := Label.new()
	intro.text = ("Choisissez l'emplacement (une partie déjà enregistrée sera remplacée)." if mode == "enregistrer"
			else "Choisissez la partie à reprendre.")
	pile.add_child(intro)
	var premier := Sauvegarde.AUTOMATIQUE if mode == "charger" else 1
	for n in range(premier, Sauvegarde.NOMBRE_EMPLACEMENTS + 1):
		var resume := Sauvegarde.info(n)
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 6)
		var bouton := Button.new()
		bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bouton.custom_minimum_size = Vector2(760, 0)
		bouton.text = _texte(n, resume)
		# Pour charger, un emplacement vide ne sert à rien.
		bouton.disabled = mode == "charger" and resume.is_empty()
		if n == Sauvegarde.dernier_emplacement and not resume.is_empty():
			bouton.text += "   (la dernière)"
		bouton.pressed.connect(_choisir.bind(n, resume, fenetre, mode, action))
		ligne.add_child(bouton)
		if not resume.is_empty():
			var effacer := Button.new()
			effacer.text = "Effacer"
			effacer.tooltip_text = "Effacer cette partie enregistrée"
			effacer.pressed.connect(_effacer.bind(n, pile, fenetre, mode, action))
			ligne.add_child(effacer)
		pile.add_child(ligne)


static func _texte(n: int, resume: Dictionary) -> String:
	var nom := "Auto" if n == Sauvegarde.AUTOMATIQUE else "%d." % n
	if resume.is_empty():
		return "%s   (vide)" % nom
	var texte := "%s   %s · %s · %d colonie%s, %d habitant%s · %d or" % [nom, resume.get("nation", "?"),
			resume.get("date", "?"), int(resume.get("colonies", 0)), "s" if int(resume.get("colonies", 0)) > 1 else "",
			int(resume.get("habitants", 0)), "s" if int(resume.get("habitants", 0)) > 1 else "", int(resume.get("or", 0))]
	if String(resume.get("horodatage", "")) != "":
		texte += "   (le %s)" % String(resume["horodatage"]).replace("T", " ")
	return texte


static func _choisir(n: int, resume: Dictionary, fenetre: AcceptDialog, mode: String, action: Callable) -> void:
	if mode == "enregistrer" and not resume.is_empty():
		# On demande avant d'écraser une partie.
		var confirmer := ConfirmationDialog.new()
		confirmer.title = "Remplacer la partie ?"
		confirmer.dialog_text = "L'emplacement %d contient déjà une partie :\n%s\n\nLa remplacer ?" % [n, _texte(n, resume)]
		confirmer.ok_button_text = "Remplacer"
		confirmer.cancel_button_text = "Annuler"
		confirmer.confirmed.connect(func() -> void:
			confirmer.queue_free()
			fenetre.queue_free()
			action.call(n))
		confirmer.canceled.connect(confirmer.queue_free)
		fenetre.add_child(confirmer)
		confirmer.popup_centered()
		return
	fenetre.queue_free()
	action.call(n)


static func _effacer(n: int, pile: VBoxContainer, fenetre: AcceptDialog, mode: String, action: Callable) -> void:
	var confirmer := ConfirmationDialog.new()
	confirmer.title = "Effacer la partie ?"
	confirmer.dialog_text = "Effacer définitivement la partie de l'emplacement %s ?" % Sauvegarde.nom_emplacement(n)
	confirmer.ok_button_text = "Effacer"
	confirmer.cancel_button_text = "Annuler"
	confirmer.confirmed.connect(func() -> void:
		confirmer.queue_free()
		Sauvegarde.supprimer(n)
		_remplir(pile, fenetre, mode, action))
	confirmer.canceled.connect(confirmer.queue_free)
	fenetre.add_child(confirmer)
	confirmer.popup_centered()
