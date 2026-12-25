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
	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	jeu.add_child(f)
	if not entetes.is_empty():
		# La fenêtre est dans l'arbre : la police est connue, on peut MESURER le tableau
		# (plutôt que deviner sa taille). Assez grand pour tout montrer, mais jamais plus
		# que l'écran : au-delà, la molette (ou les barres) fait défiler.
		var defile: ScrollContainer = pile.get_child(pile.get_child_count() - 1)
		var besoin: Vector2 = defile.get_child(0).get_minimum_size()
		var ecran := jeu.get_viewport_rect().size
		# + 20 : la place de la barre de défilement verticale (sinon elle cache la fin
		# des lignes et fait apparaître une barre horizontale inutile).
		defile.custom_minimum_size = Vector2(minf(ecran.x - 120, besoin.x + 20), minf(ecran.y - 240, besoin.y))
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
		lignes.append("Forêt (bois et fourrures ; un pionnier peut la défricher, et y découvrir parfois du tabac, du coton, de la canne ou un filon).")
	var r := c.ressource_en(case.x, case.y)
	if r > 0:
		if c.ressource_sous_foret(case.x, case.y):
			lignes.append("Ressource : %s, cachée sous la forêt : un pionnier doit défricher pour la cultiver (puis production de %s doublée)." % [
					Regles.RESSOURCES[r]["nom"], String(Regles.RESSOURCES[r]["bien"]).to_lower()])
		else:
			lignes.append("Ressource : %s (production de %s doublée)." % [Regles.RESSOURCES[r]["nom"],
					String(Regles.RESSOURCES[r]["bien"]).to_lower()])
	match c.fleuve_en(case.x, case.y):
		1: lignes.append("Rivière : déplacement trois fois plus rapide le long de l'eau ; +1 nourriture et +1 aux autres productions.")
		2: lignes.append("Grand fleuve : déplacement trois fois plus rapide le long de l'eau ; +2 nourriture et +1 aux autres productions.")
	if c.route_en(case.x, case.y):
		lignes.append("Route : déplacement trois fois plus rapide, et +1 à la production hors nourriture (+2 si la case est labourée ou porte une ressource).")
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
				"%+d" % Gouvernement.satisfaction(col), "%+d" % nourriture, projet,
				fort.capitalize() if fort != "" else "—", defenseurs])
	fenetre("Conseiller des colonies", "Impôt colonial : %d %%   ·   touche O pour le régler." % jeu.gouvernement.impot,
			["Colonie", "Habitants", "Liberté", "Satisfaction", "Nourriture", "Construction",
			"Défense", "Soldats"], lignes)


## F7 : le conseiller naval (où sont nos navires, et ce qu'ils transportent).
## Le CONSEILLER MILITAIRE, comme dans l'original : pour chaque colonie, ses défenses, ses
## soldats et ce qui la menace ; en tête, les guerres en cours.
func militaire() -> void:
	var intro := PackedStringArray()
	var guerres := PackedStringArray()
	for nation in Regles.nations_rivales():
		var e: Dictionary = jeu.rivaux.etat[nation]
		if e["rencontre"] and not e["elimine"] and e["posture"] == "guerre":
			guerres.append(jeu.rivaux.nom_peuple(nation))
	intro.append("En guerre contre : %s." % (", ".join(guerres) if not guerres.is_empty() else "personne"))
	if jeu.independance.en_guerre():
		intro.append("Guerre d'indépendance : armée royale encore en Europe : %s." % jeu.independance.texte_armee())
	var en_campagne := 0
	for u in jeu.unites:
		if u.est_militaire() and jeu.colonie_en(u.case) == null:
			en_campagne += 1
	intro.append("Unités militaires hors des colonies : %d." % en_campagne)
	var lignes := []
	for col in jeu.colonies:
		var soldats := 0
		var artillerie := 0
		var fortifies := 0
		for u in jeu.unites_en(col.case):
			if u.type == "artillerie":
				artillerie += 1
			elif u.est_militaire():
				soldats += 1
			if u.est_militaire() and u.fortifie:
				fortifies += 1
		lignes.append([col.nom, col.nom_defense() if col.nom_defense() != "" else "aucune",
				soldats, artillerie, fortifies, _menaces(col)])
	fenetre("Conseiller militaire", "\n".join(intro),
			["Colonie", "Défense", "Soldats", "Artillerie", "Fortifiés", "Menaces"], lignes)


## Ce qui menace une colonie : guerriers sur le sentier de la guerre, troupes ennemies
## proches, tribus en colère dans les environs.
func _menaces(col: Colonie) -> String:
	var m := PackedStringArray()
	var guerriers := 0
	for b in jeu.amerindiens.braves:
		if b.hostile and maxi(absi(b.case.x - col.case.x), absi(b.case.y - col.case.y)) <= 5:
			guerriers += 1
	if guerriers > 0:
		m.append("%d guerrier%s" % [guerriers, "s" if guerriers > 1 else ""])
	var ennemis := 0
	for u in jeu.unites_rivales:
		var hostile: bool = u.proprietaire == "roi" or (jeu.rivaux.etat.has(u.proprietaire)
				and jeu.rivaux.etat[u.proprietaire]["posture"] == "guerre")
		if hostile and maxi(absi(u.case.x - col.case.x), absi(u.case.y - col.case.y)) <= 4:
			ennemis += 1
	if ennemis > 0:
		m.append("%d unité%s ennemie%s" % [ennemis, "s" if ennemis > 1 else "", "s" if ennemis > 1 else ""])
	for v in jeu.amerindiens.villages:
		if v.alarme >= 50 and maxi(absi(v.case.x - col.case.x), absi(v.case.y - col.case.y)) <= 6:
			m.append("%s %s" % [v.nom_tribu(), Regles.humeur(v.alarme)])
			break
	return ", ".join(m) if not m.is_empty() else "—"


func pantheon() -> void:
	Pantheon.ouvrir(jeu)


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

## La page des unités, illustrée : chaque unité avec son dessin, ce qu'elle sait faire et
## où la mettre au travail. Les sections : [titre, [entrées]] ; une entrée :
## [type, spécialité, texte]. Le type « @Outils » désigne une icône de marchandise,
## « guerrier » le dessin d'un guerrier amérindien.
const PAGES_UNITES := [
	["Les navires", [
		["caravelle", "", "Le navire du début : ses cales prennent marchandises ou passagers. Lent et sans canon : évitez les corsaires."],
		["marchand", "", "Le cheval de trait du commerce entre l'Europe et vos colonies côtières."],
		["galion", "", "Le plus grand navire de commerce, et le seul qui peut embarquer un convoi de trésor."],
		["corsaire", "", "Rapide et armé : il attaque les navires étrangers sans déclarer la guerre."],
		["fregate", "", "Le navire de guerre : forte attaque et défense. Elle protège vos routes maritimes."],
		["vaisseau", "", "Le vaisseau de ligne de la marine royale : il arrive avec l'armée du roi pendant la guerre d'indépendance. On ne peut pas l'acheter."],
	]],
	["Les unités de terre", [
		["chariot", "", "Transporte des marchandises par la terre, entre les colonies (touche T : route commerciale automatique). Se construit dans une colonie (40 marteaux)."],
		["soldat", "", "Un colon armé de 50 mousquets. Fortifiez-le (F) dans une colonie pour la défendre, ou attaquez avec. Vaincu, il redevient colon."],
		["dragon", "", "Un soldat à cheval (50 mousquets + 50 chevaux) : 4 mouvements, la meilleure unité terrestre. Vaincu, il redevient soldat."],
		["artillerie", "", "Très forte en attaque et pour défendre une colonie, mais fragile en rase campagne. Se construit dans une colonie qui a une armurerie (192 marteaux, 40 outils) ou s'achète en Europe."],
		["tresor", "", "L'or d'une cité oubliée ou conquise. Amenez-le dans une colonie côtière : le roi le transporte (contre une part), ou un galion l'emporte en Europe."],
		["guerrier", "", "Guerrier amérindien. Avec 25 mousquets, sa tribu a des guerriers armés ; avec 25 chevaux, des guerriers montés. Achetez les terres, respectez les villages : la paix vaut mieux."],
	]],
	["Les colons : où les placer", [
		["colon", "", "Colon libre : il fait tout, sans être expert. Sur une case, aux champs ; dans un bâtiment, il produit le taux normal. Il peut apprendre un métier dans un village amérindien ou à l'école."],
		["colon", "serviteur", "Serviteur sous contrat : bon aux champs, moins bon dans les ateliers (2/3). À l'école, il devient colon libre."],
		["colon", "criminel", "Petit criminel : à mettre aux champs ; dans un atelier, il ne produit qu'un tiers. À l'école, il devient serviteur."],
		["colon", "converti", "Converti (venu d'une mission) : +1 aux champs, à la pêche, aux fourrures et aux plantations. À garder sur les cases, pas dans les ateliers."],
		["pionnier", "pionnier", "Pionnier expert : défriche, laboure (P ou L) et trace des routes (R) deux fois plus vite. Ne le mettez pas dans la colonie : il travaille sur la carte."],
		["eclaireur", "eclaireur", "Éclaireur expert : tire le meilleur des rumeurs et des ruines, parle aux chefs. Explorez avec lui (clic droit → exploration automatique)."],
		["soldat", "veteran", "Soldat vétéran : se bat 50 % mieux. Gardez-le armé, fortifié dans une colonie. Pendant la guerre d'indépendance, il peut devenir armée continentale."],
		["soldat", "continental", "Armée continentale : se bat deux fois mieux. Elle naît des vétérans fortifiés, après la déclaration d'indépendance."],
	]],
	["Les experts des champs (sur les cases autour de la colonie)", [
		["colon", "fermier", "Fermier : +2 de nourriture sur une case de terre. Prairies et plaines, labourées si possible."],
		["colon", "pecheur", "Pêcheur : +2 de nourriture sur une case d'eau (il faut des docks). Les bancs de poissons sont idéaux."],
		["colon", "bucheron", "Bûcheron : double le bois d'une case de forêt. Le bois devient marteaux chez le charpentier."],
		["colon", "trappeur", "Trappeur : double les fourrures d’une case de forêt (encore mieux sur du gibier abondant). Un savoir du Nouveau Monde : on ne le trouve pas en Europe, on l'apprend chez les Amérindiens ou au collège."],
		["colon", "mineur", "Mineur : double le minerai des collines et des montagnes. Le minerai devient outils à la forge."],
		["colon", "argentier", "Mineur d'argent : double l'argent d'une montagne ; sur un filon d'argent, c'est la fortune."],
		["colon", "sucrier", "Planteur de canne : double le sucre (savanes et marécages)."],
		["colon", "tabaculteur", "Planteur de tabac : double le tabac (herbages)."],
		["colon", "cotonnier", "Planteur de coton : double le coton (plaines et prairies)."],
	]],
	["Les maîtres artisans (dans les bâtiments de la colonie)", [
		["colon", "charpentier", "Maître charpentier : chez le charpentier, bois → marteaux, deux fois plus vite. Il fait avancer les constructions."],
		["colon", "forgeron", "Maître forgeron : à la forge, minerai → outils, deux fois plus vite."],
		["colon", "armurier", "Maître armurier : à l'armurerie, outils → mousquets, deux fois plus vite."],
		["colon", "distillateur", "Maître distillateur : à la distillerie, sucre → rhum."],
		["colon", "tabagiste", "Maître tabagiste : chez le tabagiste, tabac → cigares."],
		["colon", "tisserand", "Maître tisserand : à l'atelier de tissage, coton → tissu."],
		["colon", "pelletier", "Maître fourreur : chez le fourreur, fourrures → manteaux."],
		["colon", "homme_etat", "Homme d'État : à l'hôtel de ville, il produit des cloches (pères fondateurs, soutien à l'indépendance)."],
		["colon", "predicateur", "Prédicateur : à la chapelle ou l'église, des croix (plus d'immigrants). Envoyé dans un village, il y fonde une mission."],
	]],
	["L'équipement (aux portes d'une colonie, cliquez sur l'unité)", [
		["@Outils", "", "Outils : de 20 à 100 font d'un colon un pionnier. Chaque travail (défricher, labourer, route) en consomme 20."],
		["@Mousquets", "", "Mousquets : 50 font d'un colon un soldat, d'un éclaireur un dragon."],
		["@Chevaux", "", "Chevaux : 50 font d'un colon un éclaireur, d'un soldat un dragon. Avec 2 chevaux et de la nourriture en trop, le troupeau grandit."],
		["colon", "", "Rendre l'équipement : l'unité redevient colon, et outils, mousquets ou chevaux retournent à l'entrepôt de la colonie."],
	]],
]


func encyclopedie_unites() -> void:
	var f := AcceptDialog.new()
	f.title = "Colonizopédie : unités"
	f.ok_button_text = "Fermer"
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 6)
	var intro := Label.new()
	intro.text = ("Attaque / défense entre parenthèses. Un vétéran se bat 50 % mieux, l'armée continentale deux fois mieux.\n" +
			"Un expert produit le double dans son métier ; à défaut, un colon libre fait l'affaire.")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = 760
	pile.add_child(intro)
	for section in PAGES_UNITES:
		var titre := Label.new()
		titre.text = section[0]
		titre.add_theme_color_override("font_color", Color(0.55, 0.25, 0.05))
		pile.add_child(HSeparator.new())
		pile.add_child(titre)
		for entree in section[1]:
			pile.add_child(_fiche_unite(entree[0], entree[1], entree[2]))
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.add_child(pile)
	f.add_child(defile)
	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	jeu.add_child(f)
	var ecran := jeu.get_viewport_rect().size
	defile.custom_minimum_size = Vector2(pile.get_minimum_size().x + 20, minf(ecran.y - 240, pile.get_minimum_size().y))
	f.popup_centered()


## Une fiche : le dessin (agrandi ×2, net), le nom et ses chiffres, puis le texte.
func _fiche_unite(type: String, specialite: String, texte: String) -> Control:
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 14)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.custom_minimum_size = Vector2(64, 64)
	image.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var nom := ""
	var chiffres := ""
	if type.begins_with("@"):                       # une marchandise d'équipement
		if _icones == null:
			_icones = load("res://assets/tuiles/marchandises.png")
		var morceau := AtlasTexture.new()
		morceau.atlas = _icones
		morceau.region = Rect2(Regles.indice_icone(type.substr(1)) * 16, 0, 16, 16)
		image.texture = morceau
		nom = type.substr(1)
	elif type == "guerrier":
		var morceau := AtlasTexture.new()
		morceau.atlas = load("res://assets/tuiles/guerrier.png")
		morceau.region = Rect2(0, 0, Brave.TAILLE, Brave.TAILLE)
		image.texture = morceau
		nom = "Guerrier amérindien"
		chiffres = "2 mouvements (4 monté)  ·  force 1, +1 armé, +1 monté"
	else:
		image.texture = Unite.sprite(type, specialite)
		nom = Unite.nom_de(type, specialite)
		if specialite in ["serviteur", "criminel", "converti", "fermier", "pecheur", "bucheron", "trappeur",
				"mineur", "argentier", "sucrier", "tabaculteur", "cotonnier", "charpentier", "forgeron",
				"armurier", "distillateur", "tabagiste", "tisserand", "pelletier", "homme_etat", "predicateur"]:
			nom = Regles.SPECIALITES[specialite]["nom"]
		var t: Dictionary = Unite.TYPES[type]
		var morceaux := PackedStringArray()
		morceaux.append("%d mouvement%s" % [t["mouvements"], "s" if t["mouvements"] > 1 else ""])
		if t.has("capacite"):
			morceaux.append("%d cales" % t["capacite"])
		var force: Array = Regles.COMBAT.get(type, Regles.COMBAT_NAVAL.get(type, []))
		if not force.is_empty() and (force[0] > 0 or type != "colon"):
			var facteur: float = Regles.BONUS_COMBAT.get(specialite, 1.0)
			morceaux.append("(%s / %s)" % [_force(force[0] * facteur), _force(force[1] * facteur)])
		if Europe.FORMATION.has(specialite) and type == "colon":
			morceaux.append("formé en Europe : %d or" % Europe.FORMATION[specialite])
		elif Europe.NAVIRES_A_VENDRE.has(type):
			morceaux.append("en Europe : %d or" % Europe.NAVIRES_A_VENDRE[type])
		chiffres = "  ·  ".join(morceaux)
	ligne.add_child(image)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 0)
	var titre := Label.new()
	titre.text = nom if chiffres == "" else "%s   —   %s" % [nom, chiffres]
	titre.add_theme_color_override("font_color", Color(0.35, 0.18, 0.05))
	colonne.add_child(titre)
	var explication := Label.new()
	explication.text = texte
	explication.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explication.custom_minimum_size.x = 680
	# Le texte prend toute la largeur de la fiche (comme la ligne du nom au-dessus).
	explication.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.add_child(explication)
	ligne.add_child(colonne)
	return ligne


## 1.5 → « 1,5 » ; 2.0 → « 2 ».
func _force(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else String.num(x, 1).replace(".", ",")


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


## Les règles du jeu, en clair : une page pour tout ce qui ne tient pas dans un tableau.
const REGLES_DU_JEU := [
	["Le calendrier", "Un tour par an jusqu'en 1600, puis deux (printemps et automne). La partie s'arrête en 1850."],
	["Fils de la Liberté", "Les cloches (hôtel de ville, imprimerie, journal, hommes d'État) font grandir le soutien à l'indépendance. À 50 % de soutien, chaque travailleur produit +1 ; à 100 %, +2."],
	["Impôt colonial", "Touche O : de 0 à 30 % (10 % au départ). Il ne rapporte pas d'or : c'est un levier. Léger, il rend les colons heureux et attire les immigrants ; lourd, il les mécontente, mais fait sonner des cloches pour l'indépendance (« pas de taxation sans représentation ») : 1 par habitant et par tour à 20 %, 2 à 30 %. Un impôt élevé demande aussi plus de croix pour chaque immigrant (+40 % à 30 %, −20 % à 0 %). À ne pas confondre avec l'impôt du roi, prélevé sur les ventes en Europe."],
	["Satisfaction", "De −3 à +3 dans chaque colonie : impôt colonial (+2 à 0 %, 0 à 10 %, −1 à 20 %, −2 à 30 %), liberté (+1 à 50 % de rebelles), tories trop nombreux (−1). Chaque point donne +10 % de production (sauf la nourriture) et 10 % de nourriture en moins pour un nouveau colon. À −3, grève ou départ d'un colon."],
	["Tories", "Les colons fidèles au roi. Au-delà d'un seuil (6 en Conquistador, de 10 à 4 selon la difficulté), chaque travailleur produit 1 de moins ; au-delà du double, 2 de moins. Il faut des cloches !"],
	["Filons d'argent", "Un filon d'argent (la ressource) finit par s'épuiser : après 60 tours d'exploitation, il disparaît. La montagne donne encore un peu d'argent, sans le bonus du filon."],
	["Embuscade", "Une unité qui attaque depuis une forêt ou des collines frappe 25 % plus fort ; depuis une montagne, 50 %. Pas contre une colonie ni un village, protégés par leurs murs. (Le défenseur, lui, profite toujours du terrain où il se trouve.)"],
	["Forts et forteresses", "Leurs canons tirent, à la fin de chaque tour, sur un navire ennemi voisin : navire d'une nation en guerre avec vous, corsaire, flotte du roi. Chaque artillerie de la colonie renforce le tir. Touché, le navire coule ou s'enfuit."],
	["Capitales amérindiennes", "Chaque tribu a une capitale (un panache de plumes rouge et or) : plus de guerriers, une défense ×1,5, plus d'or et plus de terres. Si elle tombe, toute la tribu se soumet : sa colère retombe et chaque village vous verse un tribut."],
	["Fleuves", "Une rivière ou un grand fleuve se suit trois fois plus vite qu'une case ordinaire, comme une route. Une rivière donne +1 nourriture et +1 à chaque autre production de la case ; un grand fleuve, +2 nourriture et +1 au reste. Une colonie au bord d'un fleuve en profite."],
	["Routes", "Une route rend les déplacements trois fois plus rapides, et ajoute +1 à tout ce que la case produit sauf la nourriture ; +2 si la case est aussi labourée ou porte une ressource (coton, tabac, bois…)."],
	["Élevage", "À partir de 2 chevaux, le troupeau grandit quand la colonie a de la nourriture en trop : au plus 1 poulain par tranche de 10 chevaux (+1), chacun mange 1 de nourriture, jamais plus de la moitié du surplus."],
	["Enseignement", "École : fermier, pêcheur, bûcheron, mineur, charpentier. Collège : planteurs, trappeur, mineur d'argent, artisans, éclaireur, pionnier, vétéran. Université : homme d'État, prédicateur, armée continentale. Un élève tous les 6 tours : criminel → serviteur → colon libre → expert."],
	["Villages amérindiens", "Ils instruisent les colons libres et les serviteurs (pas les criminels). Une tribu inquiète vient parfois exiger un tribut : céder l'apaise, refuser l'irrite."],
	["Guerriers armés et montés", "Une tribu qui possède 25 mousquets a des guerriers armés ; 25 chevaux, des guerriers montés (deux fois plus rapides). Ils les achètent, les pillent, ou les prennent à nos soldats vaincus."],
	["Trésors", "Une cité oubliée ou une grande cité conquise donne un convoi de trésor. Dans une colonie côtière, le roi l'emporte en Europe contre la moitié (rien avec Cortés) ; un galion le vend en Europe, impôt déduit."],
	["Équiper une unité", "Aux portes d'une colonie, cliquez sur une unité : 50 mousquets font un soldat, 50 chevaux un éclaireur (ou un dragon d'un soldat), des outils un pionnier. On peut aussi rendre l'équipement, ou oublier sa spécialité."],
	["Ordres", "Clic droit sur une case : activer, fortifier, sentinelle, annuler les ordres, route commerciale. Charger un navire ou un chariot annule ses ordres."],
	["Indépendance", "Il faut 50 % de soutien. Le roi ferme ses ports et envoie son armée par vagues, avec ses vaisseaux de ligne. Les colonies acquises à la cause se défendent 50 % mieux. À 1 500 cloches sonnées pendant la guerre, une puissance étrangère intervient à nos côtés."],
	["Sauvegardes", "F5 : enregistrer dans un des 8 emplacements. F9 : charger. Une sauvegarde automatique est faite tous les 5 tours."],
]


## Le GUIDE DU DÉBUTANT : la partie pas à pas, des premiers colons à l'indépendance.
const PREMIERS_PAS := [
	["1. Le but du jeu", "Fonder des colonies dans le Nouveau Monde, les faire grandir et prospérer, puis gagner l'indépendance contre le roi. Sinon, la partie s'arrête en 1850 et on compte les points."],
	["2. La traversée", "Votre navire porte vos premiers colons. Déplacez-le vers la côte avec les flèches, ou faites-le glisser à la souris. Quand toutes vos unités ont joué, appuyez sur Entrée (ou sur « Fin du tour »)."],
	["3. Débarquer et fonder", "Contre la côte, glissez le navire sur une case de terre : les colons descendent. Choisissez une case AU BORD DE LA MER, avec des prairies ou des plaines autour (pour manger), et appuyez sur B : votre première colonie est née."],
	["4. Faire travailler les colons", "Cliquez sur la colonie. Glissez chaque colon sur une case autour (nourriture, bois, fourrures…) ou dans un bâtiment (charpentier, forge…). Surveillez la nourriture : quand il y en a assez, un nouveau colon naît ; s'il en manque, c'est la famine."],
	["5. Construire", "Dans l'écran de la colonie, choisissez ce que vous voulez construire. Les chantiers avancent avec des marteaux : un bûcheron coupe le bois, un colon chez le charpentier en fait des marteaux. Certains bâtiments demandent aussi des outils."],
	["6. Explorer", "L'éclaireur (le colon à cheval) va vite : il visite les villages amérindiens et fouille les ruines (trésors, colons, savoirs). Clic droit sur lui → « exploration automatique » : il explore tout seul."],
	["7. Commercer avec l'Europe", "Dans la colonie, glissez des marchandises de l'entrepôt vers le navire. Envoyez-le en haute mer (l'eau bleu foncé) : il part pour l'Europe (touche E pour y aller). Là, glissez les marchandises vers le marché pour les vendre, et achetez outils, chevaux, mousquets ou de nouveaux colons."],
	["8. Aménager le terrain", "Un colon qui prend 20 outils ou plus devient pionnier. Sur la carte : P pour défricher une forêt ou labourer un champ (plus de nourriture), R pour tracer une route."],
	["9. Les Amérindiens", "Restez en bons termes : achetez leurs terres plutôt que de les prendre, faites du commerce. Un colon peut apprendre un métier dans un village ; un prédicateur peut y fonder une mission. En colère, ils attaquent."],
	["10. Se défendre", "Un colon avec 50 mousquets devient soldat (avec 50 chevaux en plus : dragon). Laissez-le dans la colonie et appuyez sur F pour le fortifier. Construisez une palissade."],
	["11. Vers l'indépendance", "Un homme d'État à l'hôtel de ville produit des cloches : elles attirent des pères fondateurs (de puissants avantages) et donnent envie de liberté. À 50 % de soutien, déclarez l'indépendance (touche D), puis battez l'armée du roi."],
	["12. Si vous êtes bloqué", "Laissez la souris immobile sur un élément : une infobulle explique ce que c'est et ce qu'on peut en faire. Sous l'unité active, à droite, quelques lignes disent quoi faire. H : toutes les touches. Menu Jeu → « Revoir tous les conseils »."],
]


func premiers_pas() -> void:
	_page_texte("Premiers pas : le guide du débutant", PREMIERS_PAS)


func encyclopedie_regles() -> void:
	_page_texte("Colonizopédie : règles du jeu", REGLES_DU_JEU)


## Une page de texte : des paragraphes [titre, texte], dans une fenêtre qui défile.
func _page_texte(titre_page: String, paragraphes: Array) -> void:
	var f := AcceptDialog.new()
	f.title = titre_page
	f.ok_button_text = "Fermer"
	var defile := ScrollContainer.new()
	var ecran := jeu.get_viewport_rect().size
	defile.custom_minimum_size = Vector2(minf(ecran.x - 160, 980), minf(ecran.y - 220, 700))
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 10)
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(pile)
	for r in paragraphes:
		var titre := Label.new()
		titre.text = r[0]
		titre.add_theme_color_override("font_color", Color(0.55, 0.25, 0.05))   # comme les en-têtes
		pile.add_child(titre)
		var texte := Label.new()
		texte.text = r[1]
		# Retour à la ligne automatique : le texte suit la largeur de la fenêtre.
		texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pile.add_child(texte)
	f.add_child(defile)
	f.confirmed.connect(f.queue_free)
	f.canceled.connect(f.queue_free)
	jeu.add_child(f)
	f.popup_centered()


func encyclopedie_ressources() -> void:
	var lignes := []
	for k in range(1, Regles.RESSOURCES.size()):
		var r: Dictionary = Regles.RESSOURCES[k]
		lignes.append(["@" + r["bien"], r["nom"], "Production de %s doublée ; on y apprend le métier deux fois plus vite." % String(r["bien"]).to_lower()])
	fenetre("Colonizopédie : ressources", "", ["", "Ressource", "Effet"], lignes)
