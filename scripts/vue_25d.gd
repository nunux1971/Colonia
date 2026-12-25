## LA VUE 2.5D (0.19.0, étape 1) : la carte du jeu posée sur un PLATEAU 3D en relief, vue
## par une caméra inclinée, avec le soleil, les ombres, le flou de profondeur et un halo,
## à la manière des jeux « HD-2D ». Interrupteur : menu Vue → « Vue 2.5D oui / non ».
##
## COMMENT ÇA MARCHE (sans rien changer au reste du jeu)
##   1. Le jeu continue de tout dessiner en 2D : carte, colonies, unités, brouillard,
##      trajet… Un SubViewport (« _monde_2d ») PARTAGE ce monde 2D (même World2D) et le
##      dessine en entier, hors écran, dans une image de la taille de la carte.
##   2. Cette image sert de texture à un plateau 3D soulevé par le relief (collines et
##      montagnes), dans un second SubViewport (« _vue_3d ») affiché par-dessus la carte,
##      SOUS l'interface (CanvasLayer « Interface », passé au rang 2).
##   3. Les arbres, collines et montagnes sont retirés de l'image (la carte sans décors
##      remplace celle du jeu tant que la vue est active) et posés DEBOUT sur le plateau :
##      un seul MultiMesh de petits rectangles tournés vers la caméra, qui font de l'ombre.
##      Ceux des cases encore inexplorées sont cachés.
##   4. La caméra 3D suit la caméra du jeu (CameraCarte : position et zoom). Tout ce qui
##      la déplace (glisser, molette, suivre l'unité, manette) marche donc comme avant.
##   5. Le clic : jeu.case_sous_souris() demande ici la case visée — un rayon part de la
##      caméra, à travers le pointeur, jusqu'au plateau. Et jeu.vers_ecran() donne où une
##      case apparaît à l'écran (le curseur de case de la manette s'en sert).
##
## Étape 2 : les colonies, les villages et les unités sont DEBOUT aussi (des
## « figurines »). Ils sont rangés dans un calque à part (FIGURINES, voir _marquer) : le
## monde 2D du sol est redessiné SANS eux, et une seconde image hors écran (« _figurines »,
## fond transparent) les redessine SEULS. Chaque figurine est un rectangle debout qui
## découpe son dessin dans cette image : on voit exactement ce que le jeu dessine (fanion,
## lettre des ordres, clignotement, fumées, population…). Les noms des colonies sont des
## textes 3D, toujours lisibles par-dessus les arbres. Un clic sur une figurine vise SA
## case (et non le sol derrière elle).
class_name Vue25D
extends Node

const PIXELS := float(RenduCarte.TAILLE)        # 1 unité 3D = 1 case = 32 pixels
## Hauteur du sol au centre d'une case, selon ce qu'elle est.
const HAUTEUR_EAU := -0.16
const HAUTEUR_COLLINE := 0.32
const HAUTEUR_MONTAGNE := 0.75
const NIVEAU_MER := -0.06
## La caméra : inclinaison (degrés sous l'horizontale) et angle de vue (degrés).
const INCLINAISON := 52.0
const CHAMP := 32.0
## Les décors : 8 colonnes de 48 × 48 dans decors.png.
const SHADER_DECOR := preload("res://shaders/vue25d_decor.gdshader")
const SHADER_EAU := preload("res://shaders/vue25d_eau.gdshader")
const SHADER_FIGURINE := preload("res://shaders/vue25d_figurine.gdshader")
## Les calques de visibilité (CanvasItem.visibility_layer) : les figurines (colonies,
## villages, unités), et les noms des colonies (montrés en texte 3D à la place).
const FIGURINES := 1 << 19
const NOMS := 1 << 18
## Les unités ont leur PROPRE calque et leur propre image : dans une image commune, une
## unité posée sur une colonie (ou collée à elle) se retrouvait en partie dans le rectangle
## de la colonie — on la voyait coupée en deux en sortant de la colonie.
const UNITES := 1 << 17

var jeu: Jeu
var active := false
var construite := false

var _rendu: RenduSansDecors
var _image_sans_decors: Image
var _texture_sans_decors: ImageTexture
var _hauteurs := PackedFloat32Array()          # une par case
var _monde_2d: SubViewport
var _couche: CanvasLayer
var _cadre: SubViewportContainer
var _vue_3d: SubViewport
var _camera: Camera3D
var _attributs: CameraAttributesPractical
var _env: Environment
var _soleil: DirectionalLight3D
var _eau: MeshInstance3D
## La qualité (menu Vue) : « haute » (tout, anticrénelage ×4), « moyenne » (sans flou de
## profondeur, anticrénelage ×2), « basse » (sans ombres, flou, halo, reflets ni
## anticrénelage : pour le Steam Deck si besoin).
const QUALITES := ["haute", "moyenne", "basse"]
var qualite := "haute"
## Les unités, un peu plus grandes que leur dessin en vue 2.5D : ce sont elles qu'on suit.
## (1,25 quand les figurines étaient tassées par la perspective ; maintenant qu'elles font
## face à la caméra, +10 % suffit pour les repérer sans qu'elles dépassent les colonies.)
const ECHELLE_UNITES := 1.1
var _decors: MultiMesh
var _cases_decors: Array[Vector2i] = []        # la case de chaque décor (pour le brouillard)
## Pour chaque décor : sa case dans la planche (colonne, ligne) et s'il est montré. Gardés
## ICI : relire ces valeurs auprès de la carte graphique (get_instance_custom_data) serait
## lent, et 9 000 fois toutes les 0,3 s, ça se sentirait.
var _cellules_decors := PackedVector2Array()
var decors_montres := PackedByteArray()
var _materiau_decors: ShaderMaterial
var _prochain_brouillard := 0.0
var _figurines: SubViewport
var _materiau_figurines: ShaderMaterial
var _unites: SubViewport
var _materiau_unites: ShaderMaterial
var _quad_figurine: QuadMesh
var _reserve: Array[MeshInstance3D] = []       # les rectangles des figurines, réutilisés
## Les figurines de l'image en cours, pour le clic : [case, pied (3D), largeur, hauteur].
var _figures: Array = []
var _noms := {}                                 # id de la colonie → son nom en 3D (Label3D)


## Le rendu de la carte SANS les décors debout : on garde la liste des arbres et des
## montagnes (pied y, pied x, dessin, rangés dans un entier comme dans RenduCarte) au lieu
## de les peindre. Les COLLINES, elles, restent peintes à plat : leur dessin est une bosse
## vue de dessus, qui debout ressemblait à un chapeau de champignon (et le plateau 3D est
## déjà soulevé sous les collines).
class RenduSansDecors extends RenduCarte:
	var poses := PackedInt64Array()

	## Un décor qui reste À PLAT (une colline) ?
	static func a_plat(code: int) -> bool:
		var ligne := int(code & 0xfff) / 8
		return ligne == LIGNE_COLLINES or ligne == LIGNE_COLLINES_ARIDES

	func _poser_decors(cible: Image, origine: Vector2i, la_carte: DonneesCarte, zone: Rect2i) -> void:
		# Les collines de la zone ET de sa marge (elles débordent d'une case à l'autre),
		# peintes de haut en bas ; les autres décors des cases de la zone, mis de côté.
		var autour := zone.grow(MARGE).intersection(Rect2i(0, 0, la_carte.largeur, la_carte.hauteur))
		var collines := PackedInt64Array()
		for y in range(autour.position.y, autour.end.y):
			for x in range(autour.position.x, autour.end.x):
				var ici := PackedInt64Array()
				_decors_de_la_case(ici, la_carte, x, y)
				for code in ici:
					if a_plat(code):
						collines.append(code)
					elif zone.has_point(Vector2i(x, y)):
						poses.append(code)
		collines.sort()
		var rect := Rect2i(0, 0, TAILLE_DECOR, TAILLE_DECOR)
		for code in collines:
			var py := (code >> 36) - 1024
			var px := ((code >> 12) & 0xffffff) - 1024
			cible.blend_rect(_decors[code & 0xfff], rect, Vector2i(px, py) - ANCRE - origine)


# ================================================================== allumer, éteindre

func activer() -> void:
	if not construite:
		_construire()
	# Une fenêtre qui change de taille change aussi la finesse de la vue 3D (voir
	# appliquer_qualite).
	if not get_tree().root.size_changed.is_connected(_taille_changee):
		get_tree().root.size_changed.connect(_taille_changee)
	active = true
	jeu.carte_sprite.texture = _texture_sans_decors
	_couche.visible = true
	_monde_2d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_figurines.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_unites.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vue_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_caler_camera()
	_maj_figurines()
	_maj_brouillard()
	appliquer_qualite(str(ThemeJeu.reglage("qualite_25d", "haute")))


func desactiver() -> void:
	active = false
	if not construite:
		return
	jeu.carte_sprite.texture = jeu.texture_carte
	_couche.visible = false
	_monde_2d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_figurines.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_unites.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vue_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED


# ================================================================== construction

func _construire() -> void:
	var carte := jeu.carte
	# --- la carte sans décors, et la liste des décors
	_rendu = RenduSansDecors.new()
	_image_sans_decors = _rendu.dessiner(carte)
	_texture_sans_decors = ImageTexture.create_from_image(_image_sans_decors)
	# --- les hauteurs (le relief et l'eau ne changent pas en cours de partie)
	_hauteurs.resize(carte.largeur * carte.hauteur)
	for y in carte.hauteur:
		for x in carte.largeur:
			var h := 0.0
			if carte.est_eau(x, y):
				h = HAUTEUR_EAU
			elif carte.relief_en(x, y) == 1:
				h = HAUTEUR_COLLINE
			elif carte.relief_en(x, y) == 2:
				h = HAUTEUR_MONTAGNE
			_hauteurs[y * carte.largeur + x] = h
	# Le relief LISSÉ : chaque case prend un peu de la hauteur de ses voisines (sauf l'eau,
	# qui reste plate). Sans ça, des marches et des facettes apparaissaient au pied des
	# montagnes, en bandes claires et sombres sous le soleil rasant.
	var brut := _hauteurs.duplicate()
	for y in carte.hauteur:
		for x in carte.largeur:
			if carte.est_eau(x, y):
				continue
			var somme := 0.0
			var poids := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var vx := clampi(x + dx, 0, carte.largeur - 1)
					var vy := clampi(y + dy, 0, carte.hauteur - 1)
					var p := 2.0 if dx == 0 and dy == 0 else 1.0
					somme += brut[vy * carte.largeur + vx] * p
					poids += p
			_hauteurs[y * carte.largeur + x] = somme / poids
	# --- le monde 2D du jeu, redessiné en entier hors écran (même World2D que l'écran)
	_monde_2d = SubViewport.new()
	_monde_2d.size = Vector2i(carte.largeur, carte.hauteur) * RenduCarte.TAILLE
	_monde_2d.world_2d = jeu.get_viewport().world_2d
	_monde_2d.transparent_bg = false
	_monde_2d.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_monde_2d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# (Le sol SANS les figurines ni les noms : ils seront debout, à part.)
	_monde_2d.canvas_cull_mask = 0xFFFFFFFF & ~(FIGURINES | UNITES | NOMS)
	add_child(_monde_2d)
	# --- les figurines SEULES (colonies, villages, unités), sur fond transparent
	_figurines = SubViewport.new()
	_figurines.size = _monde_2d.size
	_figurines.world_2d = _monde_2d.world_2d
	_figurines.transparent_bg = true
	_figurines.canvas_cull_mask = FIGURINES
	_figurines.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_figurines.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_figurines)
	# --- les unités SEULES, dans leur propre image
	_unites = SubViewport.new()
	_unites.size = _monde_2d.size
	_unites.world_2d = _monde_2d.world_2d
	_unites.transparent_bg = true
	_unites.canvas_cull_mask = UNITES
	_unites.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_unites.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_unites)
	for conteneur: Node in [jeu.conteneur_colonies, jeu.conteneur_villages, jeu.conteneur_unites]:
		_marquer(conteneur)
		# (Les conteneurs eux-mêmes, dans les deux calques : les villages côtoient les
		# guerriers, et un nœud sauté fait sauter ses enfants.)
		(conteneur as CanvasItem).visibility_layer = FIGURINES | UNITES
	# Godot saute un nœud HORS du calque dessiné… et tous ses enfants avec lui. Le nœud
	# racine du jeu doit donc être dans les deux calques, sinon l'image des figurines resterait
	# vide (lui-même ne dessine rien). Les autres enfants du jeu (carte, brouillard…)
	# gardent le calque ordinaire : ils restent hors des figurines.
	jeu.visibility_layer = jeu.visibility_layer | FIGURINES | UNITES
	# --- la vue 3D, affichée sous l'interface (qui passe au rang 2)
	jeu.couche_interface.layer = 2
	_couche = CanvasLayer.new()
	_couche.layer = 1
	_couche.visible = false
	jeu.add_child(_couche)
	_cadre = SubViewportContainer.new()
	_cadre.stretch = true
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_couche.add_child(_cadre)
	_vue_3d = SubViewport.new()
	_vue_3d.own_world_3d = true
	_vue_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cadre.add_child(_vue_3d)
	_ajuster_taille()
	_construire_sol()
	_construire_eau()
	_construire_decors()
	_construire_figurines()
	_construire_lumiere()
	construite = true


## Taille de la partie VISIBLE de la carte (sans le panneau de droite), en pixels d'écran.
func _taille_vue() -> Vector2:
	var ecran := jeu.get_viewport().get_visible_rect().size
	return Vector2(maxf(64.0, ecran.x - jeu.camera.marge_droite), ecran.y)


func _ajuster_taille() -> void:
	var t := _taille_vue()
	if _cadre.size != t:
		_cadre.position = Vector2.ZERO
		_cadre.size = t          # (le cadre « stretch » donne sa taille à la vue 3D)


## La hauteur au centre d'une case.
func _hauteur_case(x: int, y: int) -> float:
	x = clampi(x, 0, jeu.carte.largeur - 1)
	y = clampi(y, 0, jeu.carte.hauteur - 1)
	return _hauteurs[y * jeu.carte.largeur + x]


## La hauteur du sol en un point (en cases), lissée entre les centres des cases voisines.
func hauteur(px: float, pz: float) -> float:
	var fx := px - 0.5
	var fz := pz - 0.5
	var x0 := floori(fx)
	var z0 := floori(fz)
	var tx := fx - x0
	var tz := fz - z0
	var a := lerpf(_hauteur_case(x0, z0), _hauteur_case(x0 + 1, z0), tx)
	var b := lerpf(_hauteur_case(x0, z0 + 1), _hauteur_case(x0 + 1, z0 + 1), tx)
	return lerpf(a, b, tz)


## Le sol : 4 sommets par case, soulevés par le relief, avec le monde 2D du jeu pour texture.
func _construire_sol() -> void:
	var carte := jeu.carte
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pas := 0.5
	var nx := int(carte.largeur / pas)
	var nz := int(carte.hauteur / pas)
	for j in nz + 1:
		for i in nx + 1:
			var x := i * pas
			var z := j * pas
			st.set_uv(Vector2(x / carte.largeur, z / carte.hauteur))
			st.add_vertex(Vector3(x, hauteur(x, z), z))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var c := a + nx + 1
			st.add_index(a); st.add_index(a + 1); st.add_index(c)
			st.add_index(a + 1); st.add_index(c + 1); st.add_index(c)
	st.generate_normals()
	var sol := MeshInstance3D.new()
	sol.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = _monde_2d.get_texture()
	# L'image du monde 2D est en couleurs « sRGB » : sans cette conversion, le plateau la
	# prenait pour des couleurs déjà linéaires et tout ressortait délavé, comme sous un voile.
	m.albedo_texture_force_srgb = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	sol.material_override = m
	_vue_3d.add_child(sol)


func _construire_eau() -> void:
	var plan := PlaneMesh.new()
	plan.size = Vector2(jeu.carte.largeur, jeu.carte.hauteur)
	var eau := MeshInstance3D.new()
	_eau = eau
	eau.mesh = plan
	eau.position = Vector3(jeu.carte.largeur / 2.0, NIVEAU_MER, jeu.carte.hauteur / 2.0)
	var m := ShaderMaterial.new()
	m.shader = SHADER_EAU
	eau.material_override = m
	eau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vue_3d.add_child(eau)


func _construire_decors() -> void:
	var quad := QuadMesh.new()
	var cote := float(RenduCarte.TAILLE_DECOR) / PIXELS                 # 48 px = 1,5 case
	quad.size = Vector2(cote, cote)
	# Le « pied » du dessin (ANCRE dans le carré de 48 × 48) est à l'origine du rectangle.
	quad.center_offset = Vector3(0.0, cote / 2.0 - (RenduCarte.TAILLE_DECOR - RenduCarte.ANCRE.y) / PIXELS, 0.0)
	_decors = MultiMesh.new()
	_decors.transform_format = MultiMesh.TRANSFORM_3D
	_decors.use_custom_data = true
	_decors.mesh = quad
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _decors
	_materiau_decors = ShaderMaterial.new()
	_materiau_decors.shader = SHADER_DECOR
	_materiau_decors.set_shader_parameter("planche", load("res://assets/tuiles/decors.png"))
	instance.material_override = _materiau_decors
	_vue_3d.add_child(instance)
	_remplir_decors()


## (Re)pose tous les décors debout d'après la liste du rendu sans décors.
func _remplir_decors() -> void:
	var poses := _rendu.poses
	_decors.instance_count = poses.size()
	_cases_decors.resize(poses.size())
	_cellules_decors.resize(poses.size())
	decors_montres.resize(poses.size())
	decors_montres.fill(1)
	for k in poses.size():
		var code := poses[k]
		var py := float((code >> 36) - 1024) / PIXELS
		var px := float(((code >> 12) & 0xffffff) - 1024) / PIXELS
		var dessin := int(code & 0xfff)
		_decors.set_instance_transform(k, Transform3D(Basis(), Vector3(px, hauteur(px, py), py)))
		_cellules_decors[k] = Vector2(dessin % 8, floori(dessin / 8.0))
		_decors.set_instance_custom_data(k, Color(_cellules_decors[k].x, _cellules_decors[k].y, 1.0, 0.0))
		# La case du décor : celle de son pied (un peu au-dessus, le pied est bas dans la case).
		_cases_decors[k] = Vector2i(floori(px), floori(py - 0.2))
	_maj_brouillard()


## Les décors des cases encore inexplorées sont cachés (le brouillard les couvrirait à plat,
## mais un arbre debout dépasserait du brouillard).
func _maj_brouillard() -> void:
	if _decors == null:
		return
	for k in _cases_decors.size():
		var vu := 1 if jeu.brouillard.est_explore(_cases_decors[k]) else 0
		if decors_montres[k] != vu:
			decors_montres[k] = vu
			_decors.set_instance_custom_data(k, Color(_cellules_decors[k].x, _cellules_decors[k].y, vu, 0.0))


func _construire_lumiere() -> void:
	var soleil := DirectionalLight3D.new()
	_soleil = soleil
	# En haut à gauche, comme dans les dessins ; assez haut pour des ombres pas trop longues.
	soleil.rotation_degrees = Vector3(-60.0, -40.0, 0.0)
	soleil.light_color = Color(1.0, 0.94, 0.82)
	soleil.light_energy = 1.2
	soleil.shadow_enabled = true
	soleil.shadow_opacity = 0.6        # des ombres franches, mais pas des trous noirs
	soleil.directional_shadow_max_distance = 60.0
	_vue_3d.add_child(soleil)
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.03, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.64, 0.68, 0.80)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	# Le halo : seulement sur ce qui brille vraiment (neige, écume, reflets). (Un « bloom »
	# au-dessus de 0 éclaircissait TOUS les pixels : un voile blanc sur toute la carte.)
	env.glow_intensity = 0.4
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.95
	# La brume : seulement AU LOIN, à partir d'une distance réglée sur la caméra (voir
	# _caler_camera). Une brume « exponentielle » voilait tout l'écran, devant compris,
	# puisque toute la carte est à peu près à la même distance de la caméra.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.60, 0.68, 0.82)
	env.fog_density = 0.6
	env.fog_sky_affect = 0.0           # (le fond au-delà de la carte reste sombre : plus de bande bleu clair)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.04
	var monde := WorldEnvironment.new()
	monde.environment = env
	_vue_3d.add_child(monde)
	_camera = Camera3D.new()
	_camera.fov = CHAMP
	_camera.far = 400.0
	_attributs = CameraAttributesPractical.new()
	_attributs.dof_blur_far_enabled = true
	_attributs.dof_blur_near_enabled = true
	_attributs.dof_blur_amount = 0.08
	_camera.attributes = _attributs
	_vue_3d.add_child(_camera)


# ================================================================== à chaque image

func _process(delta: float) -> void:
	if not active:
		return
	# Sous un écran de colonie ou d'Europe, la carte est cachée : rien à calculer.
	var cachee := jeu.ecran_colonie.visible or jeu.ecran_europe.visible
	var mode := SubViewport.UPDATE_DISABLED if cachee else SubViewport.UPDATE_ALWAYS
	if _vue_3d.render_target_update_mode != mode:
		_monde_2d.render_target_update_mode = mode
		_figurines.render_target_update_mode = mode
		_unites.render_target_update_mode = mode
		_vue_3d.render_target_update_mode = mode
	if cachee:
		return
	_ajuster_taille()
	_caler_camera()
	_maj_figurines()
	# La teinte de la saison (le monde 2D l'a déjà, les décors debout la prennent ici).
	if jeu._teinte_saison:
		_materiau_decors.set_shader_parameter("teinte", jeu._teinte_saison.color)
	_prochain_brouillard -= delta
	if _prochain_brouillard <= 0.0:
		_prochain_brouillard = 0.3
		_maj_brouillard()


## La caméra 3D regarde le point que vise la caméra du jeu, de plus ou moins loin selon le
## zoom : on voit à peu près autant de cases qu'en vue normale.
func _caler_camera() -> void:
	if _camera == null:
		return
	var cam := jeu.camera
	var centre := cam.position / PIXELS
	var cases_en_hauteur := _taille_vue().y / (PIXELS * cam.zoom.x)
	var distance := cases_en_hauteur / (2.0 * tan(deg_to_rad(CHAMP) / 2.0)) * 0.95
	var cible := Vector3(centre.x, hauteur(centre.x, centre.y), centre.y)
	var inclinaison := deg_to_rad(INCLINAISON)
	_camera.position = cible + Vector3(0.0, sin(inclinaison) * distance, cos(inclinaison) * distance)
	_camera.look_at(cible, Vector3.UP)
	# Le flou de profondeur : net autour du point visé, flou au loin et tout devant.
	_attributs.dof_blur_far_distance = distance + cases_en_hauteur * 0.25
	_attributs.dof_blur_far_transition = cases_en_hauteur * 0.5
	_attributs.dof_blur_near_distance = maxf(0.5, distance - cases_en_hauteur * 0.35)
	_attributs.dof_blur_near_transition = cases_en_hauteur * 0.2
	# La brume commence derrière le point visé et s'épaissit vers l'horizon.
	_env.fog_depth_begin = distance + cases_en_hauteur * 0.3
	_env.fog_depth_end = distance + cases_en_hauteur * 2.0


# ================================================================== écran ↔ carte

## La case sous un point de l'écran : un rayon part de la caméra à travers ce point et
## descend jusqu'au plateau. (-1, -1) : hors de la vue (sur le panneau, dans le ciel).
func case_sous(ecran: Vector2) -> Vector2i:
	if _camera == null or ecran.x < 0.0 or ecran.x >= _taille_vue().x:
		return Vector2i(-1, -1)
	# Une figurine debout sous le pointeur ? C'est SA case qu'on vise (sinon un clic sur le
	# haut d'une colonie viserait la case derrière elle).
	var figurine := _figurine_sous(ecran)
	if figurine != Vector2i(-1, -1):
		return figurine
	return case_du_sol(ecran)


## La case du SOL sous un point de l'écran (sans tenir compte des figurines).
func case_du_sol(ecran: Vector2) -> Vector2i:
	if _camera == null or ecran.x < 0.0 or ecran.x >= _taille_vue().x:
		return Vector2i(-1, -1)
	var origine := _camera.project_ray_origin(ecran)
	var dir := _camera.project_ray_normal(ecran)
	if dir.y >= -0.001:
		return Vector2i(-1, -1)
	# On part du plus haut possible (une montagne), on avance par petits pas jusqu'à
	# passer sous le sol, puis on affine entre les deux derniers pas.
	var t := maxf(0.0, (origine.y - HAUTEUR_MONTAGNE - 0.05) / -dir.y)
	var fin := (origine.y - HAUTEUR_EAU + 0.05) / -dir.y
	var pas := 0.1
	while t < fin:
		var essai := origine + dir * t
		if essai.y <= hauteur(essai.x, essai.z):
			break
		t += pas
	var a := maxf(0.0, t - pas)
	var b := t
	for i in 12:
		var m := (a + b) / 2.0
		var q := origine + dir * m
		if q.y <= hauteur(q.x, q.z):
			b = m
		else:
			a = m
	var p := origine + dir * b
	return Vector2i(floori(p.x), floori(p.z))


## Où apparaît à l'écran un point de la carte (en pixels de carte).
func vers_ecran(monde: Vector2) -> Vector2:
	_caler_camera()
	var x := monde.x / PIXELS
	var z := monde.y / PIXELS
	return _camera.unproject_position(Vector3(x, hauteur(x, z), z))


## Une case a changé (défrichage, route, labour…) : on la redessine dans la carte sans
## décors, et on repose les décors (une forêt a pu disparaître).
func redessiner(case: Vector2i) -> void:
	_rendu.poses.clear()
	_rendu.redessiner_zone(_image_sans_decors, jeu.carte, Rect2i(case, Vector2i.ONE))
	_texture_sans_decors.update(_image_sans_decors)
	_rendu.poses.clear()
	var tous := PackedInt64Array()
	for y in jeu.carte.hauteur:
		for x in jeu.carte.largeur:
			_rendu._decors_de_la_case(tous, jeu.carte, x, y)
	for code in tous:
		if not RenduSansDecors.a_plat(code):
			_rendu.poses.append(code)
	_rendu.poses.sort()
	_remplir_decors()


# ================================================================== les figurines (étape 2)

## Range un nœud (et tous ceux qu'il contiendra) dans le calque des figurines ; les noms
## des colonies (le Label enfant d'une Colonie) vont dans le calque des noms, que ni le
## sol ni les figurines ne dessinent (ils deviennent des textes 3D).
func _marquer(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).visibility_layer = _calque_de(n)
	for enfant in n.get_children():
		_marquer(enfant)
	if not n.child_entered_tree.is_connected(_marquer):
		n.child_entered_tree.connect(_marquer)


## Le calque d'un nœud : le nom d'une colonie → NOMS ; une unité ou un guerrier
## amérindien (et tout ce qu'ils contiennent) → UNITES ; le reste → FIGURINES.
func _calque_de(n: Node) -> int:
	if n is Label and n.get_parent() is Colonie:
		return NOMS
	var m := n
	while m != null and m != jeu:
		if m is Unite or m is Brave:
			return UNITES
		m = m.get_parent()
	return FIGURINES


func _construire_figurines() -> void:
	_quad_figurine = QuadMesh.new()
	_quad_figurine.size = Vector2.ONE
	_quad_figurine.center_offset = Vector3(0.0, 0.5, 0.0)          # le bas du rectangle au pied
	_materiau_figurines = ShaderMaterial.new()
	_materiau_figurines.shader = SHADER_FIGURINE
	_materiau_figurines.set_shader_parameter("figurines", _figurines.get_texture())
	_materiau_figurines.set_shader_parameter("taille_image", Vector2(_figurines.size))
	_materiau_unites = ShaderMaterial.new()
	_materiau_unites.shader = SHADER_FIGURINE
	_materiau_unites.set_shader_parameter("figurines", _unites.get_texture())
	_materiau_unites.set_shader_parameter("taille_image", Vector2(_unites.size))


## Une figurine : sa zone dans l'image (pixels de carte), le point de son pied (pixels de
## carte) et sa case.
func _ajouter(liste: Array, zone: Rect2, pied: Vector2, case: Vector2i, unite := false) -> void:
	if not jeu.carte.dans_la_carte(case.x, case.y) or not jeu.brouillard.est_explore(case):
		return                     # (une figurine debout dépasserait du brouillard)
	liste.append([zone, pied, case, unite])


## À chaque image : la liste des figurines (colonies, villages, unités visibles), et un
## rectangle debout pour chacune.
func _maj_figurines() -> void:
	var liste: Array = []
	var cases_colonies := {}
	# Colonies et villages : leur dessin (48 × 48, en -8, -12) et la fumée au-dessus.
	for c in jeu.conteneur_colonies.get_children():
		if c is Colonie and (c as Colonie).visible:
			var p := (c as Colonie).position
			var case := Vector2i((p / PIXELS).round())
			cases_colonies[case] = true
			_ajouter(liste, Rect2(p.x - 8, p.y - 22, 48, 58), Vector2(p.x + 16, p.y + 36), case)
	for v in jeu.conteneur_villages.get_children():
		if not (v is Node2D) or not (v as Node2D).visible:
			continue
		var p := (v as Node2D).position
		if v is Village:
			_ajouter(liste, Rect2(p.x - 8, p.y - 22, 48, 58), Vector2(p.x + 16, p.y + 36), (v as Village).case)
		else:
			_ajouter(liste, Rect2(p.x, p.y - 4, 32, 36), Vector2(p.x + 16, p.y + 32),
					Vector2i(((p + Vector2(16, 16)) / PIXELS).floor()), true)
	# Les unités : une figurine par position (des unités empilées n'en font qu'une, leurs
	# dessins se superposent déjà dans l'image). Une unité dans une colonie (l'unité active)
	# se tient juste DEVANT la colonie.
	var vues := {}
	for u in jeu.conteneur_unites.get_children():
		if not (u is Node2D) or not (u as Node2D).visible:
			continue
		var p := (u as Node2D).position
		var case := Vector2i(((p + Vector2(16, 16)) / PIXELS).floor())
		var cle := Vector2i(p.round())
		if vues.has(cle):
			continue
		vues[cle] = true
		var devant := 6.0 if cases_colonies.has(case) else 0.0
		_ajouter(liste, Rect2(p.x, p.y - 4, 32, 36), Vector2(p.x + 16, p.y + 32 + devant), case, true)
	# Les rectangles debout (on réutilise ceux de l'image précédente).
	while _reserve.size() < liste.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _quad_figurine
		_vue_3d.add_child(mi)
		_reserve.append(mi)
	_figures.clear()
	for i in _reserve.size():
		var mi := _reserve[i]
		if i >= liste.size():
			mi.visible = false
			continue
		var zone: Rect2 = liste[i][0]
		var pied: Vector2 = liste[i][1] / PIXELS
		var echelle := ECHELLE_UNITES if liste[i][3] else 1.0
		var largeur := zone.size.x / PIXELS * echelle
		var haut := zone.size.y / PIXELS * echelle
		var sol := Vector3(pied.x, hauteur(pied.x, pied.y), pied.y)
		mi.visible = true
		var materiau := _materiau_unites if liste[i][3] else _materiau_figurines
		if mi.material_override != materiau:
			mi.material_override = materiau
		mi.transform = Transform3D(Basis.from_scale(Vector3(largeur, haut, 1.0)), sol)
		mi.set_instance_shader_parameter("zone", Vector4(zone.position.x, zone.position.y, zone.size.x, zone.size.y))
		_figures.append([liste[i][2], sol, largeur, haut])
	_maj_noms()


## Les noms des colonies, en texte 3D au pied de la colonie : toujours lisibles (dessinés
## par-dessus tout, sans être cachés par les arbres debout).
func _maj_noms() -> void:
	var presents := {}
	for c in jeu.conteneur_colonies.get_children():
		if not (c is Colonie):
			continue
		var col := c as Colonie
		var id := col.get_instance_id()
		presents[id] = true
		var nom: Label3D = _noms.get(id)
		if nom == null:
			nom = Label3D.new()
			nom.font = ThemeJeu.charger_police()
			nom.font_size = 36             # (un quart plus petits qu'au début : ils écrasaient les villes)
			nom.pixel_size = 0.0075
			nom.outline_size = 14
			nom.outline_modulate = Color.BLACK
			nom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			nom.no_depth_test = true
			nom.render_priority = 10
			nom.outline_render_priority = 9
			nom.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			nom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_vue_3d.add_child(nom)
			_noms[id] = nom
		var case := Vector2i((col.position / PIXELS).round())
		var etiquette := col._etiquette
		nom.visible = col.visible and etiquette != null and etiquette.visible \
				and jeu.brouillard.est_explore(case)
		if not nom.visible:
			continue
		nom.text = col.nom
		nom.modulate = etiquette.get_theme_color("font_color")      # (la couleur du nom 2D)
		var x := (col.position.x + 16.0) / PIXELS
		var z := (col.position.y + 40.0) / PIXELS
		nom.position = Vector3(x, hauteur(x, z) + 0.05, z)
	# Les colonies disparues (rasées, prises…) : leur nom aussi.
	for id in _noms.keys():
		if not presents.has(id):
			(_noms[id] as Label3D).queue_free()
			_noms.erase(id)


## La figurine sous un point de l'écran (la plus proche de la caméra), ou (-1, -1).
func _figurine_sous(ecran: Vector2) -> Vector2i:
	var trouvee := Vector2i(-1, -1)
	var plus_bas := -INF
	for f in _figures:
		var sol: Vector3 = f[1]
		if _camera.is_position_behind(sol):
			continue
		var bas := _camera.unproject_position(sol)
		# (La figurine fait face à la caméra : son sommet est dans la direction « haut » de
		# la caméra, pas à la verticale.)
		var sommet := _camera.unproject_position(sol + _camera.global_transform.basis.y.normalized() * float(f[3]))
		var hauteur_ecran := bas.y - sommet.y
		if hauteur_ecran <= 0.0:
			continue
		var demi := hauteur_ecran * float(f[2]) / float(f[3]) / 2.0
		if ecran.y >= sommet.y and ecran.y <= bas.y and absf(ecran.x - bas.x) <= demi and bas.y > plus_bas:
			plus_bas = bas.y
			trouvee = f[0]
	return trouvee


# ================================================================== la qualité (Steam Deck)

## Règle les effets coûteux : ombres, flou de profondeur, halo, reflets de l'eau.
func appliquer_qualite(niveau: String) -> void:
	qualite = niveau if niveau in QUALITES else "haute"
	if not construite:
		return
	var haute := qualite == "haute"
	var basse := qualite == "basse"
	_soleil.shadow_enabled = not basse
	_attributs.dof_blur_far_enabled = haute
	_attributs.dof_blur_near_enabled = haute
	_env.glow_enabled = not basse
	_eau.visible = not basse
	# L'anticrénelage (MSAA) : les bords des figurines, des arbres et du relief ne font plus
	# d'escaliers qui scintillent ; avec l'alpha-to-coverage des shaders, le contour découpé
	# des dessins est lissé aussi. (Pas de FXAA ni de TAA : ils flouteraient le pixel art.)
	_vue_3d.msaa_3d = Viewport.MSAA_4X if haute else (Viewport.MSAA_DISABLED if basse else Viewport.MSAA_2X)
	# L'échelle de rendu (0.28.0, menu Options) : moins de pixels 3D à calculer. Et (0.29.0)
	# sur un grand écran, la vue 3D est calculée à la VRAIE résolution de l'écran (×2 en 4K),
	# et non à celle du jeu (1600 × 1000 points) puis agrandie : bien plus fine. (Au plus ×2 ;
	# en qualité basse, on reste à la résolution du jeu.)
	var plafond := 1.0 if basse else 2.0
	_vue_3d.scaling_3d_scale = clampf(Options.echelle_3d() * maxf(1.0, Options.echelle_effective()), 0.25, plafond)


func _taille_changee() -> void:
	appliquer_qualite(qualite)


## Menu Vue : haute → moyenne → basse → haute… (gardé dans les réglages). Renvoie le
## nouveau niveau.
func qualite_suivante() -> String:
	appliquer_qualite(QUALITES[(QUALITES.find(qualite) + 1) % QUALITES.size()])
	ThemeJeu.enregistrer_reglage("qualite_25d", qualite)
	return qualite
