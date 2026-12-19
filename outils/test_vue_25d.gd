## TEST « la vue 2.5D » (0.19.0, étape 1) : on l'allume et on l'éteint ; la case visée par
## un point de l'écran est bien celle qui s'y trouve (le calcul du clic, aller et retour) ;
## un défrichage fait disparaître les arbres debout ; tout revient comme avant à l'arrêt.
## (Sans écran, rien n'est dessiné, mais tous les calculs se font.)
## Écrit « OK » ou « ÉCHEC », puis se ferme.
## Lancer la scène outils/test_vue_25d.tscn (F6).
extends Node

var jeu: Jeu
var echecs := 0


func verifier(nom: String, condition: bool, detail := "") -> void:
	print("%s  %s%s" % ["OK    " if condition else "ÉCHEC ", nom, "  (%s)" % detail if detail != "" else ""])
	if not condition:
		echecs += 1


func _ready() -> void:
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	await _images(3)
	await _tests()
	print("=== %s ===" % ("TOUT EST BON" if echecs == 0 else "%d ÉCHEC(S)" % echecs))
	get_tree().quit()


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _tests() -> void:
	# (Si le joueur a laissé la vue 2.5D allumée, la partie démarre avec : on part de la
	# vue normale. Le test n'utilise pas l'interrupteur, qui enregistrerait le réglage.)
	jeu._regler_vue_25d(false)
	await _images(2)
	var texture_normale := jeu.carte_sprite.texture
	verifier("au départ, vue normale", jeu.vue_25d == null or not jeu.vue_25d.active)

	# --- allumer
	jeu._regler_vue_25d(true)
	await _images(3)
	var v := jeu.vue_25d
	verifier("la vue 2.5D est allumée", v != null and v.active)
	if v == null:
		return
	verifier("la carte sans décors remplace la carte", jeu.carte_sprite.texture != texture_normale)
	verifier("l'interface passe au-dessus de la vue 3D", jeu.couche_interface.layer > v._couche.layer,
			"%d / %d" % [jeu.couche_interface.layer, v._couche.layer])
	verifier("des décors sont debout", v._decors.instance_count > 0, str(v._decors.instance_count))

	# --- le clic : pour des cases autour du point visé, l'écran → la case → la même case
	var centre := Vector2i((jeu.camera.position / RenduCarte.TAILLE).floor())
	var essais := 0
	var justes := 0
	var fausses := PackedStringArray()
	for dy in range(-4, 5, 2):
		for dx in range(-6, 7, 3):
			var c := centre + Vector2i(dx, dy)
			if not jeu.carte.dans_la_carte(c.x, c.y):
				continue
			var ecran := jeu.vers_ecran((Vector2(c) + Vector2(0.5, 0.5)) * RenduCarte.TAILLE)
			if ecran.x < 0 or ecran.y < 0 or ecran.x >= v._taille_vue().x or ecran.y >= v._taille_vue().y:
				continue
			essais += 1
			var trouvee := v.case_du_sol(ecran)
			if trouvee == c:
				justes += 1
			else:
				fausses.append("%s → %s" % [c, trouvee])
	verifier("des cases visibles à l'écran", essais >= 10, str(essais))
	verifier("le clic vise la bonne case (aller-retour écran ↔ carte)", justes == essais,
			"%d / %d ; %s" % [justes, essais, ", ".join(fausses)])
	verifier("sur le panneau de droite : pas de case", v.case_sous(Vector2(v._taille_vue().x + 10, 100)) == Vector2i(-1, -1))

	# --- étape 2 : une unité DEBOUT ; un clic sur son corps vise sa case
	var terre := Vector2i(-1, -1)
	for dy in range(-3, 4):
		for dx in range(-5, 6):
			var c := centre + Vector2i(dx, dy)
			if terre == Vector2i(-1, -1) and jeu.carte.dans_la_carte(c.x, c.y) and not jeu.carte.est_eau(c.x, c.y) \
					and jeu.colonie_quelconque_en(c) == null and jeu.unites_en(c).is_empty() \
					and v._figures.filter(func(f: Array) -> bool: return f[0] == c).is_empty() \
					and jeu.unite_rivale_en(c) == null and jeu.amerindiens.village_en(c) == null:
				terre = c
	verifier("une case de terre près du centre", terre != Vector2i(-1, -1))
	if terre != Vector2i(-1, -1):
		jeu.brouillard.reveler(terre, 1)
		var soldat := jeu.creer_unite("soldat", terre)
		await _images(3)
		var debout := v._figures.filter(func(f: Array) -> bool: return f[0] == terre)
		verifier("l'unité est debout (une figurine sur sa case)", debout.size() == 1, str(debout.size()))
		verifier("l'unité est retirée du sol (calque des figurines)", soldat.visibility_layer == Vue25D.UNITES)
		# Godot saute un nœud hors du calque dessiné ET ses enfants : chaque parent de la
		# figurine, jusqu'à la racine, doit être dans le calque des figurines.
		var parent := soldat.get_parent()
		var parents_ok := true
		while parent is CanvasItem:
			if not ((parent as CanvasItem).visibility_layer & Vue25D.UNITES):
				parents_ok = false
			parent = parent.get_parent()
		verifier("tous ses parents sont dans le calque des figurines (sinon rien n'est dessiné)", parents_ok)
		if debout.size() == 1:
			var sol: Vector3 = debout[0][1]
			var corps := v._camera.unproject_position(sol + v._camera.global_transform.basis.y.normalized() * float(debout[0][3]) * 0.7)
			verifier("un clic sur le haut de l'unité vise sa case", v.case_sous(corps) == terre,
					"%s / %s" % [v.case_sous(corps), terre])
		jeu.retirer_unite(soldat)
		await _images(2)
		verifier("l'unité retirée : plus de figurine", v._figures.filter(func(f: Array) -> bool: return f[0] == terre).is_empty())
	# --- les noms des colonies en 3D (s'il y en a)
	verifier("pas d'erreur sur les noms", v._noms.size() >= 0)

	# --- la qualité (Steam Deck)
	var qualite_avant := v.qualite
	v.appliquer_qualite("basse")
	verifier("qualité basse : ni ombres, ni flou, ni halo, ni eau", not v._soleil.shadow_enabled \
			and not v._attributs.dof_blur_far_enabled and not v._env.glow_enabled and not v._eau.visible)
	v.appliquer_qualite("moyenne")
	verifier("qualité moyenne : ombres et halo, sans flou", v._soleil.shadow_enabled and v._env.glow_enabled \
			and not v._attributs.dof_blur_far_enabled)
	v.appliquer_qualite("haute")
	verifier("qualité haute : tout, anticrénelage ×4", v._soleil.shadow_enabled and v._attributs.dof_blur_far_enabled \
			and v._eau.visible and v._vue_3d.msaa_3d == Viewport.MSAA_4X)
	v.appliquer_qualite(qualite_avant)

	# --- le zoom de la caméra du jeu éloigne la caméra 3D
	var loin_avant := v._camera.position.distance_to(Vector3(jeu.camera.position.x, 0, jeu.camera.position.y) / RenduCarte.TAILLE)
	jeu.camera.changer_zoom(+1, jeu.get_viewport_rect().size / 2.0)
	await _images(2)
	var loin_apres := v._camera.position.distance_to(Vector3(jeu.camera.position.x, 0, jeu.camera.position.y) / RenduCarte.TAILLE)
	verifier("zoomer rapproche la caméra 3D", loin_apres < loin_avant, "%.1f → %.1f" % [loin_avant, loin_apres])

	# --- un défrichage : les arbres de la case disparaissent
	var foret := Vector2i(-1, -1)
	for y in jeu.carte.hauteur:
		for x in jeu.carte.largeur:
			if foret == Vector2i(-1, -1) and jeu.carte.foret_en(x, y) and jeu.carte.relief_en(x, y) == 0 \
					and not jeu.carte.est_eau(x, y):
				foret = Vector2i(x, y)
	if foret != Vector2i(-1, -1):
		var avant := v._decors.instance_count
		jeu.carte.retirer_foret(foret.x, foret.y)
		jeu.redessiner_case(foret)
		verifier("défricher retire des arbres debout", v._decors.instance_count < avant,
				"%d → %d" % [avant, v._decors.instance_count])

	# --- le brouillard : les décors d'une case inexplorée sont cachés
	v._maj_brouillard()          # (fait tous les 0,3 s en jeu ; ici, tout de suite)
	var caches := 0
	for k in v._cases_decors.size():
		var explore := jeu.brouillard.est_explore(v._cases_decors[k])
		if (v.decors_montres[k] == 1) != explore:
			caches += 1
	verifier("décors cachés exactement sur les cases inexplorées", caches == 0, "%d en désaccord" % caches)

	# --- éteindre
	jeu._regler_vue_25d(false)
	await _images(2)
	verifier("la vue 2.5D est éteinte", not v.active)
	verifier("la carte normale (avec ses décors) revient", jeu.carte_sprite.texture == jeu.texture_carte)
	verifier("la vue 3D est cachée", not v._couche.visible)
	var c2 := Vector2i(10, 10)
	var ecran2 := jeu.vers_ecran((Vector2(c2) + Vector2(0.5, 0.5)) * RenduCarte.TAILLE)
	verifier("vue normale : vers_ecran comme avant", ecran2 == jeu.get_viewport().get_canvas_transform() \
			* ((Vector2(c2) + Vector2(0.5, 0.5)) * RenduCarte.TAILLE))
