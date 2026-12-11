## SAUVEGARDE et CHARGEMENT d'une partie (touches F5 et F9).
##
## Tout l'état du jeu est transformé en un grand DICTIONNAIRE de valeurs simples
## (nombres, textes, listes), puis écrit au format JSON dans un fichier texte.
## Les objets (Unite, Colonie…) ne peuvent pas être écrits tels quels : chaque classe a
## donc sa fonction « vers dictionnaire » et sa fonction inverse « depuis dictionnaire ».
##
## Le fichier est dans le dossier des données de l'utilisateur (user://), sous Linux :
##   ~/.local/share/godot/app_userdata/Nouveau Monde/sauvegarde.json
## C'est un fichier texte : on peut l'ouvrir pour voir comment la partie est enregistrée.
##
## Pour CHARGER, on relance la scène (reload_current_scene) en lui laissant la partie à
## reconstruire dans Jeu.partie_a_charger : tout repart de zéro, proprement.
class_name Sauvegarde
extends RefCounted

const CHEMIN := "user://sauvegarde.json"
const VERSION := 1


static func existe() -> bool:
	return FileAccess.file_exists(CHEMIN)


## Écrit la partie dans le fichier. Renvoie un message pour le joueur.
static func enregistrer(jeu: Jeu) -> String:
	var fichier := FileAccess.open(CHEMIN, FileAccess.WRITE)
	if fichier == null:
		return "Impossible d'enregistrer la partie (erreur %d)." % FileAccess.get_open_error()
	# « \t » : le fichier est indenté avec des tabulations, plus lisible pour un humain.
	fichier.store_string(JSON.stringify(vers_dictionnaire(jeu), "\t"))
	fichier.close()
	return "Partie enregistrée (%d). F9 pour la recharger." % jeu.annee()


## Lit le fichier de sauvegarde. Renvoie un dictionnaire vide en cas de problème.
static func lire() -> Dictionary:
	if not existe():
		return {}
	var donnees = JSON.parse_string(FileAccess.get_file_as_string(CHEMIN))
	if not donnees is Dictionary or int(donnees.get("version", 0)) != VERSION:
		return {}
	return donnees


# ================================================================== écrire

static func vers_dictionnaire(jeu: Jeu) -> Dictionary:
	var colonies := []
	for c in jeu.colonies + jeu.colonies_rivales:
		colonies.append(colonie_vers(c))
	# Les passagers sont enregistrés DANS leur navire : on ne garde ici que les unités à terre
	# ou les navires (sinon les passagers seraient enregistrés deux fois).
	var unites := []
	for u in jeu.unites + jeu.unites_rivales:
		if not u.est_a_bord():
			unites.append(unite_vers(u))
	var ruines := []
	for c in jeu.rumeurs.cases():
		ruines.append(case_vers(c))
	return {
		"version": VERSION,
		"nation": Regles.joueur,
		"difficulte": Regles.difficulte,
		"tour": jeu.tour,
		"carte": carte_vers(jeu.carte),
		# Les octets du brouillard, encodés en « base64 » (du texte compact).
		"explore": Marshalls.raw_to_base64(jeu.brouillard.donnees()),
		"colonies": colonies,
		"unites": unites,
		"europe": europe_vers(jeu.europe),
		"rivaux": jeu.rivaux.etat,
		"amerindiens": amerindiens_vers(jeu.amerindiens),
		"rumeurs": ruines,
		"congres": {"membres": jeu.congres.membres, "candidat": jeu.congres.candidat,
				"cloches": jeu.congres.cloches},
		"independance": {"etat": jeu.independance.etat, "armee": jeu.independance.armee,
				"minuteur": jeu.independance.minuteur, "cloches_guerre": jeu.independance.cloches_guerre,
				"intervention_arrivee": jeu.independance.intervention_arrivee,
				"vaisseaux": jeu.independance.vaisseaux},
		"camera": [jeu.camera.position.x, jeu.camera.position.y],
	}


static func carte_vers(carte: DonneesCarte) -> Dictionary:
	var cibles := {}
	for nation in carte.cibles_rivaux:
		cibles[nation] = case_vers(carte.cibles_rivaux[nation])
	var regions := {}
	for tribu in carte.regions_tribus:
		var r: Vector2 = carte.regions_tribus[tribu]
		regions[tribu] = [r.x, r.y]
	return {
		"largeur": carte.largeur, "hauteur": carte.hauteur,
		"terrain": Array(carte.terrain),
		"foret": Marshalls.raw_to_base64(carte.foret),
		"relief": Marshalls.raw_to_base64(carte.relief),
		"laboure": Marshalls.raw_to_base64(carte.laboure),
		"route": Marshalls.raw_to_base64(carte.route),
		"ressource": Marshalls.raw_to_base64(carte.ressource),
		"depart": case_vers(carte.depart),
		"cibles_rivaux": cibles,
		# Vector2 → [x, y] (JSON ne connaît pas les vecteurs).
		"regions_tribus": regions,
	}


static func unite_vers(u: Unite) -> Dictionary:
	var passagers := []
	for p in u.cargaison:
		passagers.append(unite_vers(p))       # une fonction qui s'appelle elle-même : « récursive »
	var chemin := []
	for c in u.chemin:
		chemin.append(case_vers(c))
	var objectif := {}
	if not u.objectif.is_empty():
		objectif = {"action": u.objectif["action"], "case": case_vers(u.objectif["case"])}
	return {
		"type": u.type, "proprietaire": u.proprietaire, "specialite": u.specialite,
		"case": case_vers(u.case), "mouvements": u.mouvements_restants, "outils": u.outils,
		"travail": u.travail, "tours_travail": u.tours_travail, "fortifie": u.fortifie,
		"sentinelle": u.sentinelle,
		"route": _route_vers(u.route),
		"chemin": chemin, "vers_europe": u.vers_europe,
		"case_depart_europe": case_vers(u.case_depart_europe),
		"objectif": objectif, "marchandises": u.marchandises, "cargaison": passagers,
		"reparation": u.reparation,
		"endommagee": u.endommagee,
		"valeur": u.valeur,
		"attend": u.attend,
		"debarquer_en": case_vers(u.debarquer_en),
	}


static func colonie_vers(c: Colonie) -> Dictionary:
	var habitants := []
	for h in c.habitants:
		habitants.append({"type": h.type, "specialite": h.specialite, "poste": h.poste,
				"dx": h.dx, "dy": h.dy, "bien": h.bien, "batiment": h.batiment,
				"metier_pratique": h.metier_pratique, "experience": h.experience,
				"enseignement": h.enseignement})
	return {
		"nom": c.nom, "case": case_vers(c.case), "proprietaire": c.proprietaire,
		"tour_fondation": c.tour_fondation, "habitants": habitants, "entrepot": c.entrepot,
		"construits": c.construits, "projet": c.projet, "marteaux": c.marteaux,
		"cloches": c.cloches, "minuteur": c.minuteur,
	}


static func europe_vers(e: Europe) -> Dictionary:
	var quais := []
	for u in e.quais:
		quais.append(unite_vers(u))
	var au_port := []
	for u in e.navires_au_port:
		au_port.append(unite_vers(u))
	var voyages := []
	for v in e.voyages:
		voyages.append({"navire": unite_vers(v["navire"]), "vers": v["vers"], "tours": v["tours"]})
	return {
		"tresor": e.tresor, "impot": e.impot, "marche": e.marche, "recrues": e.recrues,
		"candidats": e.candidats, "quais": quais, "navires_au_port": au_port, "voyages": voyages,
		"croix": e.croix, "immigres_croix": e.immigres_croix, "achats_artillerie": e.achats_artillerie,
		"boycotts": e.boycotts,
	}


static func amerindiens_vers(a: Amerindiens) -> Dictionary:
	var villages := []
	for v in a.villages:
		var terres := []
		for w in v.terres:
			terres.append(case_vers(w))
		villages.append({
			"case": case_vers(v.case), "tribu": v.tribu, "genre": v.genre, "competence": v.competence,
			"produit": v.produit, "desirs": v.desirs, "alarme": v.alarme, "tresor": v.tresor,
			"tresor_max": v.tresor_max, "braves": v.braves, "parle": v.parle, "instruit": v.instruit,
			"visite": v.visite, "mission": v.mission, "terres": terres,
			"chevaux": v.chevaux, "mousquets": v.mousquets,
		})
	# Un brave est rattaché à son village par le NUMÉRO du village dans la liste.
	var braves := []
	for b in a.braves:
		braves.append({"case": case_vers(b.case), "village": a.villages.find(b.village), "hostile": b.hostile,
				"arme": b.arme, "monte": b.monte})
	return {"villages": villages, "rencontrees": a.rencontrees, "braves": braves}


## JSON ne connaît pas Vector2i : on écrit une case comme une liste [x, y].
## Une route commerciale : les étapes « colonie » (Vector2i) deviennent des listes [x, y].
static func _route_vers(route: Dictionary) -> Dictionary:
	if route.is_empty():
		return {}
	var etapes := []
	for e in route["etapes"]:
		var lieu = e["lieu"]
		etapes.append({"lieu": lieu if lieu is String else case_vers(lieu),
				"charger": e["charger"], "decharger": e["decharger"]})
	return {"etapes": etapes, "suivante": route["suivante"]}


static func _route_depuis(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	var etapes := []
	for e in d["etapes"]:
		var lieu = e["lieu"]
		etapes.append({"lieu": lieu if lieu is String else case_depuis(lieu),
				"charger": Array(e["charger"]), "decharger": Array(e["decharger"])})
	return {"etapes": etapes, "suivante": int(d["suivante"])}


static func case_vers(c: Vector2i) -> Array:
	return [c.x, c.y]


# ================================================================== relire

## Attention : en JSON, tous les nombres reviennent comme des décimaux (float).
## D'où les int(…) partout où l'on attend un entier.
static func case_depuis(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


static func carte_depuis(d: Dictionary) -> DonneesCarte:
	var c := DonneesCarte.new()
	c.largeur = int(d["largeur"])
	c.hauteur = int(d["hauteur"])
	c.terrain = PackedStringArray(d["terrain"])
	c.foret = Marshalls.base64_to_raw(d["foret"])
	c.relief = Marshalls.base64_to_raw(d["relief"])
	c.laboure = Marshalls.base64_to_raw(d["laboure"])
	c.route = Marshalls.base64_to_raw(d["route"])
	# (Les anciennes sauvegardes n'avaient pas de ressources : on les sème.)
	if d.has("ressource"):
		c.ressource = Marshalls.base64_to_raw(d["ressource"])
		c.nettoyer_ressources()
	else:
		c.placer_ressources(c.largeur * 7919 + c.hauteur)
	c.depart = case_depuis(d["depart"])
	for nation in d["cibles_rivaux"]:
		c.cibles_rivaux[nation] = case_depuis(d["cibles_rivaux"][nation])
	var regions: Dictionary = d.get("regions_tribus", {})
	for tribu in regions:
		c.regions_tribus[tribu] = Vector2(float(regions[tribu][0]), float(regions[tribu][1]))
	return c


## Recrée une unité (hors de la scène : c'est le jeu qui l'y ajoute) et ses passagers.
static func unite_depuis(d: Dictionary, jeu: Jeu) -> Unite:
	var proprietaire: String = d["proprietaire"]
	var couleur: Color = jeu.couleur_joueur if proprietaire == "" else Regles.nation(proprietaire)["couleur"]
	var u := Unite.new(d["type"], case_depuis(d["case"]), couleur, d["specialite"])
	u.proprietaire = proprietaire
	u.mouvements_restants = int(d["mouvements"])
	u.outils = int(d["outils"])
	u.travail = d["travail"]
	u.tours_travail = int(d["tours_travail"])
	u.fortifie = d["fortifie"]
	u.sentinelle = bool(d.get("sentinelle", false))
	u.route = _route_depuis(d.get("route", {}))
	u.reparation = int(d.get("reparation", 0))
	u.endommagee = d.get("endommagee", false)
	u.valeur = int(d.get("valeur", 0))
	u.attend = bool(d.get("attend", false))
	if d.has("debarquer_en"):
		u.debarquer_en = case_depuis(d["debarquer_en"])
	for c in d["chemin"]:
		u.chemin.append(case_depuis(c))
	u.vers_europe = d["vers_europe"]
	u.case_depart_europe = case_depuis(d["case_depart_europe"])
	if not d["objectif"].is_empty():
		u.objectif = {"action": d["objectif"]["action"], "case": case_depuis(d["objectif"]["case"])}
	for cale in d["marchandises"]:
		u.marchandises.append({"bien": cale["bien"], "quantite": int(cale["quantite"])})
	for pd in d["cargaison"]:
		var p := unite_depuis(pd, jeu)
		u.cargaison.append(p)
		p.transporteur = u
		p.visible = false
	return u


static func colonie_depuis(d: Dictionary, jeu: Jeu) -> Colonie:
	var proprietaire: String = d["proprietaire"]
	var couleur: Color = jeu.couleur_joueur if proprietaire == "" else Regles.nation(proprietaire)["couleur"]
	var c := Colonie.new(d["nom"], case_depuis(d["case"]), couleur, int(d["tour_fondation"]))
	c.proprietaire = proprietaire
	for hd in d["habitants"]:
		var h := Habitant.new(hd["specialite"])
		h.type = hd["type"]
		h.poste = hd["poste"]
		h.dx = int(hd["dx"])
		h.dy = int(hd["dy"])
		h.bien = hd["bien"]
		h.batiment = hd["batiment"]
		h.metier_pratique = hd.get("metier_pratique", "")
		h.experience = int(hd.get("experience", 0))
		h.enseignement = int(hd.get("enseignement", 0))
		c.habitants.append(h)
	for bien in d["entrepot"]:
		c.entrepot[bien] = int(d["entrepot"][bien])
	for cle in d["construits"]:
		c.construits.append(cle)
	c.projet = d["projet"]
	c.marteaux = int(d["marteaux"])
	c.cloches = int(d["cloches"])
	c.minuteur = int(d["minuteur"])
	return c


static func europe_depuis(d: Dictionary, e: Europe, jeu: Jeu) -> void:
	e.tresor = int(d["tresor"])
	e.impot = int(d["impot"])
	e.recrues = int(d["recrues"])
	e.croix = int(d.get("croix", 0))
	e.immigres_croix = int(d.get("immigres_croix", 0))
	e.achats_artillerie = int(d.get("achats_artillerie", 0))
	for bien in d.get("boycotts", []):
		e.boycotts.append(bien)
	for bien in d["marche"]:
		var m: Dictionary = d["marche"][bien]
		e.marche[bien] = {"vente": int(m["vente"]), "ecart": int(m["ecart"]),
				"volume": int(m["volume"]), "cumul": int(m["cumul"])}
	e.candidats.clear()
	for spe in d["candidats"]:
		e.candidats.append(spe)
	for ud in d["quais"]:
		e.quais.append(unite_depuis(ud, jeu))
	for ud in d["navires_au_port"]:
		e.navires_au_port.append(unite_depuis(ud, jeu))
	for v in d["voyages"]:
		e.voyages.append({"navire": unite_depuis(v["navire"], jeu), "vers": v["vers"], "tours": int(v["tours"])})


static func congres_depuis(d: Dictionary, c: Congres) -> void:
	for cle in d["membres"]:
		c.membres.append(cle)
	c.candidat = d["candidat"]
	c.cloches = int(d["cloches"])


static func independance_depuis(d: Dictionary, i: Independance) -> void:
	i.etat = d["etat"]
	i.minuteur = int(d["minuteur"])
	i.cloches_guerre = int(d.get("cloches_guerre", 0))
	i.intervention_arrivee = d.get("intervention_arrivee", false)
	i.vaisseaux = int(d.get("vaisseaux", Independance.VAISSEAUX_DEPART))
	for role in d["armee"]:
		i.armee[role] = int(d["armee"][role])


static func amerindiens_depuis(d: Dictionary, a: Amerindiens) -> void:
	for t in d["rencontrees"]:
		a.rencontrees.append(t)
	for vd in d["villages"]:
		var v := Village.new(case_depuis(vd["case"]), vd["tribu"])
		v.genre = vd["genre"]
		v.competence = vd["competence"]
		v.produit = vd["produit"]
		for bien in vd["desirs"]:
			v.desirs.append(bien)
		v.alarme = float(vd["alarme"])
		v.tresor = int(vd["tresor"])
		v.tresor_max = int(vd["tresor_max"])
		v.braves = int(vd["braves"])
		v.parle = vd["parle"]
		v.instruit = vd["instruit"]
		v.visite = vd["visite"]
		v.mission = vd.get("mission", false)
		v.chevaux = int(vd.get("chevaux", 0))
		v.mousquets = int(vd.get("mousquets", 0))
		for w in vd.get("terres", []):
			v.terres.append(case_depuis(w))
		a.ajouter_village(v)
	# Sauvegarde d'avant les terres indiennes : on les attribue maintenant.
	if not d["villages"].is_empty() and not d["villages"][0].has("terres"):
		a.attribuer_terres()
	for bd in d.get("braves", []):
		var i := int(bd["village"])
		if i >= 0 and i < a.villages.size():
			var b := Brave.new(a.villages[i], case_depuis(bd["case"]))
			b.hostile = bd.get("hostile", false)
			b.arme = bd.get("arme", false)
			b.monte = bd.get("monte", false)
			a.ajouter_brave(b)


## Remet l'état des rivaux (les nombres redeviennent des entiers ou des décimaux).
static func rivaux_depuis(d: Dictionary, r: Rivaux) -> void:
	for nation in d:
		var e: Dictionary = d[nation]
		r.etat[nation] = {
			"posture": e["posture"], "rencontre": e["rencontre"], "tension": float(e["tension"]),
			"tours_guerre": int(e["tours_guerre"]), "noms": int(e["noms"]),
			"immigration": int(e["immigration"]), "elimine": e["elimine"],
		}
