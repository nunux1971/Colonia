// LES EFFETS D'IMAGE (0.19.0, essai « 2.5D ») : appliqués à toute la carte, par-dessus ce
// qui est déjà dessiné (l'image de l'écran, « hint_screen_texture »). L'interface est dans
// un CanvasLayer dessiné APRÈS : elle reste nette et intacte.
//   1. MAQUETTE (tilt-shift) : le haut et le bas de l'écran sont flous, la bande du milieu
//      reste nette — comme une photo de maquette, l'effet des jeux « HD-2D ».
//   2. HALO (bloom) : ce qui est très clair (écume, neige, reflets) rayonne un peu.
//   3. COULEUR : une lumière un peu plus chaude, un peu plus de contraste et de couleur.
//   4. VIGNETTAGE : les coins s'assombrissent doucement, le regard va au centre.
// Le flou ne coûte presque rien : la carte graphique garde l'écran en versions de plus en
// plus petites (mipmaps) ; lire une version plus petite, c'est lire une image floue.

shader_type canvas_item;

// L'écran tel quel (pixels francs) et sa version « mipmap » pour les flous.
uniform sampler2D ecran : hint_screen_texture, filter_nearest;
uniform sampler2D ecran_flou : hint_screen_texture, filter_linear_mipmap;

uniform float force_maquette : hint_range(0.0, 1.0) = 1.0;
uniform float force_halo : hint_range(0.0, 1.0) = 1.0;
uniform float force_couleur : hint_range(0.0, 1.0) = 1.0;
uniform float force_vignette : hint_range(0.0, 1.0) = 1.0;
// La part de la hauteur de l'écran qui reste parfaitement nette, au milieu.
uniform float bande_nette : hint_range(0.0, 1.0) = 0.42;
// Le milieu de la bande nette (0,5 : le milieu de l'écran).
uniform float centre_net : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(ecran, uv).rgb;

	// 1. La maquette : de 0 (net) à 1 (très flou), selon l'écart à la bande nette.
	float ecart = abs(uv.y - centre_net) - bande_nette * 0.5;
	float flou = smoothstep(0.0, 0.5 - bande_nette * 0.5, ecart) * force_maquette;
	if (flou > 0.001) {
		vec3 floue = textureLod(ecran_flou, uv, flou * 2.0).rgb;
		c = mix(c, floue, smoothstep(0.0, 0.35, flou));
	}

	// 2. Le halo : la part très claire d'une version très floue de l'écran, ajoutée.
	if (force_halo > 0.001) {
		vec3 large = textureLod(ecran_flou, uv, 4.0).rgb;
		vec3 clair = max(large - vec3(0.62), vec3(0.0));
		c += clair * 0.55 * force_halo;
	}

	// 3. La couleur : un peu plus chaude, plus contrastée, plus saturée.
	if (force_couleur > 0.001) {
		vec3 chaud = c * vec3(1.05, 1.0, 0.92);
		chaud = (chaud - 0.5) * 1.07 + 0.5;
		float gris = dot(chaud, vec3(0.299, 0.587, 0.114));
		chaud = mix(vec3(gris), chaud, 1.1);
		c = mix(c, chaud, force_couleur);
	}

	// 4. Le vignettage.
	if (force_vignette > 0.001) {
		vec2 d = (uv - vec2(0.5)) * vec2(1.0, 0.85);
		float v = smoothstep(0.78, 0.32, length(d));
		c *= mix(1.0, 0.8 + 0.2 * v, force_vignette);
	}

	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
