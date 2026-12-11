## Les RAPPORTS des conseillers et la COLONIZOPÉDIE (menu en haut de l'écran).
##
## Chaque rapport est une fenêtre avec un tableau. Les données viennent toutes du jeu
## (colonies, unités, Europe…) : ce fichier ne fait que les mettre en forme.
class_name Rapports
extends RefCounted

var jeu: Jeu
static var _icones: Texture2D


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu


# ================================================================== mise en forme

## Une fenêtre avec un texte d'introduction et un tableau (« entetes » : une ligne de
## titres ; « lignes » : des listes de cellules, texte ou icône de marchandise « @Bien »).
func fenetre(titre: String, intro: String, entetes: Array, lignes: Array) -> void:
	var f := AcceptDialog.new()
	f.title = titre
	f.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	f.add_child(pile)
	if intro != "":
		var l := Label.new()
		l.text = intro
		pile.add_child(l)
	if not entetes.is_empty():
		var defile := ScrollContainer.new()
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		var grille := GridContainer.new()
		grille.columns = entetes.size()
		grille.add_theme_constant_override("h_separation", 18)
		grille.add_theme_constant_override("v_separation", 4)
		defile.add_child(grille)
		for e in entetes:
			grille.add_child(_cellule(e, true))
		for ligne in lignes:
			for c in ligne:
				grille.add_child(_cellule(c, false))
		pile.add_child(defile)
		# Assez grand pour le tableau, mais jamais plus que l'écran.
		var ecran := jeu.get_viewport_rect().size
		defile.custom_minimum_size = Vector2(
				minf(ecran.x - 160, 60 + entetes.size() * 110), minf(ecran.y - 260, 40 + (lignes.size() + 1) * 26))
	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	jeu.add_child(f)
	f.popup_centered()


func _cellule(contenu: Variant, entete: bool) -> Control:
	var texte := str(contenu)
	if texte.begins_with("@"):                       # une icône de marchandise
		if _icones == null:
			_icones = load("res://assets/tuiles/marchandises.png")
		var morceau := AtlasTexture.new()
		morceau.atlas = _icones
		morceau.region = Rect2(Regles.indice_icone(texte.substr(1)) * 16, 0, 16, 16)
		var image := TextureRect.new()
		image.texture = morceau
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.custom_minimum_size = Vector2(32, 32)
		image.tooltip_text = texte.substr(1)
		image.mouse_filter = Control.MOUSE_FILTER_PASS
		return image
	var l := Label.new()
	l.text = texte
	if entete:
		l.add_theme_color_override("font_color", Color(0.55, 0.25, 0.05))
	return l


# ================================================================== rapports

## F1 : la case sous l'unité active (ou au centre de l'écran).
func terrain() -> void:
	var case: Vector2i = jeu.unite_active.case if jeu.unite_active else Vector2i((jeu.camera.position / RenduCarte.TAILLE).floor())
	var c := jeu.carte
	if not c.dans_la_carte(case.x, case.y):
		return
	var t: String = c.terrain_en(case.x, case.y)
	var lignes := PackedStringArray()
	lignes.append("Case (%d, %d) : %s" % [case.x, case.y, Regles.TERRAINS[t]["nom"]])
	if c.relief_en(case.x, case.y) == 2:
		lignes.append("Montagnes (déplacement très lent, bonne défense).")
	elif c.relief_en(case.x, case.y) == 1:
		lignes.append("Collines (déplacement lent, défense +50 %).")
	if c.foret_en(case.x, case.y):
		lignes.append("Forêt (bois et fourrures ; un pionnier peut la défricher).")
	var r := c.ressource_en(case.x, case.y)
	if r > 0:
		lignes.append("Ressource : %s (production de %s doublée)." % [Regles.RESSOURCES[r]["nom"],
				String(Regles.RESSOURCES[r]["bien"]).to_lower()])
	if c.route_en(case.x, case.y):
		lignes.append("Route (déplacement trois fois plus rapide).")
	if c.laboure_en(case.x, case.y):
		lignes.append("Terre labourée (plus de nourriture).")
	var v = jeu.amerindiens.proprietaire_terre(case)
	if v != null:
		lignes.append("Terres du %s." % v.titre().to_lower())
	var produits := PackedStringArray()
	var rendement := Regles.rendement_case(c, case.x, case.y)
	for bien in rendement:
		produits.append("%d %s" % [rendement[bien], String(bien).to_lower()])
	lignes.append("Un colon y produirait : %s." % (", ".join(produits) if not produits.is_empty() else "rien"))
	fenetre("Informations terrain", "\n".join(lignes), [], [])


## F2 : le conseiller religieux (croix, immigration).
func religieux() -> void:
	var e: Europe = jeu.europe
	var lignes := []
	var total := 0
	for col in jeu.colonies:
		var croix: int = col.rapport(jeu.carte)["prod"]["Croix"]
		total += croix
		lignes.append([col.nom, croix])
	var intro := "Croix accumulées : %d / %d. Production : %d par tour.\n" % [e.croix, e.seuil_croix(), total]
	if total > 0:
		intro += "Prochain immigrant dans %d tour(s) environ.\n" % ceili(float(maxi(0, e.seuil_croix() - e.croix)) / total)
	var candidats := PackedStringArray()
	for cand in e.candidats:
		var r := Europe.recrue(cand)
		candidats.append(Unite.nom_de(r[0], r[1]))
	intro += "Candidats au départ, sur les quais de %s : %s." % [Europe.port(), ", ".join(candidats)]
	fenetre("Conseiller religieux", intro, ["Colonie", "Croix par tour"], lignes)


## F4 : le conseiller du travail (qui fait quoi, où).
func travail() -> void:
	var compte := {}                 # nom du métier → [dans les colonies, sur la carte]
	for col in jeu.colonies:
		for h in col.habitants:
			var nom := h.nom()
			if not compte.has(nom):
				compte[nom] = [0, 0]
			compte[nom][0] += 1
	for u in jeu.unites:
		if u.est_navire() or u.type in ["chariot", "artillerie", "tresor"]:
			continue
		var nom := u.nom()
		if not compte.has(nom):
			compte[nom] = [0, 0]
		compte[nom][1] += 1
	var lignes := []
	var noms := compte.keys()
	noms.sort()
	for nom in noms:
		lignes.append([nom, compte[nom][0], compte[nom][1]])
	fenetre("Conseiller du travail", "Vos colons, par métier.", ["Métier", "Dans les colonies", "Sur la carte"], lignes)


## F5 : le conseiller économique (les entrepôts de chaque colonie).
func economie() -> void:
	var entetes: Array = ["Colonie"]
	for bien in Regles.MARCHANDISES:
		entetes.append("@" + bien)
	var lignes := []
	for col in jeu.colonies:
		var ligne: Array = [col.nom]
		for bien in Regles.MARCHANDISES:
			ligne.append(col.entrepot[bien])
		lignes.append(ligne)
	fenetre("Conseiller économique", "Trésor : %d pièces d'or   ·   Impôt : %d %%   ·   Survolez une icône pour son nom." % [
			jeu.europe.tresor, jeu.europe.impot], entetes, lignes)


## F6 : le conseiller des colonies.
func colonies() -> void:
	var lignes := []
	for col in jeu.colonies:
		var r := col.rapport(jeu.carte)
		var nourriture: int = r["net"]["Nourriture"]
		var projet := "—"
		if col.projet != "" and Regles.PROJETS.has(col.projet):
			projet = "%s (%d/%d)" % [Regles.PROJETS[col.projet]["nom"], col.marteaux, Regles.PROJETS[col.projet]["marteaux"]]
		var defenseurs := 0
		for u in jeu.unites_en(col.case):
			if u.est_militaire():
				defenseurs += 1
		var fort := Habitats.fort_de(col.construits)
		lignes.append([col.nom, col.population(), "%d %%%s" % [col.soutien(), "  (tories %+d)" % col.bonus_liberte() if col.bonus_liberte() < 0 else ""],
				"%+d" % nourriture, projet,
				fort.capitalize() if fort != "" else "—", defenseurs])
	fenetre("Conseiller des colonies", "", ["Colonie", "Habitants", "Liberté", "Nourriture", "Construction",
			"Défense", "Soldats"], lignes)


## F7 : le conseiller naval (où sont nos navires, et ce qu'ils transportent).
func naval() -> void:
	var lignes := []
	var e: Europe = jeu.europe
	for u in jeu.unites:
		if u.est_navire():
			var col := jeu.colonie_en(u.case)
			var lieu := ("à " + col.nom) if col else "en mer (%d, %d)" % [u.case.x, u.case.y]
			lignes.append([u.nom(), lieu, _cargaison(u)])
	for n in e.navires_au_port:
		lignes.append([n.nom(), "au port de %s" % Europe.port(), _cargaison(n)])
	for v in e.voyages:
		var n: Unite = v["navire"]
		lignes.append([n.nom(), "vers %s (%d tours)" % ["l'Europe" if v["vers"] == "europe" else "le Nouveau Monde", v["tours"]],
				_cargaison(n)])
	fenetre("Conseiller naval", "", ["Navire", "Où", "Cargaison"], lignes)


func _cargaison(u: Unite) -> String:
	var morceaux := PackedStringArray()
	for p in u.cargaison:
		morceaux.append(p.nom().to_lower())
	for c in u.marchandises:
		morceaux.append("%d %s" % [c["quantite"], String(c["bien"]).to_lower()])
	return ", ".join(morceaux) if not morceaux.is_empty() else "vide"


## Commerce : les prix de La Rochelle.
func prix() -> void:
	var e: Europe = jeu.europe
	var lignes := []
	for bien in Regles.MARCHANDISES:
		lignes.append(["@" + bien, bien, e.prix_vente(bien), e.prix_achat(bien), "BOYCOTT" if bien in e.boycotts else ""])
	fenetre("Prix du marché de %s" % Europe.port(), "Impôt du roi sur les ventes : %d %%." % e.impot,
			["", "Marchandise", "Vente", "Achat", ""], lignes)


## Commerce : les routes commerciales en service.
func routes() -> void:
	var lignes := []
	for u in jeu.unites + jeu.europe.navires_au_port:
		if u.route.is_empty():
			continue
		var etapes := PackedStringArray()
		for e in u.route["etapes"]:
			var lieu = e["lieu"]
			var nom: String = "Europe" if lieu is String else (jeu.colonie_en(lieu).nom if jeu.colonie_en(lieu) else "?")
			etapes.append("%s (charge : %s)" % [nom, ", ".join(e["charger"]) if not e["charger"].is_empty() else "rien"])
		lignes.append([u.nom(), "  ⇄  ".join(etapes)])
	fenetre("Routes commerciales", "Touche T sur un chariot ou un navire pour créer ou changer sa route.",
			["Unité", "Étapes"], lignes)


# ================================================================== Colonizopédie

func encyclopedie_unites() -> void:
	var lignes := []
	for type in Unite.TYPES:
		var t: Dictionary = Unite.TYPES[type]
		var force := ""
		if Regles.COMBAT.has(type):
			force = "%d / %d" % [Regles.COMBAT[type][0], Regles.COMBAT[type][1]]
		elif Regles.COMBAT_NAVAL.has(type):
			force = "%d / %d" % [Regles.COMBAT_NAVAL[type][0], Regles.COMBAT_NAVAL[type][1]]
		lignes.append([t["nom"], t["mouvements"], t.get("capacite", 0), force])
	fenetre("Colonizopédie : unités", "Attaque / défense. Un vétéran se bat 50 % mieux, l'armée continentale deux fois mieux.",
			["Unité", "Mouvements", "Cales", "Attaque / Défense"], lignes)


func encyclopedie_terrains() -> void:
	var lignes := []
	for t in Regles.TERRAINS:
		var d: Dictionary = Regles.TERRAINS[t]
		lignes.append([d["nom"], d["nourriture"], ("%d %s" % [d["quantite"], String(d["bien"]).to_lower()]) if d["bien"] != "" else "—"])
	fenetre("Colonizopédie : terrains", "Production d'un colon libre (sans forêt, sans labour).",
			["Terrain", "Nourriture", "Autre production"], lignes)


func encyclopedie_batiments() -> void:
	var lignes := []
	for cle in Regles.PROJETS:
		var p: Dictionary = Regles.PROJETS[cle]
		lignes.append([p["nom"], p["marteaux"], p.get("outils", 0), p.get("pop", 1), p.get("desc", "")])
	fenetre("Colonizopédie : constructions", "", ["Construction", "Marteaux", "Outils", "Habitants", "Effet"], lignes)


func encyclopedie_peres() -> void:
	var lignes := []
	for cle in Congres.PERES:
		var p: Dictionary = Congres.PERES[cle]
		lignes.append([p["nom"], p["domaine"], p["effet"], "au Congrès" if cle in jeu.congres.membres else ""])
	fenetre("Colonizopédie : pères fondateurs", "", ["Père fondateur", "Domaine", "Effet", ""], lignes)


func encyclopedie_ressources() -> void:
	var lignes := []
	for k in range(1, Regles.RESSOURCES.size()):
		var r: Dictionary = Regles.RESSOURCES[k]
		lignes.append(["@" + r["bien"], r["nom"], "Production de %s doublée ; on y apprend le métier deux fois plus vite." % String(r["bien"]).to_lower()])
	fenetre("Colonizopédie : ressources", "", ["", "Ressource", "Effet"], lignes)
