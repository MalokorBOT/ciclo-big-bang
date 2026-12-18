shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Il mare di un pianeta: una sfera liscia alla quota del liquido, sopra il terreno a cubetti.
// Onde, riflesso della stella, bordo che schiarisce, lastre di ghiaccio. Il mare c'è solo nelle regioni che
// hanno liquido o ghiaccio: lo decide il vertex shader guardando la regione più vicina.
// Compatibility (WebGL2): nessuna texture, nessuna lettura dello schermo.

uniform vec3 liquid_color : source_color = vec3(0.04, 0.22, 0.42);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.5, 0.6);
uniform vec3 centroids[20];
uniform float p_water[20];
uniform float p_ice[20];
uniform float p_lava[20];
uniform float seed = 0.0;

varying vec3 v_local;
varying float v_wet;
varying float v_frozen;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	vec3 dir = normalize(VERTEX);
	float best = -2.0;
	float second = -2.0;
	int pi = 0;
	int pj = 0;
	for (int c = 0; c < 20; c++) {
		float d = dot(dir, centroids[c]);
		if (d > best) {
			second = best;
			pj = pi;
			best = d;
			pi = c;
		} else if (d > second) {
			second = d;
			pj = c;
		}
	}
	// Al confine tra due regioni il mare sfuma dall'una all'altra.
	float blend = clamp(0.5 - (best - second) / 0.14, 0.0, 0.5);
	float wet_a = step(0.02, p_water[pi] + p_ice[pi]) * step(p_lava[pi], 0.5);
	float wet_b = step(0.02, p_water[pj] + p_ice[pj]) * step(p_lava[pj], 0.5);
	v_wet = mix(wet_a, wet_b, blend);
	v_frozen = mix(p_ice[pi] / max(p_water[pi] + p_ice[pi], 0.001), p_ice[pj] / max(p_water[pj] + p_ice[pj], 0.001), blend);
	v_local = VERTEX;
}

void fragment() {
	if (v_wet < 0.5) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);
	// Onde: due strati di rumore che scorrono in versi opposti.
	vec3 p = normalize(v_local);
	float w1 = noise(p * 46.0 + vec3(TIME * 0.35, seed, TIME * 0.2));
	float w2 = noise(p * 110.0 - vec3(TIME * 0.5, TIME * 0.3, seed));
	float wave = w1 * 0.65 + w2 * 0.35;
	// Lastre di ghiaccio: coprono il mare in proporzione a quanto è gelato, con i bordi frastagliati.
	float floe = noise(p * 20.0 + seed) * 0.7 + noise(p * 55.0 + seed * 2.0) * 0.3;
	float ice = smoothstep(0.02, -0.02, floe - v_frozen * 1.05);
	vec3 water = mix(liquid_color, shallow_color, wave * 0.35 + fresnel * 0.5);
	vec3 ice_color = mix(vec3(0.78, 0.87, 0.96), vec3(0.97, 0.98, 1.0), floe);
	ALBEDO = mix(water, ice_color, ice);
	ROUGHNESS = mix(0.12 + 0.2 * wave, 0.6, ice);
	SPECULAR = mix(0.7, 0.4, ice);
	METALLIC = 0.0;
	EMISSION = ALBEDO * 0.1;
	ALPHA = mix(mix(0.72, 0.96, fresnel), 1.0, ice);
}
