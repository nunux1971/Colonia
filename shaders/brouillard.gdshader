// Shader du BROUILLARD DE GUERRE.
//
// Un shader est un petit programme exécuté par la carte graphique pour CHAQUE pixel
// affiché. Ici il décide, pixel par pixel, si le brouillard est opaque ou transparent.
//
// L'astuce : la texture du nœud Brouillard est minuscule (1 pixel par case de la carte :
// blanc = case explorée, noir = inexplorée) et elle est agrandie ×32 avec un filtrage
// LINÉAIRE. Entre une case explorée et une case inexplorée, on obtient donc un dégradé.
// Ce dégradé est ensuite transformé en TRAMAGE (motif de Bayer 4 × 4), comme dans les
// jeux VGA : un bord en damier au lieu d'un flou ou d'un carré noir.

shader_type canvas_item;

// « uniform » : un réglage modifiable depuis l'inspecteur ou depuis un script.
// source_color : Godot affiche un sélecteur de couleur dans l'inspecteur.
uniform vec4 couleur : source_color = vec4(0.03, 0.04, 0.06, 1.0);
// Taille d'une case en pixels de carte (pour que le tramage suive les pixels des tuiles).
uniform float taille_case = 32.0;
// Largeur de la zone tramée (0.5 = toute la case, 0.1 = bord très fin).
uniform float largeur_bord = 0.42;
// Force des irrégularités du bord (0 = bord régulier qui suit le quadrillage).
uniform float irregularite = 0.16;

// Matrice de Bayer 4 × 4 : l'ordre dans lequel les pixels « s'allument » quand on
// passe progressivement du transparent à l'opaque. Valeurs de 0 à 15.
const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

// Un « hasard » toujours le même pour un même point (un hachage de ses coordonnées).
float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Un bruit doux : du hasard sur une grille, lissé entre les nœuds (bruit de valeur).
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x),
			mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// Coordonnées de ce point en pixels de carte (TEXTURE_PIXEL_SIZE = 1 / taille de la texture).
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE * taille_case);
	// Valeur lissée entre 0 (inexploré) et 1 (exploré) à cet endroit de la carte…
	float explore = texture(TEXTURE, UV).r;
	// … déformée par un bruit (des « nuages » de 12 et 5 pixels) : le bord du brouillard
	// ondule au lieu de suivre le quadrillage des cases.
	float b = bruit(pixel / 12.0) * 0.65 + bruit(pixel / 5.0) * 0.35;
	explore += (b - 0.5) * 2.0 * irregularite;
	float v = smoothstep(0.5 - largeur_bord, 0.5 + largeur_bord, explore);

	int i = int(mod(pixel.x, 4.0)) + int(mod(pixel.y, 4.0)) * 4;
	float seuil = (BAYER[i] + 0.5) / 16.0;

	COLOR = couleur;
	// Deux paliers, comme une brume : au cœur du brouillard, opaque ; sur le bord, un
	// voile à moitié transparent, tramé ; côté exploré, rien.
	if (v < seuil * 0.55) {
		COLOR.a = couleur.a;
	} else if (v < seuil) {
		COLOR.a = couleur.a * 0.55;
	} else {
		COLOR.a = 0.0;
	}
}
