## Les COMBATS terrestres entre le joueur et les nations rivales.
##
## Règles reprises de la version Python :
##   - force de base : (attaque, défense) selon le type d'unité (Regles.COMBAT) ;
##   - vétéran : ×1,5 ; l'attaquant : ×1,5 ; défenseur fortifié : ×1,5 ;
##   - le défenseur profite du terrain : forêt ou colline ×1,5, montagne ×2 ;
##   - EMBUSCADE (comme dans l'original) : l'attaquant posté en forêt ou sur une colline
##     frappe ×1,25, depuis une montagne ×1,5 — sauf contre une colonie ou un village ;
##     dans une colonie : palissade ×2 pour les militaires ;
##   - on gagne avec la probabilité  attaque / (attaque + défense) ;
##   - le perdant RECULE d'un cran (dragon → soldat → colon) ; une unité désarmée meurt ;
##   - le vainqueur (soldat ou dragon sans spécialité) peut devenir vétéran (1 chance sur 5) ;
##   - s'il n'y a plus de défenseur armé : les unités désarmées sont CAPTURÉES (elles
##     gardent leur spécialité) et une colonie est PRISE.
##
## Ce sont des fonctions « static » qui reçoivent le jeu en paramètre : la logique est
## regroupée ici, et le jeu garde la gestion des listes d'unités et de colonies.
class_name Combat
extends RefCounted


## Force d'une unité, en attaque ou en défense, sur la case « case ».
static func puissance(jeu: Jeu, u: Unite, attaque: bool, case: Vector2i) -> float:
	var valeurs: Array = Regles.COMBAT.get(u.type, [0, 1])
	var p := float(valeurs[0] if attaque else valeurs[1])
	if p == 0.0:
		return 0.0
	if u.est_militaire():
		p *= Regles.BONUS_COMBAT.get(u.specialite, 1.0)   # vétéran, continental, royal
	if u.type == "artillerie" and u.endommagee:
		p *= 0.6                           # une artillerie endommagée tire moins bien
	if attaque:
		return p * 1.5                     # avantage de l'attaquant
	# L'artillerie en rase campagne, sans fortifications, est très vulnérable (−75 %).
	if u.type == "artillerie" and jeu.colonie_quelconque_en(case) == null:
		return p * 0.25
	if u.fortifie:
		p *= 1.5
	var colonie := jeu.colonie_quelconque_en(case)
	if colonie:
		if u.est_militaire():
			p *= colonie.defense()         # palissade ×2, fort ×2,5, forteresse ×3
		# Pendant la guerre d'indépendance, une colonie acquise à la cause se bat mieux.
		p *= jeu.independance.bonus_defense(colonie)
	elif jeu.carte.relief_en(case.x, case.y) == 2:
		p *= 2.0
	elif jeu.carte.relief_en(case.x, case.y) == 1 or jeu.carte.foret_en(case.x, case.y):
		p *= 1.5
	return p


## L'EMBUSCADE : l'attaquant tire parti du terrain d'où il frappe (forêt, collines,
## montagne), sauf contre une colonie ou un village, qui ont leurs murs.
static func embuscade(jeu: Jeu, attaquant: Unite, cible: Vector2i) -> float:
	if attaquant.est_navire() or jeu.colonie_quelconque_en(cible) != null or jeu.amerindiens.village_en(cible) != null:
		return 1.0
	var c := attaquant.case
	if jeu.carte.relief_en(c.x, c.y) == 2:
		return 1.5
	if jeu.carte.relief_en(c.x, c.y) == 1 or jeu.carte.foret_en(c.x, c.y):
		return 1.25
	return 1.0


## Les unités d'un camp sur une case ("" = le joueur ; à terre seulement).
static func unites_du_camp(jeu: Jeu, camp: String, case: Vector2i) -> Array[Unite]:
	var liste: Array[Unite] = []
	var source := jeu.unites if camp == "" else jeu.unites_rivales
	for u in source:
		if u.case == case and u.proprietaire == camp and not u.est_a_bord() and not u.est_navire():
			liste.append(u)
	return liste


## Le camp qui occupe une case (colonie ou unités), ou null s'il n'y a personne.
static func camp_sur(jeu: Jeu, case: Vector2i) -> Variant:
	var c := jeu.colonie_quelconque_en(case)
	if c:
		return c.proprietaire
	var r := jeu.unite_rivale_en(case)
	if r:
		return r.proprietaire
	if not unites_du_camp(jeu, "", case).is_empty():
		return ""
	return null


## L'attaquant attaque ce qui occupe la case « cible ». Renvoie un compte rendu.
static func combattre(jeu: Jeu, attaquant: Unite, cible: Vector2i) -> String:
	var camp = camp_sur(jeu, cible)
	if camp == null:
		return "Il n'y a rien à attaquer ici."
	EffetCombat.jouer(jeu, cible, attaquant.type == "artillerie")
	var colonie := jeu.colonie_quelconque_en(cible)
	var defenseurs := unites_du_camp(jeu, camp, cible)

	# Le meilleur défenseur se présente.
	var defenseur: Unite = null
	var d := 0.0
	for u in defenseurs:
		var p := puissance(jeu, u, false, cible)
		if defenseur == null or p > d:
			defenseur = u
			d = p
	var nom_defense := ""
	if defenseur != null and (defenseur.est_militaire() or colonie == null):
		nom_defense = defenseur.nom()
	elif colonie != null:
		# Pas de militaire dans la colonie : les habitants se défendent comme ils peuvent.
		defenseur = null
		d = 1.0 * colonie.defense() * (1.5 if colonie.population() >= 6 else 1.0)
		nom_defense = "les habitants de %s" % colonie.nom
		# Paul Revere : nos colons prennent les mousquets de l'entrepôt (ils se battent en soldats).
		if colonie.proprietaire == "" and Congres.a("revere") and colonie.entrepot["Mousquets"] >= 50:
			d *= 2.0
			nom_defense = "les miliciens de %s" % colonie.nom
	else:
		return "Il n'y a rien à attaquer ici."

	var a := puissance(jeu, attaquant, true, attaquant.case) * embuscade(jeu, attaquant, cible)
	if a <= 0.0:
		return "%s ne peut pas attaquer." % attaquant.nom()
	attaquant.mouvements_restants = 0
	attaquant.fortifie = false
	attaquant.queue_redraw()
	var debut := "%s (%.1f) attaque %s (%.1f) : " % [attaquant.nom(), a, nom_defense, d]

	# Le hasard décide : plus l'attaque est forte par rapport à la défense, plus on a de chances.
	if randf() >= a / (a + d):
		return debut + "défaite ! " + vaincu(jeu, attaquant)

	var texte := debut + "victoire ! "
	# Promotion : un soldat ou un dragon sans spécialité peut devenir vétéran.
	# (Avec George Washington, toute victoire de nos troupes fait un vétéran.)
	var chance_promotion := 1.0 if attaquant.proprietaire == "" and Congres.a("washington") else 0.2
	if attaquant.est_militaire() and attaquant.specialite == "" and randf() < chance_promotion:
		attaquant.specialite = "veteran"
		attaquant.queue_redraw()
		texte += "(Il gagne ses galons de vétéran !) "
	if defenseur != null and defenseur.est_militaire():
		return texte + vaincu(jeu, defenseur)

	# Plus de défenseur armé : on capture les unités désarmées, et la colonie.
	var captures := 0
	for u in unites_du_camp(jeu, camp, cible):
		jeu.transferer_unite(u, attaquant.proprietaire)
		captures += 1
	if colonie != null:
		jeu.capturer_colonie(colonie, attaquant.proprietaire, attaquant)
		return texte + "%s est prise !" % colonie.nom
	return texte + "%d unité(s) capturée(s)." % captures


## Le perdant d'un combat recule d'un cran, ou meurt s'il était désarmé.
## Renvoie la fin de la phrase du compte rendu.
static func vaincu(jeu: Jeu, u: Unite) -> String:
	# Une artillerie intacte est endommagée ; endommagée, elle est détruite (plus bas).
	if u.type == "artillerie" and not u.endommagee:
		u.endommagee = true
		u.fortifie = false
		u.queue_redraw()
		return "%s est endommagée." % ("L'artillerie" if u.proprietaire == "" else "L'artillerie ennemie")
	# Un régulier royal vaincu ne se rend pas : il est tué (il n'y a pas de « colon royal »).
	var royal_a_pied := u.proprietaire == "roi" and u.type == "soldat"
	if u.type in ["dragon", "soldat", "eclaireur"] and not royal_a_pied:
		var avant := u.nom()
		u.retrograder()
		u.fortifie = false
		return "%s recule : c'est maintenant un %s." % [avant, u.nom().to_lower()]
	var nom := u.nom()
	if u.proprietaire == "":
		jeu.retirer_unite(u)
	else:
		jeu.retirer_unite_rivale(u)
	if u.type == "tresor":
		return "Le convoi de trésor (%d pièces d'or) est pillé !" % u.valeur
	return "%s est %s." % [nom, "détruite" if u.type == "artillerie" else "tué"]


# ================================================================== combat naval

## Un navire armé attaque un autre navire. Le vainqueur pille la cargaison du vaincu.
static func combat_naval(jeu: Jeu, attaquant: Unite, defenseur: Unite) -> String:
	var a := float(Regles.COMBAT_NAVAL.get(attaquant.type, [0, 1])[0]) * 1.5
	if attaquant.type == "corsaire" and attaquant.proprietaire == "" and Congres.a("drake"):
		a *= 1.5                           # Francis Drake : nos corsaires +50 %
	var d := float(Regles.COMBAT_NAVAL.get(defenseur.type, [0, 1])[1])
	if a <= 0.0:
		return "%s n'est pas armé : il ne peut pas attaquer." % attaquant.nom()
	EffetCombat.jouer(jeu, defenseur.case, true)
	attaquant.mouvements_restants = 0
	attaquant.queue_redraw()
	var debut := "%s (%.0f) attaque %s (%.0f) : " % [_nom_navire(attaquant), a, _nom_navire(defenseur), d]
	if randf() >= a / (a + d):
		return debut + "défaite ! " + navire_vaincu(jeu, attaquant)
	# Le butin : on charge ce qu'on peut des cales du vaincu.
	var butin := PackedStringArray()
	for cale in defenseur.marchandises:
		var pris := attaquant.charger(cale["bien"], cale["quantite"])
		if pris > 0:
			butin.append("%d %s" % [pris, String(cale["bien"]).to_lower()])
	var texte := debut + "victoire ! " + navire_vaincu(jeu, defenseur)
	if not butin.is_empty():
		texte += " Butin : %s." % ", ".join(butin)
	return texte


## « Caravelle » pour nous, « Corsaire (Anglais) » pour un rival.
static func _nom_navire(u: Unite) -> String:
	return u.nom() if u.proprietaire == "" else "%s (%s)" % [u.nom(), Regles.nation(u.proprietaire)["peuple"]]


## Un navire vaincu perd sa cargaison et ses passagers. Le nôtre rentre se faire réparer
## dans notre colonie côtière la plus proche (6 tours), s'il en a la chance ; sinon il coule.
## Celui d'un rival coule, ou s'enfuit vers l'Europe (il disparaît de la carte).
static func navire_vaincu(jeu: Jeu, s: Unite) -> String:
	s.marchandises.clear()
	if s.proprietaire != "":
		jeu.retirer_unite_rivale(s)
		return "%s sombre corps et biens." % _nom_navire(s) if randf() < 0.6 \
				else "%s s'enfuit, couvert d'avaries." % _nom_navire(s)
	for p in s.cargaison.duplicate():
		jeu.retirer_unite(p)
	s.cargaison.clear()
	var port := jeu.port_de_reparation(s.case)
	if port != null and randf() < 0.6:
		s.deplacer_vers(port.case, 0)
		s.reparation = 6
		s.mouvements_restants = 0
		s.chemin.clear()
		s.queue_redraw()
		return "%s, gravement endommagé, rentre à %s pour 6 tours de réparations." % [s.nom(), port.nom]
	var nom := s.nom()
	jeu.retirer_unite(s)
	return "%s sombre corps et biens." % nom


# ================================================================== les forts tirent

## Force des canons d'une colonie contre un navire, comme dans l'original : un fort ou une
## forteresse bombarde les navires ennemis qui passent à côté. Chaque artillerie de la
## colonie ajoute sa force. 0 : la colonie n'a pas de quoi tirer.
static func force_des_canons(jeu: Jeu, c: Colonie) -> float:
	var force := 0.0
	if "forteresse" in c.construits:
		force = 8.0
	elif "fort" in c.construits:
		force = 5.0
	else:
		return 0.0
	for u in jeu.unites_en(c.case):
		if u.type == "artillerie":
			force += 2.0 if u.endommagee else 3.0
	return force


## Un navire est-il un ennemi sur lequel nos forts peuvent tirer ? Les navires d'une
## nation en guerre contre nous, la flotte du roi, et les corsaires (qui attaquent même
## en temps de paix).
static func navire_ennemi(jeu: Jeu, s: Unite) -> bool:
	if not s.est_navire() or s.proprietaire == "":
		return false
	if s.proprietaire == "roi" or s.type == "corsaire":
		return true
	return jeu.rivaux.etat.has(s.proprietaire) and jeu.rivaux.etat[s.proprietaire]["posture"] == "guerre"


## Fin de tour : chacune de nos colonies fortifiées tire UNE fois sur un navire ennemi
## voisin (le plus faible : le plus facile à toucher). Touché, il coule ou s'enfuit.
## Renvoie les nouvelles : [colonie, texte]…
static func tirs_des_forts(jeu: Jeu) -> Array:
	var recits := []
	for c in jeu.colonies:
		var force := force_des_canons(jeu, c)
		if force <= 0.0:
			continue
		var cible: Unite = null
		for u in jeu.unites_rivales:
			if navire_ennemi(jeu, u) and maxi(absi(u.case.x - c.case.x), absi(u.case.y - c.case.y)) == 1:
				if cible == null or Regles.COMBAT_NAVAL.get(u.type, [0, 1])[1] < Regles.COMBAT_NAVAL.get(cible.type, [0, 1])[1]:
					cible = u
		if cible == null:
			continue
		var d := float(Regles.COMBAT_NAVAL.get(cible.type, [0, 1])[1])
		EffetCombat.jouer(jeu, cible.case, true)
		var debut := "Les canons de %s (%.0f) tirent sur %s (%.0f) : " % [c.nom, force, _nom_navire(cible), d]
		if randf() < force / (force + d):
			recits.append([c, debut + "touché ! " + navire_vaincu(jeu, cible)])
		else:
			recits.append([c, debut + "manqué."])
	return recits


## Chance que la paix soit acceptée quand le joueur la propose.
static func chance_de_paix(jeu: Jeu, nation: String) -> float:
	if Congres.a("franklin"):
		return 1.0                         # Benjamin Franklin : la paix est toujours acceptée
	var nos := 0
	for u in jeu.unites:
		if u.est_militaire():
			nos += 1
	var leurs := 0
	for u in jeu.unites_rivales:
		if u.proprietaire == nation and u.est_militaire():
			leurs += 1
	var tours_guerre: int = jeu.rivaux.etat[nation]["tours_guerre"]
	return minf(0.85, 0.15 + 0.02 * tours_guerre + (0.25 if nos > leurs else 0.0))
