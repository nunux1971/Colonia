## Les AMÉRINDIENS : les villages des huit tribus, leur humeur, leurs cadeaux et leurs raids.
##
## Repris de la version Python :
##   - environ 54 villages répartis sur le continent ; chacun prend la tribu de la région
##     la plus proche (Iroquois au nord-est, Aztèques au Mexique, Incas dans les Andes…) ;
##   - chaque village a une COLÈRE (alarme, de 0 à 100) : elle monte quand nos colonies
##     s'installent tout près, quand on les menace ou les attaque ; elle redescend avec le temps ;
##   - amicaux, ils offrent parfois des vivres à nos colonies ; hostiles, ils lancent des RAIDS ;
##   - on les VISITE en entrant dans le village (voir Jeu.visiter_village) :
##       · un éclaireur parle au chef (terres révélées, cadeau… ou mort s'ils sont hostiles) ;
##       · un colon libre apprend leur savoir et devient un spécialiste ;
##       · un soldat ou un dragon exige un tribut, ou attaque le village ;
##       · un prédicateur y fonde une MISSION (ils s'apaisent, des convertis nous rejoignent) ;
##       · un navire chargé COMMERCE avec un village du bord de mer ;
##   - les cases autour des villages sont leurs TERRES : pour y fonder une colonie ou y faire
##     travailler un colon, il faut les acheter… ou les prendre, au risque de les fâcher ;
##   - des BRAVES se promènent autour des villages et apportent parfois des cadeaux.
class_name Amerindiens
extends RefCounted

var jeu: Jeu
var villages: Array[Village] = []
var braves: Array[Brave] = []
## Les tribus déjà rencontrées (une fenêtre de premier contact s'affiche pour chacune).
var rencontrees: Array[String] = []
var contacts_a_annoncer: Array[String] = []
## Les raids du dernier tour : le jeu les affiche dans une fenêtre, c'est important.
var alertes: Array[String] = []
## Une EXIGENCE du dernier tour (comme dans l'original, un chef inquiet vient réclamer des
## marchandises ou de l'or à une colonie) : {"village", "colonie", "bien", "quantite"}
## (bien == "" : de l'or). Le jeu pose la question au joueur ; vide s'il n'y en a pas.
var exigence := {}
var _hasard := RandomNumberGenerator.new()


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	_hasard.randomize()


# ================================================================== début de partie

## Place les villages sur la carte, au hasard mais pas n'importe où :
## sur la terre ferme (ni banquise ni montagne), à au moins 4 cases les uns des autres,
## à plus de 7 cases du point d'arrivée du joueur.
func generer() -> void:
	var carte := jeu.carte
	# Le nombre de villages dépend de la surface de TERRE (une carte haute n'est pas plus
	# peuplée qu'une carte basse) : un village pour 40 cases de terre, environ 50 à 60 en « Normal ».
	var nombre := _cases_de_terre(carte) / 40
	var candidates: Array[Vector2i] = []
	for y in range(2, carte.hauteur - 2):
		for x in carte.largeur:
			var v := Vector2i(x, y)
			if not carte.est_eau(x, y) and carte.terrain_en(x, y) != "arctique" \
					and carte.relief_en(x, y) < 2 and _distance(v, carte.depart) > 7 and not _pres_d_une_colonie(v):
				candidates.append(v)
	# shuffle() mélange le tableau : on prend ensuite les cases dans cet ordre au hasard.
	candidates.shuffle()
	var places: Array[Vector2i] = []
	for v in candidates:
		var trop_pres := false
		for autre in places:
			if _distance(v, autre) < 4:
				trop_pres = true
				break
		if not trop_pres:
			places.append(v)
			if places.size() >= nombre:
				break

	# Chaque tribu reçoit à peu près le même nombre de villages : au plus « plafond ».
	var plafond := places.size() / Regles.TRIBUS.size() + 2
	var compte := {}
	for tribu in Regles.TRIBUS:
		compte[tribu] = 0
	# On attribue les villages du nord au sud (sort_custom : tri avec notre propre règle).
	places.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y)
	for i in places.size():
		var tribu := _tribu_pour(places[i], i, places.size(), compte, plafond)
		compte[tribu] += 1
		var v := Village.new(places[i], tribu)
		_preparer(v)
		ajouter_village(v)
	designer_capitales()
	attribuer_terres()


## Une CAPITALE par tribu : le village le plus proche du cœur de sa région (à défaut, le
## premier). Elle a deux guerriers de plus et un trésor plus gros. (Aussi appelée au
## chargement d'une partie d'avant les capitales.)
func designer_capitales() -> void:
	var regions := jeu.carte.regions_tribus
	for tribu in Regles.TRIBUS:
		var siens := villages.filter(func(v: Village) -> bool: return v.tribu == tribu)
		if siens.is_empty() or siens.any(func(v: Village) -> bool: return v.capitale):
			continue
		var choisi: Village = siens[0]
		if regions.has(tribu):
			var coeur: Vector2 = regions[tribu]
			for v in siens:
				if Vector2(v.case).distance_to(coeur) < Vector2(choisi.case).distance_to(coeur):
					choisi = v
		choisi.capitale = true
		choisi.braves += 2
		choisi.tresor = choisi.tresor * 3 / 2
		choisi.tresor_max = choisi.tresor_max * 3 / 2
		choisi.queue_redraw()


## Les terres de chaque village : les cases de terre ferme dans son rayon (1, ou 2 pour
## une cité), sauf celles déjà prises par un autre village ou par une colonie.
## Les petits villages choisissent d'abord, sinon les cités prendraient tout.
func attribuer_terres() -> void:
	var prises := {}
	for v in villages:
		prises[v.case] = true
	for c in jeu.colonies + jeu.colonies_rivales:
		prises[c.case] = true
		for h in c.habitants:
			if h.poste == "case":
				prises[c.case + Vector2i(h.dx, h.dy)] = true
	var par_rayon := villages.duplicate()
	par_rayon.sort_custom(func(a: Village, b: Village) -> bool: return Village.GENRES[a.genre]["terres"] < Village.GENRES[b.genre]["terres"])
	for v in par_rayon:
		v.terres.clear()
		var r: int = Village.GENRES[v.genre]["terres"] + (1 if v.capitale else 0)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var w: Vector2i = v.case + Vector2i(dx, dy)
				if jeu.carte.dans_la_carte(w.x, w.y) and not jeu.carte.est_eau(w.x, w.y) and not prises.has(w):
					v.terres.append(w)
					prises[w] = true


## Vrai si une colonie (à nous ou à un rival) est à 2 cases ou moins. Utile quand on crée
## les villages dans une partie déjà commencée (sauvegarde d'avant les Amérindiens).
func _pres_d_une_colonie(case: Vector2i) -> bool:
	for c in jeu.colonies + jeu.colonies_rivales:
		if _distance(c.case, case) <= 2:
			return true
	return false


## La tribu d'un village : celle de la région la plus proche (parmi les trois plus proches,
## la première qui n'a pas atteint son plafond). Sans régions connues (vieille carte), on
## découpe simplement la carte en bandes du nord au sud.
func _tribu_pour(case: Vector2i, rang: int, total: int, compte: Dictionary, plafond: int) -> String:
	var regions := jeu.carte.regions_tribus
	var tribus: Array = Regles.TRIBUS.keys()
	if regions.is_empty():
		return tribus[mini(tribus.size() - 1, rang * tribus.size() / total)]
	# Distance « en degrés » : la carte couvre 110° de longitude en largeur et 130° de latitude
	# en hauteur ; une case ne fait donc pas le même nombre de degrés dans les deux sens.
	# (Le 0.8 : un degré de longitude est un peu plus court que de latitude à nos latitudes.)
	var echelle := Vector2(110.0 / jeu.carte.largeur * 0.8, 130.0 / jeu.carte.hauteur)
	var centre := Vector2(case) + Vector2(0.5, 0.5)
	tribus.sort_custom(func(a: String, b: String) -> bool: return _ecart_region(centre, regions[a], echelle) < _ecart_region(centre, regions[b], echelle))
	for tribu in tribus.slice(0, 3):
		if compte[tribu] < plafond:
			return tribu
	return tribus[0]


static func _ecart_region(centre: Vector2, region: Vector2, echelle: Vector2) -> float:
	return ((centre - region) * echelle).length()


## Ce que le village enseigne, produit et désire, selon le terrain qui l'entoure.
func _preparer(v: Village) -> void:
	var carte := jeu.carte
	var savoirs: Array[String] = []
	var cultures: Array[String] = []
	for d in Colonie.VOISINES:
		var w: Vector2i = v.case + d
		if not carte.dans_la_carte(w.x, w.y):
			continue
		var terrain := carte.terrain_en(w.x, w.y)
		if carte.est_eau(w.x, w.y):
			savoirs.append("pecheur")
		elif carte.relief_en(w.x, w.y) == 2:
			savoirs.append("argentier" if v.genre == "ville" else "mineur")
		elif carte.relief_en(w.x, w.y) == 1:
			savoirs.append("mineur")
		elif carte.foret_en(w.x, w.y):
			savoirs.append_array(["trappeur", "bucheron"])
		else:
			var bien: String = Regles.TERRAINS[terrain]["bien"]
			var planteur: String = {"Sucre": "sucrier", "Tabac": "tabaculteur", "Coton": "cotonnier"}.get(bien, "fermier")
			savoirs.append(planteur)
			if bien in ["Sucre", "Tabac", "Coton"]:
				cultures.append(bien)
			if terrain == "plaine":
				savoirs.append("fermier")
	v.competence = savoirs[_hasard.randi_range(0, savoirs.size() - 1)] if not savoirs.is_empty() else "fermier"
	match v.genre:
		"ville":
			v.produit = "Argent" if _hasard.randf() < 0.5 else (_au_hasard(cultures) if not cultures.is_empty() else "Coton")
		"camp":
			v.produit = "Fourrures"
		_:
			v.produit = _au_hasard(cultures) if not cultures.is_empty() and _hasard.randf() < 0.6 else "Fourrures"
	# Trois désirs différents : on mélange la liste et on garde les trois premiers.
	var envies: Array = Regles.DESIRS_INDIENS.duplicate()
	envies.shuffle()
	v.desirs.clear()
	for bien in envies.slice(0, 3):
		v.desirs.append(bien)
	var bornes: Array = Village.GENRES[v.genre]["or"]
	v.tresor = _hasard.randi_range(bornes[0], bornes[1])
	v.tresor_max = v.tresor
	v.alarme = _hasard.randi_range(0, 8)


func _au_hasard(liste: Array) -> Variant:
	return liste[_hasard.randi_range(0, liste.size() - 1)]


## Le village entre dans la scène (dans le conteneur Villages, sous le brouillard).
func ajouter_village(v: Village) -> void:
	villages.append(v)
	jeu.conteneur_villages.add_child(v)


func retirer_village(v: Village) -> void:
	villages.erase(v)
	for b in braves.duplicate():
		if b.village == v:
			retirer_brave(b)
	v.queue_free()


func ajouter_brave(b: Brave) -> void:
	braves.append(b)
	jeu.conteneur_villages.add_child(b)


func retirer_brave(b: Brave) -> void:
	braves.erase(b)
	b.queue_free()


# ================================================================== questions

func village_en(case: Vector2i) -> Village:
	for v in villages:
		if v.case == case:
			return v
	return null


## Un village à « distance » cases ou moins (ou null).
func village_proche(case: Vector2i, distance: int) -> Village:
	for v in villages:
		if _distance(v.case, case) <= distance:
			return v
	return null


func brave_en(case: Vector2i) -> Brave:
	for b in braves:
		if b.case == case:
			return b
	return null


## Le village à qui appartient cette case (ou null).
func proprietaire_terre(case: Vector2i) -> Village:
	# Avec Peter Minuit au Congrès, les Amérindiens cèdent leurs terres : plus aucune case
	# n'est « à eux » pour le joueur (ni question, ni case interdite dans la colonie).
	if Congres.a("minuit"):
		return null
	for v in villages:
		if case in v.terres:
			return v
	return null


## Toutes les terres indiennes : { case: "Iroquois", … } (pour l'écran de colonie).
func terres_indiennes() -> Dictionary:
	var toutes := {}
	if Congres.a("minuit"):
		return toutes                  # Peter Minuit : toutes les cases sont libres
	for v in villages:
		for w in v.terres:
			toutes[w] = v.nom_tribu()
	return toutes


func cases_des_villages() -> Array[Vector2i]:
	var liste: Array[Vector2i] = []
	for v in villages:
		liste.append(v.case)
	return liste


## Distance « de roi » (comme aux échecs) : le plus grand des deux écarts.
## Le nombre de cases de terre de la carte (hors banquise).
static func _cases_de_terre(carte: DonneesCarte) -> int:
	var n := 0
	for y in carte.hauteur:
		for x in carte.largeur:
			if not carte.est_eau(x, y) and carte.terrain_en(x, y) != "arctique":
				n += 1
	return n


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


# ================================================================== colère et contacts

## Change la colère d'un village (« n » peut être négatif pour l'apaiser) ;
## « tribu_entiere » : les autres villages de la même tribu l'apprennent aussi.
func ajouter_alarme(v: Village, n: float, tribu_entiere := 0.0) -> void:
	v.alarme = clampf(v.alarme + n, 0.0, 100.0)
	if tribu_entiere != 0.0:
		for autre in villages:
			if autre.tribu == v.tribu and autre != v:
				autre.alarme = clampf(autre.alarme + tribu_entiere, 0.0, 100.0)


## Une unité du joueur arrive sur « case » : les villages voisins sont rencontrés.
func verifier_contact(case: Vector2i) -> void:
	for v in villages:
		if _distance(v.case, case) <= 1:
			rencontrer(v.tribu)


func rencontrer(tribu: String) -> void:
	if tribu in rencontrees:
		return
	rencontrees.append(tribu)
	contacts_a_annoncer.append(tribu)


func nombre_de_villages(tribu: String) -> int:
	var n := 0
	for v in villages:
		if v.tribu == tribu:
			n += 1
	return n


# ================================================================== tour des Amérindiens

## Ce qui arrive à une de nos colonies pendant le tour des Amérindiens (un converti, un
## cadeau) : [colonie, texte]. Le jeu les met dans la fenêtre « Nouvelles des colonies »,
## pour qu'elles ne passent pas inaperçues.
var nouvelles_colonies: Array = []


## Un tour de jeu. Renvoie les nouvelles à afficher ; les raids vont aussi dans « alertes ».
func tour() -> Array[String]:
	var nouvelles: Array[String] = []
	nouvelles_colonies.clear()
	for v in villages.duplicate():
		# Nos colonies à 3 cases ou moins les inquiètent ; le temps les apaise.
		var proches := 0
		for c in jeu.colonies:
			if _distance(c.case, v.case) <= 3:
				proches += 1
		# Une mission apaise un peu plus vite. La difficulté et l'atout de la France
		# (coopération) changent la vitesse à laquelle monte leur colère.
		var facteur: float = Regles.reglage("colere") * (0.5 if Regles.joueur == "france" else 1.0)
		var apaisement := 1.0
		if v.mission:
			apaisement = 2.0 if Congres.a("brebeuf") else 1.5
		ajouter_alarme(v, mini(proches, 3) * 0.6 * facteur - apaisement)
		# Le trésor du village se reconstitue lentement.
		v.tresor = mini(v.tresor_max, v.tresor + maxi(1, v.tresor_max / 60))
		# Les chevaux se multiplient (il en faut au moins deux…).
		if v.chevaux >= 2 and v.chevaux < 200 and _hasard.randf() < 0.5:
			v.chevaux += maxi(1, v.chevaux / 25)
		if not v.tribu in rencontrees:
			continue
		# Amicaux : un cadeau de temps en temps à la colonie la plus proche.
		if v.alarme < 20 and _hasard.randf() < 0.015:
			var amie := _colonie_la_plus_proche(v.case, 6)
			if amie:
				var bien: String = _au_hasard(["Nourriture", "Nourriture", v.produit])
				var n := _hasard.randi_range(2, 6) * 10
				amie.entrepot[bien] += n
				var cadeau := "Les %s offrent %d %s à %s en signe d'amitié." % [v.nom_tribu(), n, bien.to_lower(), amie.nom]
				nouvelles.append(cadeau)
				nouvelles_colonies.append([amie, cadeau])
		# Hostiles : des guerriers partent sur le sentier de la guerre vers nos colonies.
		elif v.alarme >= 75 and Regles.reglage_ou("raids", true) and _hasard.randf() < 0.1 \
				and _colonie_la_plus_proche(v.case, 8) != null:
			var guerriers := 0
			for i in _hasard.randi_range(1, 2 if v.genre == "camp" else 3):
				var depart := _case_libre_autour(v.case, v)
				if depart == Vector2i(-1, -1):
					break
				var b := Brave.new(v, depart)
				b.hostile = true
				ajouter_brave(b)
				guerriers += 1
			if guerriers > 0:
				var texte := "Des guerriers %s prennent le sentier de la guerre !" % v.nom_tribu()
				nouvelles.append(texte)
				alertes.append(texte)
		# Inquiets (sans être encore sur le sentier de la guerre) : le chef vient exiger
		# un tribut d'une de nos colonies voisines. Une seule exigence par tour.
		if v.alarme >= 40 and v.alarme < 75 and exigence.is_empty() and Regles.reglage_ou("raids", true) \
				and _hasard.randf() < 0.02:
			var visee := _colonie_la_plus_proche(v.case, 6)
			if visee:
				exigence = _preparer_exigence(v, visee)
		# Une mission convertit parfois un habitant, qui rejoint une de nos colonies.
		if v.mission and _hasard.randf() < (0.05 if Congres.a("brebeuf") else 0.025):
			var accueil := _colonie_la_plus_proche(v.case, 10)
			if accueil:
				jeu.creer_unite("colon", accueil.case, "converti")
				var arrivee := ("Un converti de la mission des %s arrive aux portes de %s : mettez-le aux champs " +
						"(+1 nourriture, fourrures, sucre, tabac, coton).") % [v.nom_tribu(), accueil.nom]
				nouvelles.append(arrivee)
				nouvelles_colonies.append([accueil, arrivee])
	nouvelles.append_array(_tour_des_braves())
	return nouvelles


func _colonie_la_plus_proche(case: Vector2i, distance_max: int) -> Colonie:
	var meilleure: Colonie = null
	var meilleure_distance := distance_max + 1
	for c in jeu.colonies:
		var d := _distance(c.case, case)
		if d < meilleure_distance:
			meilleure = c
			meilleure_distance = d
	return meilleure


## Des guerriers attaquent une colonie. Les soldats et la palissade aident à les repousser.
## Un guerrier attaque une colonie. Le meilleur défenseur se présente (sinon les colons,
## comme contre les Européens) ; le guerrier a une force de 1, ×1,5 en attaque.
## Renvoie le récit. S'il perd, le guerrier est tué.
func _assaut(b: Brave, c: Colonie) -> String:
	EffetCombat.jouer(jeu, c.case)
	var v := b.village
	var defenseur: Unite = null
	var d := 1.0 * c.defense()
	for u in jeu.unites_en(c.case):
		var p := Combat.puissance(jeu, u, false, c.case)
		if u.est_militaire() and p > d:
			defenseur = u
			d = p
	var a := 1.5 * b.force()
	var debut := "Des %s %s (%.1f) attaquent %s (%.1f) : " % [b.nom(true), v.nom_tribu(), a, c.nom, d]
	if _hasard.randf() >= a / (a + d):
		_perte_du_brave(b)
		retirer_brave(b)
		ajouter_alarme(v, -5)
		return debut + "ils sont repoussés !"
	if defenseur != null:
		# Le défenseur est vaincu (il recule d'un cran) ; la colonie est pillée quand même.
		var prise := _prise_de_guerre(v, defenseur)
		return debut + Combat.vaincu(jeu, defenseur) + prise + " " + _raid(v, c)
	return debut + _raid(v, c)


## Ce que les guerriers font d'une colonie où ils ont percé : pillage, incendie, victime.
func _raid(v: Village, c: Colonie) -> String:
	# Le raid réussit : leur colère retombe un peu (ils se sont vengés)…
	ajouter_alarme(v, -20)
	var r := _hasard.randf()
	var biens: Array[String] = []
	for bien in c.entrepot:
		if c.entrepot[bien] > 0:
			biens.append(bien)
	if r < 0.4 and not biens.is_empty():
		var bien: String = _au_hasard(biens)
		var n := maxi(1, c.entrepot[bien] * _hasard.randi_range(30, 60) / 100)
		c.entrepot[bien] -= n
		if bien == "Chevaux":
			v.chevaux += n
		elif bien == "Mousquets":
			v.mousquets += n
		return "Des guerriers %s pillent %s et emportent %d %s !" % [v.nom_tribu(), c.nom, n, bien.to_lower()]
	if r < 0.65 and jeu.europe.tresor > 0:
		var n := mini(400, maxi(1, jeu.europe.tresor / 10))
		jeu.europe.tresor -= n
		return "Des guerriers %s pillent %s et volent %d pièces d'or !" % [v.nom_tribu(), c.nom, n]
	if r < 0.85 and c.marteaux > 0:
		c.marteaux = 0
		return "Des guerriers %s incendient le chantier de %s !" % [v.nom_tribu(), c.nom]
	if c.habitants.size() > 1:
		c.habitants.remove_at(_hasard.randi_range(0, c.habitants.size() - 1))
		c.queue_redraw()
		return "Un raid des %s sur %s fait une victime parmi les colons !" % [v.nom_tribu(), c.nom]
	return "Des guerriers %s sèment la panique à %s." % [v.nom_tribu(), c.nom]


# ================================================================== visites

## Un éclaireur parle au chef. Renvoie le compte rendu.
## Petite divergence avec l'original : l'éclaireur EXPERT n'est jamais tué et rapporte
## de plus beaux cadeaux (il connaît les usages).
func parler_au_chef(u: Unite, v: Village) -> String:
	v.parle = true
	var expert := u.specialite == "eclaireur"
	var r := _hasard.randf()
	ajouter_alarme(v, -3)
	if v.alarme >= 70 and r < 0.3 and not expert:
		jeu.retirer_unite(u)
		return "Les %s, hostiles, ont tué votre éclaireur !" % v.nom_tribu()
	if r < 0.35:
		jeu.brouillard.reveler(v.case, 7)
		return "Le chef vous raconte les légendes de ses ancêtres : les terres alentour vous sont révélées."
	if r < (0.85 if expert else 0.7):
		var cadeau := _hasard.randi_range(5, 30) * (25 if v.genre == "ville" else 10)
		if expert:
			cadeau = cadeau * 3 / 2
		jeu.europe.tresor += cadeau
		return "Le chef vous offre un présent de %d pièces d'or." % cadeau
	return "Le chef vous écoute poliment, sans plus."


## Un colon libre vit parmi eux et apprend leur savoir : il devient un spécialiste.
func instruire(u: Unite, v: Village) -> String:
	u.specialite = v.competence
	v.instruit = true
	ajouter_alarme(v, -5)
	u.queue_redraw()
	return "Le colon vit plusieurs saisons parmi les %s et devient %s !" % [v.nom_tribu(),
			String(Regles.SPECIALITES[v.competence]["nom"]).to_lower()]


## Un soldat ou un dragon exige un tribut : de l'or s'ils ont peur, leur colère sinon.
func exiger_tribut(_u: Unite, v: Village) -> String:
	if v.alarme < 50 and _hasard.randf() < 0.55:
		var montant := maxi(20, v.tresor / 4)
		v.tresor -= mini(v.tresor, montant)
		jeu.europe.tresor += montant
		ajouter_alarme(v, 15, 3)
		return "Intimidés, les %s vous remettent %d pièces d'or." % [v.nom_tribu(), montant]
	ajouter_alarme(v, 25, 5)
	return "Les %s refusent avec mépris. Leur colère grandit." % v.nom_tribu()


## Attaque d'un village. Il faut plusieurs victoires (ses braves) pour le détruire.
func attaquer(u: Unite, v: Village) -> String:
	EffetCombat.jouer(jeu, v.case, u.type == "artillerie")
	var a := Combat.puissance(jeu, u, true, u.case) * _bonus_conquete()
	var d: float = v.defense() * (1.25 if v.alarme >= 50 else 1.0)
	# Des braves armés et montés défendent bien mieux leur village.
	if v.mousquets >= Brave.EQUIPEMENT:
		d *= 1.5
	if v.chevaux >= Brave.EQUIPEMENT:
		d *= 1.25
	u.mouvements_restants = 0
	u.fortifie = false
	u.queue_redraw()
	ajouter_alarme(v, 40, 15)
	var debut := "%s (%.1f) attaque le %s (%.1f) : " % [u.nom(), a, v.titre().to_lower(), d]
	if _hasard.randf() >= a / (a + d):
		# Défaite : comme contre les Européens, l'unité recule d'un cran (et perd ses galons).
		var prise := _prise_de_guerre(v, u)
		return debut + "défaite ! " + Combat.vaincu(jeu, u) + prise
	var texte := debut + "victoire ! "
	if u.est_militaire() and u.specialite == "" and _hasard.randf() < 0.2:
		u.specialite = "veteran"
		u.queue_redraw()
		texte += "(Il gagne ses galons de vétéran !) "
	# Sepúlveda : les vaincus sont « soumis », et l'un d'eux nous rejoint comme converti.
	if Congres.a("sepulveda") and _hasard.randf() < 0.5:
		jeu.creer_unite("colon", u.case, "converti")
		texte += "Un converti des %s rejoint nos rangs. " % v.nom_tribu()
	v.braves -= 1
	# Le brave tombé emporte ses armes et son cheval.
	v.mousquets = maxi(0, v.mousquets - Brave.EQUIPEMENT)
	v.chevaux = maxi(0, v.chevaux - Brave.EQUIPEMENT)
	if v.braves > 0:
		return texte + "Les braves reculent ; il en reste %d." % v.braves
	# Le village est détruit : on trouve de l'or dans les ruines, la tribu crie vengeance.
	var bornes: Array = Village.GENRES[v.genre]["butin"]
	var butin := _hasard.randi_range(bornes[0], bornes[1])
	if Congres.a("cortes"):
		butin = butin * 3 / 2
	retirer_village(v)
	# La CAPITALE tombe : le reste de la tribu, terrifié, se soumet (sa colère retombe),
	# et chaque village paie un tribut. Ailleurs, la tribu crie vengeance (plus bas).
	if v.capitale:
		var tribut := 0
		for autre in villages:
			if autre.tribu == v.tribu:
				autre.alarme = maxf(0.0, autre.alarme - 50.0)
				var part := autre.tresor / 2
				autre.tresor -= part
				tribut += part
		jeu.europe.tresor += tribut
		if v.genre == "ville":
			jeu.creer_tresor(v.case, butin)
			return texte + ("La capitale des %s tombe ! Un convoi de trésor de %d pièces d'or est à vous. " +
					"Terrifiée, toute la tribu se soumet et vous verse %d pièces d'or.") % [v.nom_tribu(), butin, tribut]
		jeu.europe.tresor += butin
		return texte + ("La capitale des %s tombe : %d pièces d'or dans les ruines. Terrifiée, toute la tribu " +
				"se soumet et vous verse %d pièces d'or de tribut.") % [v.nom_tribu(), butin, tribut]
	if v.genre == "ville":
		# Une grande cité (Aztèques, Incas) : son or part en convoi de trésor.
		jeu.creer_tresor(v.case, butin)
		for autre in villages:
			if autre.tribu == v.tribu:
				ajouter_alarme(autre, 30)
		return texte + "La %s tombe ! Un convoi de trésor de %d pièces d'or est à vous : ramenez-le à une colonie côtière. Toute la tribu des %s crie vengeance." \
				% [v.titre().to_lower(), butin, v.nom_tribu()]
	jeu.europe.tresor += butin
	for autre in villages:
		if autre.tribu == v.tribu:
			ajouter_alarme(autre, 30)
	return texte + "Le %s est détruit. Vous trouvez %d pièces d'or dans les ruines. Toute la tribu des %s crie vengeance." \
			% [v.titre().to_lower(), butin, v.nom_tribu()]


# ================================================================== terres

## Acheter une case de leurs terres. Renvoie un message ; « » si l'achat a réussi.
func acheter_terre(case: Vector2i) -> String:
	var v := proprietaire_terre(case)
	if v == null:
		return ""
	var prix := v.prix_terre()
	if jeu.europe.tresor < prix:
		return "Pas assez d'or pour acheter ces terres (%d pièces)." % prix
	jeu.europe.tresor -= prix
	v.tresor += prix
	v.terres.erase(case)
	ajouter_alarme(v, -2)
	return ""


## Prendre une case de force : c'est gratuit, mais toute la tribu s'en souvient.
func prendre_terre(case: Vector2i) -> void:
	var v := proprietaire_terre(case)
	if v == null:
		return
	v.terres.erase(case)
	ajouter_alarme(v, 20, 6)


# ================================================================== missions

## Un prédicateur s'installe au village : la mission les apaise et convertit des habitants.
func fonder_mission(u: Unite, v: Village) -> String:
	v.mission = true
	v.queue_redraw()
	ajouter_alarme(v, -15)
	jeu.retirer_unite(u)
	return "Le prédicateur fonde une mission chez les %s. Avec le temps, des convertis rejoindront nos colonies." \
			% v.nom_tribu()


# ================================================================== commerce

## Ce qu'un village offre pour « n » unités d'un bien : bien plus que l'Europe pour ce
## qu'il désire (surtout son premier désir), presque rien pour ce qu'il produit lui-même.
## Il ne peut pas payer plus que son trésor, et il paie moins quand il est fâché.
func offre(v: Village, bien: String, n: int) -> int:
	var base := maxi(1, jeu.europe.prix_vente(bien))
	var facteur := 1.0
	if not v.desirs.is_empty() and bien == v.desirs[0]:
		facteur = 2.5
	elif bien in v.desirs:
		facteur = 2.0
	elif bien == v.produit:
		facteur = 0.3
	return clampi(int(n * base * facteur * (1.0 - v.alarme / 200.0)), 0, v.tresor)


## Prix de 100 unités de ce que produit le village (un peu moins cher qu'en Europe).
func prix_produit(v: Village) -> int:
	return Europe.CALE * maxi(1, jeu.europe.prix_vente(v.produit)) * 6 / 10


func vendre(navire: Unite, v: Village, i: int) -> String:
	var cale: Dictionary = navire.marchandises[i]
	var bien: String = cale["bien"]
	var n: int = cale["quantite"]
	var prix := offre(v, bien, n)
	if prix <= 0:
		return "Les %s n'ont plus d'or à vous offrir." % v.nom_tribu()
	navire.marchandises.remove_at(i)
	navire.queue_redraw()
	_recevoir(v, bien, n)
	v.tresor -= prix
	jeu.europe.tresor += prix
	ajouter_alarme(v, -4)
	# Un désir satisfait est parfois remplacé par un autre.
	if bien in v.desirs and _hasard.randf() < 0.5:
		v.desirs.erase(bien)
		var autres: Array = Regles.DESIRS_INDIENS.filter(func(b: String) -> bool: return not b in v.desirs and b != bien)
		v.desirs.append(_au_hasard(autres))
	return "Vente aux %s : %d %s pour %d pièces d'or." % [v.nom_tribu(), n, bien.to_lower(), prix]


func acheter(navire: Unite, v: Village) -> String:
	var prix := prix_produit(v)
	if jeu.europe.tresor < prix:
		return "Pas assez d'or (%d pièces)." % prix
	if navire.place_pour(v.produit) < Europe.CALE:
		return "Il faut une cale vide."
	navire.charger(v.produit, Europe.CALE)
	jeu.europe.tresor -= prix
	v.tresor += prix
	ajouter_alarme(v, -2)
	return "Achat de %d %s aux %s pour %d pièces d'or." % [Europe.CALE, v.produit.to_lower(), v.nom_tribu(), prix]


## Offrir une cale en cadeau : la colère du village (et un peu de la tribu) retombe.
func offrir(navire: Unite, v: Village, i: int) -> String:
	var cale: Dictionary = navire.marchandises[i]
	navire.marchandises.remove_at(i)
	navire.queue_redraw()
	var bien: String = cale["bien"]
	var n: int = cale["quantite"]
	var gain := maxi(5, n * maxi(1, jeu.europe.prix_vente(bien)) / 15)
	ajouter_alarme(v, -gain, -gain / 3.0)
	_recevoir(v, bien, n)
	return "Les %s apprécient votre cadeau (%d %s)." % [v.nom_tribu(), n, bien.to_lower()]


# ================================================================== braves

## Les braves naissent dans les villages des tribus rencontrées, se promènent autour,
## apportent des cadeaux aux colonies voisines, puis rentrent chez eux.
func _tour_des_braves() -> Array[String]:
	var nouvelles: Array[String] = []
	var connus := villages.filter(func(v: Village) -> bool: return v.tribu in rencontrees)
	if not connus.is_empty() and braves.size() < connus.size() / 2 and _hasard.randf() < 0.3:
		var v: Village = _au_hasard(connus)
		var depart := _case_libre_autour(v.case, v)
		if depart != Vector2i(-1, -1):
			ajouter_brave(Brave.new(v, depart))
	for b in braves.duplicate():
		if not b in braves:
			continue
		# La tribu s'est calmée : le guerrier redevient un simple promeneur.
		if b.hostile and b.village.alarme < 50:
			b.hostile = false
		if b.hostile:
			var recit := _tour_guerrier(b)
			if recit != "":
				nouvelles.append(recit)
				alertes.append(recit)
			continue
		var suivante := _case_libre_autour(b.case, b.village)
		if suivante != Vector2i(-1, -1):
			b.aller_en(suivante)
		# À côté d'une de nos colonies, un brave d'une tribu amicale apporte un cadeau.
		var c := _colonie_la_plus_proche(b.case, 1)
		if c and b.village.alarme < 25 and _hasard.randf() < 0.3:
			var bien: String = _au_hasard(["Nourriture", b.village.produit])
			var n := _hasard.randi_range(1, 4) * 10
			c.entrepot[bien] += n
			nouvelles.append("Un brave %s apporte %d %s à %s." % [b.village.nom_tribu(), n, bien.to_lower(), c.nom])
		if _hasard.randf() < 0.05:
			retirer_brave(b)
	return nouvelles


## Un guerrier marche (2 cases par tour) vers notre colonie la plus proche, et l'attaque
## dès qu'il est à côté. Après l'attaque, il rentre au village (il disparaît).
func _tour_guerrier(b: Brave) -> String:
	var cible := _colonie_la_plus_proche(b.case, 12)
	if cible == null:
		retirer_brave(b)
		return ""
	for pas in (4 if b.monte else 2):
		if _distance(b.case, cible.case) <= 1:
			break
		var meilleure := Vector2i(-1, -1)
		var meilleure_distance := _distance(b.case, cible.case)
		for d in Colonie.VOISINES:
			var w: Vector2i = b.case + d
			if _case_libre_pour_brave(w) and _distance(w, cible.case) < meilleure_distance:
				meilleure = w
				meilleure_distance = _distance(w, cible.case)
		if meilleure == Vector2i(-1, -1):
			break
		b.aller_en(meilleure)
	if _distance(b.case, cible.case) > 1:
		return ""
	var recit := _assaut(b, cible)
	if b in braves:
		retirer_brave(b)          # le raid fait, il rentre chez lui
	return recit


## Une de nos unités attaque un guerrier. Renvoie le récit.
## Défense du guerrier : 1, ×1,5 en forêt ou sur une colline, ×2 en montagne.
func combattre_brave(u: Unite, b: Brave) -> String:
	EffetCombat.jouer(jeu, b.case, u.type == "artillerie")
	var a := Combat.puissance(jeu, u, true, u.case) * _bonus_conquete() * Combat.embuscade(jeu, u, b.case)
	var d := b.force()
	var carte := jeu.carte
	if carte.relief_en(b.case.x, b.case.y) == 2:
		d *= 2.0
	elif carte.relief_en(b.case.x, b.case.y) == 1 or carte.foret_en(b.case.x, b.case.y):
		d *= 1.5
	u.mouvements_restants = 0
	u.fortifie = false
	u.queue_redraw()
	var debut := "%s (%.1f) attaque un %s %s (%.1f) : " % [u.nom(), a, b.nom(), b.village.nom_tribu(), d]
	if _hasard.randf() >= a / (a + d):
		var prise := _prise_de_guerre(b.village, u)
		return debut + "défaite ! " + Combat.vaincu(jeu, u) + prise
	_perte_du_brave(b)
	retirer_brave(b)
	ajouter_alarme(b.village, 5, 2)
	return debut + "victoire ! Le guerrier est tué."


# ================================================================== exigences

## Ce que le chef réclame : de préférence ce que désire sa tribu, sinon la marchandise la
## plus abondante de l'entrepôt, sinon de l'or. {} s'il n'y a rien à prendre.
func _preparer_exigence(v: Village, c: Colonie) -> Dictionary:
	var bien := ""
	for d in v.desirs:
		if c.entrepot.get(d, 0) >= 20:
			bien = d
			break
	if bien == "":
		var plus := 0
		for b in c.entrepot:
			if b != "Nourriture" and c.entrepot[b] > plus and c.entrepot[b] >= 30:
				bien = b
				plus = c.entrepot[b]
	if bien != "":
		var n := mini(100, maxi(10, c.entrepot[bien] / 2 / 10 * 10))
		return {"village": v, "colonie": c, "bien": bien, "quantite": n}
	if jeu.europe.tresor >= 100:
		return {"village": v, "colonie": c, "bien": "", "quantite": mini(500, jeu.europe.tresor / 10 / 10 * 10)}
	return {}


## Le texte de l'exigence en cours.
func texte_exigence() -> String:
	var e := exigence
	var v: Village = e["village"]
	var c: Colonie = e["colonie"]
	var quoi: String = "%d pièces d'or" % e["quantite"] if e["bien"] == "" \
			else "%d %s" % [e["quantite"], String(e["bien"]).to_lower()]
	return ("Le chef des %s se présente à %s : les siens sont %s.\n\n« Vos colons prennent nos terres et chassent notre gibier. " +
			"Donnez-nous %s, et nous resterons en paix. »") % [v.nom_tribu(), c.nom, Regles.humeur(v.alarme), quoi]


## La réponse du joueur. Renvoie le récit.
func repondre_exigence(accepte: bool) -> String:
	var e := exigence
	exigence = {}
	var v: Village = e["village"]
	var c: Colonie = e["colonie"]
	if not v in villages or not c in jeu.colonies:
		return ""
	if accepte:
		if e["bien"] == "":
			jeu.europe.tresor -= mini(jeu.europe.tresor, e["quantite"])
		else:
			c.entrepot[e["bien"]] = maxi(0, c.entrepot[e["bien"]] - e["quantite"])
			_recevoir(v, e["bien"], e["quantite"])
		ajouter_alarme(v, -25, -5)
		return "Les %s repartent satisfaits. Leur colère retombe." % v.nom_tribu()
	# Un refus : la colère monte ; parfois, les guerriers se vengent aussitôt.
	ajouter_alarme(v, 20, 5)
	if v.alarme >= 75 and Regles.reglage_ou("raids", true) and _hasard.randf() < 0.5:
		var depart := _case_libre_autour(v.case, v)
		if depart != Vector2i(-1, -1):
			var b := Brave.new(v, depart)
			b.hostile = true
			ajouter_brave(b)
			return "Les %s repartent furieux… et prennent le sentier de la guerre !" % v.nom_tribu()
	return "Les %s repartent furieux. Leur colère grandit." % v.nom_tribu()


## Les tribus reçoivent des chevaux ou des mousquets (vente, cadeau).
func _recevoir(v: Village, bien: String, n: int) -> void:
	if bien == "Chevaux":
		v.chevaux += n
	elif bien == "Mousquets":
		v.mousquets += n


## Une de nos unités est vaincue par les braves : ils ramassent ce qu'elle perd
## (les chevaux d'un dragon ou d'un éclaireur, les mousquets d'un soldat).
## À appeler AVANT Combat.vaincu, qui fait reculer l'unité d'un cran.
func _prise_de_guerre(v: Village, u: Unite) -> String:
	match u.type:
		"dragon", "eclaireur":
			v.chevaux += 50
			return " Les %s s'emparent de ses chevaux." % v.nom_tribu()
		"soldat":
			v.mousquets += 50
			return " Les %s s'emparent de ses mousquets." % v.nom_tribu()
	return ""


## Un brave est tué : son village perd le mousquet et le cheval qu'il portait.
func _perte_du_brave(b: Brave) -> void:
	if b.arme:
		b.village.mousquets = maxi(0, b.village.mousquets - Brave.EQUIPEMENT)
	if b.monte:
		b.village.chevaux = maxi(0, b.village.chevaux - Brave.EQUIPEMENT)


## Une case voisine de « case » où un brave peut aller (terre ferme, libre, à 5 cases
## au plus de son village), au hasard ; (-1, -1) s'il n'y en a pas.
func _case_libre_autour(case: Vector2i, v: Village) -> Vector2i:
	var choix: Array[Vector2i] = []
	for d in Colonie.VOISINES:
		var w: Vector2i = case + d
		if _distance(w, v.case) <= 5 and _case_libre_pour_brave(w):
			choix.append(w)
	if choix.is_empty():
		return Vector2i(-1, -1)
	return choix[_hasard.randi_range(0, choix.size() - 1)]


func _case_libre_pour_brave(w: Vector2i) -> bool:
	var carte := jeu.carte
	if not carte.dans_la_carte(w.x, w.y) or carte.est_eau(w.x, w.y) or carte.relief_en(w.x, w.y) == 2:
		return false
	if village_en(w) or brave_en(w) or jeu.colonie_quelconque_en(w) or jeu.unite_rivale_en(w):
		return false
	return jeu.unites_en(w).is_empty()


## Une de nos unités veut entrer sur la case d'un brave : il s'écarte poliment
## (ou rentre au village s'il n'a nulle part où aller).
func ecarter_brave(b: Brave) -> void:
	var ailleurs := _case_libre_autour(b.case, b.village)
	if ailleurs == Vector2i(-1, -1):
		retirer_brave(b)
	else:
		b.aller_en(ailleurs)


## Atout de l'Espagne : +50 % d'attaque contre les Amérindiens.
static func _bonus_conquete() -> float:
	return 1.5 if Regles.joueur == "espagne" else 1.0


# ================================================================== rapport

## Touche I : les affaires indiennes, tribu par tribu.
func rapport() -> String:
	if rencontrees.is_empty():
		return "Vous n'avez encore rencontré aucune tribu."
	var lignes := PackedStringArray()
	for tribu in Regles.TRIBUS:
		if not tribu in rencontrees:
			continue
		var n := 0
		var colere := 0.0
		for v in villages:
			if v.tribu == tribu:
				n += 1
				colere += v.alarme
		if n == 0:
			lignes.append("%s : anéantis." % Regles.TRIBUS[tribu]["nom"])
			continue
		var genre: String = Village.GENRES[Regles.TRIBUS[tribu]["genre"]]["nom"]
		lignes.append("%s : %d %s%s, %s." % [Regles.TRIBUS[tribu]["nom"], n, genre, "s" if n > 1 else "",
				Regles.humeur(colere / n)])
	return "\n".join(lignes)
