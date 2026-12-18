shader_type spatial;
render_mode unshaded, cull_back;
// Gigante gassoso o di ghiaccio: fasce di nubi che scorrono a velocità diverse, turbolenze e una grande tempesta.
// Compatibility (WebGL2): nessuna texture, luce della stella calcolata a mano.

uniform vec3 base_color : source_color = vec3(0.85, 0.72, 0.55);
uniform vec3 band_color : source_color = vec3(0.6, 0.42, 0.3);
uniform vec3 storm_color : source_color = vec3(0.8, 0.3, 0.2);
uniform float bands = 9.0;
uniform float turbulence : hint_range(0.0, 1.0) = 0.5;
uniform float seed = 0.0;
uniform float heat : hint_range(0.0, 1.0) = 0.0;       // lato notturno incandescente dei giganti roventi
uniform float life : hint_range(0.0, 1.0) = 0.0;       // esseri che galleggiano tra le nubi
uniform vec3 life_color : source_color = vec3(0.5, 1.0, 0.7);
uniform vec3 star_direction = vec3(0.0, 0.0, 1.0);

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
	vec3 n = normalize(local_pos);
	float lat = n.y;
	// Le fasce si deformano: il vento le piega.
	float warp = (noise(n * 3.0 + vec3(seed, 0.0, TIME * 0.015)) - 0.5) * turbulence;
	float wave = sin((lat + warp * 0.3) * bands * 3.14159 + seed);
	// Ogni fascia scorre in senso opposto alla vicina.
	float drift = TIME * 0.02 * sign(wave);
	float streak = noise(vec3(n.x * 5.0 + drift, lat * 34.0, n.z * 5.0 + drift) + seed);
	float swirl = noise(n * 9.0 + vec3(drift * 2.0, seed, 0.0));
	vec3 color = mix(band_color, base_color, smoothstep(-0.5, 0.5, wave + (swirl - 0.5) * turbulence));
	color *= 0.82 + 0.3 * streak;
	// Grande tempesta ovale.
	float storm_lat = -0.32 + 0.2 * sin(seed * 3.7);
	float lon = atan(n.z, n.x);
	vec2 d = vec2(mod(lon - seed * 1.3 + 3.14159, 6.28318) - 3.14159, (lat - storm_lat) * 2.2);
	float spot = 1.0 - smoothstep(0.1, 0.19, length(d * vec2(0.55, 1.0)));
	color = mix(color, storm_color * (0.8 + 0.4 * swirl), spot * 0.85);
	// Vita: chiazze colorate che seguono le correnti.
	float specks = smoothstep(0.8 - 0.25 * life, 0.9, noise(n * 24.0 + vec3(drift * 4.0, 0.0, seed))) * step(0.01, life);
	color = mix(color, life_color, specks * 0.8);
	// Luce avvolgente: l'atmosfera spessa diffonde la luce oltre il terminatore, e il lato notturno non è nero.
	float lit = clamp(dot(normalize(world_normal), normalize(star_direction)) * 0.75 + 0.25, 0.0, 1.0);
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 glow = vec3(1.0, 0.35, 0.12) * heat * (0.25 + 0.5 * streak);
	ALBEDO = color * (0.16 + 0.84 * pow(lit, 0.8)) * (0.55 + 0.45 * facing) + glow * (1.0 - lit * 0.7);
}
