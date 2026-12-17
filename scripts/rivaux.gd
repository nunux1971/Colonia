## Les PUISSANCES RIVALES (Angleterre, Espagne, Hollande) et leur intelligence artificielle.
##
## Reprise du comportement de la version Python, volontairement simple :
##   - chaque nation fonde une première colonie dans sa région historique ;
##   - ses colonies grandissent avec le temps, des immigrants arrivent ;
##   - ses colons partent fonder de nouvelles colonies (ou rejoignent une colonie existante) ;
##   - ses soldats gardent les colonies ;
##   - la TENSION avec le joueur monte quand ses colonies sont proches des nôtres,
##     jusqu'à la déclaration de guerre (les combats viendront à l'étape suivante).
##
## Les rivaux ne gèrent pas d'économie détaillée : c'est une IA « de façade », suffisante
## pour peupler le continent et créer de la concurrence.
class_name Rivaux
extends RefCounted

## Ce que l'on sait de chaque nation : { "angleterre": { "posture": "paix", … }, … }
var etat := {}
## Les nations rencontrées depuis le dernier tour : le jeu affiche une fenêtre pour chacune.
var rencontres_a_annoncer: Array[String] = []
## Les nations qui viennent de déclarer la guerre, ou qui proposent la paix (fenêtres).
var guerres_a_annoncer: Array[String] = []
## Les guerres que le ROI déclare en Europe et qui nous entraînent (comme dans l'original) :
## le jeu les annonce, et propose parfois des mercenaires.
var guerres_du_roi: Array[String] = []
## Les colonies laissées par une nation qui se retire : le jeu nous les propose à l'achat.
var colonies_a_vendre: Array[Colonie] = []
var paix_proposees: Array[String] = []
## Les exigences des rivaux qui attendent la réponse du joueur : [{ "nation", "or" }].
var exigences: Array[Dictionary] = []

var jeu: Jeu
var _hasard := RandomNumberGenerator.new()


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	_hasard.randomize()
	for nation in Regles.nations_rivales():
		etat[nation] = {
			"posture": "paix",       # "paix" ou "guerre"
			"rencontre": false,      # le joueur les a-t-il déjà croisés ?
			"tension": 10.0,         # de 0 à 100 : à partir de 55, la guerre menace
			"tours_guerre": 0,
			"treve": 0,              # tours de trêve après une paix : pas de guerre possible
			"noms": 0,               # nombre de colonies déjà nommées
			"immigration": 0,        # tours depuis le dernier immigrant
			"elimine": false,
			"or": 400,               # leur trésor
			"stock": 0,              # la valeur des marchandises qui attendent un navire
			"derniere_fondation": 0, # le tour de sa dernière fondation (0.18.0)
		}


func nom_peuple(nation: String) -> String:
	return Regles.NATIONS[nation]["peuple"]


func colonies_de(nation: String) -> Array[Colonie]:
	var liste: Array[Colonie] = []
	for c in jeu.colonies_rivales:
		if c.proprietaire == nation:
			liste.append(c)
	return liste


func unites_de(nation: String) -> Array[Unite]:
	var liste: Array[Unite] = []
	for u in jeu.unites_rivales:
		if u.proprietaire == nation:
			liste.append(u)
	return liste


# ================================================================== début de partie

## Chaque nation fonde sa première colonie sur la côte la plus proche de sa région,
## à au moins 6 cases des autres colonies de départ. Un soldat et un colon l'accompagnent.
## Aux niveaux faciles (0.18.0), elles s'installent plus loin de notre point de départ
## (« depart_rivaux » : 16 cases en Découvreur), pour nous laisser le temps de grandir ;
## si la carte n'a pas de côte assez loin, on revient aux 6 cases habituelles.
func installer() -> void:
	var carte := jeu.carte
	var cotes: Array[Vector2i] = []
	for y in range(4, carte.hauteur - 4):
		for x in carte.largeur:
			if _site_possible(Vector2i(x, y)) and _au_bord_de_l_eau(Vector2i(x, y)):
				cotes.append(Vector2i(x, y))
	var pris: Array[Vector2i] = [carte.depart]
	for nation in Regles.nations_rivales():
		var cible: Vector2i = carte.cibles_rivaux.get(nation, Vector2i(_hasard.randi_range(0, carte.largeur - 1),
				_hasard.randi_range(0, carte.hauteur - 1)))
		var meilleure := Vector2i(-1, -1)
		var loin_de_nous := int(Regles.reglage_ou("depart_rivaux", 6))
		for ecart in [loin_de_nous, 6]:
			var meilleure_distance := INF
			for c in cotes:
				if _distance_min(c, pris) < 6 or _distance(c, carte.depart) < ecart:
					continue
				var d := Vector2(c - cible).length()
				if d < meilleure_distance:
					meilleure = c
					meilleure_distance = d
			if meilleure != Vector2i(-1, -1):
				break
		if meilleure == Vector2i(-1, -1):
			etat[nation]["elimine"] = true
			continue
		pris.append(meilleure)
		var colonie := fonder(nation, meilleure)
		ajouter_habitant(colonie)
		jeu.creer_unite_rivale("soldat", meilleure, nation)
		jeu.creer_unite_rivale("colon", meilleure, nation)


# ================================================================== un tour

## Le tour des rivaux. Renvoie les messages à afficher au joueur.
func tour() -> Array[String]:
	var messages: Array[String] = []
	for nation in Regles.nations_rivales():
		var e: Dictionary = etat[nation]
		if e["elimine"]:
			# Une colonie restée sans maître (nation retirée, offre d'achat refusée ou perdue
			# au chargement d'une partie) disparaît.
			for c in colonies_de(nation):
				if not c in colonies_a_vendre:
					jeu.retirer_colonie_rivale(c)
			continue
		var cols := colonies_de(nation)
		var unites := unites_de(nation)
		if cols.is_empty() and unites.is_empty():
			e["elimine"] = true
			if e["rencontre"]:
				messages.append("Les %s ont été chassés du Nouveau Monde !" % nom_peuple(nation))
			continue
		if e["posture"] == "guerre":
			e["tours_guerre"] += 1
		_economie(nation, cols, unites)
		_croissance(nation, cols)
		_recrutement(nation, cols, unites)
		if e["posture"] == "guerre" and _hasard.randf() < 0.08 * float(Regles.reglage("tension")):
			var expedition := _lancer_expedition(nation, cols)
			if expedition != "":
				messages.append(expedition)
		# Le comportement de chaque unité (on reprend la liste : il a pu en arriver).
		for u in unites_de(nation):
			# Une unité tuée pendant ce tour (contre-attaque…) n'est plus dans la liste.
			if not u in jeu.unites_rivales:
				continue
			u.nouveau_tour()
			if u.est_militaire():
				var compte_rendu := _ia_militaire(u, nation)
				if compte_rendu != "":
					messages.append("%s : %s" % [nom_peuple(nation), compte_rendu])
			elif u.type == "colon":
				_ia_colon(u, nation)
		# Les navires de guerre : corsaires (même en paix) et frégates (en guerre).
		for texte in _tour_naval(nation, cols):
			messages.append(texte)
		var message := _diplomatie(nation)
		if message != "":
			messages.append(message)
		_verifier_contact(nation)
	for nation in Regles.nations_rivales():
		var retrait := _retrait(nation)
		if retrait != "":
			messages.append(retrait)
	var guerre_royale := _guerre_du_roi()
	if guerre_royale != "":
		messages.append(guerre_royale)
	return messages


## LE RETRAIT d'une nation affaiblie : après 1650, une nation réduite à une seule petite
## colonie (3 habitants au plus) finit parfois par abandonner le Nouveau Monde. Sa colonie
## reste sur place, désormais indépendante… et à vendre : la couronne la cède à qui veut
## l'acheter. Comme nous sommes là, c'est à nous qu'on la propose (voir Jeu).
func _retrait(nation: String) -> String:
	var e: Dictionary = etat[nation]
	if e["elimine"] or jeu.annee() < 1650 or _hasard.randf() >= 0.02:
		return ""
	var cols := colonies_de(nation)
	if cols.size() != 1 or cols[0].population() > 3:
		return ""
	var derniere: Colonie = cols[0]
	# Les soldats et colons rentrent en Europe.
	for u in unites_de(nation):
		jeu.retirer_unite_rivale(u)
	e["elimine"] = true
	if e["rencontre"]:
		colonies_a_vendre.append(derniere)
		return "Les %s se retirent du Nouveau Monde ! Leur dernière colonie, %s, est à vendre." % [
				nom_peuple(nation), derniere.nom]
	jeu.retirer_colonie_rivale(derniere)
	return ""


## LES GUERRES DU ROI : de temps en temps (à partir de 1550, avant l'indépendance), le roi
## déclare la guerre à une nation rivale en Europe… et ses colonies sont en guerre avec les
## nôtres, que nous le voulions ou non. Environ une fois tous les 100 tours.
func _guerre_du_roi() -> String:
	# Au niveau Découvreur, le roi ne vous entraîne pas dans ses guerres d'Europe.
	if not Regles.reglage_ou("guerres_du_roi", true):
		return ""
	if jeu.annee() < 1550 or jeu.independance.etat != "" or _hasard.randf() >= 0.01:
		return ""
	var possibles: Array[String] = []
	for nation in Regles.nations_rivales():
		var e: Dictionary = etat[nation]
		if e["rencontre"] and not e["elimine"] and e["posture"] == "paix":
			possibles.append(nation)
	if possibles.is_empty():
		return ""
	var nation: String = possibles[_hasard.randi_range(0, possibles.size() - 1)]
	declarer_guerre(nation)
	etat[nation]["tension"] = maxf(etat[nation]["tension"], 60.0)
	guerres_du_roi.append(nation)
	return "Le roi déclare la guerre aux %s ! Nos colonies sont en guerre avec les leurs." % nom_peuple(nation)


# ================================================================== marine

## Les navires armés d'une nation. De temps en temps, un corsaire (ou, en guerre, une
## frégate) sort en haute mer près de ses colonies et chasse nos navires dans un rayon
## de 10 cases. Un navire qui n'a plus de proie retourne parfois en Europe (il disparaît).
func _tour_naval(nation: String, cols: Array[Colonie]) -> Array[String]:
	var messages: Array[String] = []
	var guerre: bool = etat[nation]["posture"] == "guerre"
	_tour_marchand(nation, cols)
	var navires: Array[Unite] = []
	for u in unites_de(nation):
		if u.est_navire() and u.type in ["corsaire", "fregate"]:
			navires.append(u)
	# Aux niveaux faciles (0.18.0) : aucun avant un certain tour, et moins souvent.
	var chance := (0.04 if guerre else 0.006) * float(Regles.reglage_ou("corsaires", 1.0))
	if not cols.is_empty() and navires.size() < (2 if guerre else 1) \
			and jeu.tour >= int(Regles.reglage_ou("corsaires_des", 0)) and _hasard.randf() < chance:
		var depart := Itineraire.haute_mer_la_plus_proche(jeu.carte, cols[0].case)
		if depart != Vector2i(-1, -1) and jeu.unite_rivale_en(depart) == null and jeu.unites_en(depart).is_empty():
			var genre := "fregate" if guerre and _hasard.randf() < 0.5 else "corsaire"
			navires.append(jeu.creer_unite_rivale(genre, depart, nation))
	for s in navires:
		if not s in jeu.unites_rivales:
			continue
		s.nouveau_tour()
		# Une frégate n'attaque qu'en temps de guerre ; un corsaire, toujours.
		var proie: Unite = null
		if s.type == "corsaire" or guerre:
			for p in jeu.unites:
				if p.est_navire() and p.reparation == 0 and jeu.colonie_en(p.case) == null \
						and _distance(p.case, s.case) <= 10 \
						and (proie == null or _distance(p.case, s.case) < _distance(proie.case, s.case)):
					proie = p
		if proie == null:
			if _hasard.randf() < 0.02:
				jeu.retirer_unite_rivale(s)         # retour en Europe
			continue
		var pas := 0
		while s.mouvements_restants > 0 and pas < 10:
			pas += 1
			if _distance(proie.case, s.case) <= 1:
				messages.append("%s : %s" % [nom_peuple(nation), Combat.combat_naval(jeu, s, proie)])
				break
			if not _naviguer_vers(s, proie.case):
				break
	return messages


## Les navires MARCHANDS d'une nation : un seul à la fois fait la navette entre l'Europe
## (il apparaît et disparaît en haute mer) et une de ses colonies côtières, les cales
## pleines de marchandises… que nos corsaires peuvent piller.
func _tour_marchand(nation: String, cols: Array[Colonie]) -> void:
	var marchand: Unite = null
	for u in unites_de(nation):
		if u.type in ["marchand", "galion"]:
			marchand = u
	var cotieres: Array[Colonie] = []
	for c in cols:
		if c.est_cotiere(jeu.carte):
			cotieres.append(c)
	if marchand == null:
		if cotieres.is_empty() or _hasard.randf() > 0.08:
			return
		var port: Colonie = cotieres[_hasard.randi_range(0, cotieres.size() - 1)]
		var depart := Itineraire.haute_mer_la_plus_proche(jeu.carte, port.case)
		if depart == Vector2i(-1, -1) or jeu.unite_rivale_en(depart) != null or not jeu.unites_en(depart).is_empty():
			return
		marchand = jeu.creer_unite_rivale("galion" if _hasard.randf() < 0.3 else "marchand", depart, nation)
		for i in _hasard.randi_range(1, 3):
			var bien: String = ["Outils", "Mousquets", "Tissu", "Rhum", "Chevaux", "Cigares"][_hasard.randi_range(0, 5)]
			marchand.charger(bien, _hasard.randi_range(5, 10) * 10)
		marchand.objectif = {"action": "port", "case": port.case}
		return
	marchand.nouveau_tour()
	if marchand.objectif.is_empty():
		return
	var cible: Vector2i = marchand.objectif["case"]
	var pas := 0
	while marchand.mouvements_restants > 0 and pas < 10 and _distance(marchand.case, cible) > 1:
		pas += 1
		if not _naviguer_vers(marchand, cible):
			break
	if _distance(marchand.case, cible) <= 1:
		if marchand.objectif["action"] == "port":
			# Arrivé au port : il décharge les produits d'Europe, charge les denrées de la
			# colonie (que nos corsaires peuvent intercepter !), puis repart vers l'Europe.
			marchand.marchandises.clear()
			var e: Dictionary = etat[nation]
			var quantite := mini(e.get("stock", 0) / PRIX_DENREE, marchand.capacite() * Europe.CALE)
			var denrees := ["Sucre", "Tabac", "Fourrures", "Coton"]
			while quantite > 0 and marchand.places_libres() > 0:
				var n := mini(quantite, Europe.CALE)
				marchand.charger(denrees[_hasard.randi_range(0, denrees.size() - 1)], n)
				quantite -= n
			e["stock"] = 0
			var retour := Itineraire.haute_mer_la_plus_proche(jeu.carte, marchand.case)
			marchand.objectif = {"action": "europe", "case": retour}
		else:
			# Il disparaît vers l'Europe, où il vend sa cargaison.
			var vente := 0
			for cale in marchand.marchandises:
				vente += cale["quantite"] * PRIX_DENREE
			etat[nation]["or"] = etat[nation].get("or", 0) + vente
			jeu.retirer_unite_rivale(marchand)


## Un pas d'un navire vers une case, sur l'eau libre. Faux s'il est bloqué.
func _naviguer_vers(s: Unite, cible: Vector2i) -> bool:
	var meilleure := Vector2i(-1, -1)
	var meilleure_distance := _distance(s.case, cible) + 1
	for d in Colonie.VOISINES:
		var v: Vector2i = s.case + d
		if not jeu.carte.dans_la_carte(v.x, v.y) or not jeu.carte.est_eau(v.x, v.y):
			continue
		if jeu.unite_rivale_en(v) != null or not jeu.unites_en(v).is_empty():
			continue
		var dist := _distance(v, cible)
		if dist < meilleure_distance:
			meilleure = v
			meilleure_distance = dist
	if meilleure == Vector2i(-1, -1):
		return false
	s.deplacer_vers(meilleure, Unite.MP)
	return true


## Les colonies grandissent avec le temps (sans économie détaillée).
## L'ÉPOQUE : les colonies rivales grandissent plus vite et plus grand avec le temps,
## comme les nôtres (1 jusqu'en 1600, puis 1,3 jusqu'en 1700, puis 1,6).
## Le rythme des rivaux selon le niveau (0.18.0) : 1 aux niveaux normaux et difficiles,
## moins aux niveaux faciles (0,5 en Découvreur : deux fois moins d'immigrants).
func _rythme() -> float:
	return float(Regles.reglage_ou("rythme_rivaux", 1.0))


func _epoque() -> float:
	var annee := jeu.annee()
	return 1.0 if annee < 1600 else (1.3 if annee < 1700 else 1.6)


## La taille maximale d'une colonie rivale : 9 au début, 12 après 1600, 16 après 1700.
func _taille_max() -> int:
	var annee := jeu.annee()
	return 9 if annee < 1600 else (12 if annee < 1700 else 16)


func _croissance(nation: String, cols: Array[Colonie]) -> void:
	var e: Dictionary = etat[nation]
	for c in cols:
		c.minuteur += 1
		if c.minuteur >= (14 + 3 * c.population()) / (_epoque() * _rythme()) and c.population() < _taille_max():
			c.minuteur = 0
			ajouter_habitant(c)
		# Ils fortifient leurs colonies à mesure qu'elles grandissent : palissade, fort,
		# forteresse… s'ils en ont les moyens.
		if c.population() >= 3 and not "palissade" in c.construits and _hasard.randf() < 0.04:
			_construire(nation, c, "palissade", COUT_PALISSADE)
		elif c.population() >= 5 and "palissade" in c.construits and not "fort" in c.construits \
				and _hasard.randf() < 0.02:
			_construire(nation, c, "fort", COUT_FORT)
		elif c.population() >= 8 and "fort" in c.construits and not "forteresse" in c.construits \
				and _hasard.randf() < 0.01:
			_construire(nation, c, "forteresse", COUT_FORTERESSE)
		c.queue_redraw()          # la population ou l'enceinte a pu changer : on redessine
	# Un immigrant arrive d'Europe tous les 12 tours environ (plus souvent avec les
	# siècles) ; une nation riche en fait venir d'autres en les payant.
	# Caractère des nations, comme dans l'original : l'Angleterre attire plus de colons.
	e["immigration"] += 1
	var delai := (12.0 if nation != "angleterre" else 8.0) / (_epoque() * _rythme())
	if not cols.is_empty() and e["immigration"] >= delai:
		e["immigration"] = 0
		jeu.creer_unite_rivale("colon", cols[0].case, nation)
	elif not cols.is_empty() and e.get("or", 0) >= 1200 and _hasard.randf() < 0.05 * _rythme():
		e["or"] -= COUT_COLON
		jeu.creer_unite_rivale("colon", cols[0].case, nation)


## Les prix pour les rivaux (comme pour le joueur, à peu près).
const COUT_PALISSADE := 150
const COUT_FORT := 500
const COUT_FORTERESSE := 1200
const COUT_COLON := 600
const COUT_SOLDAT := 400
const COUT_DRAGON := 700
## Combien rapporte une unité de marchandise coloniale vendue en Europe.
const PRIX_DENREE := 2


func _construire(nation: String, c: Colonie, ouvrage: String, cout: int) -> void:
	var e: Dictionary = etat[nation]
	if e.get("or", 0) < cout:
		return
	e["or"] -= cout
	c.construits.append(ouvrage)


## L'ÉCONOMIE d'une nation rivale, chaque tour :
##   - ses colonies produisent des denrées (sucre, tabac, fourrures…), qui s'entassent
##     jusqu'au passage de son navire marchand, qui les emporte vendre en Europe ;
##   - elle commerce avec les villages amérindiens voisins (de l'or tout de suite) ;
##   - elle entretient ses soldats (une petite solde).
## Les Hollandais, nation marchande, gagnent moitié plus.
func _economie(nation: String, cols: Array[Colonie], unites: Array[Unite]) -> void:
	var e: Dictionary = etat[nation]
	var bonus := 1.5 if nation == "hollande" else 1.0
	for c in cols:
		e["stock"] = e.get("stock", 0) + int(c.population() * 4 * bonus)
		var voisin := jeu.amerindiens.village_proche(c.case, 6)
		if _hasard.randf() < 0.05 and voisin != null:
			e["or"] = e.get("or", 0) + int(_hasard.randi_range(30, 100) * bonus)
			# Comme nous, les rivaux vendent parfois des chevaux ou des mousquets aux tribus.
			if _hasard.randf() < 0.3:
				if _hasard.randf() < 0.5:
					voisin.chevaux += 10
				else:
					voisin.mousquets += 25
	var solde := 0
	for u in unites:
		if u.est_militaire():
			solde += 2
	e["or"] = maxi(0, e.get("or", 0) - solde)


## Quelques soldats pour garder les colonies (davantage en temps de guerre).
func _recrutement(nation: String, cols: Array[Colonie], unites: Array[Unite]) -> void:
	if cols.is_empty():
		return
	var guerre: bool = etat[nation]["posture"] == "guerre"
	var militaires := 0
	for u in unites:
		if u.est_militaire():
			militaires += 1
	var objectif := 2 * cols.size() + 1 if guerre else cols.size()
	if militaires < objectif and _hasard.randf() < (0.25 if guerre else 0.06):
		var c: Colonie = cols[_hasard.randi_range(0, cols.size() - 1)]
		var type := "soldat"
		if guerre and _hasard.randf() < 0.3:
			type = "dragon"
		# Les soldats viennent d'Europe : il faut les payer.
		var cout := COUT_DRAGON if type == "dragon" else COUT_SOLDAT
		var e: Dictionary = etat[nation]
		if e.get("or", 0) < cout:
			return
		e["or"] -= cout
		jeu.creer_unite_rivale(type, c.case, nation)


# ------------------------------------------------------------------ comportement des unités

## Un soldat. En paix : il rentre à la colonie la plus proche et s'y fortifie.
## En guerre : il attaque les unités et les colonies du joueur à 9 cases ou moins
## (en gardant au moins un défenseur dans chaque colonie). Renvoie un compte rendu, ou "".
func _ia_militaire(u: Unite, nation: String) -> String:
	var ici := jeu.colonie_quelconque_en(u.case)
	# Une EXPÉDITION en cours : elle marche sur une colonie du joueur, même lointaine.
	if not u.objectif.is_empty() and u.objectif["action"] == "assaut":
		var compte_rendu := _expedition(u, nation)
		if not u.objectif.is_empty():
			return compte_rendu
	# Les conquistadors : en paix, un soldat espagnol attaque parfois un village
	# amérindien proche de ses colonies.
	if nation == "espagne" and etat[nation]["posture"] == "paix" and _hasard.randf() < 0.01:
		var village := jeu.amerindiens.village_proche(u.case, 5)
		if village != null:
			return _attaquer_village(u, nation, village)
	if etat[nation]["posture"] == "guerre":
		var cible := _cible_la_plus_proche(u)
		var garnison := 0
		for o in unites_de(nation):
			if o.case == u.case and o.est_militaire():
				garnison += 1
		var garder := ici != null and garnison <= 1
		if cible != Vector2i(-1, -1) and _distance(cible, u.case) <= 9 \
				and not (garder and _distance(cible, u.case) > 1):
			if _distance(cible, u.case) > 1:
				_marcher_vers(u, cible)
			if _distance(cible, u.case) == 1 and u.mouvements_restants > 0:
				return Combat.combattre(jeu, u, cible)
			return ""
	if ici != null:
		u.fortifie = true
		u.queue_redraw()
		return ""
	var cols := colonies_de(nation)
	if cols.is_empty():
		return ""
	var proche := cols[0]
	for c in cols:
		if _distance(c.case, u.case) < _distance(proche.case, u.case):
			proche = c
	_marcher_vers(u, proche.case)
	return ""


## Une expédition : l'unité marche (par la terre) vers la colonie visée, puis l'attaque.
## Si elle n'avance plus pendant 3 tours (une mer à traverser…), elle abandonne.
func _expedition(u: Unite, nation: String) -> String:
	var cible: Vector2i = u.objectif["case"]
	if etat[nation]["posture"] != "guerre" or jeu.colonie_en(cible) == null:
		u.objectif = {}
		return ""
	var avant := _distance(u.case, cible)
	if avant > 1:
		_marcher_vers(u, cible)
	if _distance(u.case, cible) == 1 and u.mouvements_restants > 0:
		u.objectif = {}
		return Combat.combattre(jeu, u, cible)
	if _distance(u.case, cible) >= avant:
		u.objectif["bloque"] = u.objectif.get("bloque", 0) + 1
		if u.objectif["bloque"] >= 3:
			u.objectif = {}
	return ""


## En guerre, une nation forte lance de temps en temps une expédition : 2 ou 3 de ses
## soldats (pas le dernier défenseur d'une colonie) partent ensemble vers notre colonie
## la plus proche.
func _lancer_expedition(nation: String, cols: Array[Colonie]) -> String:
	if jeu.colonies.is_empty() or cols.is_empty():
		return ""
	var disponibles: Array[Unite] = []
	for u in unites_de(nation):
		if not u.est_militaire() or not u.objectif.is_empty():
			continue
		var c := jeu.colonie_quelconque_en(u.case)
		var garnison := 0
		if c != null:
			for o in unites_de(nation):
				if o.case == u.case and o.est_militaire():
					garnison += 1
		if c == null or garnison > 1:
			disponibles.append(u)
	if disponibles.size() < 2:
		return ""
	var depart := disponibles[0].case
	var cible: Colonie = jeu.colonies[0]
	for c in jeu.colonies:
		if _distance(c.case, depart) < _distance(cible.case, depart):
			cible = c
	for u in disponibles.slice(0, 3):
		u.objectif = {"action": "assaut", "case": cible.case}
	return "Les %s lancent une expédition contre %s !" % [nom_peuple(nation), cible.nom]


## Un soldat rival attaque un village amérindien.
func _attaquer_village(u: Unite, _nation: String, village: Village) -> String:
	var a := Combat.puissance(jeu, u, true, u.case)
	var d: float = village.defense()
	u.mouvements_restants = 0
	if _hasard.randf() >= a / (a + d):
		var avant := u.nom()
		Combat.vaincu(jeu, u)
		return "les %s repoussent %s." % [village.nom_tribu(), avant.to_lower()]
	village.braves -= 1
	if village.braves > 0:
		return ""
	var connu := village.tribu in jeu.amerindiens.rencontrees
	var titre := village.titre().to_lower()
	jeu.amerindiens.retirer_village(village)
	return "le %s est détruit par leurs soldats." % titre if connu else ""


## La case la plus proche occupée par le joueur (unité à terre ou colonie).
func _cible_la_plus_proche(u: Unite) -> Vector2i:
	var meilleure := Vector2i(-1, -1)
	var cases: Array[Vector2i] = []
	for p in jeu.unites:
		if not p.est_a_bord() and not p.est_navire():
			cases.append(p.case)
	for c in jeu.colonies:
		cases.append(c.case)
	for c in cases:
		if meilleure == Vector2i(-1, -1) or _distance(c, u.case) < _distance(meilleure, u.case):
			meilleure = c
	return meilleure


## Un colon cherche un bon emplacement pour fonder une colonie, ou rejoint une colonie.
func _ia_colon(u: Unite, nation: String) -> void:
	var cols := colonies_de(nation)
	# Plus de colonies avec le temps : 8 au début, 12 après 1600, 16 après 1700.
	# Une nouvelle colonie seulement quand une des colonies existantes compte déjà au
	# moins 3 habitants : au début, le colon renforce la première au lieu d'aller en
	# fonder une deuxième au loin dès le troisième tour.
	var plus_grande := 0
	for c in cols:
		plus_grande = maxi(plus_grande, c.population())
	# Aux niveaux faciles (0.18.0), un délai entre deux fondations d'une même nation.
	var depuis: int = jeu.tour - int(etat[nation].get("derniere_fondation", -999))
	var peut_fonder := cols.size() < _taille_max() - 1 and (cols.is_empty() or plus_grande >= 3) \
			and depuis >= int(Regles.reglage_ou("fondation_rivaux", 0))
	# Un ordre « fonder » donné avant cette règle (une ancienne sauvegarde) est annulé.
	if u.objectif.get("action", "") == "fonder" and not peut_fonder:
		u.objectif = {}
	if u.objectif.is_empty():
		var site := _choisir_site(nation) if peut_fonder else Vector2i(-1, -1)
		if site != Vector2i(-1, -1):
			u.objectif = {"action": "fonder", "case": site}
		elif not cols.is_empty():
			var choix := cols[0]
			for c in cols:
				if c.population() < _taille_max() and _distance(c.case, u.case) < _distance(choix.case, u.case):
					choix = c
			u.objectif = {"action": "rejoindre", "case": choix.case}
		else:
			return
	var cible: Vector2i = u.objectif["case"]
	if not _marcher_vers(u, cible) and _hasard.randf() < 0.3:
		u.objectif = {}          # bloqué : il choisira un autre objectif au prochain tour
		return
	if u.case != cible:
		return
	# Arrivé : il fonde ou rejoint.
	var ici := jeu.colonie_quelconque_en(cible)
	if u.objectif["action"] == "rejoindre" and ici != null and ici.proprietaire == nation:
		ici.accueillir(u, jeu.carte, null, jeu.cases_occupees(ici))
		jeu.retirer_unite_rivale(u)
	elif u.objectif["action"] == "fonder" and ici == null and _site_libre(cible, nation):
		var c := fonder(nation, cible)
		c.accueillir(u, jeu.carte, null, jeu.cases_occupees(c))
		jeu.retirer_unite_rivale(u)
	else:
		u.objectif = {}


## Avance pas à pas vers une case, en choisissant à chaque fois la case voisine qui
## rapproche le plus (méthode « gloutonne », simple et suffisante ici).
## Renvoie false si l'unité est bloquée.
## Version « publique » de _marcher_vers, utilisée aussi par l'armée royale (independance.gd).
func marcher_vers(u: Unite, cible: Vector2i) -> bool:
	return _marcher_vers(u, cible)


func _marcher_vers(u: Unite, cible: Vector2i) -> bool:
	var pas := 0
	# (On s'arrête à côté de la cible si elle est occupée : on ne peut pas y entrer.)
	while u.mouvements_restants > 0 and u.case != cible and pas < 6 \
			and not (_distance(u.case, cible) == 1 and not _praticable(u, cible)):
		pas += 1
		var d0 := _distance(u.case, cible)
		var meilleure := Vector2i(-1, -1)
		var meilleur_score := INF
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var v := u.case + Vector2i(dx, dy)
				if v == u.case or not _praticable(u, v):
					continue
				var cout := jeu.cout_deplacement(u, u.case, v)
				var score := _distance(v, cible) + cout / 30.0 + _hasard.randf() * 0.01
				if score < d0 + 0.5 and score < meilleur_score:
					meilleure = v
					meilleur_score = score
		if meilleure == Vector2i(-1, -1):
			return false
		u.deplacer_vers(meilleure, jeu.cout_deplacement(u, u.case, meilleure))
	return true


## Une unité rivale peut-elle entrer sur cette case ?
func _praticable(u: Unite, v: Vector2i) -> bool:
	var carte := jeu.carte
	if not carte.dans_la_carte(v.x, v.y) or carte.est_eau(v.x, v.y):
		return false
	var c := jeu.colonie_quelconque_en(v)
	if c != null and c.proprietaire != u.proprietaire:
		return false
	if jeu.amerindiens.village_en(v) != null or jeu.amerindiens.brave_en(v) != null:
		return false
	for autre in jeu.unites:
		if autre.case == v and not autre.est_a_bord() and not autre.est_navire():
			return false
	for autre in jeu.unites_rivales:
		if autre.case == v and autre.proprietaire != u.proprietaire:
			return false
	return true


# ------------------------------------------------------------------ nouvelles colonies

func fonder(nation: String, case: Vector2i) -> Colonie:
	var e: Dictionary = etat[nation]
	e["noms"] += 1                        # (gardé pour les anciennes sauvegardes)
	e["derniere_fondation"] = jeu.tour
	return jeu.creer_colonie_rivale(jeu.nom_de_colonie(nation), case, nation)


## Un nouvel habitant (immigration, naissance) s'installe dans une colonie rivale.
func ajouter_habitant(c: Colonie) -> void:
	var h := Habitant.new()
	c.habitants.append(h)
	c.placement_automatique(h, jeu.carte, null, jeu.cases_occupees(c))
	c.queue_redraw()


## Cherche, autour des colonies de la nation, un bon emplacement : beaucoup de nourriture
## autour, au bord de l'eau si possible, pas trop loin. Renvoie (-1, -1) si rien ne convient.
func _choisir_site(nation: String) -> Vector2i:
	var meilleur := Vector2i(-1, -1)
	var meilleur_score := -INF
	for c in colonies_de(nation):
		for _essai in 25:
			# Pas trop loin des colonies existantes (5 cases au plus) : la nation s'étend de
			# proche en proche.
			var v := c.case + Vector2i(_hasard.randi_range(-5, 5), _hasard.randi_range(-5, 5))
			if v.y < 2 or v.y >= jeu.carte.hauteur - 2 or not _site_possible(v) or not _site_libre(v, nation):
				continue
			var nourriture := 0
			for d in Colonie.VOISINES:
				var w: Vector2i = v + d
				if jeu.carte.dans_la_carte(w.x, w.y):
					nourriture += int(Regles.rendement_case(jeu.carte, w.x, w.y).get("Nourriture", 0))
			var score := nourriture + (6 if _au_bord_de_l_eau(v) else 0) - _distance(c.case, v) + _hasard.randf() * 3
			if score > meilleur_score:
				meilleur = v
				meilleur_score = score
	return meilleur


## Terrain où l'on peut fonder : la terre, ni banquise ni montagne, pas collé à un village.
func _site_possible(v: Vector2i) -> bool:
	var carte := jeu.carte
	return carte.dans_la_carte(v.x, v.y) and not carte.est_eau(v.x, v.y) \
			and carte.terrain_en(v.x, v.y) != "arctique" and carte.relief_en(v.x, v.y) < 2 \
			and jeu.amerindiens.village_proche(v, 1) == null


## Assez loin des autres colonies : 2 cases des rivales ; des nôtres, 3 cases… ou plus
## aux niveaux faciles (0.18.0 : 7 en Découvreur, hors de la zone de 5 cases où une
## colonie rivale fait monter la tension).
func _site_libre(v: Vector2i, _nation: String) -> bool:
	var ecart := int(Regles.reglage_ou("distance_rivaux", 3))
	for c in jeu.colonies_rivales:
		if _distance(c.case, v) < 2:
			return false
	for c in jeu.colonies:
		if _distance(c.case, v) < ecart:
			return false
	return true


func _au_bord_de_l_eau(v: Vector2i) -> bool:
	for d in Colonie.VOISINES:
		var w: Vector2i = v + d
		if jeu.carte.dans_la_carte(w.x, w.y) and jeu.carte.est_eau(w.x, w.y):
			return true
	return false


## Distance « du roi aux échecs » : le plus grand des deux écarts.
static func _distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _distance_min(v: Vector2i, cases: Array[Vector2i]) -> int:
	var d := 1 << 30
	for c in cases:
		d = mini(d, _distance(v, c))
	return d


# ================================================================== diplomatie

## La tension monte quand les colonies rivales sont TOUT PRÈS des nôtres (5 cases ou
## moins) ; au-delà de 55, la nation peut déclarer la guerre. Renvoie un message, ou "".
## (Avant, à 8 cases, presque toutes les colonies comptaient — les rivaux en fondent des
## dizaines — et la guerre était inévitable, même au niveau Découvreur.)
const DISTANCE_VOISINES := 5
const BAISSE_TENSION := 0.5        # la tension retombe d'elle-même, tour après tour
const TREVE := 30                  # tours sans guerre possible après une paix


func _diplomatie(nation: String) -> String:
	var e: Dictionary = etat[nation]
	if not e["rencontre"]:
		return ""
	var voisines := 0
	for c in jeu.colonies:
		for o in colonies_de(nation):
			if _distance(c.case, o.case) <= DISTANCE_VOISINES:
				voisines += 1
	# (La difficulté accélère ou ralentit la montée de la tension.)
	var facteur: float = Regles.reglage("tension")
	e["tension"] = clampf(e["tension"] + (mini(voisines, 3) * 0.5 + 0.15) * facteur - BAISSE_TENSION,
			0.0, 100.0)
	if e.get("treve", 0) > 0:
		e["treve"] -= 1
	# Quand la tension monte, ils exigent parfois un tribut (le joueur répond : voir
	# Jeu.annoncer_diplomatie) : payer apaise, refuser envenime.
	if e["posture"] == "paix" and e["tension"] >= 40 and e["tension"] < 55 and _hasard.randf() < 0.02 \
			and jeu.europe.tresor >= 200:
		exigences.append({"nation": nation, "or": clampi(jeu.europe.tresor / 10 / 50 * 50, 100, 1000)})
	if e["posture"] == "paix" and e["tension"] >= 55 and e.get("treve", 0) <= 0 \
			and _hasard.randf() < 0.03 * facteur:
		declarer_guerre(nation)
		guerres_a_annoncer.append(nation)
		return "Les %s vous déclarent la guerre !" % nom_peuple(nation)
	# Après une longue guerre, ils finissent par proposer la paix.
	if e["posture"] == "guerre" and e["tours_guerre"] > 12 and _hasard.randf() < 0.03 \
			and not nation in paix_proposees:
		paix_proposees.append(nation)
	return ""


func declarer_guerre(nation: String) -> void:
	etat[nation]["posture"] = "guerre"
	etat[nation]["tours_guerre"] = 0


func faire_la_paix(nation: String) -> void:
	etat[nation]["posture"] = "paix"
	etat[nation]["tension"] = 10.0
	etat[nation]["tours_guerre"] = 0
	etat[nation]["treve"] = TREVE


## Première rencontre : une unité ou une colonie rivale à 2 cases ou moins des nôtres,
## ou une colonie rivale sur une case déjà explorée.
func _verifier_contact(nation: String) -> void:
	if etat[nation]["rencontre"]:
		return
	var leurs: Array[Vector2i] = []
	for c in colonies_de(nation):
		if jeu.brouillard.est_explore(c.case):
			rencontrer(nation)
			return
		leurs.append(c.case)
	for u in unites_de(nation):
		leurs.append(u.case)
	var nos: Array[Vector2i] = []
	for u in jeu.unites:
		nos.append(u.case)
	for c in jeu.colonies:
		nos.append(c.case)
	for a in leurs:
		if _distance_min(a, nos) <= 2:
			rencontrer(nation)
			return


func rencontrer(nation: String) -> void:
	if etat[nation]["rencontre"]:
		return
	etat[nation]["rencontre"] = true
	rencontres_a_annoncer.append(nation)


## Le texte du rapport diplomatique (touche D).
func rapport() -> String:
	var lignes := PackedStringArray()
	for nation in Regles.nations_rivales():
		var e: Dictionary = etat[nation]
		var peuple := nom_peuple(nation)
		if not e["rencontre"]:
			lignes.append("%s : pas encore rencontrés." % peuple)
		elif e["elimine"]:
			lignes.append("%s : chassés du Nouveau Monde." % peuple)
		else:
			var tension: float = e["tension"]
			var humeur := "cordiale" if tension < 30 else ("tendue" if tension < 55 else "hostile")
			var population := 0
			for c in colonies_de(nation):
				population += c.population()
			var soldats := 0
			for u in unites_de(nation):
				if u.est_militaire():
					soldats += 1
			var richesse: int = e.get("or", 0)
			var fortune := "pauvres" if richesse < 300 else ("aisés" if richesse < 1000 else ("riches" if richesse < 3000 else "très riches"))
			lignes.append("%s : %s, relations %s (tension %d %%).\n    %d colonie(s), %d colons, %d soldats ; on les dit %s." % [
					peuple, "EN GUERRE" if e["posture"] == "guerre" else "en paix", humeur, int(tension),
					colonies_de(nation).size(), population, soldats, fortune])
	return "\n".join(lignes)
