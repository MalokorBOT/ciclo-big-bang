shader_type spatial;
// Placca di un pianeta. Scritto per il renderer Compatibility (WebGL2): nessuna texture,
// nessuna trasparenza. Tutto l'aspetto deriva dai numeri della simulazione.

uniform vec3 base_color : source_color = vec3(0.5, 0.45, 0.4);
uniform float integrity : hint_range(0.0, 1.0) = 1.0;    // 1 = intatta, 0 = sul punto di staccarsi
uniform float heat : hint_range(0.0, 1.0) = 0.0;         // incandescenza
uniform float corruption : hint_range(0.0, 1.0) = 0.0;   // erosione dell'AI
uniform float window : hint_range(0.0, 1.0) = 0.0;       // finestra di vita aperta
uniform float life_amount : hint_range(0.0, 1.0) = 0.0;  // biomassa della colonia
uniform vec3 life_color : source_color = vec3(0.2, 0.9, 0.5);
uniform float life_pulse = 1.5;
uniform float seed = 0.0;

varying vec3 local_pos;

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
}

void fragment() {
	vec3 p = local_pos * 4.0 + vec3(seed);
	float rock = noise(p) * 0.6 + noise(p * 2.7) * 0.4;
	// Rilievo della mesh: 0 nei bacini, 1 sulle cime. Con le placche lisce resta a metà.
	float h = clamp((length(local_pos) - 0.985) / 0.06, 0.0, 1.0);
	vec3 lowland = base_color * vec3(0.62, 0.64, 0.72);
	vec3 highland = mix(base_color, vec3(0.86, 0.82, 0.76), 0.45);
	vec3 color = mix(lowland, highland, smoothstep(0.15, 0.85, h + (rock - 0.5) * 0.25)) * (0.8 + 0.4 * rock);

	// Crepe: compaiono man mano che l'integrità cala.
	float crack_noise = abs(noise(p * 1.8 + 7.0) - 0.5) * 2.0;
	float cracks = (1.0 - smoothstep(0.0, 0.12 + 0.25 * (1.0 - integrity), crack_noise)) * (1.0 - integrity);
	color = mix(color, vec3(0.03, 0.02, 0.02), cracks * 0.85);

	// Vita: macchie del colore del genoma che pulsano.
	float patch_noise = noise(p * 1.3 + 3.0);
	// La vita parte dai bacini e sale: le cime restano spoglie più a lungo.
	float life_field = clamp(patch_noise + (0.5 - h) * 0.35, 0.0, 1.0);
	float life = smoothstep(1.0 - life_amount, 1.0 - life_amount * 0.55, life_field) * step(0.001, life_amount);
	float pulse = 0.75 + 0.25 * sin(TIME * life_pulse + patch_noise * 6.0);
	color = mix(color, life_color * pulse, life * 0.85);

	// Corruzione dell'AI: vene scure violacee che avanzano.
	float veins = 1.0 - smoothstep(0.0, 0.1 + 0.5 * corruption, abs(noise(p * 2.2 - TIME * 0.05) - 0.5) * 2.0);
	float corrupt = clamp(veins * corruption * 1.6 + corruption * 0.35, 0.0, 1.0);
	color = mix(color, vec3(0.16, 0.02, 0.22), corrupt);

	ALBEDO = color;
	ROUGHNESS = mix(0.7, 0.95, h);

	vec3 glow = vec3(1.0, 0.35, 0.08) * heat * heat * (0.6 + 0.8 * rock) * 2.2;
	glow += vec3(1.0, 0.45, 0.1) * cracks * (0.4 + heat) * 1.5;
	glow += life_color * life * 0.35 * pulse;
	glow += vec3(0.55, 0.1, 0.8) * corrupt * 0.5 * (0.6 + 0.4 * sin(TIME * 2.0 + rock * 5.0));
	glow += vec3(0.1, 0.5, 0.45) * window * 0.22 * (0.5 + 0.5 * sin(TIME * 1.2 + seed));
	EMISSION = glow;
}
