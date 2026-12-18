shader_type spatial;
// Terreno di un pianeta di cubetti: una mesh sola con le facce visibili.
// Lo stato del cubetto (ghiacci, lava, vita, sgretolamento) si decide nel vertex shader, una volta per
// vertice; la luce si calcola per punto, con la normale ammorbidita verso quella della sfera.
// Dati per vertice: CUSTOM0 = (quota 0..1, regione, caso, caso 2), CUSTOM1 = centro del cubetto.

uniform vec3 base_color : source_color = vec3(0.54, 0.5, 0.45);
uniform float level_step = 0.2;
uniform float voxel_size = 0.05;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
// Quota del mare, uguale su tutto il pianeta (0 = nessun mare).
uniform float sea_level : hint_range(0.0, 1.0) = 0.0;
// Colore del liquido: tinge il fondale.
uniform vec3 liquid_color : source_color = vec3(0.04, 0.22, 0.42);
// Raggio della superficie del mare (la sfera liscia disegnata a parte).
uniform float sea_radius = 0.0;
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
varying float v_metal;

void vertex() {
	float level = CUSTOM0.x;
	int pi = int(CUSTOM0.y + 0.5);
	float rnd = CUSTOM0.z;
	float rnd2 = CUSTOM0.w;
	vec3 centre = CUSTOM1.xyz;
	vec3 dir = normalize(centre);
	// Faccia in cima (1) o parete di un gradino (0).
	float top = smoothstep(0.3, 0.8, dot(NORMAL, dir));

	float water = p_water[pi];
	float ice = p_ice[pi];
	float lava = p_lava[pi];
	// Dove la regione non ha né liquido né ghiaccio (troppo caldo o senz'aria) il bacino resta asciutto.
	float sea = sea_level * step(0.02, water + ice);
	float above = step(sea, level);
	float depth = clamp((sea - level) / 0.35, 0.0, 1.0);

	// Roccia: pianure scure, cime chiare; le pareti dei gradini mostrano la roccia nuda, più scura.
	vec3 lowland = base_color * vec3(0.6, 0.58, 0.55);
	vec3 highland = mix(base_color, vec3(0.82, 0.8, 0.77), 0.5);
	vec3 color = mix(lowland, highland, smoothstep(0.3, 0.92, level)) * (0.9 + 0.2 * rnd);
	color *= mix(0.72, 1.0, top);
	color *= mix(1.0, 0.8, rain * above);
	float rough = 0.92;
	float metal = 0.0;
	vec3 glow = vec3(0.0);

	// Fondale: prende il colore del liquido e scurisce con la profondità.
	color = mix(color, mix(color * 0.8 + liquid_color * 0.35, liquid_color * 0.35, depth), 1.0 - above);
	// Spiagge: una fascia chiara di sabbia sopra la riva.
	float shore = above * (1.0 - smoothstep(sea, sea + level_step * 1.3, level)) * step(0.05, water) * step(0.02, sea);
	color = mix(color, vec3(0.8, 0.74, 0.55) * (0.88 + 0.24 * rnd), shore * top);

	// Vita: parte dalle rive e sale verso l'interno; copre le cime dei gradini più delle pareti.
	float life = p_life[pi];
	float alive = step(rnd2 + max(0.0, level - sea) * 0.6, life * 1.2) * above * step(0.001, life);
	vec3 life_color = p_life_color[pi];
	color = mix(color, life_color * (0.34 + 0.3 * rnd) * mix(0.75, 1.0, top), alive * mix(0.55, 0.92, top));
	glow += life_color * alive * 0.1 * (0.5 + 0.5 * sin(TIME * 2.0 + rnd * 30.0));
	glow += mix(life_color, vec3(1.0), 0.4) * alive * p_link[pi] * 0.5 * (0.5 + 0.5 * sin(TIME * 2.5));
	// Finestra di vita aperta: le rive brillano piano.
	glow += vec3(0.2, 0.8, 0.6) * p_window[pi] * 0.1 * step(level, sea + level_step * 2.0) * above * (0.5 + 0.5 * sin(TIME * 1.5 + rnd * 20.0));

	// Neve e ghiaccio: prima le cime, poi tutto. Sulle pareti ripide ne resta meno.
	float snow = step(1.0 - ice * 1.6, level + (rnd - 0.5) * 0.25 - (1.0 - top) * 0.12) * step(0.01, ice);
	color = mix(color, mix(vec3(0.78, 0.86, 0.95), vec3(0.97, 0.98, 1.0), rnd2), snow);
	rough = mix(rough, 0.45, snow);

	// Corruzione.
	color = mix(color, vec3(0.35, 0.08, 0.5), p_corruption[pi] * 0.8);

	// Lava: sale dai punti bassi; crosta scura che si crepa e pulsa.
	float molten = step(rnd * 0.45 + level * 0.55, lava * 1.05) * step(0.01, lava);
	float crust = step(0.6, rnd2);
	color = mix(color, mix(vec3(0.8, 0.25, 0.04), vec3(0.09, 0.05, 0.04), crust), molten);
	rough = mix(rough, mix(0.5, 0.85, crust), molten);
	glow = mix(glow, vec3(1.0, 0.38, 0.06) * (1.0 - crust * 0.85) * (1.5 + 0.6 * sin(TIME * 1.7 + rnd * 50.0)), molten);
	glow += vec3(1.0, 0.3, 0.05) * p_heat[pi] * 0.5 * (1.0 - level);

	// Sgretolamento: con l'integrità che scende i cubetti si sollevano e spariscono.
	float c = fract(rnd * 7.13 + 0.2);
	float gone = smoothstep(0.0, 0.12, c - p_integrity[pi] * 1.15);
	float show = step(dot(dir, patch_dir), patch_cos);
	VERTEX = centre + (VERTEX - centre) * (1.0 - gone) * show + dir * gone * 1.5 * voxel_size;
	// Gli spigoli dei cubetti sommersi non bucano la superficie del mare: restano appena sotto.
	float under = (1.0 - above) * step(0.02, sea);
	VERTEX *= mix(1.0, min(1.0, (sea_radius - 0.15 * voxel_size) / max(length(VERTEX), 0.001)), under);
	// La luce segue un po' la sfera e un po' la faccia: il pianeta resta tondo e i gradini si leggono.
	NORMAL = normalize(mix(NORMAL, dir, 0.45));

	v_color = color;
	v_glow = glow;
	v_rough = rough;
	v_metal = metal;
}

void fragment() {
	ALBEDO = v_color;
	// Un filo di luce propria: il lato in ombra resta leggibile quando si guarda la superficie.
	EMISSION = v_glow + v_color * 0.2;
	ROUGHNESS = v_rough;
	METALLIC = v_metal;
	SPECULAR = 0.3;
}
