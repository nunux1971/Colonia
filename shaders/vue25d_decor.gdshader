// VUE 2.5D : un décor de decors.png (arbre, colline, montagne) DEBOUT sur le plateau.
// Le rectangle tourne autour de l'axe vertical pour toujours faire face à la caméra ;
// chaque instance du MultiMesh dit quelle case de la planche montrer (INSTANCE_CUSTOM :
// colonne, ligne) et si elle est visible (troisième valeur : 0 sur une case inexplorée).
// Les pixels transparents sont coupés net : le dessin fait l'ombre de sa vraie silhouette.

shader_type spatial;
render_mode cull_disabled;

uniform sampler2D planche : source_color, filter_nearest;
uniform vec2 cases = vec2(8.0, 10.0);          // decors.png : 8 colonnes, 10 lignes de 48 × 48
uniform vec4 teinte : source_color = vec4(1.0); // la teinte de la saison (CanvasModulate du jeu)

varying vec2 cellule;
varying float visible;

void vertex() {
	cellule = INSTANCE_CUSTOM.xy;
	visible = INSTANCE_CUSTOM.z;
	// Entièrement tourné vers la caméra (penché en arrière, pied au sol) : bien vertical, il
	// était vu d'en haut et paraissait tassé.
	vec3 droite = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 haut = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 face = normalize(INV_VIEW_MATRIX[2].xyz);
	mat4 monde = mat4(vec4(droite, 0.0), vec4(haut, 0.0), vec4(face, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * monde;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	if (visible < 0.5) {
		discard;
	}
	vec2 uv = (cellule + UV) / cases;
	vec4 c = texture(planche, uv);
	ALBEDO = c.rgb * teinte.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// L'anticrénelage du CONTOUR (avec le MSAA de la vue 3D) : le bord découpé du dessin
	// est lissé, l'intérieur reste net, pixel par pixel. (Sans MSAA : sans effet.)
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = uv * vec2(textureSize(planche, 0));
	ROUGHNESS = 1.0;
	// Éclairé surtout comme le sol (normale vers le haut) : pas de face sombre à contre-jour.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.65));
}
