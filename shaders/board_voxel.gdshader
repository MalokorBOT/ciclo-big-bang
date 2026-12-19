shader_type spatial;
// I cubetti di una casella della plancia. Colore dal vertice; alfa < 1 nel colore = ornamento che oscilla
// (chiome, spighe, cristalli). glow: casella uscita col dado o da scegliere; dim: bloccata dal Razziatore.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform float glow = 0.0;
uniform float dim = 0.0;
uniform float fade = 1.0;

varying float sway;

void vertex() {
	sway = 1.0 - COLOR.a;
	if (sway > 0.01) {
		float t = TIME * 1.8 + (MODEL_MATRIX[3].x + VERTEX.x) * 3.0 + (MODEL_MATRIX[3].z + VERTEX.z) * 2.0;
		VERTEX.x += sin(t) * 0.012 * sway * max(VERTEX.y - 0.2, 0.0) * 6.0;
		VERTEX.z += cos(t * 0.8) * 0.01 * sway * max(VERTEX.y - 0.2, 0.0) * 6.0;
	}
}

void fragment() {
	vec3 base = COLOR.rgb;
	base = mix(base, vec3(1.0, 0.92, 0.6), glow * 0.45);
	base *= 1.0 - dim;
	ALBEDO = base;
	EMISSION = base * (0.03 + glow * 0.5);
	ROUGHNESS = 0.9;
}
