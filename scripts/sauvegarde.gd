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
	return {
		"version": VERSION,
		"tour": jeu.tour,
		"carte": carte_vers(jeu.carte),
		# Les octets du brouillard, encodés en « base64 » (du texte compact).
		"explore": Marshalls.raw_to_base64(jeu.brouillard.donnees()),
		"colonies": colonies,
		"unites": unites,
		"europe": europe_vers(jeu.europe),
		"rivaux": jeu.rivaux.etat,
		"camera": [jeu.camera.position.x, jeu.camera.position.y],
	}


static func carte_vers(carte: DonneesCarte) -> Dictionary:
	var cibles := {}
	for nation in carte.cibles_rivaux:
		cibles[nation] = case_vers(carte.cibles_rivaux[nation])
	return {
		"largeur": carte.largeur, "hauteur": carte.hauteur,
		"terrain": Array(carte.terrain),
		"foret": Marshalls.raw_to_base64(carte.foret),
		"relief": Marshalls.raw_to_base64(carte.relief),
		"laboure": Marshalls.raw_to_base64(carte.laboure),
		"route": Marshalls.raw_to_base64(carte.route),
		"depart": case_vers(carte.depart),
		"cibles_rivaux": cibles,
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
		"chemin": chemin, "vers_europe": u.vers_europe,
		"case_depart_europe": case_vers(u.case_depart_europe),
		"objectif": objectif, "marchandises": u.marchandises, "cargaison": passagers,
	}


static func colonie_vers(c: Colonie) -> Dictionary:
	var habitants := []
	for h in c.habitants:
		habitants.append({"type": h.type, "specialite": h.specialite, "poste": h.poste,
				"dx": h.dx, "dy": h.dy, "bien": h.bien, "batiment": h.batiment})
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
	}


## JSON ne connaît pas Vector2i : on écrit une case comme une liste [x, y].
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
	c.depart = case_depuis(d["depart"])
	for nation in d["cibles_rivaux"]:
		c.cibles_rivaux[nation] = case_depuis(d["cibles_rivaux"][nation])
	return c


## Recrée une unité (hors de la scène : c'est le jeu qui l'y ajoute) et ses passagers.
static func unite_depuis(d: Dictionary, jeu: Jeu) -> Unite:
	var proprietaire: String = d["proprietaire"]
	var couleur: Color = jeu.couleur_joueur if proprietaire == "" else Regles.NATIONS[proprietaire]["couleur"]
	var u := Unite.new(d["type"], case_depuis(d["case"]), couleur, d["specialite"])
	u.proprietaire = proprietaire
	u.mouvements_restants = int(d["mouvements"])
	u.outils = int(d["outils"])
	u.travail = d["travail"]
	u.tours_travail = int(d["tours_travail"])
	u.fortifie = d["fortifie"]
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
	var couleur: Color = jeu.couleur_joueur if proprietaire == "" else Regles.NATIONS[proprietaire]["couleur"]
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


## Remet l'état des rivaux (les nombres redeviennent des entiers ou des décimaux).
static func rivaux_depuis(d: Dictionary, r: Rivaux) -> void:
	for nation in d:
		var e: Dictionary = d[nation]
		r.etat[nation] = {
			"posture": e["posture"], "rencontre": e["rencontre"], "tension": float(e["tension"]),
			"tours_guerre": int(e["tours_guerre"]), "noms": int(e["noms"]),
			"immigration": int(e["immigration"]), "elimine": e["elimine"],
		}
