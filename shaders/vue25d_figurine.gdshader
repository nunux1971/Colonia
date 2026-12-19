// VUE 2.5D (étape 2) : une FIGURINE debout — une colonie, un village, une unité. Elle
// montre exactement son dessin 2D du jeu : la vue 2.5D redessine, hors écran et sur fond
// transparent, seulement les colonies, villages et unités (l'image « figurines ») ; chaque
// figurine en découpe sa zone (« zone », en pixels de carte). Tout ce que le jeu dessine
// y est donc : fanion et lettre des ordres, clignotement de l'unité active, fumées,
// population, drapeaux, saisons…
// Le rectangle fait ENTIÈREMENT face à la caméra (il se penche en arrière, pied posé au
// sol) : bien vertical, il était vu d'en haut et paraissait tassé (à 52° d'inclinaison, il
// ne gardait que 60 % de sa hauteur). Il garde la taille donnée par l'instance (son
// « scale ») et projette l'ombre de sa vraie silhouette.

shader_type spatial;
render_mode cull_disabled;

uniform sampler2D figurines : filter_nearest;
uniform vec2 taille_image;                     // taille de l'image des figurines, en pixels
instance uniform vec4 zone;                    // x, y, largeur, hauteur (pixels de carte)

// L'image vient d'un SubViewport en couleurs sRGB : on la repasse en couleurs linéaires
// (sinon tout ressortirait délavé, comme le sol avant sa correction).
vec3 vers_lineaire(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	float ex = length(MODEL_MATRIX[0].xyz);
	float ey = length(MODEL_MATRIX[1].xyz);
	vec3 droite = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 haut = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 face = normalize(INV_VIEW_MATRIX[2].xyz);
	mat4 monde = mat4(vec4(droite * ex, 0.0), vec4(haut * ey, 0.0), vec4(face, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * monde;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX * mat4(vec4(droite, 0.0), vec4(haut, 0.0), vec4(face, 0.0), vec4(0.0, 0.0, 0.0, 1.0)));
}

void fragment() {
	vec2 uv = (zone.xy + UV * zone.zw) / taille_image;
	vec4 c = texture(figurines, uv);
	ALBEDO = vers_lineaire(c.rgb);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// L'anticrénelage du contour (avec le MSAA de la vue 3D), comme pour les décors.
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = uv * taille_image;
	ROUGHNESS = 1.0;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.65));
}
