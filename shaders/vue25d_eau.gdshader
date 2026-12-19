// VUE 2.5D : la nappe d'eau. Un voile bleu un peu transparent (on voit dessous la mer
// dessinée de la carte), dont la surface ondule lentement : le soleil y fait des reflets
// qui bougent, que le halo fait briller.

shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// (Presque transparente : les navires et les médaillons dessinés sur la mer restent nets
// sous la nappe ; elle n'apporte que les reflets du soleil qui bougent.)
uniform vec4 couleur : source_color = vec4(0.10, 0.26, 0.52, 0.10);

varying vec3 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = monde.xz;
	float t = TIME;
	// Deux trains de vagues croisés, plus une petite ride.
	float dx = sin(p.x * 2.6 + t * 0.9) * 0.07 + sin((p.x + p.y) * 5.3 - t * 1.4) * 0.03;
	float dz = cos(p.y * 2.2 - t * 0.7) * 0.07 + sin((p.x - p.y) * 4.7 + t * 1.1) * 0.03;
	vec3 n = normalize(vec3(dx, 1.0, dz));
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ALBEDO = couleur.rgb;
	ALPHA = couleur.a;
	ROUGHNESS = 0.12;
	SPECULAR = 0.9;
}
