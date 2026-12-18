shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
// Guscio d'atmosfera attorno a un pianeta: alone sul bordo più nubi procedurali.
// Compatibility (WebGL2): nessuna texture, nessuna lettura dello schermo.

uniform float density : hint_range(0.0, 1.0) = 0.5;     // spessore simulato
uniform vec3 tint : source_color = vec3(0.55, 0.75, 1.0);
uniform float heat : hint_range(0.0, 1.0) = 0.0;         // foschia arancio quando il pianeta scotta
uniform float clouds : hint_range(0.0, 1.0) = 1.0;
uniform float rain : hint_range(0.0, 1.0) = 0.0;         // piogge: nubi più estese e più grigie
uniform float seed = 0.0;
uniform vec3 star_direction = vec3(0.0, 0.0, 1.0);       // verso la stella, in spazio mondo

varying vec3 local_pos;
varying vec3 world_normal;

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
	local_pos = VERTEX;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.2);
	// Fasce di nubi che scorrono lente, più fitte con l'atmosfera densa.
	vec3 p = local_pos * vec3(3.0, 6.0, 3.0) + vec3(TIME * 0.03 + seed, seed, 0.0);
	float n = noise(p) * 0.65 + noise(p * 2.6 + 4.0) * 0.35;
	float cloud = smoothstep(0.78 - 0.3 * density - 0.22 * rain, 0.95 - 0.2 * density - 0.12 * rain, n) * clouds;
	float lit = clamp(dot(normalize(world_normal), normalize(star_direction)) * 0.6 + 0.5, 0.12, 1.0);
	vec3 color = mix(tint, vec3(1.0, 0.55, 0.25), heat * 0.8);
	vec3 cloud_color = mix(vec3(1.0), vec3(1.0, 0.75, 0.55), heat);
	// Dove piove le nubi sono scure e striate.
	float storm = smoothstep(0.55, 0.9, noise(p * 0.7 + 9.0)) * rain;
	cloud_color = mix(cloud_color, vec3(0.5, 0.55, 0.63), storm * 0.8);
	float fade_edge = smoothstep(0.0, 0.25, facing);     // evita il bordo netto sul profilo
	float glow = rim * fade_edge * density * 1.5;
	float veil = cloud * density * 0.75 * (0.4 + 0.6 * facing);
	ALBEDO = (color * glow + cloud_color * veil) / max(glow + veil, 0.001) * (0.35 + 0.75 * lit);
	ALPHA = clamp(glow + veil, 0.0, 0.85);
}
