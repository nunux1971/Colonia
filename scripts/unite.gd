## Une UNITÉ sur la carte : caravelle, colon, soldat, pionnier…
##
## C'est un Node2D qui se dessine lui-même dans _draw() : son sprite (voir sprite()),
## puis le petit fanion aux couleurs de la nation (comme dans l'original).
## L'unité active CLIGNOTE, autre clin d'œil aux jeux de l'époque.
class_name Unite
extends Node2D

const TAILLE := 32

## Caractéristiques de chaque type d'unité (reprises de la version Python).
## « mouvements » : nombre de cases par tour sur terrain dégagé.
const TYPES := {
	"caravelle": {"nom": "Caravelle", "mouvements": 4, "domaine": "mer", "vue": 1, "capacite": 2},
	"marchand": {"nom": "Navire marchand", "mouvements": 5, "domaine": "mer", "vue": 1, "capacite": 4},
	"galion": {"nom": "Galion", "mouvements": 6, "domaine": "mer", "vue": 2, "capacite": 6},
	"corsaire": {"nom": "Corsaire", "mouvements": 8, "domaine": "mer", "vue": 2, "capacite": 2},
	"fregate": {"nom": "Frégate", "mouvements": 6, "domaine": "mer", "vue": 2, "capacite": 4},
	# Le chariot transporte des marchandises par la terre (pas de passagers).
	"chariot": {"nom": "Chariot", "mouvements": 2, "domaine": "terre", "vue": 1, "capacite": 2},
	"colon": {"nom": "Colon libre", "mouvements": 1, "domaine": "terre", "vue": 1},
	"soldat": {"nom": "Soldat", "mouvements": 1, "domaine": "terre", "vue": 1},
	"pionnier": {"nom": "Pionnier", "mouvements": 1, "domaine": "terre", "vue": 1},
	"dragon": {"nom": "Dragon", "mouvements": 4, "domaine": "terre", "vue": 1},
	"eclaireur": {"nom": "Éclaireur", "mouvements": 4, "domaine": "terre", "vue": 2},
	"artillerie": {"nom": "Artillerie", "mouvements": 1, "domaine": "terre", "vue": 1},
	# Le convoi de TRÉSOR (l'or d'une cité oubliée, d'une cité pillée) : il faut l'amener
	# dans une colonie côtière, puis le faire passer en Europe (le roi, ou un galion).
	# Le VAISSEAU DE LIGNE : la marine du roi pendant la guerre d'indépendance.
	"vaisseau": {"nom": "Vaisseau de ligne", "mouvements": 6, "domaine": "mer", "vue": 2, "capacite": 6},
	"tresor": {"nom": "Convoi de trésor", "mouvements": 1, "domaine": "terre", "vue": 1},
}

## L'ÉQUIPEMENT fait le rôle :
##   colon + 50 mousquets = soldat ;  soldat + 50 chevaux = dragon ;
##   colon + 50 chevaux = éclaireur ;  éclaireur + 50 mousquets = dragon ;
##   colon + outils = pionnier.
## Une défaite fait descendre d'un cran (voir retrograder).
## Colonne de chaque rôle dans personnages.png.
const COLONNE_ROLE := {"colon": 0, "pionnier": 1, "soldat": 2, "dragon": 3, "eclaireur": 4}

## Les points de mouvement sont comptés en TIERS : une case dégagée coûte 3, une case
## sur une route 1 seulement, une forêt 6, une montagne 9 (voir jeu.gd, cout_deplacement).
const MP := 3

## Outils consommés par chaque travail de pionnier.
const OUTILS_PAR_TRAVAIL := 20


## Le dessin d'une unité. Pour les colons, pionniers… on va le chercher dans
## personnages.png : la LIGNE dépend de la spécialité (couleur de l'habit), la COLONNE
## du rôle, donc de l'équipement (voir COLONNE_ROLE). Les navires sont dans unites.png.
## Le résultat est un AtlasTexture : un « morceau » d'une grande image. On le garde
## en cache pour ne pas le recréer à chaque image affichée.
static var _cache_sprites := {}
## En vue 2.5D, la figurine est debout et étroite : le fanion, dans le coin de la case,
## semblait flotter à côté d'elle. On le rapproche alors de son épaule (voir _draw).
## Les navires, qui remplissent leur case, gardent le fanion dans le coin.
static var fanion_contre_la_figurine := false
## La place des navires et du canon dans unites.png (voir outils/generer_tuiles.py, unites()).
const INDEX_UNITES := {"caravelle": 0, "artillerie": 6, "marchand": 7, "galion": 8, "corsaire": 9, "fregate": 10,
		"chariot": 11, "tresor": 12, "vaisseau": 13}
static var _planche_unites: Texture2D
static var _planche_personnages: Texture2D


static func sprite(type_unite: String, specialite_unite: String) -> AtlasTexture:
	var cle := type_unite + "|" + specialite_unite
	if _cache_sprites.has(cle):
		return _cache_sprites[cle]
	if _planche_unites == null:
		_planche_unites = load("res://assets/tuiles/unites.png")
		_planche_personnages = load("res://assets/tuiles/personnages.png")
	var morceau := AtlasTexture.new()
	match type_unite:
		"caravelle", "artillerie", "marchand", "galion", "corsaire", "fregate", "chariot", "tresor", "vaisseau":
			# Ces unités sont dans unites.png (6 dessins par rangée) : n° → colonne et rangée.
			var n: int = INDEX_UNITES[type_unite]
			morceau.atlas = _planche_unites
			morceau.region = Rect2((n % 6) * TAILLE, (n / 6) * TAILLE, TAILLE, TAILLE)
		_:
			var ligne := maxi(0, Regles.ORDRE_SPECIALITES.find(specialite_unite))
			var colonne: int = COLONNE_ROLE.get(type_unite, 0)
			morceau.atlas = _planche_personnages
			morceau.region = Rect2(colonne * TAILLE, ligne * TAILLE, TAILLE, TAILLE)
	_cache_sprites[cle] = morceau
	return morceau


## Nom affiché, selon le rôle (type) et la spécialité.
static func nom_de(type_unite: String, specialite_unite: String) -> String:
	var base: String = TYPES[type_unite]["nom"]
	if specialite_unite == "" or not Regles.SPECIALITES.has(specialite_unite):
		# Un simple colon équipé : « Colon pionnier », pour ne pas le confondre avec un
		# pionnier de métier (le nom d'un spécialiste dit déjà qu'il est expert).
		if type_unite in ["pionnier", "eclaireur"]:
			return "Colon " + base.to_lower()
		return base
	var expert: String = Regles.SPECIALITES[specialite_unite]["nom"]
	match specialite_unite:
		"continental":
			match type_unite:
				"soldat":
					return "Soldat continental"
				"dragon":
					return "Cavalier continental"
		"royal":
			match type_unite:
				"soldat":
					return "Régulier royal"
				"dragon":
					return "Cavalerie royale"
				"artillerie":
					return "Artillerie royale"
		"veteran":
			match type_unite:
				"soldat":
					return "Soldat vétéran"
				"dragon":
					return "Dragon vétéran"
				"colon":
					return "Vétéran sans armes"
		"pionnier":
			match type_unite:
				"pionnier":
					return "Pionnier"
				"colon":
					return "Pionnier, sans outils"
		"eclaireur":
			match type_unite:
				"eclaireur":
					return "Éclaireur"
				"colon":
					return "Éclaireur, sans cheval"
	match type_unite:
		"colon":
			return expert
		"pionnier":
			return "%s, avec outils" % expert
	return "%s (%s)" % [base, expert.to_lower()]


var type: String                   # rôle : "colon", "soldat", "pionnier", "caravelle"…
## À qui appartient l'unité : "" = le joueur, sinon une nation rivale ("angleterre"…).
var proprietaire := ""
## Pour l'IA des rivaux : ce que l'unité cherche à faire, par exemple
## { "action": "fonder", "case": Vector2i(…) } ; vide si elle n'a pas encore d'objectif.
var objectif := {}
var case: Vector2i                 # position sur la carte, en cases
var couleur_nation: Color
var mouvements_restants: int       # en tiers de point (voir MP)
## Expertise (fermier expert, vétéran…), conservée quand l'unité entre dans une colonie.
var specialite := ""
## Outils portés (pionnier). Un pionnier neuf en a 100 ; chaque travail en consomme 20.
var outils := 0
## Navire endommagé : tours de réparation restants (il ne bouge pas en attendant).
var reparation := 0
## En Europe, sur les quais : vrai si l'unité NE DOIT PAS embarquer au prochain départ.
var attend := false
## Travail en cours d'un pionnier : "" (aucun), "defricher", "labourer" ou "route".
var travail := ""
var tours_travail := 0
## Fortifiée (touche F) : meilleure défense (×1,5) ; l'unité reste en place et n'est
## plus proposée à chaque tour, jusqu'à ce qu'on la déplace.
var fortifie := false
## En SENTINELLE : l'unité attend, immobile, sans être proposée à chaque tour, jusqu'à ce
## qu'un ennemi s'approche (elle se « réveille » alors : voir Jeu._reveiller_sentinelles).
var sentinelle := false
## En EXPLORATION AUTOMATIQUE (éclaireurs) : à chaque tour, l'unité marche d'elle-même
## vers la terre inconnue la plus proche (voir Jeu.explorer_auto).
var explorer := false
## Une ROUTE COMMERCIALE (chariots et navires) : voir routes_commerciales.gd. {} = aucune.
var route := {}
## Une case VISÉE au bout d'un trajet (un village à visiter, un ennemi à attaquer…) :
## l'unité marche jusqu'à côté, puis y entre (voir Jeu.avancer_sur_chemin). (-1, -1) = rien.
var viser := Vector2i(-1, -1)
## La valeur d'un convoi de trésor, en pièces d'or.
var valeur := 0
## Une artillerie vaincue n'est pas détruite tout de suite : elle est ENDOMMAGÉE (plus
## faible). Vaincue une seconde fois, elle est perdue (comme dans l'original).
var endommagee := false

## TRANSPORT : un navire a une « cargaison » (les unités à son bord) ;
## une unité embarquée connaît son « transporteur ». Les deux liens vont ensemble.
var cargaison: Array[Unite] = []
var transporteur: Unite = null
## Marchandises à bord : une liste de cales, chacune { "bien": …, "quantite": ≤ 100 }.
## Une cale contient SOIT un passager, SOIT une marchandise : les deux se partagent
## la capacité du navire.
var marchandises: Array[Dictionary] = []
## Case de la carte d'où le navire est parti pour l'Europe (il y reviendra).
var case_depart_europe := Vector2i(-1, -1)
## « Aller à » : les cases qui restent à parcourir (calculées par Itineraire), et si
## l'unité doit faire voile vers l'Europe en arrivant (navire en route vers la haute mer).
var chemin: Array[Vector2i] = []
var vers_europe := false
## Un navire dont on a « glissé » la destination sur la terre : arrivé à côté, ses passagers
## débarquent sur cette case. (-1, -1) : pas de débarquement prévu.
var debarquer_en := Vector2i(-1, -1)

## Une « propriété avec setter » : à chaque changement, on redessine l'unité.
var selectionnee := false:
	set(valeur):
		selectionnee = valeur
		queue_redraw()

var _visible_clignotement := true
var _tween: Tween
## Les cases encore à parcourir à l'écran : quand une unité fait plusieurs pas d'un coup
## (un « aller à »), on les enchaîne au lieu de sauter directement à la dernière.
var _pas_a_animer: Array[Vector2] = []
## Ce qu'il faut faire quand les pas en cours seront tous animés (se cacher en entrant
## dans une colonie, prendre le large vers l'Europe…). Voir quand_arrive().
var _apres_animation: Array[Callable] = []
## Le balancement des navires sur la houle (en pixels, -1, 0 ou 1).
var _houle := 0
# La marche : 0 = au repos, 1 = le pas (corps soulevé, jambes allongées). On alterne
# les deux images toutes les 0,11 s pendant un déplacement, au lieu de glisser.
var _pas := 0
# Le drapeau des navires flotte : on le redessine quand sa « phase » change.
var _phase_drapeau := 0

## Le haut du mât de chaque navire, dans son dessin de 32 × 32 (repéré sur unites.png).
## Sur la caravelle, le corsaire et le vaisseau, le dessin a déjà un fanion : on pose le
## drapeau dessus (hampe courte, z = 1) ; sur les autres, on allonge le mât (z = 4).
const MATS := {"caravelle": Vector3(21, 1, 1), "marchand": Vector3(17, 2, 4), "galion": Vector3(16, 2, 4),
		"corsaire": Vector3(23, 1, 1), "fregate": Vector3(16, 1, 4), "vaisseau": Vector3(16, 1, 1)}


## Un drapeau qui flotte au vent, en haut d'une hampe dont le pied est en « pied ».
## Chaque colonne de pixels du drapeau monte et descend selon une sinusoïde décalée :
## cela fait une vague qui court de la hampe vers le bout. « t » = le temps en secondes.
## C'est une fonction « static » : la colonie s'en sert aussi (Unite.dessiner_drapeau).
static func dessiner_drapeau(ci: CanvasItem, pied: Vector2, couleur: Color, t: float, hauteur := 6.0) -> void:
	var haut := pied - Vector2(0, hauteur)
	ci.draw_rect(Rect2(haut.x, haut.y - 1, 1, hauteur + 1), Color(0.3, 0.19, 0.08))   # la hampe
	# Cinq colonnes de 3 pixels : le haut éclairé, le bas assombri (un relief sans contour,
	# qui alourdirait un si petit drapeau).
	for i in 5:
		# Plus on s'éloigne de la hampe, plus l'ondulation est forte.
		var dy := roundf(sin(t * 7.0 - i * 0.9) * (0.2 + i * 0.22))
		var x := haut.x + 1 + i
		ci.draw_rect(Rect2(x, haut.y + dy, 1, 1), couleur.lightened(0.3))
		ci.draw_rect(Rect2(x, haut.y + dy + 1, 1, 1), couleur)
		ci.draw_rect(Rect2(x, haut.y + dy + 2, 1, 1), couleur.darkened(0.35))


## _init reçoit les arguments de Unite.new(type, case, couleur).
func _init(type_unite: String, case_depart: Vector2i, couleur: Color, specialite_unite := "") -> void:
	type = type_unite
	specialite = specialite_unite
	case = case_depart
	couleur_nation = couleur
	mouvements_restants = mouvements_max()
	if type == "pionnier":
		outils = 100
	position = Vector2(case * TAILLE)


## Annule les ordres de l'unité : elle n'est plus fortifiée ni en sentinelle, oublie son
## trajet (« aller à », départ pour l'Europe) et arrête son travail. (La route commerciale,
## un ordre permanent, se retire à part.) Renvoie vrai si elle avait un ordre.
func annuler_ordres() -> bool:
	var avait := fortifie or sentinelle or explorer or not chemin.is_empty() or vers_europe or travail != ""
	fortifie = false
	sentinelle = false
	explorer = false
	chemin.clear()
	viser = Vector2i(-1, -1)
	vers_europe = false
	travail = ""
	tours_travail = 0
	queue_redraw()
	return avait


## Les spécialités qu'on peut OUBLIER pour redevenir colon libre (l'ordre « Effacer la
## spécialité » de l'original). Pas les serviteurs, criminels ni convertis : ce sont des
## conditions, pas des savoirs (et un colon libre vaut mieux).
func peut_oublier_specialite() -> bool:
	return proprietaire == "" and specialite not in ["", "serviteur", "criminel", "converti"] \
			and Regles.SPECIALITES.has(specialite)


## L'unité oublie sa spécialité : elle redevient colon libre (soldat, pionnier… sans grade).
## (À ne pas confondre avec retrograder(), plus bas : le recul d'un cran après une défaite.)
func oublier_specialite() -> void:
	specialite = ""
	queue_redraw()


## Son état, en quelques mots (« fortifié », « en sentinelle »…), ou "".
## La lettre du fanion, comme dans l'original : T = au travail, F = fortifiée,
## S = sentinelle, R = en réparation, C = route commerciale ("" : aucune).
## (Aussi sur les jetons de l'écran de la colonie, depuis la 0.18.0.)
func lettre_ordres() -> String:
	return "T" if travail != "" else ("F" if fortifie else ("S" if sentinelle else ("R" if reparation > 0 \
			else ("C" if not route.is_empty() else ""))))


func texte_ordres() -> String:
	var etats := PackedStringArray()
	if fortifie:
		etats.append("fortifié")
	if sentinelle:
		etats.append("en sentinelle")
	if travail != "":
		etats.append("au travail")
	if explorer:
		etats.append("en exploration")
	elif not chemin.is_empty() or vers_europe:
		etats.append("en route")
	if not route.is_empty():
		etats.append("route commerciale")
	return ", ".join(etats)


func nom() -> String:
	if type == "artillerie" and endommagee:
		return "Artillerie endommagée"
	return nom_de(type, specialite)


func mouvements_max() -> int:
	# Magellan : nos navires gagnent un mouvement.
	var bonus := 1 if est_navire() and proprietaire == "" and Congres.a("magellan") else 0
	return (TYPES[type]["mouvements"] + bonus) * MP


## Les mouvements restants en texte : « 1 », « 2/3 », « 1 1/3 »…
func texte_mouvements() -> String:
	var entiers := mouvements_restants / MP
	var tiers := mouvements_restants % MP
	if tiers == 0:
		return str(entiers)
	if entiers == 0:
		return "%d/3" % tiers
	return "%d %d/3" % [entiers, tiers]


func est_expert_pionnier() -> bool:
	return specialite == "pionnier"


func est_expert_eclaireur() -> bool:
	return specialite == "eclaireur"


func est_militaire() -> bool:
	return type in ["soldat", "dragon", "artillerie"]


func portee_vue() -> int:
	# De Soto : nos unités terrestres voient une case plus loin.
	var bonus := 1 if not est_navire() and proprietaire == "" and Congres.a("desoto") else 0
	return TYPES[type]["vue"] + bonus


func est_navire() -> bool:
	return TYPES[type]["domaine"] == "mer"


## Nombre de places à bord (0 pour une unité terrestre).
## .get(clé, défaut) : renvoie la valeur par défaut si la clé n'existe pas.
func capacite() -> int:
	return TYPES[type].get("capacite", 0)


func places_libres() -> int:
	return capacite() - cargaison.size() - marchandises.size()


## Combien d'unités d'un bien ce navire peut encore embarquer
## (complément des cales déjà entamées + cales vides).
func place_pour(bien: String) -> int:
	var place := places_libres() * Europe.CALE
	for cale in marchandises:
		if cale["bien"] == bien:
			place += Europe.CALE - cale["quantite"]
	return place


## Charge « n » unités d'un bien : on complète d'abord les cales entamées, puis on
## en ouvre de nouvelles. Renvoie la quantité réellement chargée.
func charger(bien: String, n: int) -> int:
	var charge := 0
	for cale in marchandises:
		if cale["bien"] == bien and cale["quantite"] < Europe.CALE and n > 0:
			var k := mini(n, Europe.CALE - cale["quantite"])
			cale["quantite"] += k
			n -= k
			charge += k
	while n > 0 and places_libres() > 0:
		var k := mini(n, Europe.CALE)
		marchandises.append({"bien": bien, "quantite": k})
		n -= k
		charge += k
	queue_redraw()
	return charge


func est_a_bord() -> bool:
	return transporteur != null


# ------------------------------------------------------------------ transport

## Fait monter une unité à bord de ce navire. Elle disparaît de la carte
## (visible = false) mais existe toujours : elle voyage avec le navire.
func embarquer(passager: Unite) -> void:
	cargaison.append(passager)
	passager.transporteur = self
	passager.case = case
	passager.position = position
	passager.mouvements_restants = 0
	passager.selectionnee = false
	passager.visible = false
	queue_redraw()   # pour mettre à jour les petits carrés de cargaison


## Fait descendre un passager sur une case voisine. Comme dans l'original,
## débarquer prend tous les mouvements du tour.
func debarquer(passager: Unite, case_cible: Vector2i) -> void:
	cargaison.erase(passager)
	passager.transporteur = null
	# Pour le jeu, il est à terre tout de suite…
	passager.case = case_cible
	passager.fortifie = false
	passager.sentinelle = false
	passager.mouvements_restants = 0
	# … mais à l'écran, il reste caché tant que le navire n'a pas fini d'arriver (sinon
	# il apparaissait sur la colonie AVANT le navire). Ensuite, il part du navire et
	# glisse jusqu'à sa case.
	passager.visible = false
	# (Un lien « faible » vers le passager : entre-temps, il a pu disparaître de la carte
	# — entré dans une colonie, fondé la sienne, dispersé… Il n'y a alors rien à montrer.)
	var lien: WeakRef = weakref(passager)
	quand_arrive(func() -> void:
		var p: Unite = lien.get_ref()
		if p == null or not p.is_inside_tree():
			return
		p.position = position
		p.visible = true
		p._pas_a_animer.append(Vector2(case_cible * TAILLE))
		if not (p._tween and p._tween.is_running()):
			p._pas_suivant())
	queue_redraw()


## Le clignotement : toutes les 0,3 s environ, l'unité sélectionnée s'éclaire. (Avant la
## 0.28.0, elle DISPARAISSAIT une fois sur deux, comme dans l'original : sur une case à
## plusieurs unités, on voyait alors surtout celle du dessous. Elle reste maintenant
## toujours visible, au-dessus, avec un anneau doré à ses pieds.)
func _process(_delta: float) -> void:
	# Les navires se balancent doucement sur la houle (chacun à son rythme).
	# Pendant un déplacement à terre : on alterne les deux images de la marche.
	var pas := 0
	if not est_navire() and _tween and _tween.is_running():
		pas = (Time.get_ticks_msec() / 110) % 2
	if pas != _pas:
		_pas = pas
		queue_redraw()
	if est_navire():
		# Le drapeau change d'image 8 fois par seconde.
		var phase := Time.get_ticks_msec() / 125
		if phase != _phase_drapeau:
			_phase_drapeau = phase
			queue_redraw()
		var houle := roundi(sin(Time.get_ticks_msec() / 650.0 + get_instance_id() % 97))
		if houle != _houle:
			_houle = houle
			queue_redraw()
	var visible_maintenant := not selectionnee or (Time.get_ticks_msec() / 300) % 2 == 0
	# Pendant un déplacement animé, on reste visible.
	if _tween and _tween.is_running():
		visible_maintenant = true
	if visible_maintenant != _visible_clignotement:
		_visible_clignotement = visible_maintenant
		queue_redraw()


## _draw est appelé par Godot quand on a demandé queue_redraw().
## Les coordonnées sont relatives à l'unité : (0, 0) = coin haut-gauche de sa case.
func _draw() -> void:
	# Le temps « éclairé » du clignotement de l'unité active.
	var eclat := Color(1.45, 1.38, 1.15) if selectionnee and not _visible_clignotement else Color.WHITE
	# draw_set_transform : tout ce qu'on dessine ensuite est décalé (ici, de la houle).
	if _houle != 0:
		draw_set_transform(Vector2(0, _houle))
	var dessin := sprite(type, specialite)
	if not est_navire():
		# Une ombre douce au sol : un disque noir transparent, aplati en ellipse par
		# l'échelle (1, 0.28) de draw_set_transform. Elle détache l'unité du terrain.
		draw_set_transform(Vector2(16, 29), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.25))
		draw_set_transform(Vector2.ZERO)
	if selectionnee:
		# L'anneau doré de l'unité active, à ses pieds (il palpite avec le clignotement).
		draw_set_transform(Vector2(16, 28 if not est_navire() else 27), 0.0, Vector2(1.0, 0.32))
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 28, Color(1.0, 0.85, 0.3, 0.95 if _visible_clignotement else 0.55), 3.0)
		draw_set_transform(Vector2(0, _houle))
	if _pas == 0:
		draw_texture_rect_region(dessin.atlas, Rect2(0, 0, TAILLE, TAILLE), dessin.region, eclat)
	else:
		# L'image du pas : le haut du corps (lignes 0 à 21) est soulevé d'un pixel, les
		# jambes (ou les sabots, les roues) restent au sol : elles paraissent allongées.
		var coupe := 22.0
		var source := dessin.region
		draw_texture_rect_region(dessin.atlas, Rect2(0, -1, TAILLE, coupe),
				Rect2(source.position, Vector2(TAILLE, coupe)), eclat)
		draw_texture_rect_region(dessin.atlas, Rect2(0, coupe - 1, TAILLE, TAILLE - coupe + 1),
				Rect2(source.position + Vector2(0, coupe - 1), Vector2(TAILLE, TAILLE - coupe + 1)), eclat)
	if MATS.has(type):
		# Le pavillon de la nation flotte en haut du mât (noir pour le corsaire).
		var pavillon := Color(0.08, 0.08, 0.08) if type == "corsaire" else couleur_nation
		var mat: Vector3 = MATS[type]
		dessiner_drapeau(self, Vector2(mat.x, mat.y), pavillon, Time.get_ticks_msec() / 1000.0 + get_instance_id() % 13, mat.z)
	if endommagee:
		# Une artillerie endommagée : une roue brisée et un panache de fumée grise.
		for k in 3:
			draw_circle(Vector2(22 + k * 2, 10 - k * 3), 2.5 + k * 0.6, Color(0.45, 0.45, 0.45, 0.75 - k * 0.15))
		draw_line(Vector2(9, 22), Vector2(14, 27), Color(0.1, 0.06, 0.03), 2.0)

	# Fanion : un petit rectangle de la couleur de la nation, cerclé de noir.
	# Il s'assombrit quand l'unité n'a plus de mouvements, comme dans l'original.
	var couleur := couleur_nation if mouvements_restants > 0 else couleur_nation.darkened(0.55)
	var coin := Vector2(5, 7) if fanion_contre_la_figurine and not est_navire() else Vector2.ZERO
	var fanion := Rect2(coin + Vector2(1, 1), Vector2(7, 9))
	draw_rect(fanion.grow(1), Color(0.06, 0.05, 0.04))
	draw_rect(fanion, couleur)
	draw_rect(Rect2(fanion.position, Vector2(7, 1)), couleur.lightened(0.35))   # reflet sur le haut
	# Une lettre blanche sur le fanion, comme dans l'original : T = au travail, F = fortifiée.
	var lettre := lettre_ordres()
	if lettre != "":
		draw_string(ThemeJeu.charger_police(), coin + Vector2(2, 9), lettre, HORIZONTAL_ALIGNMENT_LEFT, -1, ThemeJeu.PETITE, Color.WHITE)

	# Navire : un petit carré par cale occupée, en haut à droite :
	# blanc pour un passager, brun pour une marchandise.
	var occupees := cargaison.size() + marchandises.size()
	for i in occupees:
		var r := Rect2(TAILLE - 5 - i * 5, 1, 3, 3)
		draw_rect(r.grow(1), Color(0.06, 0.05, 0.04))
		draw_rect(r, Color(0.95, 0.95, 0.9) if i < cargaison.size() else Color(0.75, 0.5, 0.25))


## Fait glisser l'unité vers une case voisine (petite animation de 0,12 s).
## « cout » : points de mouvement dépensés, en tiers. Comme dans l'original, une unité
## qui a encore des points peut toujours avancer, même si le terrain coûte plus cher.
func deplacer_vers(nouvelle_case: Vector2i, cout := MP) -> void:
	case = nouvelle_case
	fortifie = false
	sentinelle = false
	mouvements_restants = maxi(0, mouvements_restants - cout)
	# On ajoute ce pas à la file des animations ; s'il n'y en a pas en cours, on démarre.
	_pas_a_animer.append(Vector2(case * TAILLE))
	if not (_tween and _tween.is_running()):
		_pas_suivant()
	# Les passagers voyagent avec le navire (ils sont invisibles, on met juste à jour leur case).
	for passager in cargaison:
		passager.case = case
		passager.position = Vector2(case * TAILLE)
	queue_redraw()


## Pose l'unité directement sur une case, SANS animation, et oublie les pas qui restaient
## à animer (un navire qui part pour l'Europe ou en revient, une unité qu'on place…).
func placer(nouvelle_case: Vector2i) -> void:
	arreter_animation()
	case = nouvelle_case
	position = Vector2(case * TAILLE)


## Vrai pendant que l'unité se déplace à l'écran.
func anime() -> bool:
	return (_tween != null and _tween.is_running()) or not _pas_a_animer.is_empty()


## Appelle « action » quand l'unité aura fini d'animer ses pas (tout de suite si elle est
## immobile). Les actions en attente forment une FILE : elles seront toutes faites, dans
## l'ordre (la même action demandée deux fois n'est gardée qu'une fois).
func quand_arrive(action: Callable) -> void:
	if anime():
		if not action in _apres_animation:
			_apres_animation.append(action)
	else:
		action.call()


## Le navire prend le large : il glisse vers l'est (vers l'Europe) en s'effaçant, puis
## « fin » est appelée (le jeu le retire alors de la carte).
func animer_depart(fin: Callable) -> void:
	quand_arrive(func() -> void:
		var t := create_tween().set_parallel(true)
		_tween = t      # (ainsi, arreter_animation l'arrête aussi)
		t.tween_property(self, "position", position + Vector2(TAILLE * 1.5, 0), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.tween_property(self, "modulate:a", 0.0, 0.8)
		t.chain().tween_callback(func() -> void:
			modulate.a = 1.0
			fin.call()))


## Le navire revient d'Europe : il arrive de l'est en apparaissant peu à peu.
func animer_arrivee() -> void:
	var arrivee := position
	position = arrivee + Vector2(TAILLE * 1.5, 0)
	modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "position", arrivee, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.6)


func arreter_animation() -> void:
	_apres_animation.clear()
	_pas_a_animer.clear()
	if _tween:
		_tween.kill()
		_tween = null


## Anime le pas suivant de la file. Un Tween fait varier une propriété au fil du temps
## (ici la position) ; « set_trans » et « set_ease » choisissent la courbe : un départ et
## une arrivée en douceur, plutôt qu'une vitesse constante. Quand le pas est fini, le
## Tween appelle de nouveau cette fonction (tween_callback) pour le pas d'après.
func _pas_suivant() -> void:
	if _pas_a_animer.is_empty() or not is_inside_tree():
		_pas_a_animer.clear()
		# Les pas sont finis : ce qui attendait la fin du déplacement peut se faire.
		var actions := _apres_animation.duplicate()
		_apres_animation.clear()
		for action in actions:
			if action.is_valid() and is_inside_tree():
				action.call()
		return
	var cible: Vector2 = _pas_a_animer.pop_front()
	# Une longue file (un grand trajet) va plus vite, pour ne pas faire attendre.
	var duree := 0.16 if _pas_a_animer.size() < 3 else 0.08
	_tween = create_tween()
	_tween.tween_property(self, "position", cible, duree).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_pas_suivant)


## Après une DÉFAITE, l'unité descend d'un cran : dragon → soldat → colon.
## Comme dans l'original, un vétéran qui recule perd sa spécialité… sauf s'il est
## capturé par des Européens (il change alors de camp en la gardant).
## Renvoie un message. (Sera utilisé quand les combats arriveront.)
func retrograder(capture_par_europeens := false) -> String:
	var avant := nom()
	match type:
		"dragon":
			changer_type("soldat")      # il perd ses 50 chevaux
		"soldat":
			changer_type("colon")       # il perd ses 50 mousquets
		"eclaireur":
			changer_type("colon")       # il perd ses 50 chevaux
	if specialite == "veteran" and not capture_par_europeens:
		specialite = ""
		queue_redraw()
	elif specialite == "continental" and type == "colon":
		# Le soldat continental vaincu garde ses mousquets mais redevient simple vétéran.
		changer_type("soldat")
		specialite = "veteran"
	return "%s est vaincu : c'est maintenant un %s." % [avant, nom().to_lower()]


## Change de rôle (un colon qu'on arme devient soldat, etc.).
func changer_type(nouveau_type: String) -> void:
	type = nouveau_type
	mouvements_restants = mini(mouvements_restants, mouvements_max())
	queue_redraw()


func nouveau_tour() -> void:
	mouvements_restants = mouvements_max()
	# Un navire en réparation reste au port.
	if reparation > 0:
		reparation -= 1
		mouvements_restants = 0
	queue_redraw()
