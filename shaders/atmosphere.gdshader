shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
// Guscio d'atmosfera attorno a un pianeta: l'aria diffonde la luce (azzurra di giorno, rossa al tramonto,
// niente di notte), più nubi procedurali con la loro ombra. Compatibility (WebGL2): nessuna texture.

uniform float density : hint_range(0.0, 1.0) = 0.5;     // spessore simulato
uniform vec3 tint : source_color = vec3(0.55, 0.75, 1.0);
uniform float heat : hint_range(0.0, 1.0) = 0.0;         // foschia arancio quando il pianeta scotta
uniform float clouds : hint_range(0.0, 1.0) = 1.0;
uniform float rain : hint_range(0.0, 1.0) = 0.0;         // piogge: nubi più estese e più grigie
uniform float seed = 0.0;
uniform vec3 star_direction = vec3(0.0, 0.0, 1.0);       // verso la stella, in spazio mondo
uniform vec3 star_color : source_color = vec3(1.0, 0.96, 0.9);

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

float cloud_cover(vec3 p) {
	// Il rumore grosso piega quello fine: le nubi fanno fronti e vortici invece di macchie tonde.
	vec3 warp = vec3(noise(p * 0.9 + 3.0), noise(p * 0.9 + 11.0), noise(p * 0.9 + 19.0)) - 0.5;
	vec3 q = p + warp * 1.3;
	return noise(q) * 0.55 + noise(q * 2.3 + 4.0) * 0.3 + noise(q * 5.1 + 9.0) * 0.15;
}

void vertex() {
	local_pos = VERTEX;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.4);
	float sun = dot(normalize(world_normal), normalize(star_direction));
	float day = smoothstep(-0.25, 0.35, sun);
	// Vicino al confine tra giorno e notte la luce attraversa più aria e arrossa.
	float dusk = exp(-sun * sun * 26.0);

	vec3 p = local_pos * vec3(2.6, 5.2, 2.6) + vec3(TIME * 0.025 + seed, seed, 0.0);
	float lo = 0.7 - 0.14 * density - 0.16 * rain;
	float n = cloud_cover(p);
	float cloud = smoothstep(lo, lo + 0.14, n) * clouds;
	// L'ombra che le nubi fanno su se stesse: dove verso la stella ce ne sono altre, sono più scure.
	float shade = smoothstep(lo, lo + 0.14, cloud_cover(p + normalize(star_direction) * 0.12)) * clouds;
	float storm = smoothstep(0.55, 0.9, noise(p * 0.7 + 9.0)) * rain;

	vec3 air = mix(tint, vec3(1.0, 0.55, 0.25), heat * 0.8);
	air = mix(air, vec3(1.0, 0.45, 0.2), dusk * 0.7);
	vec3 cloud_color = mix(vec3(1.0), vec3(1.0, 0.75, 0.55), heat);
	cloud_color = mix(cloud_color, vec3(0.5, 0.55, 0.63), storm * 0.8);
	cloud_color *= mix(1.0, 0.62, shade * 0.8);
	cloud_color = mix(cloud_color, cloud_color * vec3(1.0, 0.62, 0.42), dusk * 0.8);

	float fade_edge = smoothstep(0.0, 0.22, facing);     // evita il bordo netto sul profilo
	float glow = rim * fade_edge * density * 1.7 * (0.06 + 0.94 * day);
	// Un velo sottile anche al centro del disco, di giorno: l'aria si vede, non solo il bordo.
	glow += density * 0.045 * day * fade_edge;
	float veil = cloud * (0.4 + 0.4 * density) * (0.45 + 0.55 * facing);
	// Di notte le nubi non prendono luce: restano un velo scuro appena accennato, non macchie grigie.
	veil *= mix(0.3, 1.0, day);
	float light = 0.04 + 1.0 * day;
	ALBEDO = (air * glow * (0.6 + 0.6 * day) + cloud_color * veil * light) * star_color / max(glow + veil, 0.001);
	ALPHA = clamp(glow + veil, 0.0, 0.9);
}
