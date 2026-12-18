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
uniform float water : hint_range(0.0, 1.0) = 0.0;        // acqua liquida: riempie i bacini
uniform float ice : hint_range(0.0, 1.0) = 0.0;          // ghiaccio: scende dalle cime
uniform float lava : hint_range(0.0, 1.0) = 0.0;         // lava: risale dai bacini e dalle crepe
uniform float rain : hint_range(0.0, 1.0) = 0.0;         // pioggia: terre più scure e umide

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

	// Pioggia: le terre emerse si scuriscono e prendono un po' di verde-bruno.
	color = mix(color, color * vec3(0.72, 0.78, 0.7), rain * 0.6);

	// Acqua: riempie il rilievo fino al livello del mare. Più è profonda, più è scura.
	float sea_level = water * 0.95;
	float depth = clamp((sea_level - h) / 0.35, 0.0, 1.0);
	float sea = smoothstep(0.0, 0.03, sea_level - h) * step(0.004, water);
	vec3 sea_color = mix(vec3(0.16, 0.5, 0.62), vec3(0.02, 0.1, 0.3), depth);
	float glint = 0.5 + 0.5 * sin(TIME * 1.3 + noise(p * 3.0) * 9.0);
	sea_color += vec3(0.05, 0.08, 0.1) * glint;
	color = mix(color, sea_color, sea);

	// Ghiaccio: prima le cime, poi tutto, mare compreso.
	float ice_line = 1.0 - ice * 1.6;
	float frozen = smoothstep(ice_line - 0.08, ice_line + 0.08, h + (rock - 0.5) * 0.3) * step(0.004, ice);
	color = mix(color, mix(vec3(0.78, 0.88, 0.96), vec3(0.96, 0.98, 1.0), rock), frozen);

	// Lava: colate dai punti bassi, crosta scura che si spacca.
	float lava_field = noise(p * 1.6 + 11.0) * 0.6 + (1.0 - h) * 0.4;
	float molten = smoothstep(1.0 - lava, 1.0 - lava * 0.6, lava_field) * step(0.01, lava);
	float crust = smoothstep(0.35, 0.65, noise(p * 3.4 + vec3(TIME * 0.04)));
	color = mix(color, mix(vec3(0.9, 0.32, 0.05), vec3(0.08, 0.04, 0.03), crust * 0.85), molten);
	sea *= 1.0 - molten;
	frozen *= 1.0 - molten;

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
	ROUGHNESS = mix(mix(0.7, 0.95, h), 0.18, max(sea, frozen * 0.5));
	SPECULAR = mix(0.3, 0.75, sea);

	vec3 glow = vec3(1.0, 0.35, 0.08) * heat * heat * (0.6 + 0.8 * rock) * 2.2;
	glow += vec3(1.0, 0.45, 0.1) * cracks * (0.4 + heat) * 1.5;
	glow += life_color * life * 0.35 * pulse;
	glow += vec3(0.55, 0.1, 0.8) * corrupt * 0.5 * (0.6 + 0.4 * sin(TIME * 2.0 + rock * 5.0));
	glow += vec3(0.1, 0.5, 0.45) * window * 0.22 * (0.5 + 0.5 * sin(TIME * 1.2 + seed));
	glow += vec3(1.0, 0.42, 0.08) * molten * (1.0 - crust * 0.8) * (1.6 + 0.5 * sin(TIME * 1.7 + rock * 8.0));
	EMISSION = glow;
}
