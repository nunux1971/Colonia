## Le GOUVERNEMENT COLONIAL : l'impôt que nos colonies versent au gouverneur (le joueur),
## et la façon dont il dépense ce revenu. C'est l'étape 1 de docs/conception_economie_science.md.
##
## - L'IMPÔT COLONIAL (de 0 à 30 %) fixe la taille du gâteau : chaque colonie verse
##   « habitants × 2 × impôt / 10 » pièces d'or par tour (6 colons à 10 % : 12 or).
##   Un impôt faible rend les colons contents et attire les immigrants ; un impôt fort
##   remplit les caisses, mais mécontente et décourage l'immigration.
## - Le BUDGET partage ce revenu en trois parts, dont la somme fait toujours 100 % :
##   le TRÉSOR (de l'or), la SCIENCE (des points de recherche, gardés pour la suite) et
##   les FÊTES (de la satisfaction : +1 par tranche de 25 % du budget).
## - La SATISFACTION de chaque colonie, de −3 à +3 : voir satisfaction().
##
## L'impôt DU ROI, sur les ventes en Europe (Europe.impot), n'a rien à voir : il reste à part.
## Les colonies rivales ne sont pas concernées (pour l'instant : leur satisfaction vaut 0).
class_name Gouvernement
extends RefCounted

## Le gouvernement de la partie en cours (comme Congres.actuel) : les colonies le lisent
## pour connaître leur satisfaction.
static var actuel: Gouvernement

## Les taux d'impôt possibles, et la satisfaction que chacun donne (même rang).
const TAUX := [0, 5, 10, 15, 20, 25, 30]
const SATISFACTION_TAUX := [2, 1, 0, 0, -1, -1, -2]
## Une colonie à −3 : à chaque tour, ce risque de grève ou de départ d'un colon.
const RISQUE_MECONTENTEMENT := 0.2

var jeu: Jeu
var impot := 10                     # en pourcentage
## Les parts du budget, en pourcentage (multiples de 10, somme : 100).
var part_tresor := 100
var part_science := 0
var part_fetes := 0
## Les points de science accumulés (ils serviront aux découvertes, dans une prochaine version).
var science := 0
## Ce que les colonies ont versé au dernier tour (pour l'affichage).
var dernier_revenu := 0

var _hasard := RandomNumberGenerator.new()


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	actuel = self
	_hasard.randomize()


# ------------------------------------------------------------------ revenu et budget

## Ce qu'une colonie verse par tour, à ce taux d'impôt.
func revenu_colonie(c: Colonie, taux := -1) -> int:
	if taux < 0:
		taux = impot
	return c.population() * 2 * taux / 10


## Le revenu de toutes nos colonies, par tour.
func revenu_total(taux := -1) -> int:
	var total := 0
	for c in jeu.colonies:
		total += revenu_colonie(c, taux)
	return total


## Le partage d'un revenu : { "or", "science", "fetes" } (ce qui va aux fêtes est dépensé).
func repartir(revenu: int) -> Dictionary:
	var gain_or := revenu * part_tresor / 100
	var points := revenu * part_science / 100
	return {"or": gain_or, "science": points, "fetes": revenu - gain_or - points}


## Change une part du budget ; les deux autres se partagent le reste, en gardant leur
## proportion (comme les curseurs de Civilization). Tout reste en multiples de 10.
func regler_part(quelle: String, valeur: int) -> void:
	valeur = clampi(snappedi(valeur, 10), 0, 100)
	var parts := {"tresor": part_tresor, "science": part_science, "fetes": part_fetes}
	var autres: Array = parts.keys().filter(func(k: String) -> bool: return k != quelle)
	var reste := 100 - valeur
	var a: int = parts[autres[0]]
	var b: int = parts[autres[1]]
	var pour_a := reste / 2 if a + b == 0 else snappedi(reste * a / float(a + b), 10)
	pour_a = clampi(snappedi(pour_a, 10), 0, reste)
	parts[quelle] = valeur
	parts[autres[0]] = pour_a
	parts[autres[1]] = reste - pour_a
	part_tresor = parts["tresor"]
	part_science = parts["science"]
	part_fetes = parts["fetes"]


## Fin de tour : les colonies versent l'impôt, le budget le partage. Renvoie les nouvelles
## (grèves, départs) ; le revenu lui-même s'affiche dans le panneau.
func tour() -> Array[String]:
	dernier_revenu = revenu_total()
	var parts := repartir(dernier_revenu)
	jeu.europe.tresor += parts["or"]
	science += parts["science"]
	var nouvelles: Array[String] = []
	for c in jeu.colonies:
		var texte := _mecontentement(c)
		if texte != "":
			nouvelles.append(texte)
	return nouvelles


# ------------------------------------------------------------------ satisfaction

## La satisfaction que donne l'impôt seul (de +2 à 0 % jusqu'à −2 à 30 %).
func satisfaction_impot(taux := -1) -> int:
	if taux < 0:
		taux = impot
	var i := TAUX.find(taux)
	return SATISFACTION_TAUX[i] if i >= 0 else 0


## Les fêtes : +1 par tranche de 25 % du budget.
func bonus_fetes() -> int:
	return part_fetes / 25


## La SATISFACTION d'une colonie, de −3 à +3. Elle additionne :
##   l'impôt colonial (+2 à 0 %, 0 à 10 %, −2 à 30 %) ;
##   les fêtes (+1 par tranche de 25 % du budget) ;
##   la liberté (+1 à 50 % de rebelles ou plus) ;
##   les tories (−1 quand ils sont trop nombreux, comme pour leur frein à la production).
## Effets (voir Colonie) : production +10 % par point (−10 % par point négatif, sauf la
## nourriture) ; nourriture pour un nouveau colon −10 % par point (+10 % si négatif) ;
## à −3, risque de grève ou de départ d'un colon.
static func satisfaction(c: Colonie) -> int:
	if actuel == null or c.proprietaire != "":
		return 0
	return clampi(actuel.detail_satisfaction(c)["total"], -3, 3)


## Le détail de la satisfaction (pour les infobulles) : { "impot", "fetes", "liberte",
## "tories", "total" } (total pas encore borné).
func detail_satisfaction(c: Colonie) -> Dictionary:
	var d := {
		"impot": satisfaction_impot(),
		"fetes": bonus_fetes(),
		"liberte": 1 if c.soutien() >= 50 else 0,
		"tories": -1 if c.penalite_tories() > 0 and c.soutien() < 50 else 0,
	}
	d["total"] = d["impot"] + d["fetes"] + d["liberte"] + d["tories"]
	return d


## Le multiplicateur de production d'une satisfaction (+1 → ×1,1).
static func multiplicateur(s: int) -> float:
	return 1.0 + 0.1 * s


## Les croix nécessaires à un immigrant sont multipliées par 1 + (impôt − 10 %) × 2 :
## à 30 %, il en faut 40 % de plus ; à 0 %, 20 % de moins.
func multiplicateur_croix(taux := -1) -> float:
	if taux < 0:
		taux = impot
	return 1.0 + (taux - 10) * 2 / 100.0


## Une colonie à −3 : une grève (un bâtiment s'arrête le tour suivant) ou un colon qui
## repart en Europe. Renvoie la nouvelle, ou "".
func _mecontentement(c: Colonie) -> String:
	c.greve = ""
	if satisfaction(c) > -3 or _hasard.randf() >= RISQUE_MECONTENTEMENT:
		return ""
	var ateliers: Array[String] = []
	for cle in Regles.ORDRE_PRODUCTION:
		if not c.dans_batiment(cle).is_empty():
			ateliers.append(cle)
	if not ateliers.is_empty() and (c.population() <= 1 or _hasard.randf() < 0.5):
		c.greve = ateliers[_hasard.randi_range(0, ateliers.size() - 1)]
		var texte := "Grève à %s : les colons, mécontents, ne travaillent pas ce tour (%s)." % [
				c.nom, c.nom_batiment(c.greve).to_lower()]
		c.nouvelles.append(texte)
		return texte
	if c.population() > 1:
		var parti: Habitant = c.habitants[_hasard.randi_range(0, c.habitants.size() - 1)]
		c.habitants.erase(parti)
		c.queue_redraw()
		var texte := "%s : un colon mécontent quitte la colonie et repart en Europe." % c.nom
		c.nouvelles.append(texte)
		return texte
	return ""
