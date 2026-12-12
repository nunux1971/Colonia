// La CARTE VIVANTE : trois effets dessinés par-dessus l'image fixe de la carte.
//   1. la HOULE : de longues ondulations claires et sombres qui avancent lentement sur l'eau ;
//   2. l'ÉCUME : une frange blanche qui va et vient le long des côtes ;
//   3. les OMBRES DE NUAGES : de grandes taches sombres qui glissent sur toute la carte.
//
// Comme pour le brouillard, la texture est minuscule (1 pixel par case) et agrandie avec
// un filtrage LINÉAIRE. Son canal vert vaut 1 sur la terre, 0,5 sur l'eau qui touche la
// terre, 0 au large : la valeur lissée dit donc « à quelle distance de la côte » on est.
// Tout est tramé (Bayer 4 × 4) et calé sur les pixels ×2 des tuiles : ça reste du pixel art.

shader_type canvas_item;

uniform float taille_case = 32.0;
// Force de chaque effet (0 = éteint).
uniform float force_houle = 1.0;
uniform float force_ecume = 1.0;
uniform float force_nuages = 1.0;

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x),
			mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Plusieurs bruits superposés (gros + moyens + petits) : des formes de nuages.
float nuages(vec2 p) {
	return bruit(p) * 0.55 + bruit(p * 2.1) * 0.3 + bruit(p * 4.3) * 0.15;
}

void fragment() {
	// Le point, en « gros pixels » de 2 × 2 (la taille d'un pixel des tuiles).
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE * taille_case / 2.0);
	vec2 p = pixel * 2.0;
	int i = int(mod(pixel.x, 4.0)) + int(mod(pixel.y, 4.0)) * 4;
	float seuil = (BAYER[i] + 0.5) / 16.0;
	float terre = texture(TEXTURE, UV).g;       // 0 au large … 0,5 près des côtes … 1 à terre
	float t = TIME;
	vec4 c = vec4(0.0);

	// 3. Les ombres de nuages (en premier : elles sont « sous » l'écume et la houle claire).
	float n = nuages(p / 220.0 + vec2(t * 0.010, t * 0.004));
	float ombre = smoothstep(0.58, 0.72, n) * 0.16 * force_nuages;
	if (ombre > seuil * 0.16) {
		c = vec4(0.02, 0.03, 0.10, ombre + 0.04);
	}

	if (terre < 0.72) {
		// 1. La houle : des bandes obliques, déformées par un bruit, qui avancent.
		float onde = sin(p.x * 0.045 + p.y * 0.09 + t * 0.9 + bruit(p / 60.0) * 6.0);
		float large = 1.0 - smoothstep(0.3, 0.6, terre);     // plus calme près du rivage
		if (onde > 0.93 && seuil < 0.55 * large * force_houle) {
			c = vec4(0.80, 0.90, 1.0, 0.13);
		} else if (onde < -0.95 && seuil < 0.45 * large * force_houle) {
			c = vec4(0.0, 0.05, 0.18, 0.10);
		}
		// 2. L'écume : une frange à une certaine « distance » de la terre, qui avance et
		// recule doucement (le ressac), plus ou moins large selon l'endroit.
		float ressac = 0.62 + 0.05 * sin(t * 1.3 + bruit(p / 18.0) * 5.0);
		float frange = 1.0 - smoothstep(0.0, 0.05, abs(terre - ressac));
		if (frange * force_ecume > seuil + 0.15) {
			c = vec4(0.95, 0.98, 1.0, 0.55);
		}
	}
	COLOR = c;
}
