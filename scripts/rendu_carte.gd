## Le DESSIN de la carte : assemble les graphismes en une seule grande image.
##
## LA GRILLE DUALE
## La carte n'est pas peinte case par case, mais par « cases duales » : des carrés de
## 32 × 32 pixels DÉCALÉS d'une demi-case. Les 4 coins d'une case duale sont les centres
## de 4 cases de la carte :
##
##        case (x-1, y-1) ●───────● case (x, y-1)
##                        │ case  │
##                        │ duale │
##        case (x-1, y)   ●───────● case (x, y)
##
## Le dessin d'une case duale ne dépend que de ce qu'il y a à ses 4 coins : pour une côte,
## 16 combinaisons (terre ou eau à chaque coin). Les formes de ces 16 combinaisons sont
## calculées à l'avance (outils/generer_decors.py) pour se raccorder entre elles : le
## rivage devient une courbe continue qui ne suit plus le quadrillage. Même principe
## entre deux sols (prairie et forêt…) : la frontière ondule, avec un bord tramé.
##
## Ensuite on pose les DÉCORS (arbres, collines, montagnes), triés de haut en bas pour
## que ceux de devant cachent ceux de derrière, comme dans un tableau.
##
## Tout est fait UNE FOIS au chargement, dans une Image (des pixels en mémoire), puis
## transformé en texture affichée par un simple Sprite2D.
class_name RenduCarte
extends RefCounted

## Taille d'une case en pixels.
const TAILLE := 32
const DEMI := TAILLE / 2
const RECT := Rect2i(0, 0, TAILLE, TAILLE)
const DOSSIER := "res://assets/tuiles/"

## Les sols, dans l'ordre des lignes de sols.png. C'est AUSSI l'ordre de priorité : un sol
## déborde sur ceux qui le précèdent dans la liste (la forêt sur la prairie, etc.).
const SOLS := [
	"haute_mer", "ocean", "marecage", "marais", "herbage", "prairie", "plaine", "savane",
	"desert", "toundra", "arctique", "foret_broussailles", "foret_palmiers", "foret_feuillus",
	"foret_feuillus_sombres", "foret_jungle", "foret_coniferes", "collines", "montagnes",
]

## Quelle sorte de forêt pousse sur chaque terrain…
const ARBRES := {
	"plaine": "feuillus", "prairie": "feuillus", "herbage": "coniferes", "toundra": "coniferes",
	"savane": "palmiers", "desert": "broussailles", "marais": "feuillus_sombres", "marecage": "jungle",
}
## … et sa ligne dans decors.png (8 dessins par ligne).
const LIGNE_ARBRE := {
	"feuillus": 0, "feuillus_sombres": 1, "jungle": 2, "coniferes": 3, "palmiers": 4, "broussailles": 5,
}
const LIGNE_COLLINES := 6
const LIGNE_COLLINES_ARIDES := 7
const LIGNE_MONTAGNES := 8
const LIGNE_MONTAGNES_DESERT := 9
## Un décor occupe un carré de 48 × 48 ; son « pied » (le point posé au sol) est en ANCRE.
const TAILLE_DECOR := 48
const ANCRE := Vector2i(24, 44)
## Les décors débordent sur les cases voisines (une montagne monte d'une case et demie) :
## quand on redessine une zone, on prend cette marge (en cases) autour.
const MARGE := 2

## Les 8 voisins, dans l'ordre des tronçons de routes.png (N E S O NE SE SO NO).
const DECALAGES := [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1),
]

# Les morceaux découpés dans les planches.
var _pieces: Array[Image] = []        # 16 morceaux de 32 × 32 par sol (texture de 4 × 4 cases)
var _masques_sol: Array[Image] = []   # 16 combinaisons × 4 variantes : frontière entre deux sols
var _masques_eau: Array[Image] = []   # 16 × 4 : la partie EAU d'une case duale côtière
var _cotes: Array[Image] = []         # 16 × 4 : plage, écume et hauts-fonds
var _decors: Array[Image] = []        # arbres, collines, montagnes (48 × 48)
var _labours: Array[Image] = []
var _routes: Array[Image] = []
var _ressources: Array[Image] = []   # médaillons de 20 × 20
var _rang := {}                       # nom du sol → rang dans SOLS


func _init() -> void:
	var planche_sols := _planche("sols.png")
	# Chaque sol est une texture de 128 × 128 : on la découpe en 4 × 4 morceaux.
	for s in SOLS.size():
		for j in 4:
			for i in 4:
				_pieces.append(planche_sols.get_region(Rect2i(i * TAILLE, s * 128 + j * TAILLE, TAILLE, TAILLE)))
	_masques_sol = _decouper("masques_sol.png", TAILLE)
	_masques_eau = _decouper("masques_eau.png", TAILLE)
	_cotes = _decouper("cotes.png", TAILLE)
	_decors = _decouper("decors.png", TAILLE_DECOR)
	_labours = _decouper("labours.png", TAILLE)
	_routes = _decouper("routes.png", TAILLE)
	_ressources = _decouper("ressources.png", 20)
	for i in SOLS.size():
		_rang[SOLS[i]] = i


## Charge une planche en pixels RGBA « bruts » (Godot peut les stocker compressées).
func _planche(nom_fichier: String) -> Image:
	var planche := (load(DOSSIER + nom_fichier) as Texture2D).get_image()
	if planche.is_compressed():
		planche.decompress()
	planche.convert(Image.FORMAT_RGBA8)
	return planche


## Découpe une planche en carrés de `taille` pixels, de gauche à droite puis de haut en bas.
func _decouper(nom_fichier: String, taille: int) -> Array[Image]:
	var planche := _planche(nom_fichier)
	var morceaux: Array[Image] = []
	for y in range(0, planche.get_height(), taille):
		for x in range(0, planche.get_width(), taille):
			morceaux.append(planche.get_region(Rect2i(x, y, taille, taille)))
	return morceaux


## Petit « hachage » : des coordonnées → un grand nombre qui a l'air aléatoire, mais qui est
## TOUJOURS le même pour les mêmes coordonnées. La carte est variée, mais identique à
## chaque chargement. (Algorithme FNV-1a.)
static func h32(valeurs: Array) -> int:
	var h := 2166136261
	for v in valeurs:
		h = ((h ^ (int(v) & 0xffffffff)) * 16777619) & 0xffffffff
	return h


## Le « sol » visible d'une case : un terrain, une forêt, des collines ou des montagnes.
## (Hors de la carte, DonneesCarte renvoie la case du bord la plus proche.)
func _sol(carte: DonneesCarte, x: int, y: int) -> String:
	var terrain := carte.terrain_en(x, y)
	if terrain in DonneesCarte.EAUX:
		return terrain
	match carte.relief_en(x, y):
		2:
			return "montagnes"
		1:
			return "collines"
	if carte.foret_en(x, y) and ARBRES.has(terrain):
		return "foret_" + ARBRES[terrain]
	return terrain


## Le morceau de texture d'un sol pour la case duale (i, j).
func _piece(sol: String, i: int, j: int) -> Image:
	return _pieces[_rang[sol] * 16 + posmod(j, 4) * 4 + posmod(i, 4)]


# ====================================================================== dessin

## Dessine toute la carte et renvoie l'image (largeur × 32 par hauteur × 32 pixels).
func dessiner(carte: DonneesCarte) -> Image:
	var image := Image.create_empty(carte.largeur * TAILLE, carte.hauteur * TAILLE, false, Image.FORMAT_RGBA8)
	_dessiner(image, Vector2i.ZERO, carte, Rect2i(0, 0, carte.largeur, carte.hauteur))
	return image


## Redessine un rectangle de cases (après un défrichage, une route…).
## Les décors débordent d'une case à l'autre : on repeint une zone plus large dans une
## image de travail, puis on recopie seulement la partie utile dans la carte.
func redessiner_zone(image: Image, carte: DonneesCarte, zone: Rect2i) -> void:
	var carte_entiere := Rect2i(0, 0, carte.largeur, carte.hauteur)
	zone = zone.grow(1).intersection(carte_entiere)
	var travail_cases := zone.grow(MARGE)
	var travail := Image.create_empty(travail_cases.size.x * TAILLE, travail_cases.size.y * TAILLE, false,
			Image.FORMAT_RGBA8)
	var origine := travail_cases.position * TAILLE        # coin de l'image de travail, en pixels carte
	_dessiner(travail, origine, carte, travail_cases.intersection(carte_entiere))
	var utile := Rect2i((zone.position - travail_cases.position) * TAILLE, zone.size * TAILLE)
	image.blit_rect(travail, utile, zone.position * TAILLE)


## Peint les cases de `zone` dans `cible`, dont le coin haut-gauche correspond au pixel
## `origine` de la carte. Les dessins qui dépassent de `cible` sont simplement coupés.
func _dessiner(cible: Image, origine: Vector2i, carte: DonneesCarte, zone: Rect2i) -> void:
	# 1. Les sols, case duale par case duale (une de plus que de cases dans chaque sens).
	for j in range(zone.position.y, zone.end.y + 1):
		for i in range(zone.position.x, zone.end.x + 1):
			_case_duale(cible, Vector2i(i, j) * TAILLE - Vector2i(DEMI, DEMI) - origine, carte, i, j)
	# 2. Les aménagements des pionniers, posés sur le sol.
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			_amenagements(cible, Vector2i(x, y) * TAILLE - origine, carte, x, y)
	# 3. Les décors, du haut vers le bas.
	_poser_decors(cible, origine, carte, zone)
	# 4. Les routes des collines et des montagnes PAR-DESSUS les reliefs (sinon le dessin
	#    de la montagne les cacherait) : elles semblent franchir le col.
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			if carte.relief_en(x, y) > 0 and carte.route_en(x, y):
				_routes_de_la_case(cible, Vector2i(x, y) * TAILLE - origine, carte, x, y)
	# 5. Les ressources : un médaillon dans le coin bas-droit, au-dessus de tout.
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			var r := carte.ressource_en(x, y)
			if r > 0:
				cible.blend_rect(_ressources[r - 1], Rect2i(0, 0, 20, 20),
						Vector2i(x, y) * TAILLE - origine + Vector2i(12, 12))


## Une case duale : ses 4 coins sont les cases (i-1, j-1), (i, j-1), (i-1, j) et (i, j).
func _case_duale(cible: Image, pos: Vector2i, carte: DonneesCarte, i: int, j: int) -> void:
	var coins: Array[String] = [_sol(carte, i - 1, j - 1), _sol(carte, i, j - 1), _sol(carte, i - 1, j), _sol(carte, i, j)]
	var variante := posmod(i, 2) + 2 * posmod(j, 2)
	var terres: Array[String] = []
	var bits_terre := 0
	var eau_la_plus_claire := ""
	for b in 4:
		if coins[b] in DonneesCarte.EAUX:
			if eau_la_plus_claire == "" or _rang[coins[b]] > _rang[eau_la_plus_claire]:
				eau_la_plus_claire = coins[b]
		else:
			terres.append(coins[b])
			bits_terre |= 1 << b
	if bits_terre == 0 or bits_terre == 15:
		# Que de l'eau, ou que de la terre : les sols se superposent par ordre de priorité.
		_superposer(cible, pos, coins, coins, i, j, variante)
		return
	# Une côte : on peint la terre partout, puis l'eau par-dessus à travers le masque du
	# rivage, et enfin le décor du rivage (plage, écume, hauts-fonds).
	_superposer(cible, pos, coins, terres, i, j, variante)
	var morceau := bits_terre * 4 + variante
	cible.blend_rect_mask(_piece(eau_la_plus_claire, i, j), _masques_eau[morceau], RECT, pos)
	cible.blend_rect(_cotes[morceau], RECT, pos)


## Peint les sols de la liste `presents` : le plus faible partout, puis chacun des plus
## forts à travers un masque qui couvre les coins où il est (lui, ou plus fort que lui).
func _superposer(cible: Image, pos: Vector2i, coins: Array[String], presents: Array[String],
		i: int, j: int, variante: int) -> void:
	var sols: Array[String] = []
	for s in presents:
		if not s in sols:
			sols.append(s)
	sols.sort_custom(func(a: String, b: String) -> bool: return _rang[a] < _rang[b])
	cible.blit_rect(_piece(sols[0], i, j), RECT, pos)
	for k in range(1, sols.size()):
		var rang: int = _rang[sols[k]]
		var bits := 0
		for b in 4:
			if coins[b] in presents and _rang[coins[b]] >= rang:
				bits |= 1 << b
		# blend_rect_mask : copie la source seulement là où le masque est opaque.
		cible.blend_rect_mask(_piece(sols[k], i, j), _masques_sol[bits * 4 + variante], RECT, pos)


## Labours et routes d'une case.
func _amenagements(cible: Image, pos: Vector2i, carte: DonneesCarte, x: int, y: int) -> void:
	if carte.est_eau(x, y):
		return
	if carte.fleuve_en(x, y) > 0:
		_riviere(cible, pos, carte, x, y)
	if carte.laboure_en(x, y) and _sol(carte, x, y) == carte.terrain_en(x, y):
		cible.blend_rect(_labours[h32([x, y, 11]) % 2], RECT, pos)
	if carte.route_en(x, y) and carte.relief_en(x, y) == 0:
		_routes_de_la_case(cible, pos, carte, x, y)


## Les couleurs d'un fleuve : la berge (terre mouillée), l'eau, et un reflet clair.
const BERGE := Color(0.33, 0.29, 0.17)
const EAU_FLEUVE := Color(0.20, 0.42, 0.74)
const REFLET_FLEUVE := Color(0.50, 0.72, 0.95)


## Un fleuve sur une case : un bras d'eau vers chaque voisin « en croix » qui est lui
## aussi un fleuve, ou la mer (l'embouchure). On peint des rectangles : la berge un peu
## plus large d'abord, l'eau ensuite, puis un mince reflet au milieu. Un grand fleuve
## est plus large qu'une rivière. (Le cours serpente grâce aux coudes de son tracé.)
func _riviere(cible: Image, pos: Vector2i, carte: DonneesCarte, x: int, y: int) -> void:
	var largeur := 10 if carte.fleuve_en(x, y) == 2 else 6
	# Le cœur du fleuve, un peu décalé du milieu (toujours le même pour une case donnée) :
	# les bras y font un coude, et le cours serpente au lieu d'être tiré à la règle.
	var h := h32([x, y, 31])
	var centre := Vector2i(DEMI + h % 7 - 3, DEMI + (h / 7) % 7 - 3)
	var bras: Array[Vector2i] = []
	var masque := carte.fleuve_bras(x, y)
	for i in DonneesCarte.CROIX.size():
		var d: Vector2i = DonneesCarte.CROIX[i]
		var v: Vector2i = Vector2i(x, y) + d
		if masque != 0:
			# Le vrai cours : seulement les bras notés au tracé.
			if masque & (1 << i):
				bras.append(d)
		elif carte.dans_la_carte(v.x, v.y) and (carte.fleuve_en(v.x, v.y) > 0 or carte.est_eau(v.x, v.y)):
			bras.append(d)        # vieille sauvegarde : on relie tous les voisins
	var case_rect := Rect2i(pos, Vector2i(TAILLE, TAILLE))
	for couche in 3:
		var e: int = [largeur + 4, largeur, 2][couche]          # épaisseur du trait
		var couleur: Color = [BERGE, EAU_FLEUVE, REFLET_FLEUVE][couche]
		var m := e / 2
		var morceaux: Array[Rect2i] = [Rect2i(centre.x - m, centre.y - m, e, e)]    # le cœur
		for d in bras:
			# Chaque bras fait un coude : du centre (décalé) jusqu'à l'axe du milieu de la
			# case, puis tout droit jusqu'au bord, où le bras du voisin reprend.
			if d.x != 0:
				morceaux.append(Rect2i(centre.x - m, mini(centre.y, DEMI) - m, e, absi(centre.y - DEMI) + e))
				if d.x > 0:
					morceaux.append(Rect2i(centre.x - m, DEMI - m, TAILLE - (centre.x - m), e))
				else:
					morceaux.append(Rect2i(0, DEMI - m, centre.x - m + e, e))
			else:
				morceaux.append(Rect2i(mini(centre.x, DEMI) - m, centre.y - m, absi(centre.x - DEMI) + e, e))
				if d.y > 0:
					morceaux.append(Rect2i(DEMI - m, centre.y - m, e, TAILLE - (centre.y - m)))
				else:
					morceaux.append(Rect2i(DEMI - m, 0, e, centre.y - m + e))
		for r in morceaux:
			var ici := Rect2i(r.position + pos, r.size).intersection(case_rect)
			if ici.has_area():
				cible.fill_rect(ici, couleur)


## Un tronçon de route vers chaque voisin qui a lui aussi une route, puis le carrefour.
## Une DIAGONALE n'est pas dessinée quand les deux côtés qui l'encadrent (nord et est pour
## le nord-est…) ont déjà une route : on passe par l'angle. Sinon, autour des colonies, un
## réseau dense se couvrait de croix et devenait un grillage. (Le dessin seul change : la
## route compte toujours pour le déplacement en diagonale.)
const COTES_DES_DIAGONALES := [[0, 1], [1, 2], [2, 3], [3, 0]]

func _routes_de_la_case(cible: Image, pos: Vector2i, carte: DonneesCarte, x: int, y: int) -> void:
	var voisins: Array[bool] = []
	for k in 8:
		var d: Vector2i = DECALAGES[k]
		voisins.append(carte.dans_la_carte(x + d.x, y + d.y) and carte.route_en(x + d.x, y + d.y))
	for k in 8:
		if not voisins[k]:
			continue
		if k >= 4 and voisins[COTES_DES_DIAGONALES[k - 4][0]] and voisins[COTES_DES_DIAGONALES[k - 4][1]]:
			continue
		cible.blend_rect(_routes[k], RECT, pos)
	cible.blend_rect(_routes[8], RECT, pos)


## Les décors de la zone (et des cases autour, qui peuvent déborder dedans), triés par la
## hauteur de leur pied : ce qui est plus bas sur l'écran est plus près de nous.
func _poser_decors(cible: Image, origine: Vector2i, carte: DonneesCarte, zone: Rect2i) -> void:
	var autour := zone.grow(MARGE).intersection(Rect2i(0, 0, carte.largeur, carte.hauteur))
	# Chaque décor est rangé dans UN SEUL entier : pied y, pied x, numéro du dessin.
	# Trier ces entiers les trie donc par y, puis par x (tri natif, très rapide).
	var liste := PackedInt64Array()
	for y in range(autour.position.y, autour.end.y):
		for x in range(autour.position.x, autour.end.x):
			_decors_de_la_case(liste, carte, x, y)
	liste.sort()
	var rect := Rect2i(0, 0, TAILLE_DECOR, TAILLE_DECOR)
	for code in liste:
		var py := (code >> 36) - 1024
		var px := ((code >> 12) & 0xffffff) - 1024
		var dessin: Image = _decors[code & 0xfff]
		cible.blend_rect(dessin, rect, Vector2i(px, py) - ANCRE - origine)


## Ajoute à la liste les décors d'une case : quelques arbres, des collines ou un massif.
func _decors_de_la_case(liste: PackedInt64Array, carte: DonneesCarte, x: int, y: int) -> void:
	var sol := _sol(carte, x, y)
	var coin := Vector2i(x, y) * TAILLE
	var terrain := carte.terrain_en(x, y)
	if sol.begins_with("foret_"):
		var genre := sol.trim_prefix("foret_")
		var ligne: int = LIGNE_ARBRE[genre]
		var clairsemee := genre in ["palmiers", "broussailles"]
		# Une route traverse la forêt : on laisse libre la croix centrale (la route y passe).
		var route := carte.route_en(x, y) or carte.fleuve_en(x, y) > 0
		# Une grille de 3 × 3 emplacements, chacun un peu décalé au hasard ; quelques-uns
		# restent vides pour que la forêt ne soit pas trop régulière.
		for a in 3:
			for b in 3:
				var h := h32([x, y, 100 + a * 7 + b])
				if route and (a == 1 or b == 1):
					continue
				if h % 100 < (35 if clairsemee else 22):
					continue
				var jeu_x := 7 if clairsemee else 5
				var px := coin.x + (b * 2 + 1) * TAILLE / 6 + (h >> 8) % jeu_x - jeu_x / 2
				var py := coin.y + (a * 2 + 1) * TAILLE / 6 + 5 + (h >> 12) % 5 - 2
				_ajouter(liste, px, py, ligne * 8 + (h >> 16) % 8)
	elif sol == "collines":
		var ligne := LIGNE_COLLINES_ARIDES if terrain in ["desert", "savane"] else LIGNE_COLLINES
		var places := [Vector2i(9, 14), Vector2i(24, 18), Vector2i(14, 29)]
		for k in places.size():
			var h := h32([x, y, 200 + k])
			var p: Vector2i = places[k]
			_ajouter(liste, coin.x + p.x + (h >> 8) % 5 - 2, coin.y + p.y + (h >> 4) % 3, ligne * 8 + h % 8)
	elif sol == "montagnes":
		var ligne := LIGNE_MONTAGNES_DESERT if terrain == "desert" else LIGNE_MONTAGNES
		var h := h32([x, y, 300])
		_ajouter(liste, coin.x + 16 + h % 5 - 2, coin.y + 29, ligne * 8 + (h >> 4) % 4)
		if h % 10 < 4:      # parfois un petit sommet à côté
			_ajouter(liste, coin.x + (6 if h & 1024 else 26), coin.y + 31, ligne * 8 + 4 + (h >> 6) % 4)


func _ajouter(liste: PackedInt64Array, px: int, py: int, dessin: int) -> void:
	liste.append(((py + 1024) << 36) | ((px + 1024) << 12) | dessin)
