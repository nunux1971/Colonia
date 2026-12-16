## Le GÉNÉRATEUR DE CARTE : fabrique les Amériques en cases, différentes à chaque partie.
##
## Porté de la version Python (generate_americas). Les étapes :
##   1. on « peint » les contours des continents (GeographieAmeriques) sur une grille fine,
##      6 × 6 points par case, et on compte quelle part de chaque case est couverte de terre ;
##   2. on ajoute un BRUIT (des valeurs au hasard, adoucies) pour déformer un peu les côtes :
##      une case à moitié couverte peut devenir terre ou mer selon la partie ;
##   3. le climat : la température dépend de la latitude, l'humidité d'un autre bruit et des
##      grandes régions (déserts du Mexique, Amazonie…) → le terrain de chaque case ;
##   4. le relief le long des grandes chaînes (Rocheuses, Andes, Appalaches…), les forêts ;
##   5. la haute mer (à 3 cases ou plus d'une terre), le point d'arrivée du joueur,
##      les régions des rivaux et des tribus.
##
## La même GRAINE donne toujours la même carte : pratique pour rejouer ou signaler un bug.
##
## Trois sortes de cartes (« mode »), comme les deux choix de l'original et un de plus :
##   "reelle"   : la vraie carte des Amériques, sans hasard sur les côtes ni le climat ;
##   "variee"   : les Amériques, mais côtes et climat changent un peu à chaque partie ;
##   "inconnue" : un Nouveau Monde inventé, un continent tiré au hasard (_fabriquer_inconnue).
class_name GenerateurCarte
extends RefCounted

## Finesse du tracé des côtes : 6 × 6 points par case.
const FINESSE := 6
const VOISINES := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0),
		Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]

var largeur: int
var hauteur: int
var hasard := RandomNumberGenerator.new()
## La nation du joueur : il arrive au large de sa région historique.
var nation := "france"
var mode := "variee"
## Le lieu d'arrivée choisi par le joueur (Vector2 longitude, latitude), ou null.
var arrivee: Variant = null


## Point d'entrée : GenerateurCarte.generer(1234) renvoie une carte toute neuve.
## « lieu_arrivee » : où le joueur aborde (longitude, latitude), ou null pour la région
## historique de sa nation.
static func generer(graine: int, largeur_carte := 80, hauteur_carte := 60, nation_joueur := "france",
		mode_carte := "variee", lieu_arrivee: Variant = null) -> DonneesCarte:
	var g := GenerateurCarte.new()
	g.largeur = largeur_carte
	g.hauteur = hauteur_carte
	# Les Amériques couvrent 110° de longitude et 130° de latitude : une carte plus haute
	# que large les déforme moins (sinon le continent paraît écrasé et les isthmes,
	# la Floride ou le Yucatán, trop fins, disparaissent).
	if mode_carte != "inconnue":
		g.hauteur = roundi(largeur_carte * 1.18)
	# La vraie carte est toujours la même : une graine fixe (1492, bien sûr).
	g.hasard.seed = 1492 if mode_carte == "reelle" else graine
	g.nation = nation_joueur
	g.mode = mode_carte
	g.arrivee = lieu_arrivee
	var carte := g._fabriquer_inconnue() if mode_carte == "inconnue" else g._fabriquer()
	carte.tracer_fleuves(graine)
	carte.placer_ressources(graine)
	return carte


# ================================================================== coordonnées

## Longitude/latitude → position sur la carte, en cases (avec des décimales).
func vers_carte(p: Vector2) -> Vector2:
	return Vector2((p.x - GeographieAmeriques.LON_OUEST) / (GeographieAmeriques.LON_EST - GeographieAmeriques.LON_OUEST) * largeur,
			(GeographieAmeriques.LAT_NORD - p.y) / (GeographieAmeriques.LAT_NORD - GeographieAmeriques.LAT_SUD) * hauteur)


## Case → longitude/latitude de son centre.
func vers_geo(x: int, y: int) -> Vector2:
	return Vector2(GeographieAmeriques.LON_OUEST + (x + 0.5) / largeur * (GeographieAmeriques.LON_EST - GeographieAmeriques.LON_OUEST),
			GeographieAmeriques.LAT_NORD - (y + 0.5) / hauteur * (GeographieAmeriques.LAT_NORD - GeographieAmeriques.LAT_SUD))


# ================================================================== la fabrique

func _fabriquer() -> DonneesCarte:
	var n := largeur * hauteur
	# --- 1. les contours, sur une grille fine
	var fin := PackedByteArray()
	fin.resize(n * FINESSE * FINESSE)
	fin.fill(0)
	for nom in GeographieAmeriques.CONTINENTS:
		_peindre(fin, GeographieAmeriques.CONTINENTS[nom], 1)
	for nom in GeographieAmeriques.MERS:
		_peindre(fin, GeographieAmeriques.MERS[nom], 0)
	var fin_iles := PackedByteArray()
	fin_iles.resize(fin.size())
	fin_iles.fill(0)
	for nom in GeographieAmeriques.ILES:
		_peindre(fin_iles, GeographieAmeriques.ILES[nom], 1)
	var couverture := _couverture(fin)
	var couverture_iles := _couverture(fin_iles)
	var fin_lacs := PackedByteArray()
	fin_lacs.resize(fin.size())
	fin_lacs.fill(0)
	for nom in GeographieAmeriques.LACS:
		_peindre(fin_lacs, GeographieAmeriques.LACS[nom], 1)
	var couverture_lacs := _couverture(fin_lacs)
	# Seuil de terre : sur la vraie carte, un peu plus bas (0,38), pour garder les terres
	# étroites (isthme de Panamá, Floride) qu'une case de plus de 100 km couvre mal.
	var seuil := 0.38 if mode == "reelle" else 0.5

	# --- les bruits (chacun avec ses propres « octaves » : [taille en cases, poids])
	var b_cote := Bruit.new(hasard, largeur, hauteur, [[5, 0.6], [2, 0.4]])
	var b_humidite := Bruit.new(hasard, largeur, hauteur, [[8, 0.45], [4, 0.35], [2, 0.2]])
	var b_temperature := Bruit.new(hasard, largeur, hauteur, [[11, 0.7], [5, 0.3]])
	var b_foret := Bruit.new(hasard, largeur, hauteur, [[7, 0.6], [3, 0.4]])
	var b_relief := Bruit.new(hasard, largeur, hauteur, [[6, 0.6], [3, 0.4]])

	# --- 2. terre ou mer ?
	var terre := PackedByteArray()
	terre.resize(n)
	for y in hauteur:
		for x in largeur:
			var i := y * largeur + x
			# (Sur la vraie carte, pas de bruit : la côte suit exactement les contours.)
			var v := couverture[i] + (0.0 if mode == "reelle" else (b_cote.valeur(x, y) - 0.5) * 0.45)
			# Les rangées du haut et du bas sont la banquise.
			terre[i] = 1 if v > seuil or couverture_iles[i] > 0.235 or y == 0 or y == hauteur - 1 else 0
	_combler_mers_fermees(terre)
	# Les Grands Lacs (et le golfe de Californie), après le comblement des mers fermées
	# (sinon ils seraient comblés). Seuil bas (un quart de case) : les lacs Érié et Ontario,
	# longs et étroits, couvrent rarement plus d'un tiers d'une case.
	for i in terre.size():
		if couverture_lacs[i] > 0.25:
			terre[i] = 0

	# --- 3 et 4. climat, terrain, relief, forêts
	var cretes := []
	for c in GeographieAmeriques.CRETES:
		var ligne := PackedVector2Array()
		for p in c[0]:
			ligne.append(vers_carte(p))
		cretes.append([ligne, c[1]])

	var carte := DonneesCarte.creer(largeur, hauteur)
	carte.terrain.fill("ocean")
	for y in hauteur:
		for x in largeur:
			var i := y * largeur + x
			if terre[i] == 0:
				continue
			if y == 0 or y == hauteur - 1:
				carte.terrain[i] = "arctique"
				continue
			var geo := vers_geo(x, y)
			# Plus on s'éloigne de l'équateur, plus il fait froid (0 = pôle, 1 = équateur).
			var ecart_temperature := 0.0 if mode == "reelle" else (b_temperature.valeur(x, y) - 0.5) * 0.18
			var temperature := 1.0 - absf(geo.y) / 72.0 + ecart_temperature
			var humidite := clampf((b_humidite.valeur(x, y) - 0.5) * 1.9 + 0.5, 0.0, 1.0)
			var desert := false
			for c in GeographieAmeriques.CLIMATS:
				if geo.x >= c[0] and geo.x <= c[1] and geo.y >= c[2] and geo.y <= c[3]:
					humidite = clampf(humidite + c[4], 0.0, 1.0)
					desert = desert or c[5]
			var t := _terrain(temperature, humidite, desert)
			carte.terrain[i] = t

			# Le relief : près d'une crête, collines ou montagnes (le bruit rend les bords irréguliers).
			var centre := Vector2(x + 0.5, y + 0.5)
			var e := b_relief.valeur(x, y)
			var r := 0
			if t != "arctique":
				for c in cretes:
					var d := _distance_ligne(centre, c[0])
					if c[1] == 2 and d < 0.55 + e * 0.8:
						r = 2
					elif d < (0.8 if c[1] == 1 else 1.5) + e * 0.7:
						r = maxi(r, 1)
				# Quelques collines isolées, ailleurs.
				if r == 0 and b_relief.valeur(fmod(x * 1.3, largeur), y) > 0.84 \
						and not t in ["marais", "marecage"]:
					r = 1
			carte.relief[i] = r

			var f := b_foret.valeur(x, y) + (0.15 if humidite > 0.6 else 0.0) - (0.2 if desert else 0.0)
			if geo.x >= -76 and geo.x <= -48 and geo.y >= -14 and geo.y <= 5:
				f += 0.25        # la forêt amazonienne
			if r < 2 and t != "arctique" and t != "desert":
				carte.foret[i] = 1 if f > 0.46 else 0
			elif t == "desert":
				carte.foret[i] = 1 if f > 0.75 else 0

	# --- 5. haute mer, arrivée, rivaux, tribus
	_haute_mer(carte, terre)
	var cible: Vector2 = arrivee if arrivee is Vector2 else GeographieAmeriques.CIBLES_NATIONS[nation]
	carte.depart = _point_d_arrivee(terre, cible)
	for rivale in GeographieAmeriques.CIBLES_NATIONS:
		if rivale != nation:
			var p := vers_carte(GeographieAmeriques.CIBLES_NATIONS[rivale])
			carte.cibles_rivaux[rivale] = Vector2i(roundi(p.x), roundi(p.y))
	for tribu in GeographieAmeriques.REGIONS_TRIBUS:
		carte.regions_tribus[tribu] = vers_carte(GeographieAmeriques.REGIONS_TRIBUS[tribu])
	return carte


# ================================================================== le Nouveau Monde inconnu

## Un continent inventé (porté de generate_world, version Python) : une longue bande de
## terre du nord au sud, qui ondule ; ses bords sont découpés par le bruit ; quelques îles
## au large ; une chaîne de montagnes le long de la côte ouest. On y place ensuite les
## nations et les tribus à des latitudes « vraisemblables ».
func _fabriquer_inconnue() -> DonneesCarte:
	var b_terre := Bruit.new(hasard, largeur, hauteur, [[13, 0.55], [6, 0.3], [3, 0.15]])
	var b_temperature := Bruit.new(hasard, largeur, hauteur, [[11, 0.7], [5, 0.3]])
	var b_humidite := Bruit.new(hasard, largeur, hauteur, [[8, 0.45], [4, 0.35], [2, 0.2]])
	var b_foret := Bruit.new(hasard, largeur, hauteur, [[7, 0.6], [3, 0.4]])
	var b_relief := Bruit.new(hasard, largeur, hauteur, [[8, 0.55], [4, 0.3], [2, 0.15]])
	var phase1 := hasard.randf_range(0.0, TAU)
	var phase2 := hasard.randf_range(0.0, TAU)
	var n := largeur * hauteur
	var terre := PackedByteArray()
	terre.resize(n)
	for y in hauteur:
		for x in largeur:
			var i := y * largeur + x
			if y == 0 or y == hauteur - 1:
				terre[i] = 1
				continue
			var d := absf(x - _centre(y, phase1)) / _demi_largeur(y, phase2)
			var v := (1.0 - d) * 0.8 + b_terre.valeur(x, y) * 0.65
			if x < largeur * 0.05 or x > largeur * 0.81:
				v -= 0.6               # de l'océan à l'ouest et surtout à l'est (vers l'Europe)
			if v > 0.70:
				terre[i] = 1
			elif x > largeur * 0.06 and x < largeur * 0.8 and d > 1.05 \
					and b_terre.valeur(fmod(x + 41.0, largeur), fmod(y + 17.0, hauteur)) > 0.72:
				terre[i] = 1           # une île au large
	_combler_mers_fermees(terre)

	var carte := DonneesCarte.creer(largeur, hauteur)
	carte.terrain.fill("ocean")
	for y in hauteur:
		var latitude := absf(y - (hauteur - 1) / 2.0) / ((hauteur - 1) / 2.0)   # 0 à l'équateur, 1 aux pôles
		for x in largeur:
			var i := y * largeur + x
			if terre[i] == 0:
				continue
			if y == 0 or y == hauteur - 1:
				carte.terrain[i] = "arctique"
				continue
			var temperature := 1.0 - latitude + (b_temperature.valeur(x, y) - 0.5) * 0.35
			var h := clampf((b_humidite.valeur(x, y) - 0.5) * 1.9 + 0.5, 0.0, 1.0)
			var t := _terrain(temperature, h, false)
			carte.terrain[i] = t
			# La chaîne de montagnes longe la côte ouest.
			var crete := maxf(0.0, 1.0 - absf(x - (_centre(y, phase1) - _demi_largeur(y, phase2) * 0.55)) / 4.0) * 0.18
			var e := b_relief.valeur(x, y) + crete
			var r := 0
			if t != "arctique":
				if e > 0.76:
					r = 2
				elif e > 0.675:
					r = 1
			carte.relief[i] = r
			var f := b_foret.valeur(x, y)
			if r < 2 and t != "arctique":
				carte.foret[i] = 1 if f > (0.62 if t == "desert" else 0.44) else 0

	_haute_mer(carte, terre)
	# Les nations s'installent à des latitudes différentes (comme dans la réalité : les
	# Français au nord, les Espagnols au sud…), sur la côte est du continent.
	var latitudes := {"france": 0.22, "angleterre": 0.35, "hollande": 0.48, "espagne": 0.62}
	for cle in latitudes:
		var y := int(hauteur * latitudes[cle])
		var cote := _cote_est(terre, y)
		if cle == nation:
			carte.depart = _point_d_arrivee_case(terre, cote)
		else:
			carte.cibles_rivaux[cle] = cote
	# Les tribus : chacune sa région, du nord au sud, à l'est (+1), au centre (0) ou à l'ouest (-1).
	var regions := {"iroquois": [0.22, 0.6], "cherokee": [0.38, 0.6], "sioux": [0.25, 0.0],
			"apache": [0.42, -0.6], "azteque": [0.55, 0.0], "arawak": [0.66, 0.6],
			"inca": [0.75, -0.5], "tupi": [0.84, 0.4]}
	for tribu in regions:
		var y: float = hauteur * regions[tribu][0]
		carte.regions_tribus[tribu] = Vector2(_centre(int(y), phase1) + regions[tribu][1] * _demi_largeur(int(y), phase2), y)
	return carte


## Le milieu du continent à la ligne y (il ondule du nord au sud).
func _centre(y: int, phase: float) -> float:
	return largeur * 0.4 + largeur * 0.0875 * sin(float(y) / hauteur * TAU + phase)


## Sa demi-largeur à la ligne y.
func _demi_largeur(y: int, phase: float) -> float:
	return largeur * 0.2625 + largeur * 0.075 * sin(float(y) / hauteur * PI * 3.0 + phase)


## La case de terre la plus à l'est sur la ligne y (ou près d'elle).
func _cote_est(terre: PackedByteArray, y: int) -> Vector2i:
	for decalage in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
		var ligne: int = clampi(y + decalage, 2, hauteur - 3)
		for x in range(largeur - 1, -1, -1):
			if terre[ligne * largeur + x] == 1:
				return Vector2i(x, ligne)
	return Vector2i(largeur / 2, y)


## Comme _point_d_arrivee, mais à partir d'une case de côte déjà connue.
func _point_d_arrivee_case(terre: PackedByteArray, cote: Vector2i) -> Vector2i:
	return _point_d_arrivee(terre, Vector2.ZERO, cote)


## Le terrain selon la température et l'humidité (repris tel quel de la version Python).
func _terrain(temperature: float, h: float, desert: bool) -> String:
	if temperature < 0.07:
		return "arctique"
	if temperature < 0.21:
		return "toundra"
	if desert:
		return "desert" if h < 0.55 else "plaine"
	if temperature < 0.5:          # régions tempérées froides
		if h < 0.38: return "plaine"
		if h < 0.55: return "prairie"
		if h < 0.75: return "herbage"
		return "marais"
	if temperature < 0.76:         # tempérées chaudes
		if h < 0.18: return "desert"
		if h < 0.36: return "plaine"
		if h < 0.52: return "herbage"
		if h < 0.74: return "prairie"
		return "marais"
	# tropiques
	if h < 0.16: return "desert"
	if h < 0.64: return "savane"
	return "marecage"


# ================================================================== tracé des côtes

## Remplit un polygone (donné en longitude/latitude) sur la grille fine, ligne par ligne :
## pour chaque ligne, on cherche où elle croise les bords du polygone, puis on remplit
## entre les croisements pris deux par deux (entrée… sortie… entrée… sortie).
func _peindre(fin: PackedByteArray, polygone: Array, valeur: int) -> void:
	var points := PackedVector2Array()
	for p in polygone:
		points.append(vers_carte(p) * FINESSE)
	var lf := largeur * FINESSE
	for ly in hauteur * FINESSE:
		var y := ly + 0.5                        # le centre de la ligne
		var croisements: Array[float] = []
		for i in points.size():
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			if (a.y <= y) != (b.y <= y):         # ce bord traverse la ligne
				croisements.append(a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y))
		croisements.sort()
		for k in range(0, croisements.size() - 1, 2):
			var x0 := maxi(0, ceili(croisements[k] - 0.5))
			var x1 := mini(lf - 1, floori(croisements[k + 1] - 0.5))
			for lx in range(x0, x1 + 1):
				fin[ly * lf + lx] = valeur


## Pour chaque case, la part (de 0 à 1) de ses 36 petits points qui sont « peints ».
func _couverture(fin: PackedByteArray) -> PackedFloat32Array:
	var resultat := PackedFloat32Array()
	resultat.resize(largeur * hauteur)
	var lf := largeur * FINESSE
	for y in hauteur:
		for x in largeur:
			var total := 0
			for dy in FINESSE:
				var debut := (y * FINESSE + dy) * lf + x * FINESSE
				for dx in FINESSE:
					total += fin[debut + dx]
			resultat[y * largeur + x] = float(total) / (FINESSE * FINESSE)
	return resultat


## Les lacs « par accident » (eau qui ne touche pas l'océan) deviennent de la terre.
## On part des bords gauche et droit et on suit l'eau de proche en proche : l'eau jamais
## atteinte est enfermée. (La baie d'Hudson est sauvée par son détroit.)
func _combler_mers_fermees(terre: PackedByteArray) -> void:
	var vue := PackedByteArray()
	vue.resize(terre.size())
	vue.fill(0)
	var pile: Array[Vector2i] = []
	for y in range(1, hauteur - 1):
		for x in [0, largeur - 1]:
			if terre[y * largeur + x] == 0:
				vue[y * largeur + x] = 1
				pile.append(Vector2i(x, y))
	while not pile.is_empty():
		var c: Vector2i = pile.pop_back()
		for d in VOISINES:
			var v: Vector2i = c + d
			if v.x < 0 or v.y < 0 or v.x >= largeur or v.y >= hauteur:
				continue
			var i := v.y * largeur + v.x
			if vue[i] == 0 and terre[i] == 0:
				vue[i] = 1
				pile.append(v)
	for i in terre.size():
		if terre[i] == 0 and vue[i] == 0:
			terre[i] = 1


## Distance d'un point à une ligne brisée (la plus courte, segment par segment).
static func _distance_ligne(p: Vector2, ligne: PackedVector2Array) -> float:
	var meilleure := INF
	for i in ligne.size() - 1:
		# Geometry2D : boîte à outils de Godot pour la géométrie.
		var proche := Geometry2D.get_closest_point_to_segment(p, ligne[i], ligne[i + 1])
		meilleure = minf(meilleure, p.distance_to(proche))
	return meilleure


# ================================================================== finitions

## Haute mer : l'eau à 3 cases ou plus de toute terre. On calcule la distance à la terre
## par un « parcours en largeur » : d'abord toutes les terres (distance 0), puis leurs
## voisines (1), puis les voisines des voisines (2)…
func _haute_mer(carte: DonneesCarte, terre: PackedByteArray) -> void:
	var distance := PackedInt32Array()
	distance.resize(terre.size())
	distance.fill(99)
	var file: Array[Vector2i] = []
	for y in hauteur:
		for x in largeur:
			if terre[y * largeur + x] == 1:
				distance[y * largeur + x] = 0
				file.append(Vector2i(x, y))
	var lecture := 0
	while lecture < file.size():
		var c := file[lecture]
		lecture += 1
		var dc := distance[c.y * largeur + c.x]
		for d in VOISINES:
			var v: Vector2i = c + d
			if v.x < 0 or v.y < 0 or v.x >= largeur or v.y >= hauteur:
				continue
			if distance[v.y * largeur + v.x] > dc + 1:
				distance[v.y * largeur + v.x] = dc + 1
				file.append(v)
	for i in terre.size():
		if terre[i] == 0 and distance[i] >= 3:
			carte.terrain[i] = "haute_mer"


## Le joueur arrive par la mer, au large de la côte la plus proche de « cible » (lon, lat) :
## une case d'eau à environ 3 cases de la terre, plutôt à l'est (il vient d'Europe).
func _point_d_arrivee(terre: PackedByteArray, cible: Vector2, cote_connue := Vector2i(-1, -1)) -> Vector2i:
	var cote := cote_connue if cote_connue != Vector2i(-1, -1) else _cote_la_plus_proche(terre, vers_carte(cible))
	var meilleur := Vector2i(mini(largeur - 2, cote.x + 4), cote.y)
	var meilleur_score := INF
	for y in range(maxi(1, cote.y - 9), mini(hauteur - 1, cote.y + 10)):
		for x in range(maxi(0, cote.x - 9), mini(largeur, cote.x + 10)):
			if terre[y * largeur + x] == 1:
				continue
			var proche := _distance_terre(terre, x, y, 4)
			if proche < 2:
				continue
			var score := absi(proche - 3) * 2 + Vector2(x - cote.x, y - cote.y).length() * 0.6 \
					+ (0.5 if x < cote.x else 0.0)
			if score < meilleur_score:
				meilleur_score = score
				meilleur = Vector2i(x, y)
	return meilleur


## La case de terre COTIÈRE (qui touche l'eau) la plus proche d'un point de la carte.
func _cote_la_plus_proche(terre: PackedByteArray, point: Vector2) -> Vector2i:
	var meilleure := Vector2i(largeur / 2, hauteur / 2)
	var meilleure_distance := INF
	for y in range(2, hauteur - 2):
		for x in largeur:
			if terre[y * largeur + x] == 0 or _distance_terre(terre, x, y, 1, true) > 1:
				continue
			var d := point.distance_to(Vector2(x + 0.5, y + 0.5))
			if d < meilleure_distance:
				meilleure_distance = d
				meilleure = Vector2i(x, y)
	return meilleure


## Distance (« de roi ») à la terre la plus proche, cherchée jusqu'à « rayon » ; rayon + 5
## si rien. Avec « chercher_eau », c'est l'eau la plus proche qu'on cherche.
func _distance_terre(terre: PackedByteArray, x: int, y: int, rayon: int, chercher_eau := false) -> int:
	var meilleure := rayon + 5
	for b in range(y - rayon, y + rayon + 1):
		for a in range(x - rayon, x + rayon + 1):
			if (a == x and b == y) or a < 0 or b < 0 or a >= largeur or b >= hauteur:
				continue
			if (terre[b * largeur + a] == 1) != chercher_eau:
				meilleure = mini(meilleure, maxi(absi(a - x), absi(b - y)))
	return meilleure


# ================================================================== le bruit

## Un BRUIT FRACTAL : on tire des nombres au hasard sur une grille grossière (une valeur
## toutes les « taille » cases), et entre deux points on passe en douceur de l'un à
## l'autre. On additionne plusieurs grilles (les « octaves ») : une grosse pour les grandes
## formes, une plus fine pour les détails. Résultat : des valeurs entre 0 et 1 qui varient
## doucement, comme un relief naturel.
class Bruit:
	var octaves := []        # pour chacune : [taille, poids, grille, largeur de la grille]
	var total := 0.0

	func _init(hasard: RandomNumberGenerator, largeur: int, hauteur: int, reglages: Array) -> void:
		for r in reglages:
			var taille: int = r[0]
			var lg := largeur / taille + 3
			var hg := hauteur / taille + 3
			var grille := PackedFloat32Array()
			grille.resize(lg * hg)
			for i in grille.size():
				grille[i] = hasard.randf()
			octaves.append([taille, float(r[1]), grille, lg])
			total += float(r[1])

	func valeur(x: float, y: float) -> float:
		var somme := 0.0
		for o in octaves:
			var grille: PackedFloat32Array = o[2]
			var lg: int = o[3]
			var fx: float = x / o[0]
			var fy: float = y / o[0]
			var ix := int(fx)
			var iy := int(fy)
			# smoothstep : un passage en « S », plus doux qu'une ligne droite.
			var tx := smoothstep(0.0, 1.0, fx - ix)
			var ty := smoothstep(0.0, 1.0, fy - iy)
			var haut := lerpf(grille[iy * lg + ix], grille[iy * lg + ix + 1], tx)
			var bas := lerpf(grille[(iy + 1) * lg + ix], grille[(iy + 1) * lg + ix + 1], tx)
			somme += lerpf(haut, bas, ty) * o[1]
		return somme / total
