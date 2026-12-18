shader_type spatial;
// Un cubetto di pianeta. Tutto lo stato (mari, ghiacci, lava, vita, sgretolamento) si decide
// nel vertex shader, una volta per cubetto: il colore è piatto, come nei voxel.
// Dati per cubetto: COLOR.rgb = direzione dal centro (0..1), COLOR.a = quota 0..1,
// INSTANCE_CUSTOM = (regione, caso, tipo: 0 terreno / 1 acqua, caso 2).

uniform vec3 base_color : source_color = vec3(0.54, 0.5, 0.45);
uniform float level_step = 0.2;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
// Quota del mare, uguale su tutto il pianeta (0 = nessun mare).
uniform float sea_level : hint_range(0.0, 1.0) = 0.0;
// Stato delle 20 regioni della simulazione.
uniform float p_integrity[20];
uniform float p_water[20];
uniform float p_ice[20];
uniform float p_lava[20];
uniform float p_heat[20];
uniform float p_corruption[20];
uniform float p_window[20];
uniform float p_life[20];
// 1 dove la colonia è collegata alla mente collettiva: quelle regioni pulsano insieme.
uniform float p_link[20];
// Zona vista da vicino, coperta dai cubetti fini: qui i cubetti grossi si nascondono.
uniform vec3 patch_dir = vec3(0.0, 1.0, 0.0);
uniform float patch_cos = 2.0;
uniform vec3 p_life_color[20] : source_color;

varying vec3 v_color;
varying vec3 v_glow;
varying float v_rough;

void vertex() {
	int pi = int(INSTANCE_CUSTOM.x + 0.5);
	float rnd = INSTANCE_CUSTOM.y;
	float kind = INSTANCE_CUSTOM.z;
	float rnd2 = INSTANCE_CUSTOM.w;
	vec3 dir = normalize(COLOR.rgb * 2.0 - 1.0);
	float level = COLOR.a;

	float water = p_water[pi];
	float ice = p_ice[pi];
	float lava = p_lava[pi];
	// Dove la regione non ha né acqua né ghiaccio (troppo caldo o senz'aria) il bacino resta asciutto.
	float sea = sea_level * step(0.02, water + ice);
	float frozen_sea = ice / max(water + ice, 0.001);
	float show = 1.0;
	vec3 color;
	vec3 glow = vec3(0.0);
	float rough = 0.9;

	if (kind > 0.5) {
		// Acqua: si vedono solo gli strati in cima al mare.
		show = step(level, sea) * step(sea - level_step * 3.0, level) * step(0.02, sea) * step(lava, 0.5);
		float wave = 0.5 + 0.5 * sin(TIME * 1.2 + rnd * 40.0);
		color = mix(vec3(0.03, 0.2, 0.45), vec3(0.1, 0.42, 0.6), rnd * 0.5 + wave * 0.3);
		rough = 0.2;
		if (rnd2 < frozen_sea) {
			color = mix(vec3(0.75, 0.86, 0.95), vec3(0.95, 0.98, 1.0), rnd);
			rough = 0.5;
		}
	} else {
		// Terreno: pianure più scure, cime più chiare.
		vec3 lowland = base_color * vec3(0.62, 0.6, 0.56);
		vec3 highland = mix(base_color, vec3(0.86, 0.84, 0.8), 0.45);
		color = mix(lowland, highland, smoothstep(0.25, 0.9, level)) * (0.88 + 0.24 * rnd);
		color *= mix(1.0, 0.8, rain * step(sea, level));
		// Fondale e spiagge.
		color = mix(color, color * vec3(0.55, 0.7, 0.8), step(level, sea));
		color = mix(color, vec3(0.78, 0.72, 0.52) * (0.85 + 0.3 * rnd), step(sea, level) * step(level, sea + level_step * 0.8) * step(0.05, water));
		// Vita: parte dalle rive e sale verso l'interno.
		float life = p_life[pi];
		float alive = step(rnd2 + max(0.0, level - sea) * 0.6, life * 1.2) * step(sea, level) * step(0.001, life);
		color = mix(color, p_life_color[pi] * (0.4 + 0.3 * rnd), alive * 0.9);
		glow += p_life_color[pi] * alive * 0.12 * (0.5 + 0.5 * sin(TIME * 2.0 + rnd * 30.0));
		glow += mix(p_life_color[pi], vec3(1.0), 0.4) * alive * p_link[pi] * 0.55 * (0.5 + 0.5 * sin(TIME * 2.5));
		// Finestra di vita aperta: le rive brillano piano.
		glow += vec3(0.2, 0.8, 0.6) * p_window[pi] * 0.1 * step(level, sea + level_step * 2.0) * step(sea, level) * (0.5 + 0.5 * sin(TIME * 1.5 + rnd * 20.0));
		// Ghiaccio: prima le cime, poi tutto.
		float snow = step(1.0 - ice * 1.6, level + (rnd - 0.5) * 0.25) * step(0.01, ice);
		color = mix(color, mix(vec3(0.8, 0.88, 0.96), vec3(0.97, 0.98, 1.0), rnd2), snow);
		rough = mix(rough, 0.55, snow);
		// Corruzione.
		color = mix(color, vec3(0.35, 0.08, 0.5), p_corruption[pi] * 0.8);
		// Lava: sale dai punti bassi; crosta scura che pulsa.
		float molten = step(rnd * 0.45 + level * 0.55, lava * 1.05) * step(0.01, lava);
		float crust = step(0.62, rnd2);
		color = mix(color, mix(vec3(0.85, 0.28, 0.04), vec3(0.1, 0.05, 0.04), crust), molten);
		glow = mix(glow, vec3(1.0, 0.4, 0.07) * (1.0 - crust * 0.85) * (1.5 + 0.6 * sin(TIME * 1.7 + rnd * 50.0)), molten);
		glow += vec3(1.0, 0.3, 0.05) * p_heat[pi] * 0.5 * (1.0 - level);
	}

	// Sgretolamento: con l'integrità che scende i cubetti si sollevano e spariscono.
	float c = fract(rnd * 7.13 + 0.2);
	float gone = smoothstep(0.0, 0.12, c - p_integrity[pi] * 1.15);
	show *= step(dot(dir, patch_dir), patch_cos);
	VERTEX = VERTEX * (1.0 - gone) * show + dir * gone * 1.5;

	v_color = color;
	v_glow = glow;
	v_rough = rough;
}

void fragment() {
	ALBEDO = v_color;
	// Un po' di luce propria: il lato in ombra resta leggibile quando si guarda la superficie.
	EMISSION = v_glow + v_color * 0.22;
	ROUGHNESS = v_rough;
	SPECULAR = 0.35;
}
