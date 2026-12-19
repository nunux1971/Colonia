## MAQUETTE « 2.5D » (essai, 0.19.0) : la carte du jeu posée sur un PLATEAU 3D en relief,
## vue par une caméra inclinée, avec le soleil, les ombres, le flou de profondeur et un
## halo — à la manière des jeux « HD-2D ». Les arbres, collines et montagnes sont les
## dessins de decors.png, mais DEBOUT sur le plateau (toujours tournés vers la caméra),
## et ils projettent leur ombre.
##
## Ce n'est PAS le jeu : rien n'y est jouable et rien du jeu n'est modifié. On y regarde
## ce que donnerait la carte. Elle reprend la carte de la sauvegarde automatique si elle
## existe, sinon une carte neuve.
##
## Lancer la scène outils/maquette_25d.tscn (F6).
##   Flèches / ZQSD / stick gauche : déplacer      A / E / stick droit : tourner
##   Molette / LB-RB / + - : zoom                   F1 : flou de profondeur oui / non
##   F2 : ombres oui / non      F3 : halo oui / non       F4 : eau oui / non
##   Échap : quitter
extends Node3D

const CASES_PAR_UNITE := 1.0           # 1 unité 3D = 1 case de la carte (32 pixels)
const PIXELS := float(RenduCarte.TAILLE)
## Hauteur du sol selon le relief de la case (eau, plat, colline, montagne).
const HAUTEUR_EAU := -0.16
const HAUTEUR_COLLINE := 0.32
const HAUTEUR_MONTAGNE := 0.75
const NIVEAU_MER := -0.06

var carte: DonneesCarte
var _pivot: Node3D
var _camera: Camera3D
var _soleil: DirectionalLight3D
var _env: Environment
var _attributs: CameraAttributesPractical
var _eau: MeshInstance3D
var _infos: Label
var _distance := 14.0
var _angle := 0.0


## Le rendu de la carte SANS les décors (ils seront posés debout en 3D) : on garde la
## liste des décors au lieu de les peindre dans l'image.
class RenduSansDecors extends RenduCarte:
	var poses := PackedInt64Array()

	func _poser_decors(_cible: Image, _origine: Vector2i, la_carte: DonneesCarte, zone: Rect2i) -> void:
		for y in range(zone.position.y, zone.end.y):
			for x in range(zone.position.x, zone.end.x):
				_decors_de_la_case(poses, la_carte, x, y)


func _ready() -> void:
	carte = _charger_carte()
	var rendu := RenduSansDecors.new()
	var image := rendu.dessiner(carte)
	image.generate_mipmaps()
	_construire_sol(ImageTexture.create_from_image(image))
	_construire_eau()
	_construire_decors(rendu.poses)
	_construire_lumiere()
	_construire_camera()
	_construire_infos()
	print("Maquette 2.5D : %d × %d cases, %d décors debout." % [carte.largeur, carte.hauteur, rendu.poses.size()])


## La carte de la sauvegarde automatique (la partie en cours), sinon une carte neuve.
func _charger_carte() -> DonneesCarte:
	var f := FileAccess.open(Sauvegarde.chemin(0), FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary and (d as Dictionary).has("carte"):
			var c := Sauvegarde.carte_depuis(d["carte"])
			if c != null:
				return c
	return GenerateurCarte.generer(4242, 80, 60, "france", "variee")


# ------------------------------------------------------------------ le plateau

## La hauteur au CENTRE d'une case, selon son relief.
func _hauteur_case(x: int, y: int) -> float:
	x = clampi(x, 0, carte.largeur - 1)
	y = clampi(y, 0, carte.hauteur - 1)
	if carte.est_eau(x, y):
		return HAUTEUR_EAU
	match carte.relief_en(x, y):
		1:
			return HAUTEUR_COLLINE
		2:
			return HAUTEUR_MONTAGNE
	return 0.0


## La hauteur du sol en un point (en cases), lissée entre les centres des cases voisines.
func hauteur(px: float, pz: float) -> float:
	var fx := px - 0.5
	var fz := pz - 0.5
	var x0 := floori(fx)
	var z0 := floori(fz)
	var tx := fx - x0
	var tz := fz - z0
	# (smoothstep : des pentes douces plutôt que des arêtes droites)
	tx = tx * tx * (3.0 - 2.0 * tx)
	tz = tz * tz * (3.0 - 2.0 * tz)
	var a := lerpf(_hauteur_case(x0, z0), _hauteur_case(x0 + 1, z0), tx)
	var b := lerpf(_hauteur_case(x0, z0 + 1), _hauteur_case(x0 + 1, z0 + 1), tx)
	return lerpf(a, b, tz)


## Le sol : une grille de 4 sommets par case, soulevée selon le relief, avec l'image de la
## carte du jeu pour texture (pixels francs).
func _construire_sol(texture: Texture2D) -> void:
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
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_normals()
	var sol := MeshInstance3D.new()
	sol.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 1.0
	sol.material_override = m
	add_child(sol)


## L'eau : une nappe un peu transparente au niveau de la mer, qui ondule et accroche le
## soleil (le bleu de la carte se voit dessous).
func _construire_eau() -> void:
	var plan := PlaneMesh.new()
	plan.size = Vector2(carte.largeur, carte.hauteur)
	_eau = MeshInstance3D.new()
	_eau.mesh = plan
	_eau.position = Vector3(carte.largeur / 2.0, NIVEAU_MER, carte.hauteur / 2.0)
	var m := ShaderMaterial.new()
	m.shader = load("res://outils/maquette_eau.gdshader")
	_eau.material_override = m
	_eau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_eau)


# ------------------------------------------------------------------ les décors debout

## Les décors (arbres, collines, montagnes) : tous dans UN SEUL MultiMesh (des milliers de
## petits rectangles dessinés d'un coup), chacun avec sa case de decors.png.
func _construire_decors(poses: PackedInt64Array) -> void:
	var quad := QuadMesh.new()
	var cote := float(RenduCarte.TAILLE_DECOR) / PIXELS                 # 48 px = 1,5 case
	quad.size = Vector2(cote, cote)
	# Le « pied » du dessin (ANCRE : 24, 44 dans 48 × 48) doit être à l'origine.
	quad.center_offset = Vector3(0.0, cote / 2.0 - (RenduCarte.TAILLE_DECOR - RenduCarte.ANCRE.y) / PIXELS, 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = poses.size()
	for k in poses.size():
		var code := poses[k]
		var py := float((code >> 36) - 1024) / PIXELS
		var px := float(((code >> 12) & 0xffffff) - 1024) / PIXELS
		var dessin := int(code & 0xfff)
		mm.set_instance_transform(k, Transform3D(Basis(), Vector3(px, hauteur(px, py), py)))
		mm.set_instance_custom_data(k, Color(dessin % 8, floori(dessin / 8.0), 0.0, 0.0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://outils/maquette_decor.gdshader")
	m.set_shader_parameter("planche", load("res://assets/tuiles/decors.png"))
	instance.material_override = m
	add_child(instance)


# ------------------------------------------------------------------ lumière et caméra

func _construire_lumiere() -> void:
	_soleil = DirectionalLight3D.new()
	_soleil.rotation_degrees = Vector3(-48.0, -40.0, 0.0)       # en haut à gauche, comme les dessins
	_soleil.light_color = Color(1.0, 0.93, 0.80)
	_soleil.light_energy = 1.25
	_soleil.shadow_enabled = true
	_soleil.directional_shadow_max_distance = 45.0
	add_child(_soleil)

	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.05, 0.07, 0.14)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.62, 0.66, 0.78)
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.08
	_env.glow_hdr_threshold = 0.85
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.62, 0.70, 0.84)
	_env.fog_density = 0.012
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.12
	_env.adjustment_contrast = 1.05
	var monde := WorldEnvironment.new()
	monde.environment = _env
	add_child(monde)


func _construire_camera() -> void:
	_pivot = Node3D.new()
	var depart := Vector2(carte.depart) if carte.dans_la_carte(carte.depart.x, carte.depart.y) \
			else Vector2(carte.largeur / 2.0, carte.hauteur / 2.0)
	_pivot.position = Vector3(depart.x - 6.0, 0.0, depart.y)          # (le départ est en mer, à l'est)
	add_child(_pivot)
	_camera = Camera3D.new()
	_camera.fov = 32.0                       # un petit angle : peu de déformation, effet maquette
	_attributs = CameraAttributesPractical.new()
	_attributs.dof_blur_far_enabled = true
	_attributs.dof_blur_near_enabled = true
	_attributs.dof_blur_amount = 0.14
	_camera.attributes = _attributs
	_pivot.add_child(_camera)
	_placer_camera()


## La caméra regarde le pivot d'en haut, inclinée à 50°, à la distance voulue ; le flou
## de profondeur garde nette une bande autour du pivot.
func _placer_camera() -> void:
	var inclinaison := deg_to_rad(50.0)
	_camera.position = Vector3(0.0, sin(inclinaison) * _distance, cos(inclinaison) * _distance)
	_camera.look_at(_pivot.global_position, Vector3.UP)
	_attributs.dof_blur_far_distance = _distance + 2.5
	_attributs.dof_blur_far_transition = _distance * 0.6
	_attributs.dof_blur_near_distance = maxf(0.5, _distance - 4.0)
	_attributs.dof_blur_near_transition = 2.5


func _construire_infos() -> void:
	var couche := CanvasLayer.new()
	add_child(couche)
	_infos = Label.new()
	_infos.position = Vector2(12, 10)
	_infos.add_theme_color_override("font_outline_color", Color.BLACK)
	_infos.add_theme_constant_override("outline_size", 6)
	couche.add_child(_infos)


func _process(delta: float) -> void:
	# Déplacement : clavier (flèches, ZQSD) ou stick gauche ; rotation : A / E ou stick droit.
	var dir := Vector2(
			Input.get_axis("ui_left", "ui_right") + float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_Q)),
			Input.get_axis("ui_up", "ui_down") + float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_Z)))
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.2:
		dir += stick
	var tourne := float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_A))
	var droit := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(droit) > 0.2:
		tourne += droit
	_angle += tourne * delta * 1.2
	_pivot.rotation.y = _angle
	var vitesse := 0.6 * _distance
	var deplacement := Vector3(dir.x, 0.0, dir.y).rotated(Vector3.UP, _angle) * vitesse * delta
	_pivot.position += deplacement
	_pivot.position.x = clampf(_pivot.position.x, 0.0, carte.largeur)
	_pivot.position.z = clampf(_pivot.position.z, 0.0, carte.hauteur)
	_pivot.position.y = hauteur(_pivot.position.x, _pivot.position.z)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER):
		_zoomer(1.0 + delta * 1.5)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER):
		_zoomer(1.0 - delta * 1.5)
	_placer_camera()
	_infos.text = ("MAQUETTE 2.5D — %d images/s\nFlèches/ZQSD : déplacer · A/E : tourner · molette : zoom\n" +
			"F1 flou %s · F2 ombres %s · F3 halo %s · F4 eau %s · Échap : quitter") % [
			Engine.get_frames_per_second(), _oui(_attributs.dof_blur_far_enabled), _oui(_soleil.shadow_enabled),
			_oui(_env.glow_enabled), _oui(_eau.visible)]


func _oui(b: bool) -> String:
	return "oui" if b else "non"


func _zoomer(facteur: float) -> void:
	_distance = clampf(_distance * facteur, 4.0, 40.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoomer(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoomer(1.1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1:
				_attributs.dof_blur_far_enabled = not _attributs.dof_blur_far_enabled
				_attributs.dof_blur_near_enabled = _attributs.dof_blur_far_enabled
			KEY_F2:
				_soleil.shadow_enabled = not _soleil.shadow_enabled
			KEY_F3:
				_env.glow_enabled = not _env.glow_enabled
			KEY_F4:
				_eau.visible = not _eau.visible
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
				_zoomer(0.9)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoomer(1.1)
			KEY_ESCAPE:
				get_tree().quit()
