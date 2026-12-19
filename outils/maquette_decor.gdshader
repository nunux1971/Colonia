// MAQUETTE 2.5D : un décor de decors.png (arbre, colline, montagne) DEBOUT sur le plateau.
// Le rectangle tourne autour de l'axe vertical pour toujours faire face à la caméra (comme
// les personnages des jeux « HD-2D ») ; chaque instance du MultiMesh dit quelle case de la
// planche montrer (INSTANCE_CUSTOM : colonne, ligne). Les pixels transparents sont coupés
// net (alpha scissor) : le dessin projette donc l'ombre de sa vraie silhouette.

shader_type spatial;
render_mode cull_disabled;

uniform sampler2D planche : source_color, filter_nearest;
uniform vec2 cases = vec2(8.0, 10.0);     // decors.png : 8 colonnes, 10 lignes de 48 × 48

varying vec2 cellule;

void vertex() {
	cellule = INSTANCE_CUSTOM.xy;
	// Tourné vers la caméra autour de la verticale seulement : le dessin reste debout.
	vec3 droite = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 haut = vec3(0.0, 1.0, 0.0);
	vec3 face = cross(droite, haut);
	mat4 monde = mat4(vec4(droite, 0.0), vec4(haut, 0.0), vec4(face, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * monde;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(planche, (cellule + UV) / cases);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	// Éclairé surtout comme le sol (normale vers le haut) : pas de face sombre à contre-jour.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.65));
}
