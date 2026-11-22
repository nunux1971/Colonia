## Le DESSIN de la carte : assemble les tuiles pixel art en une seule grande image.
##
## Principe (le même que les jeux de l'époque) :
##   1. chaque case reçoit la texture de son « sol » (prairie, forêt, collines…) ;
##   2. aux frontières, le sol voisin « déborde » sur la case avec un bord tramé
##      (des pixels en damier) : ce sont les FRANGES, elles évitent l'effet de quadrillage ;
##   3. le long des côtes, on ajoute plage, écume et hauts-fonds ;
##   4. les aménagements des pionniers (labours, routes) ;
##   5. enfin on pose les sommets des montagnes par-dessus.
##
## Tout est fait UNE FOIS au chargement, dans une Image (des pixels en mémoire),
## puis transformé en texture affichée par un simple Sprite2D. À l'écran ensuite,
## la carte ne coûte presque rien à afficher.
##
## Les images sources sont dans assets/tuiles/ et sont produites par
## outils/generer_tuiles.py (tu peux les retoucher dans un logiciel de dessin).
class_name RenduCarte
extends RefCounted

## Taille d'une case en pixels.
const TAILLE := 32
const RECT := Rect2i(0, 0, TAILLE, TAILLE)
const DOSSIER := "res://assets/tuiles/"

## Les 8 directions autour d'une case, dans l'ordre des colonnes des planches
## masques_franges.png, cotes_eau.png et cotes_terre.png.
## Les 4 premières sont les côtés (N, E, S, O), les 4 suivantes les coins.
const DECALAGES := [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),    # N  E  S  O
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1),  # NE SE SO NO
]

## Ligne de chaque terrain dans terrains.png (4 variantes par ligne).
## La ligne 2 (hauts-fonds) n'est pas utilisée pour l'instant.
const LIGNE_TERRAIN := {
	"ocean": 0, "haute_mer": 1, "plaine": 3, "herbage": 4, "prairie": 5, "savane": 6,
	"desert": 7, "toundra": 8, "marais": 9, "marecage": 10, "arctique": 11,
}

## Quelle sorte de forêt pousse sur chaque terrain, et sa ligne dans forets.png.
const ARBRES := {
	"plaine": "feuillus", "prairie": "feuillus", "herbage": "coniferes", "toundra": "coniferes",
	"savane": "palmiers", "desert": "broussailles", "marais": "feuillus_sombres", "marecage": "jungle",
}
const LIGNE_FORET := {
	"feuillus": 0, "feuillus_sombres": 1, "jungle": 2, "coniferes": 3, "palmiers": 4, "broussailles": 5,
}

## Ordre de priorité des sols : un sol ne déborde que sur un sol de priorité plus basse.
## (Sinon les deux déborderaient l'un sur l'autre et la frontière serait brouillonne.)
const ORDRE_PRIORITE := [
	"haute_mer", "ocean",
	"marecage", "marais", "herbage", "prairie", "plaine", "savane", "desert", "toundra", "arctique",
	"foret_broussailles", "foret_palmiers", "foret_feuillus", "foret_feuillus_sombres",
	"foret_jungle", "foret_coniferes", "collines", "montagnes",
]

# Les tuiles découpées dans les planches (tableaux d'Image de 32 × 32).
var _terrains: Array[Image] = []
var _forets: Array[Image] = []
var _reliefs: Array[Image] = []      # ligne 0 : collines, ligne 1 : sol des montagnes
var _sommets: Array[Image] = []      # ligne 0 : sommets enneigés, ligne 1 : sommets nus (désert)
var _masques: Array[Image] = []      # 3 variantes × 8 directions
var _cotes_eau: Array[Image] = []    # posées sur une case d'eau qui touche la terre
var _cotes_terre: Array[Image] = []  # posées sur une case de terre qui touche l'eau
var _labours: Array[Image] = []      # sillons (2 variantes)
var _routes: Array[Image] = []       # 8 tronçons (même ordre que DECALAGES) + le carrefour central
var _priorite := {}                  # nom du sol → rang dans ORDRE_PRIORITE


## _init() est appelé à la création de l'objet : RenduCarte.new()
func _init() -> void:
	_terrains = _decouper("terrains.png", 4)
	_forets = _decouper("forets.png", 4)
	_reliefs = _decouper("reliefs_sols.png", 4)
	_sommets = _decouper("montagnes.png", 4)
	_masques = _decouper("masques_franges.png", 8)
	_cotes_eau = _decouper("cotes_eau.png", 8)
	_cotes_terre = _decouper("cotes_terre.png", 8)
	_labours = _decouper("labours.png", 2)
	_routes = _decouper("routes.png", 9)
	for i in ORDRE_PRIORITE.size():
		_priorite[ORDRE_PRIORITE[i]] = i


## Découpe une planche (image contenant plusieurs tuiles côte à côte) en tuiles séparées,
## lues de gauche à droite puis de haut en bas.
func _decouper(nom_fichier: String, colonnes: int) -> Array[Image]:
	var texture := load(DOSSIER + nom_fichier) as Texture2D
	var planche := texture.get_image()
	# Godot peut stocker les images compressées : on les remet en pixels RGBA « bruts ».
	if planche.is_compressed():
		planche.decompress()
	planche.convert(Image.FORMAT_RGBA8)
	var tuiles: Array[Image] = []
	var lignes := planche.get_height() / TAILLE
	for ligne in lignes:
		for colonne in colonnes:
			tuiles.append(planche.get_region(Rect2i(colonne * TAILLE, ligne * TAILLE, TAILLE, TAILLE)))
	return tuiles


## Petit « hachage » : transforme des coordonnées en un grand nombre qui a l'air aléatoire,
## mais qui est TOUJOURS le même pour les mêmes coordonnées. On s'en sert pour choisir
## une variante de tuile : la carte est variée, mais identique à chaque chargement.
## (Algorithme FNV-1a, le même que dans la version Python.)
static func h32(valeurs: Array) -> int:
	var h := 2166136261
	for v in valeurs:
		h = ((h ^ (int(v) & 0xffffffff)) * 16777619) & 0xffffffff
	return h


## Le « sol » visible d'une case : un terrain, une forêt, des collines ou des montagnes.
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


func _est_eau(sol: String) -> bool:
	return sol in DonneesCarte.EAUX


## L'image (32 × 32) d'un sol, avec une des 4 variantes choisie selon la position.
func _texture(sol: String, x: int, y: int) -> Image:
	var variante := h32([x, y]) % 4
	if sol.begins_with("foret_"):
		return _forets[LIGNE_FORET[sol.trim_prefix("foret_")] * 4 + variante]
	if sol == "collines":
		return _reliefs[variante]
	if sol == "montagnes":
		return _reliefs[4 + variante]
	return _terrains[LIGNE_TERRAIN[sol] * 4 + variante]


## Dessine toute la carte et renvoie l'image (largeur × 32 par hauteur × 32 pixels).
func dessiner(carte: DonneesCarte) -> Image:
	var image := Image.create_empty(carte.largeur * TAILLE, carte.hauteur * TAILLE, false, Image.FORMAT_RGBA8)
	redessiner_zone(image, carte, Rect2i(0, 0, carte.largeur, carte.hauteur))
	return image


## Redessine un rectangle de cases (après un défrichage, une route…).
## Une case dépend de ses voisines (franges, côtes) : on élargit donc la zone d'une case.
func redessiner_zone(image: Image, carte: DonneesCarte, zone: Rect2i) -> void:
	zone = zone.grow(1).intersection(Rect2i(0, 0, carte.largeur, carte.hauteur))
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			_dessiner_case(image, carte, x, y)
	# Les sommets des montagnes en dernier : ils débordent un peu sur les cases voisines.
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			if carte.relief_en(x, y) == 2 and not carte.est_eau(x, y):
				var v := h32([x, y, 3]) % 4
				var sommet: Image = _sommets[4 + v] if carte.terrain_en(x, y) == "desert" else _sommets[v]
				image.blend_rect(sommet, RECT, Vector2i(x, y) * TAILLE)


## Dessine le sol d'une case, avec ses franges et ses côtes.
func _dessiner_case(image: Image, carte: DonneesCarte, x: int, y: int) -> void:
	var sol := _sol(carte, x, y)
	var eau := _est_eau(sol)
	var pos := Vector2i(x, y) * TAILLE

	# 1. Le sol de la case.
	image.blit_rect(_texture(sol, x, y), RECT, pos)

	# 2. Les franges : les voisins plus « forts » débordent sur nous, en tramé.
	var variante_masque := h32([x, y, 5]) % 3
	for i in 8:
		var d: Vector2i = DECALAGES[i]
		var voisin := _sol(carte, x + d.x, y + d.y)
		# Pas de frange entre deux sols identiques, ni entre la terre et l'eau
		# (les côtes ont leur propre dessin), ni d'un sol plus faible vers un plus fort.
		if voisin == sol or _est_eau(voisin) != eau or _priorite[voisin] < _priorite[sol]:
			continue
		# Coin : inutile si un des deux côtés voisins a déjà débordé (même sol).
		if i >= 4 and (_sol(carte, x + d.x, y) == voisin or _sol(carte, x, y + d.y) == voisin):
			continue
		# blend_rect_mask : copie l'image source seulement là où le masque n'est pas transparent.
		image.blend_rect_mask(_texture(voisin, x + d.x, y + d.y),
				_masques[variante_masque * 8 + i], RECT, pos)

	# 3. Les côtes, des deux côtés du rivage.
	var variante_cote := h32([x, y, 9]) % 3
	for i in 8:
		var d: Vector2i = DECALAGES[i]
		if carte.est_eau(x + d.x, y + d.y) == eau:
			continue   # même nature que nous : pas de rivage de ce côté
		if i >= 4 and (carte.est_eau(x + d.x, y) != eau or carte.est_eau(x, y + d.y) != eau):
			continue   # coin déjà couvert par un côté
		var cote: Image = _cotes_eau[variante_cote * 8 + i] if eau else _cotes_terre[variante_cote * 8 + i]
		# blend_rect : copie en respectant la transparence de l'image source.
		image.blend_rect(cote, RECT, pos)

	# 4. Les aménagements des pionniers : labours, puis routes.
	if eau:
		return
	if carte.laboure_en(x, y) and sol == carte.terrain_en(x, y):   # pas sur forêt, colline, montagne
		image.blend_rect(_labours[h32([x, y, 11]) % 2], RECT, pos)
	if carte.route_en(x, y):
		# Un tronçon vers chaque voisin qui a lui aussi une route, puis le carrefour.
		for i in 8:
			var d: Vector2i = DECALAGES[i]
			if carte.route_en(x + d.x, y + d.y):
				image.blend_rect(_routes[i], RECT, pos)
		image.blend_rect(_routes[8], RECT, pos)
