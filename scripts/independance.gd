## L'INDÉPENDANCE : le but de la partie.
##
## Comme dans l'original (et la version Python) :
##   1. les CLOCHES de l'hôtel de ville font monter le soutien à l'indépendance de chaque
##      colonie (Colonie.soutien) ; à 50 % et 100 %, les colons produisent davantage ;
##   2. inquiet, le roi RENFORCE son armée (l'armée royale) ;
##   3. quand la moitié des colons soutiennent la cause, on peut PROCLAMER l'indépendance
##      (touche D) : l'Europe ferme ses ports, nos navires là-bas sont confisqués, et les
##      vétérans fortifiés dans nos colonies deviennent l'ARMÉE CONTINENTALE ;
##   4. l'armée royale DÉBARQUE par vagues près de nos colonies et attaque ; ses VAISSEAUX
##      DE LIGNE escortent les débarquements, puis chassent nos navires en mer ;
##   5. pendant la guerre, nos colonies acquises à la cause (soutien ≥ 50 %) se défendent
##      mieux (+50 %), et les cloches continuent de sonner : quand il y en a assez, une
##      puissance étrangère INTERVIENT et nous envoie des troupes et une frégate ;
##   6. on GAGNE quand toute l'armée royale est détruite ; on PERD si elle prend toutes
##      nos colonies.
##
## Les troupes royales sont des unités « rivales » dont le propriétaire est "roi" : le
## combat, la capture des colonies, la sauvegarde… fonctionnent comme pour les rivaux.
class_name Independance
extends RefCounted

## Soutien (en %) nécessaire pour proclamer l'indépendance.
const SOUTIEN_REQUIS := 50
## L'armée royale qui reste à débarquer : [rôle de l'unité, nombre].
const DEPART := {"soldat": 6, "dragon": 3, "artillerie": 2}

var jeu: Jeu
## "" avant la déclaration, puis "guerre", et enfin "gagnee" ou "perdue".
var etat := ""
var armee := DEPART.duplicate()
## Les vaisseaux de ligne que le roi peut encore envoyer (au plus 2 à la fois sur la carte).
const VAISSEAUX_DEPART := 2
var vaisseaux := VAISSEAUX_DEPART
## Tours depuis le dernier débarquement.
var minuteur := 0
## Les cloches sonnées depuis la déclaration : à SEUIL_INTERVENTION, une puissance
## étrangère (rivale du roi) vient à notre secours, comme la France en 1778.
const SEUIL_INTERVENTION := 1500
## Ce qu'elle envoie : [type d'unité, nombre].
const FORCE_INTERVENTION := {"soldat": 3, "dragon": 2, "artillerie": 2}
var cloches_guerre := 0
var intervention_arrivee := false
var _hasard := RandomNumberGenerator.new()


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	_hasard.randomize()


## Le soutien de l'ensemble des colons (moyenne pondérée par la population).
func soutien_global() -> int:
	var population := 0
	var partisans := 0
	for c in jeu.colonies:
		population += c.population()
		partisans += c.population() * c.soutien()
	return 0 if population == 0 else partisans / population


func taille_armee() -> int:
	var n := 0
	for role in armee:
		n += armee[role]
	return n


func texte_armee() -> String:
	return "%d réguliers, %d cavaliers, %d canons, %d vaisseau%s de ligne" % [armee["soldat"], armee["dragon"],
			armee["artillerie"], vaisseaux, "x" if vaisseaux > 1 else ""]


func en_guerre() -> bool:
	return etat == "guerre"


## Peut-on proclamer l'indépendance ? Renvoie la raison du refus, ou "".
func raison_refus() -> String:
	if etat != "":
		return "L'indépendance est déjà proclamée."
	var s := soutien_global()
	if s < SOUTIEN_REQUIS:
		return "Seuls %d %% des colons soutiennent la cause : il en faut %d %%. Produisez des cloches (hôtel de ville) !" \
				% [s, SOUTIEN_REQUIS]
	return ""


## La puissance qui nous soutient : la France (l'histoire !), ou l'Espagne si c'est
## de la France qu'on se libère.
func puissance_alliee() -> String:
	return "espagne" if Regles.joueur == "france" else "france"


## Bonus de défense des colonies acquises à la cause, pendant la guerre.
func bonus_defense(c: Colonie) -> float:
	if en_guerre() and c.proprietaire == "" and c.soutien() >= SOUTIEN_REQUIS:
		return 1.5
	return 1.0


# ================================================================== l'intervention

## Les cloches du tour (pendant la guerre). Renvoie le récit de l'intervention, ou "".
func ajouter_cloches(n: int) -> String:
	if not en_guerre() or intervention_arrivee:
		return ""
	cloches_guerre += n
	if cloches_guerre < SEUIL_INTERVENTION:
		return ""
	return _intervention()


func _intervention() -> String:
	# Les alliés débarquent dans notre colonie côtière la plus peuplée.
	var accueil: Colonie = null
	for c in jeu.colonies:
		if _est_cotiere(c.case) and (accueil == null or c.population() > accueil.population()):
			accueil = c
	if accueil == null:
		return ""          # pas de port : ils attendront qu'on en ait un
	intervention_arrivee = true
	var arrives := PackedStringArray()
	for type in FORCE_INTERVENTION:
		for i in FORCE_INTERVENTION[type]:
			# Des troupes aguerries : des vétérans (l'artillerie n'a pas de grade).
			var u := jeu.creer_unite(type, accueil.case, "veteran" if type != "artillerie" else "")
			u.fortifie = true
			u.queue_redraw()
		arrives.append("%d %s" % [FORCE_INTERVENTION[type], _pluriel(type)])
	# Et une frégate, au mouillage à côté de la colonie.
	for d in Colonie.VOISINES:
		var w: Vector2i = accueil.case + d
		if jeu.carte.dans_la_carte(w.x, w.y) and jeu.carte.est_eau(w.x, w.y):
			jeu.creer_unite("fregate", w)
			arrives.append("1 frégate")
			break
	var allie: Dictionary = Regles.nation(puissance_alliee())
	return ("Les cloches de la liberté ont été entendues jusqu'en Europe !
" +
			"La %s, ennemie du roi, reconnaît notre indépendance et entre en guerre à nos côtés.
" +
			"Ses troupes débarquent à %s : %s.") % [allie["nom"], accueil.nom, ", ".join(arrives)]


static func _pluriel(type: String) -> String:
	match type:
		"soldat":
			return "soldats vétérans"
		"dragon":
			return "dragons vétérans"
		"artillerie":
			return "canons"
	return type


## Où en est l'intervention, pour les rapports.
func texte_intervention() -> String:
	if intervention_arrivee:
		return "La %s s'est engagée à nos côtés." % Regles.nation(puissance_alliee())["nom"]
	return "Intervention de la %s : %d / %d cloches." % [Regles.nation(puissance_alliee())["nom"],
			cloches_guerre, SEUIL_INTERVENTION]


# ================================================================== la déclaration

## Proclame l'indépendance. Renvoie le texte de la proclamation.
func declarer() -> String:
	etat = "guerre"
	minuteur = 2                  # premier débarquement au tour suivant
	# L'Europe ferme ses ports : ce qui s'y trouve (ou y va) est confisqué.
	var europe := jeu.europe
	var perdus := europe.navires_au_port.size() + europe.voyages.size()
	europe.navires_au_port.clear()
	europe.voyages.clear()
	europe.quais.clear()
	europe.impot = 0
	# Les vétérans FORTIFIÉS dans une de nos colonies sont promus : armée continentale.
	var promus := 0
	for u in jeu.unites:
		if u.specialite == "veteran" and u.est_militaire() and u.fortifie and jeu.colonie_en(u.case) != null:
			u.specialite = "continental"
			u.queue_redraw()
			promus += 1
	var texte := ("%d : les représentants des colonies proclament leur indépendance !\n" +
			"Le roi ferme ses ports et envoie son armée mater la rébellion.\n\n" +
			"Armée royale : %s.") % [jeu.annee(), texte_armee()]
	if promus > 0:
		texte += "\n%d vétéran%s fortifié%s rejoi%s l'armée continentale !" % [promus,
				"s" if promus > 1 else "", "s" if promus > 1 else "", "gnent" if promus > 1 else "nt"]
	if perdus > 0:
		texte += "\n%d navire%s en Europe ou en mer %s confisqué%s." % [perdus, "s" if perdus > 1 else "",
				"sont" if perdus > 1 else "est", "s" if perdus > 1 else ""]
	texte += "\n\nDéfendez vos colonies : palissades, soldats fortifiés. Les troupes royales débarqueront par vagues."
	texte += ("\nLes colonies acquises à la cause (soutien ≥ %d %%) se défendront mieux. Continuez de sonner " +
			"les cloches : à %d, la %s interviendra à nos côtés.") % [SOUTIEN_REQUIS, SEUIL_INTERVENTION,
			Regles.nation(puissance_alliee())["nom"]]
	return texte


# ================================================================== un tour de jeu

## Renvoie les nouvelles du tour ; « alertes » reçoit les événements graves (débarquements).
func tour(alertes: Array[String]) -> Array[String]:
	var nouvelles: Array[String] = []
	if etat == "":
		# Avant la guerre : plus l'esprit rebelle grandit, plus le roi renforce son armée.
		var s := soutien_global()
		if s >= 25 and _hasard.randf() < 0.02 + s / 2000.0:
			var role: String = ["soldat", "soldat", "dragon", "artillerie"][_hasard.randi_range(0, 3)]
			armee[role] += 1
			nouvelles.append("Inquiet de l'esprit rebelle des colons, le roi renforce son armée.")
		return nouvelles
	if etat != "guerre":
		return nouvelles

	# Débarquement : une vague tous les 3 tours, près de notre colonie côtière la plus peuplée.
	minuteur += 1
	if minuteur >= 3 and taille_armee() > 0 and not jeu.colonies.is_empty():
		minuteur = 0
		var texte := _debarquer()
		if texte != "":
			nouvelles.append(texte)
			alertes.append(texte)

	# Les vaisseaux de ligne chassent nos navires.
	for texte in _tour_vaisseaux():
		nouvelles.append(texte)

	# Les troupes royales marchent sur nos colonies et attaquent.
	for u in _troupes():
		if not u in jeu.unites_rivales:       # tuée pendant ce tour
			continue
		u.nouveau_tour()
		var resultat := _ia(u)
		if resultat != "":
			nouvelles.append(resultat)

	# Fin de la guerre ?
	if taille_armee() == 0 and _troupes().is_empty():
		etat = "gagnee"
		# La flotte du roi rentre en Europe.
		for s in _vaisseaux():
			jeu.retirer_unite_rivale(s)
		_liberer_colonies()
	elif jeu.colonies.is_empty():
		etat = "perdue"
	return nouvelles


func _troupes() -> Array[Unite]:
	var liste: Array[Unite] = []
	for u in jeu.unites_rivales:
		if u.proprietaire == "roi" and u.est_militaire():
			liste.append(u)
	return liste


func _debarquer() -> String:
	# La cible : une colonie au bord de l'eau (les navires du roi y accostent), la plus peuplée.
	var cible: Colonie = null
	for c in jeu.colonies:
		if _est_cotiere(c.case) and (cible == null or c.population() > cible.population()):
			cible = c
	if cible == null:
		cible = jeu.colonies[0]
	var places: Array[Vector2i] = []
	for d in Colonie.VOISINES:
		var v: Vector2i = cible.case + d
		if jeu.carte.dans_la_carte(v.x, v.y) and not jeu.carte.est_eau(v.x, v.y) \
				and jeu.colonie_quelconque_en(v) == null and jeu.amerindiens.village_en(v) == null \
				and jeu.unites_en(v).is_empty() and jeu.unite_rivale_en(v) == null:
			places.append(v)
	if places.is_empty():
		return ""
	var debarques := PackedStringArray()
	for i in mini(4, taille_armee()):
		var roles: Array = armee.keys().filter(func(r: String) -> bool: return armee[r] > 0)
		var role: String = roles[_hasard.randi_range(0, roles.size() - 1)]
		armee[role] -= 1
		var u := jeu.creer_unite_rivale(role, places[_hasard.randi_range(0, places.size() - 1)], "roi")
		u.specialite = "royal"
		u.mouvements_restants = 0
		u.queue_redraw()
		debarques.append(u.nom().to_lower())
	jeu.brouillard.reveler(cible.case, 2)
	# Un vaisseau de ligne escorte le débarquement (s'il en reste, et pas plus de deux en mer).
	if vaisseaux > 0 and _vaisseaux().size() < 2:
		for d in Colonie.VOISINES:
			var w: Vector2i = cible.case + d * 2
			if jeu.carte.dans_la_carte(w.x, w.y) and jeu.carte.est_eau(w.x, w.y) \
					and jeu.unite_rivale_en(w) == null and jeu.unites_en(w).is_empty():
				var s := jeu.creer_unite_rivale("vaisseau", w, "roi")
				s.mouvements_restants = 0
				vaisseaux -= 1
				debarques.append("un vaisseau de ligne")
				break
	return "L'armée royale débarque près de %s : %s !" % [cible.nom, ", ".join(debarques)]


func _vaisseaux() -> Array[Unite]:
	var liste: Array[Unite] = []
	for u in jeu.unites_rivales:
		if u.proprietaire == "roi" and u.type == "vaisseau":
			liste.append(u)
	return liste


## Chaque vaisseau de ligne fond sur notre navire le plus proche (à 12 cases au plus, hors
## de nos ports) et l'attaque ; sans proie, il croise au large (il bloque nos côtes).
func _tour_vaisseaux() -> Array[String]:
	var recits: Array[String] = []
	for s in _vaisseaux():
		s.nouveau_tour()
		var proie: Unite = null
		for p in jeu.unites:
			if p.est_navire() and p.reparation == 0 and not p.est_a_bord() and jeu.colonie_en(p.case) == null \
					and _distance(p.case, s.case) <= 12 \
					and (proie == null or _distance(p.case, s.case) < _distance(proie.case, s.case)):
				proie = p
		if proie == null:
			continue
		var pas := 0
		while s.mouvements_restants > 0 and pas < 10:
			pas += 1
			if _distance(proie.case, s.case) <= 1:
				recits.append("Marine royale : " + Combat.combat_naval(jeu, s, proie))
				break
			if not jeu.rivaux._naviguer_vers(s, proie.case):
				break
	return recits


func _est_cotiere(case: Vector2i) -> bool:
	for d in Colonie.VOISINES:
		var v: Vector2i = case + d
		if jeu.carte.dans_la_carte(v.x, v.y) and jeu.carte.est_eau(v.x, v.y):
			return true
	return false


## Une unité royale : elle va vers la colonie (ou l'unité) du joueur la plus proche et
## l'attaque dès qu'elle est à côté. Elle garde une colonie reprise s'y elle est seule.
func _ia(u: Unite) -> String:
	var cible := Vector2i(-1, -1)
	var meilleure := 9999
	for c in jeu.colonies:
		var d := _distance(c.case, u.case)
		if d < meilleure:
			cible = c.case
			meilleure = d
	if cible == Vector2i(-1, -1):
		return ""
	if _distance(cible, u.case) > 1:
		jeu.rivaux.marcher_vers(u, cible)
	if _distance(cible, u.case) == 1 and u.mouvements_restants > 0:
		return Combat.combattre(jeu, u, cible)
	return ""


## Victoire : les colonies que le roi avait prises nous reviennent, ses colons aussi.
func _liberer_colonies() -> void:
	for c in jeu.colonies_rivales.duplicate():
		if c.proprietaire == "roi":
			jeu.capturer_colonie(c, "", null)
	for u in jeu.unites_rivales.duplicate():
		if u.proprietaire == "roi" and not u.est_navire():
			jeu.transferer_unite(u, "")


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
