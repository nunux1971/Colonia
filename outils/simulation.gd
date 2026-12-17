## SIMULATION : un joueur automatique joue une PARTIE ENTIÈRE (jusqu'en 1850, ou l'année
## choisie), et vérifie à chaque tour que tout reste cohérent. À la fin : un bilan, puis
## la partie est enregistrée, rechargée et rejouée quelques tours (la sauvegarde complète).
##
## Le joueur est simple mais complet : il débarque, fonde des colonies, y fait entrer les
## colons, place au mieux, laboure et trace des routes, explore, fortifie ses soldats,
## commerce avec l'Europe (vendre, recruter, acheter des outils), règle l'impôt colonial,
## et peut déclarer l'indépendance. Les fenêtres (annonces, questions) sont acceptées.
##
## Les réglages de la partie (nation, niveau, carte…) sont dans la scène (simulation_*.tscn).
## Lancer une scène outils/simulation_*.tscn (F6). Le compte-rendu s'écrit dans la sortie.
##
## Vos DONNÉES sont protégées : les réglages (conseils lus, Panthéon…) et la sauvegarde
## automatique sont copiés au début et remis à la fin — même après une simulation
## interrompue (la copie restante est remise au lancement suivant).
extends Node

@export var nom := "A"
@export var nation := "france"
@export var difficulte := 3
@export var carte := "variee"
@export var initiation := false
## "normal" (10 %, puis 20 % à partir du tour 200, pour préparer l'indépendance),
## "lourd" (30 % : grèves, mais des cloches), "leger" (0 % : colons heureux).
@export var impot_plan := "normal"
## L'année où l'on déclare l'indépendance (0 : jamais).
@export var independance_en := 0
@export var annee_fin := 1850
@export var nombre_colonies := 6
## Trace les décisions des navires (pour chercher un blocage).
@export var trace := false

var jeu: Jeu
var anomalies := {}                # texte → [nombre, premier tour]
var fenetres := {}                 # titre → nombre (ce qui s'est ouvert pendant la partie)
var duree_tours: Array[int] = []   # ms par fin de tour
var maxima := {"colonies": 0, "habitants": 0, "unites": 0, "tresor": 0}
var evenements := {"greves": 0, "departs": 0, "famines": 0, "naissances": 0, "constructions": 0,
		"immigrants": 0, "ventes_europe": 0, "recrues": 0, "hausses_refusees": 0}
var _refus := 0
var _colonies_connues := {}        # nom → colonie (pour voir lesquelles on perd, et comment)
var _postures := {}                # nation rivale → paix / guerre…
var pertes: Array[String] = []
var guerres := 0

const FICHIERS_PROTEGES := ["user://reglages.cfg", "user://sauvegardes/partie_0.json",
		"user://sauvegardes/partie_0.info.json"]


func _ready() -> void:
	_proteger_donnees()
	print("=== SIMULATION %s : %s, niveau %d, carte %s%s, impôt %s, indépendance %s ===" % [nom,
			nation, difficulte, carte, " (initiation)" if initiation else "", impot_plan,
			str(independance_en) if independance_en > 0 else "jamais"])
	Jeu.parametres = {"nation": nation, "difficulte": difficulte, "carte": carte, "initiation": initiation}
	# Les animations vont 20 fois plus vite : la carte se libère vite entre deux tours.
	Engine.time_scale = 20.0
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _images(3)
	var debut := Time.get_ticks_msec()
	while jeu.annee() < annee_fin and jeu.tour < 800:
		await _jouer_tour()
		if jeu.tour % 50 == 0:
			_point()
	_point()
	print("Partie jouée en %.0f s (%d tours)." % [(Time.get_ticks_msec() - debut) / 1000.0, jeu.tour])
	_bilan()
	await _recharger()
	_restaurer_donnees()
	Engine.time_scale = 1.0
	print("=== FIN DE LA SIMULATION %s : %d anomalie%s ===" % [nom, anomalies.size(), "s" if anomalies.size() > 1 else ""])
	get_tree().quit()


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ================================================================== un tour

func _jouer_tour() -> void:
	await _fermer_fenetres()
	await _attendre_carte_libre()
	_regler_impot()
	_gerer_europe()
	# Les unités : plusieurs passes, car un ordre peut en libérer d'autres (débarquement).
	for passe in 2:
		for u in jeu.unites.duplicate():
			if is_instance_valid(u) and u in jeu.unites:
				var quoi := "%s %s" % [u.nom(), u.case]
				_jouer_unite(u)
				_verifier_listes("ordre à " + quoi)
				await _fermer_fenetres(false)
	if jeu.tour % 3 == 0:
		for c in jeu.colonies:
			var interdites: Dictionary = jeu.cases_occupees(c).duplicate()
			interdites.merge(jeu.amerindiens.terres_indiennes())
			c.placer_au_mieux(jeu.carte, jeu.brouillard, interdites)
	if independance_en > 0 and jeu.annee() >= independance_en and jeu.independance.etat == "":
		jeu._proclamer_independance()
		print("  %d : indépendance déclarée." % jeu.annee())
		await _fermer_fenetres()
	var avant := Time.get_ticks_msec()
	jeu.fin_du_tour()
	duree_tours.append(Time.get_ticks_msec() - avant)
	_verifier_listes("fin du tour")
	_compter_nouvelles()
	await _fermer_fenetres()
	_verifier_etat()


## Comme un joueur : on attend que les animations finissent et que les questions et les
## annonces en attente (choix d'un père fondateur, visite d'un village…) passent.
func _attendre_carte_libre() -> void:
	for i in 200:
		if jeu.carte_libre() and jeu._actions_carte.is_empty() and jeu._annonces_en_attente.is_empty() \
				and jeu._nouvelles_en_attente.is_empty():
			return
		await _images(1)
		await _fermer_fenetres(false)


## Toutes les fenêtres ouvertes : on accepte (le bouton OK), comme un joueur pressé.
func _fermer_fenetres(attendre := true) -> void:
	for passe in 4:
		if attendre:
			await _images(2)
		var ouvertes := 0
		for s in jeu.find_children("*", "SceneAnimee", true, false):
			s._finir()
		if jeu.ecran_colonie.visible:
			jeu.ecran_colonie.fermer()
		if jeu.ecran_europe.visible:
			jeu.ecran_europe.fermer()
		if jeu.ecran_congres.visible:
			jeu.ecran_congres.fermer()
		for w in jeu.find_children("*", "Window", true, false):
			if not is_instance_valid(w) or not w.visible:
				continue
			ouvertes += 1
			var titre := String(w.title).get_slice(" ", 0) if w.title != "" else w.get_class()
			fenetres[titre] = fenetres.get(titre, 0) + 1
			var titre_complet := String(w.title)
			if w is FenetreListe:
				(w as FenetreListe).fermer()
			elif w is AcceptDialog:
				# Un choix à faire (un père fondateur, une action au village…) : le premier.
				# Sinon OK. (En haute mer, OK = faire voile vers l'Europe.)
				var choix := _boutons_de_choix(w as AcceptDialog)
				if not choix.is_empty() and not "Haute mer" in w.title:
					choix[0].pressed.emit()
				else:
					(w as AcceptDialog).get_ok_button().pressed.emit()
				if is_instance_valid(w) and w.visible:
					w.hide()
					w.queue_free()
			elif w is PopupMenu:
				w.hide()
			_verifier_listes("fenêtre « %s »" % titre_complet)
		if ouvertes == 0 and passe > 0:
			return
		if not attendre:
			return


## Une unité en cours de suppression encore dans une liste, ou dans les deux listes : on le
## signale avec ce qui vient de se passer (pour trouver d'où ça vient).
func _verifier_listes(contexte: String) -> void:
	for liste in [["nos unités", jeu.unites], ["unités rivales", jeu.unites_rivales]]:
		for u in liste[1]:
			if not is_instance_valid(u):
				_anomalie("%s : une unité détruite y reste (après : %s)" % [liste[0], contexte])
			elif u.is_queued_for_deletion():
				_anomalie("%s : %s (%s, %s) va être détruite mais y reste (après : %s)" % [liste[0], u.nom(),
						u.proprietaire, u.case, contexte])
	for u in jeu.unites:
		if u in jeu.unites_rivales:
			_anomalie("%s est dans les deux listes (après : %s)" % [u.nom(), contexte])


## Les boutons ajoutés à une fenêtre (add_button), hors OK et Annuler.
func _boutons_de_choix(w: AcceptDialog) -> Array[Button]:
	var liste: Array[Button] = []
	var ok := w.get_ok_button()
	for b in ok.get_parent().get_children():
		if b is Button and b != ok and b.visible and not (b as Button).disabled \
				and not (w is ConfirmationDialog and b == (w as ConfirmationDialog).get_cancel_button()):
			liste.append(b)
	return liste


# ================================================================== les décisions

func _regler_impot() -> void:
	var g := jeu.gouvernement
	match impot_plan:
		"lourd":
			g.impot = 30
		"leger":
			g.impot = 0
		_:
			g.impot = 10 if jeu.tour < 200 else 20


func _jouer_unite(u: Unite) -> void:
	if u.fortifie or u.sentinelle or u.explorer or u.travail != "" or not u.chemin.is_empty() \
			or u.vers_europe or u.est_a_bord():
		return
	jeu.selectionner(u)
	if u.est_navire():
		_jouer_navire(u)
	elif u.type == "eclaireur":
		u.explorer = true
		jeu.explorer_auto(u)
	elif u.type in ["soldat", "dragon", "artillerie", "continental", "cavalerie"]:
		_aller_defendre(u)
	elif u.type == "pionnier" and u.outils >= Unite.OUTILS_PAR_TRAVAIL and not jeu.colonies.is_empty():
		_jouer_pionnier(u)
	elif u.type in ["chariot"]:
		u.sentinelle = true
	elif u.type == "tresor":
		var c := _colonie_proche(u.case, true)
		if c != null and c.case != u.case:
			jeu.donner_destination(u, c.case)
		else:
			u.sentinelle = true
	else:
		_jouer_colon(u)


func _jouer_navire(u: Unite) -> void:
	var ici := jeu.colonie_en(u.case)
	if trace and jeu.tour % 5 == 0:
		print("  [navire tour %d] case %s (%s), passagers %d, cales %d, mouvements %d, colonies %d, or %d, recrue %d" % [
				jeu.tour, u.case, jeu.carte.terrain_en(u.case.x, u.case.y), u.cargaison.size(), u.marchandises.size(),
				u.mouvements_restants, jeu.colonies.size(), jeu.europe.tresor, jeu.europe.prix_recrutement()])
	if not u.cargaison.is_empty():
		var cotes := jeu._cotes_de_debarquement(u)
		if jeu.colonies.is_empty() and not cotes.is_empty():
			jeu.deplacer_unite(u, cotes[0][0], true)          # débarquer, avant la 1re colonie
			return
		var c := _colonie_proche(u.case, true)
		if c != null:
			if c.case != u.case:
				jeu.donner_destination(u, c.case)              # au port : ils descendent
			return
		var terre := _terre_proche(u.case)
		if terre != Vector2i(-1, -1):
			jeu.donner_destination(u, terre)                  # débarquement à l'arrivée
		return
	if ici != null:
		# Au port : on charge ce qui se vend, puis cap sur l'Europe.
		for bien in ["Fourrures", "Manteaux", "Sucre", "Rhum", "Tabac", "Cigares", "Coton", "Tissu", "Argent"]:
			if u.places_libres() <= 0:
				break
			var n: int = mini(ici.entrepot[bien], Europe.CALE)
			if n >= 30:
				var charge := u.charger(bien, n)
				ici.entrepot[bien] -= charge
	if jeu.independance.etat != "":
		u.sentinelle = true
		return
	if ici != null or jeu.europe.tresor >= jeu.europe.prix_recrutement() + 200 or not u.marchandises.is_empty():
		jeu.partir_vers_europe_de_partout()
		if trace and jeu.tour % 5 == 0:
			print("    → vers l'Europe : chemin %d, vers_europe %s, sur la carte %s, message « %s »" % [u.chemin.size(),
					u.vers_europe, u in jeu.unites, jeu.dernier_message if "dernier_message" in jeu else "?"])
		return
	var c2 := _colonie_proche(u.case, true)
	if c2 != null and c2.case != u.case:
		jeu.donner_destination(u, c2.case)
	else:
		u.sentinelle = true


func _jouer_colon(u: Unite) -> void:
	var ici := jeu.colonie_en(u.case)
	var veut_fonder := jeu.colonies.size() < nombre_colonies and (ici == null or ici.population() >= 4)
	if ici != null and not veut_fonder:
		jeu.fonder_colonie()                                 # il entre dans la colonie
		return
	if jeu.carte.est_eau(u.case.x, u.case.y):
		return
	if ici == null and jeu.raison_refus_fondation(u) == "" and SitesFondation.note(jeu, u.case) >= 12.0 \
			and _distance_colonie(u.case) >= 4:
		jeu.fonder_colonie()
		return
	if veut_fonder:
		var site := _meilleur_site(u.case)
		if site != Vector2i(-1, -1) and site != u.case:
			jeu.donner_destination(u, site)
			return
		if site == u.case and jeu.raison_refus_fondation(u) == "":
			jeu.fonder_colonie()
			return
	var c := _colonie_proche(u.case, false)
	if c != null and c.case != u.case:
		jeu.donner_destination(u, c.case)
	elif c != null:
		jeu.fonder_colonie()
	else:
		u.sentinelle = true


func _jouer_pionnier(u: Unite) -> void:
	var c := _colonie_proche(u.case, false)
	if c == null:
		return
	# Une case autour de la colonie à labourer (ou une route à tracer), la plus proche.
	for travail_route in [false, true]:
		for d in Colonie.VOISINES:
			var v: Vector2i = c.case + d
			if not jeu.carte.dans_la_carte(v.x, v.y) or jeu.carte.est_eau(v.x, v.y) \
					or jeu.carte.terrain_en(v.x, v.y) == "arctique" or jeu.carte.relief_en(v.x, v.y) >= 2:
				continue
			if jeu.amerindiens.terres_indiennes().has(v):
				continue
			var a_faire := not jeu.carte.route_en(v.x, v.y) if travail_route else not jeu.carte.laboure_en(v.x, v.y)
			if not a_faire or _travail_en_cours(v):
				continue
			if u.case == v:
				jeu.commencer_travail(travail_route)
			else:
				jeu.donner_destination(u, v)
			return
	u.sentinelle = true


func _travail_en_cours(v: Vector2i) -> bool:
	for autre in jeu.unites:
		if autre.travail != "" and autre.case == v:
			return true
	return false


func _aller_defendre(u: Unite) -> void:
	var meilleure: Colonie = null
	var moins := 999
	for c in jeu.colonies:
		var n := jeu.unites_en(c.case).filter(func(x: Unite) -> bool: return x.est_militaire()).size()
		if n < moins:
			moins = n
			meilleure = c
	if meilleure == null:
		_jouer_colon(u)            # avant la première colonie, un soldat peut fonder
		return
	if u.case == meilleure.case or jeu.colonie_en(u.case) != null:
		u.fortifie = true
		u.mouvements_restants = 0
	else:
		jeu.donner_destination(u, meilleure.case)


func _gerer_europe() -> void:
	var e := jeu.europe
	for navire in e.navires_au_port.duplicate():
		for i in range(navire.marchandises.size() - 1, -1, -1):
			var bien: String = navire.marchandises[i]["bien"]
			if bien in e.boycotts or bien == "Outils":
				continue
			e.vendre(navire, i)
			evenements["ventes_europe"] += 1
			if not e.hausse_proposee.is_empty():
				_refus += 1
				if _refus % 4 == 0:
					jeu.ecran_europe._refuser_hausse(ConfirmationDialog.new())
					evenements["hausses_refusees"] += 1
				else:
					e.impot = e.hausse_proposee["nouveau"]
					e.hausse_proposee = {}
		var manque_outils := jeu.colonies.any(func(c: Colonie) -> bool: return c.entrepot["Outils"] < 30)
		if manque_outils and e.tresor > 1500 and not "Outils" in e.boycotts and navire.places_libres() > 0:
			e.acheter(navire, "Outils", 100)
		while e.tresor >= e.prix_recrutement() + 300 and e.quais.size() < 4:
			e.recruter(0, jeu.fabriquer_unite)
			evenements["recrues"] += 1
		for q in e.quais.duplicate():
			if navire.places_libres() <= 0:
				break
			e.quais.erase(q)
			navire.embarquer(q)
		e.partir_pour_amerique(navire)


# ================================================================== la carte

func _colonie_proche(depuis: Vector2i, cotiere: bool) -> Colonie:
	var meilleure: Colonie = null
	var d_min := 9999
	for c in jeu.colonies:
		if cotiere and not c.est_cotiere(jeu.carte):
			continue
		var d := maxi(absi(c.case.x - depuis.x), absi(c.case.y - depuis.y))
		if d < d_min:
			d_min = d
			meilleure = c
	return meilleure


func _distance_colonie(c: Vector2i) -> int:
	var d_min := 9999
	for col in jeu.colonies + jeu.colonies_rivales:
		d_min = mini(d_min, maxi(absi(col.case.x - c.x), absi(col.case.y - c.y)))
	return d_min


func _meilleur_site(depuis: Vector2i) -> Vector2i:
	var meilleur := Vector2i(-1, -1)
	var note_max := 0.0
	for dy in range(-8, 9):
		for dx in range(-8, 9):
			var c := depuis + Vector2i(dx, dy)
			if _distance_colonie(c) < 4:
				continue
			var n := SitesFondation.note(jeu, c) - 0.3 * maxi(absi(dx), absi(dy))
			if n > note_max:
				note_max = n
				meilleur = c
	return meilleur


func _terre_proche(depuis: Vector2i) -> Vector2i:
	for r in range(1, 30):
		var meilleure := Vector2i(-1, -1)
		var note_max := -1.0
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := depuis + Vector2i(dx, dy)
				if not jeu.carte.dans_la_carte(c.x, c.y) or jeu.carte.est_eau(c.x, c.y):
					continue
				if jeu.amerindiens.village_en(c) != null or jeu.existe_colonie_en(c):
					continue
				var n := SitesFondation.note(jeu, c)
				if n > note_max:
					note_max = n
					meilleure = c
		if meilleure != Vector2i(-1, -1):
			return meilleure
	return Vector2i(-1, -1)


# ================================================================== les vérifications

func _anomalie(texte: String) -> void:
	if not anomalies.has(texte):
		anomalies[texte] = [0, jeu.tour]
		print("  ANOMALIE (tour %d, %d) : %s" % [jeu.tour, jeu.annee(), texte])
	anomalies[texte][0] += 1


func _verifier_etat() -> void:
	var e := jeu.europe
	if e.tresor < 0:
		_anomalie("trésor négatif (%d)" % e.tresor)
	if not jeu.gouvernement.impot in Gouvernement.TAUX:
		_anomalie("impôt colonial hors des taux possibles (%d)" % jeu.gouvernement.impot)
	var habitants := 0
	for c in jeu.colonies:
		habitants += c.population()
		if c.population() < 1:
			_anomalie("colonie sans habitant : %s" % c.nom)
		for bien in Regles.MARCHANDISES:
			var n: int = c.entrepot[bien]
			if n < 0:
				_anomalie("entrepôt négatif (%s)" % bien)
			if bien != "Nourriture" and n > c.capacite():
				evenements["entrepot_deborde"] = evenements.get("entrepot_deborde", 0) + 1
		if c.marteaux < 0:
			_anomalie("marteaux négatifs")
		var s := Gouvernement.satisfaction(c)
		if s < -3 or s > 3:
			_anomalie("satisfaction hors de -3..3 (%d)" % s)
		if c.greve != "" and not c.greve in Regles.ORDRE_PRODUCTION:
			_anomalie("grève sur un bâtiment inconnu (%s)" % c.greve)
		var cases := {}
		var dans := {}
		for h in c.habitants:
			if h.poste == "case":
				var d := Vector2i(h.dx, h.dy)
				if cases.has(d):
					_anomalie("deux colons sur la même case")
				cases[d] = true
			elif h.poste == "batiment":
				dans[h.batiment] = dans.get(h.batiment, 0) + 1
			else:
				_anomalie("habitant sans poste")
		for cle in dans:
			if dans[cle] > c.places_batiment(cle):
				_anomalie("bâtiment trop plein (%s)" % cle)
		if c.projet != "" and not Regles.PROJETS.has(c.projet):
			_anomalie("chantier inconnu (%s)" % c.projet)
	for u in jeu.unites:
		if not is_instance_valid(u):
			_anomalie("unité détruite restée dans la liste")
			continue
		if not jeu.carte.dans_la_carte(u.case.x, u.case.y):
			_anomalie("unité hors de la carte (%s)" % u.type)
		elif u.est_navire() and not jeu.carte.est_eau(u.case.x, u.case.y) and jeu.colonie_en(u.case) == null:
			_anomalie("navire sur la terre ferme")
		elif not u.est_navire() and not u.est_a_bord() and jeu.carte.est_eau(u.case.x, u.case.y):
			_anomalie("unité de terre sur l'eau (%s)" % u.type)
		if u.est_a_bord() and not u.transporteur in jeu.unites:
			_anomalie("passager d'un navire qui n'est plus sur la carte")
		for p in u.cargaison:
			if p.transporteur != u:
				_anomalie("passager dont le transporteur ne correspond pas")
	# Les colonies perdues, et comment ; les guerres qui commencent ou finissent.
	for c in jeu.colonies:
		_colonies_connues[c.nom] = c
	for nom_c in _colonies_connues.keys():
		var c: Colonie = _colonies_connues[nom_c]
		if not is_instance_valid(c) or not c in jeu.colonies:
			var comment := "abandonnée"
			if is_instance_valid(c) and c in jeu.colonies_rivales:
				comment = "prise par %s" % ("le roi" if c.proprietaire == "roi" else c.proprietaire)
			var texte := "%d : %s %s (%d habitants, %d soldats autour)" % [jeu.annee(), nom_c, comment,
					c.population() if is_instance_valid(c) else 0,
					jeu.unites_rivales.filter(func(x: Unite) -> bool: return is_instance_valid(c) and \
							maxi(absi(x.case.x - c.case.x), absi(x.case.y - c.case.y)) <= 2).size()]
			pertes.append(texte)
			print("  PERTE " + texte)
			_colonies_connues.erase(nom_c)
	for nation_r in jeu.rivaux.etat:
		var p: String = jeu.rivaux.etat[nation_r].get("posture", "?")
		if _postures.get(nation_r, "paix") != p:
			if p == "guerre":
				guerres += 1
			print("  %d : %s → %s (tension %.0f)" % [jeu.annee(), nation_r, p, float(jeu.rivaux.etat[nation_r].get("tension", 0.0))])
			_postures[nation_r] = p
	var vus := {}
	for c in jeu.colonies + jeu.colonies_rivales:
		if vus.has(c.nom):
			_anomalie("deux colonies portent le même nom (%s)" % c.nom)
		vus[c.nom] = true
	maxima["colonies"] = maxi(maxima["colonies"], jeu.colonies.size())
	maxima["habitants"] = maxi(maxima["habitants"], habitants)
	maxima["unites"] = maxi(maxima["unites"], jeu.unites.size())
	maxima["tresor"] = maxi(maxima["tresor"], e.tresor)


func _compter_nouvelles() -> void:
	for c in jeu.colonies:
		for n in c.nouvelles:
			if n.begins_with("Grève"):
				evenements["greves"] += 1
			elif "repart en Europe" in n:
				evenements["departs"] += 1
			elif "amine" in n:
				evenements["famines"] += 1
			elif "nouveau colon est né" in n:
				evenements["naissances"] += 1
			elif "a terminé" in n:
				evenements["constructions"] += 1
	if jeu.europe.immigres_croix > evenements["immigrants"]:
		evenements["immigrants"] = jeu.europe.immigres_croix


# ================================================================== comptes-rendus

func _point() -> void:
	var habitants := 0
	for c in jeu.colonies:
		habitants += c.population()
	var rivaux := 0
	for c in jeu.colonies_rivales:
		rivaux += 1
	var soutien := jeu.independance.soutien_global() if jeu.independance.has_method("soutien_global") else -1
	print("  %s tour %3d : %d colonies, %d habitants, %d unités, %d or, impôt colonial %d %%, soutien %d %%, roi %d %%, rivaux %d colonies, indépendance « %s », %d ms/tour" % [
			jeu.date_texte().lpad(15), jeu.tour, jeu.colonies.size(), habitants, jeu.unites.size(), jeu.europe.tresor,
			jeu.gouvernement.impot, soutien, jeu.europe.impot, rivaux, jeu.independance.etat,
			_moyenne(duree_tours.slice(-50))])


func _moyenne(liste: Array) -> int:
	if liste.is_empty():
		return 0
	var t := 0
	for x in liste:
		t += x
	return t / liste.size()


func _bilan() -> void:
	var s := jeu.score()
	print("BILAN %s :" % nom)
	print("  score : %d points" % s[1])
	for l in s[0]:
		print("    %s : %d" % [l[0], l[1]])
	print("  maxima : %s" % str(maxima))
	print("  événements : %s" % str(evenements))
	var plus_lent := 0
	for d in duree_tours:
		plus_lent = maxi(plus_lent, d)
	print("  fin de tour : %d ms en moyenne, %d ms au plus" % [_moyenne(duree_tours), plus_lent])
	print("  pères fondateurs : %d   ·   guerres déclarées : %d   ·   impôt du roi : %d %%   ·   boycotts : %s" % [
			jeu.congres.membres.size(), guerres, jeu.europe.impot, str(jeu.europe.boycotts)])
	var titres := fenetres.keys()
	titres.sort_custom(func(a: String, b: String) -> bool: return fenetres[a] > fenetres[b])
	var lignes := PackedStringArray()
	for t in titres.slice(0, 15):
		lignes.append("%s ×%d" % [t, fenetres[t]])
	print("  fenêtres ouvertes : %s" % ", ".join(lignes))
	var etats := {}
	for u in jeu.unites:
		var etat := "fortifié" if u.fortifie else ("sentinelle" if u.sentinelle else ("explore" if u.explorer \
				else ("travaille" if u.travail != "" else ("en route" if not u.chemin.is_empty() else "libre"))))
		var cle := "%s (%s)" % [u.nom(), etat]
		etats[cle] = etats.get(cle, 0) + 1
	print("  unités sur la carte : %s" % str(etats))
	print("  sur les quais d'Europe : %d   ·   navires au port d'Europe : %d   ·   en mer : %d" % [
			jeu.europe.quais.size(), jeu.europe.navires_au_port.size(), jeu.europe.voyages.size()])
	print("  colonies perdues : %d" % pertes.size())
	if anomalies.is_empty():
		print("  anomalies : aucune")
	else:
		for a in anomalies:
			print("  ANOMALIE : %s (×%d, dès le tour %d)" % [a, anomalies[a][0], anomalies[a][1]])


## La sauvegarde complète : on enregistre (en texte JSON, comme sur le disque), on
## recharge dans une partie neuve, on compare, puis on rejoue quelques tours.
func _recharger() -> void:
	var d := Sauvegarde.vers_dictionnaire(jeu)
	var relu = JSON.parse_string(JSON.stringify(d, "\t"))
	var attendu := {"tour": jeu.tour, "colonies": jeu.colonies.size(), "unites": jeu.unites.size(),
			"tresor": jeu.europe.tresor, "impot": jeu.gouvernement.impot, "habitants": maxima["habitants"]}
	var tensions := {}
	for n in jeu.rivaux.etat:
		tensions[n] = [jeu.rivaux.etat[n].get("or", -1), jeu.rivaux.etat[n].get("treve", -1)]
	attendu["rivaux"] = tensions
	var habitants := 0
	for c in jeu.colonies:
		habitants += c.population()
	attendu["habitants"] = habitants
	jeu.queue_free()
	await _images(3)
	Jeu.partie_a_charger = relu
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _images(4)
	await _fermer_fenetres()
	var habitants2 := 0
	for c in jeu.colonies:
		habitants2 += c.population()
	var obtenu := {"tour": jeu.tour, "colonies": jeu.colonies.size(), "unites": jeu.unites.size(),
			"tresor": jeu.europe.tresor, "impot": jeu.gouvernement.impot, "habitants": habitants2}
	var tensions2 := {}
	for n in jeu.rivaux.etat:
		tensions2[n] = [jeu.rivaux.etat[n].get("or", -1), jeu.rivaux.etat[n].get("treve", -1)]
	obtenu["rivaux"] = tensions2
	if obtenu == attendu:
		print("  rechargement : identique (%s)" % str(obtenu))
	else:
		_anomalie("rechargement différent : %s au lieu de %s" % [str(obtenu), str(attendu)])
	for i in 10:
		await _jouer_tour()
	print("  10 tours rejoués après le rechargement : %d colonies, %d or." % [jeu.colonies.size(), jeu.europe.tresor])


# ================================================================== vos données

func _proteger_donnees() -> void:
	DirAccess.make_dir_recursive_absolute(Sauvegarde.DOSSIER)
	for f in FICHIERS_PROTEGES:
		var copie: String = f + ".avant_simulation"
		var absent: String = f + ".absent_avant_simulation"
		if FileAccess.file_exists(copie) or FileAccess.file_exists(absent):
			continue                     # une simulation interrompue : sa copie fait foi
		if FileAccess.file_exists(f):
			DirAccess.copy_absolute(f, copie)
		else:
			FileAccess.open(absent, FileAccess.WRITE).store_string("")


func _restaurer_donnees() -> void:
	for f in FICHIERS_PROTEGES:
		var copie: String = f + ".avant_simulation"
		var absent: String = f + ".absent_avant_simulation"
		if FileAccess.file_exists(copie):
			DirAccess.copy_absolute(copie, f)
			DirAccess.remove_absolute(copie)
		elif FileAccess.file_exists(absent):
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(f)
			DirAccess.remove_absolute(absent)
	print("  vos réglages et votre sauvegarde automatique sont remis comme avant.")
