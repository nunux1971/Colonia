## Le GOUVERNEMENT COLONIAL : l'IMPÔT COLONIAL (de 0 à 30 %), que le gouverneur — le
## joueur — fait peser sur ses colonies. Il ne rapporte pas d'or : c'est un LEVIER entre
## la prospérité et l'esprit rebelle. (En 0.15, il rapportait de l'or et un budget le
## partageait entre trésor, science et fêtes ; simulé sur des parties entières, il
## rapportait plus que le commerce, qui doit rester le cœur du jeu : retiré en 0.17.)
##
## - Un impôt LÉGER rend les colons contents (satisfaction : ils produisent plus, la
##   colonie grandit plus vite) et attire les immigrants (moins de croix nécessaires).
## - Un impôt LOURD les mécontente (production en baisse, grèves, départs) et décourage
##   l'immigration… mais il pousse les colons vers la cause de l'indépendance : « pas de
##   taxation sans représentation ». Chaque colonie sonne des CLOCHES en plus.
##
## L'impôt DU ROI, sur les ventes en Europe (Europe.impot), n'a rien à voir : il reste à part.
## Les colonies rivales ne sont pas concernées : leur satisfaction vaut 0.
class_name Gouvernement
extends RefCounted

## Le gouvernement de la partie en cours (comme Congres.actuel) : les colonies le lisent
## pour connaître leur satisfaction et leurs cloches.
static var actuel: Gouvernement

## Les taux d'impôt possibles, et la satisfaction que chacun donne (même rang).
const TAUX := [0, 5, 10, 15, 20, 25, 30]
const SATISFACTION_TAUX := [2, 1, 0, 0, -1, -1, -2]
## Une colonie à −3 : à chaque tour, ce risque de grève ou de départ d'un colon.
const RISQUE_MECONTENTEMENT := 0.2

var jeu: Jeu
var impot := 10                     # en pourcentage

var _hasard := RandomNumberGenerator.new()


func _init(le_jeu: Jeu) -> void:
	jeu = le_jeu
	actuel = self
	_hasard.randomize()


## Fin de tour : les colonies très mécontentes font grève ou perdent un colon. Renvoie
## les nouvelles.
func tour() -> Array[String]:
	var nouvelles: Array[String] = []
	for c in jeu.colonies:
		var texte := _mecontentement(c)
		if texte != "":
			nouvelles.append(texte)
	return nouvelles


# ------------------------------------------------------------------ l'esprit rebelle

## Les cloches que l'impôt fait sonner dans une colonie, par tour : 1 par habitant et
## par tranche de 10 % au-dessus de 10 % (20 % : 1 par habitant ; 30 % : 2). Elles
## comptent comme les autres : soutien à l'indépendance et pères fondateurs.
static func cloches(c: Colonie) -> int:
	if actuel == null or c.proprietaire != "" or actuel.impot <= 10:
		return 0
	return c.population() * (actuel.impot - 10) / 10


# ------------------------------------------------------------------ satisfaction

## La satisfaction que donne l'impôt seul (de +2 à 0 % jusqu'à −2 à 30 %).
func satisfaction_impot(taux := -1) -> int:
	if taux < 0:
		taux = impot
	var i := TAUX.find(taux)
	return SATISFACTION_TAUX[i] if i >= 0 else 0


## La SATISFACTION d'une colonie, de −3 à +3. Elle additionne :
##   l'impôt colonial (+2 à 0 %, 0 à 10 %, −2 à 30 %) ;
##   la liberté (+1 à 50 % de rebelles ou plus) ;
##   les tories (−1 quand ils sont trop nombreux, comme pour leur frein à la production).
## Effets (voir Colonie) : production +10 % par point (−10 % par point négatif, sauf la
## nourriture) ; nourriture pour un nouveau colon −10 % par point (+10 % si négatif) ;
## à −3, risque de grève ou de départ d'un colon.
static func satisfaction(c: Colonie) -> int:
	if actuel == null or c.proprietaire != "":
		return 0
	return clampi(actuel.detail_satisfaction(c)["total"], -3, 3)


## Le détail de la satisfaction (pour les infobulles) : { "impot", "liberte", "tories",
## "total" } (total pas encore borné).
func detail_satisfaction(c: Colonie) -> Dictionary:
	var d := {
		"impot": satisfaction_impot(),
		"liberte": 1 if c.soutien() >= 50 else 0,
		"tories": -1 if c.penalite_tories() > 0 and c.soutien() < 50 else 0,
	}
	d["total"] = d["impot"] + d["liberte"] + d["tories"]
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
