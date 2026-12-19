shader_type canvas_item;
// La plancia del gioco da tavolo vista dall'orbita: spazio, atmosfera, mare con onde e i 19 terreni.
// Un solo passaggio a tutto schermo (renderer Compatibility): niente texture, solo rumore.

uniform vec2 rect_size = vec2(390.0, 844.0);
uniform vec2 origin = vec2(195.0, 400.0);
uniform float side = 30.0;
// Il terreno di ogni casella, in griglia 5x5 (q+2, r+2); -1 = mare.
uniform int grid[25];
// La casella bloccata dal Razziatore (indice in griglia, -1 = nessuna).
uniform int raider = -1;
// Il colore dell'alone attorno al pianeta: lo dà il bioma del sistema scelto.
uniform vec3 glow = vec3(0.25, 0.55, 1.0);
// 0 = terreni sul pianeta, 1 = un pianeta in shader dentro ogni casella, 2 = solo la cornice (il pianeta lo disegna la vista).
uniform int style = 0;

const float SQRT3 = 1.7320508;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 19.1) * 0.15;
}

vec3 land(int t, vec2 u, float n) {
	if (t == 0) {
		// Selva: chiome fitte.
		float canopy = smoothstep(0.35, 0.75, noise(u * 11.0));
		return mix(vec3(0.05, 0.22, 0.12), vec3(0.16, 0.46, 0.24), n) * (0.75 + 0.35 * canopy);
	} else if (t == 1) {
		// Prateria: erba pettinata dal vento.
		float wind = noise(vec2(u.x * 3.0 + u.y, u.y * 16.0));
		return mix(vec3(0.34, 0.42, 0.17), vec3(0.58, 0.62, 0.3), n * 0.6 + wind * 0.4);
	} else if (t == 2) {
		// Bassopiano: solchi dorati.
		float rows = 0.5 + 0.5 * sin((u.x * 0.8 + u.y * 0.45) * 34.0 + n * 5.0);
		return mix(vec3(0.5, 0.36, 0.08), vec3(0.86, 0.66, 0.2), 0.35 + 0.45 * rows * n + 0.2 * n);
	} else if (t == 3) {
		// Calanchi: terrazze d'argilla.
		float bands = fract(n * 5.0);
		return mix(vec3(0.42, 0.17, 0.1), vec3(0.78, 0.4, 0.24), n) * (0.78 + 0.3 * smoothstep(0.0, 0.25, bands));
	} else if (t == 4) {
		// Vette: creste e neve.
		float ridge = 1.0 - abs(noise(u * 5.0 + 3.0) - 0.5) * 2.0;
		vec3 rock = mix(vec3(0.2, 0.24, 0.34), vec3(0.46, 0.52, 0.64), n);
		return mix(rock, vec3(0.92, 0.95, 1.0), smoothstep(0.78, 0.95, ridge * (0.6 + 0.5 * n)));
	}
	// Desolazione: roccia spaccata, con brace nelle crepe.
	float crack = smoothstep(0.06, 0.0, abs(noise(u * 6.0 + 11.0) - 0.5));
	vec3 ground = mix(vec3(0.08, 0.08, 0.11), vec3(0.2, 0.19, 0.22), n);
	return ground + vec3(0.9, 0.3, 0.08) * crack * (0.45 + 0.35 * sin(TIME * 1.7 + n * 9.0));
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 u = (px - origin) / side;
	float rd = length(u);

	// Lo spazio, con poche stelle e l'alone dell'atmosfera.
	vec3 col = vec3(0.02, 0.03, 0.07);
	float star = hash(floor(px / 3.0));
	col += vec3(0.8, 0.85, 1.0) * step(0.9965, star) * (0.5 + 0.5 * sin(TIME * 2.0 + star * 90.0));
	col += glow * 0.5 * exp(-max(rd - 5.0, 0.0) * 2.6);

	if (style >= 1) {
		// Spazio profondo con un velo di nebulosa e due cerchi olografici attorno alla plancia.
		col += glow * 0.10 * fbm(u * 0.35 + 4.0) + vec3(0.25, 0.1, 0.4) * 0.08 * fbm(u * 0.5 - 9.0);
		col += vec3(0.35, 0.75, 1.0) * (0.22 * smoothstep(0.025, 0.0, abs(rd - 5.0)) + 0.1 * smoothstep(0.025, 0.0, abs(rd - 5.35)));
		col -= glow * 0.5 * exp(-max(rd - 5.0, 0.0) * 2.6) * 0.85;
	}
	if (rd < 5.0 || style >= 1) {
		// Il mare: più chiaro vicino alla terra, onde che vanno verso la costa.
		float depth = smoothstep(2.6, 4.9, rd);
		vec3 sea = mix(vec3(0.07, 0.42, 0.56), vec3(0.02, 0.1, 0.3), depth);
		float swell = noise(u * 2.6 + vec2(TIME * 0.12, -TIME * 0.08));
		float wave = sin(rd * 11.0 + swell * 6.0 - TIME * 1.3);
		sea += vec3(0.45, 0.7, 0.8) * smoothstep(0.82, 1.0, wave) * (0.4 - 0.3 * depth);
		sea *= 0.82 + 0.3 * swell;
		// Il bordo del pianeta si scurisce e prende il colore dell'aria.
		float rim = smoothstep(4.2, 5.0, rd);
		if (style >= 1) {
			// Nessun pianeta sotto: solo spazio.
		} else if (style == 0) {
			col = mix(sea, glow * 0.9, rim * 0.55) * (1.0 - 0.35 * rim);
		}

		// La casella sotto il punto.
		float fq = u.x * SQRT3 / 3.0 - u.y / 3.0;
		float fr = u.y * 2.0 / 3.0;
		float fs = -fq - fr;
		float rq = round(fq);
		float rr = round(fr);
		float rs = round(fs);
		float dq = abs(rq - fq);
		float dr = abs(rr - fr);
		float ds = abs(rs - fs);
		if (dq > dr && dq > ds) {
			rq = -rr - rs;
		} else if (dr > ds) {
			rr = -rq - rs;
		}
		int iq = int(rq);
		int ir = int(rr);
		if (abs(iq) <= 2 && abs(ir) <= 2 && abs(iq + ir) <= 2) {
			int cell = (iq + 2) + (ir + 2) * 5;
			int t = grid[cell];
			if (t >= 0) {
				vec2 centre = vec2(SQRT3 * (rq + rr * 0.5), 1.5 * rr);
				vec2 a = abs(u - centre);
				float edge = 0.8660254 - max(a.x, a.x * 0.5 + a.y * 0.8660254);
				if (style >= 1) {
					// Cornice olografica e, dentro, un pianeta illuminato dall'alto a sinistra.
					vec3 tile = vec3(0.022, 0.04, 0.085) + glow * 0.025;
					tile += vec3(0.35, 0.75, 1.0) * 0.55 * smoothstep(0.035, 0.0, edge);
					vec2 p = (u - centre) / 0.72;
					float r2 = dot(p, p);
					// Un anello attorno ai mondi dorati.
					if (style == 1 && t == 2) {
						vec2 q = vec2(p.x * 0.94 + p.y * 0.34, (p.y * 0.94 - p.x * 0.34) * 3.2);
						float band = length(q);
						float ring = smoothstep(1.1, 1.16, band) * smoothstep(1.42, 1.36, band);
						if (r2 > 1.0 || p.y * 0.94 - p.x * 0.34 > 0.0) {
							tile = mix(tile, vec3(0.95, 0.8, 0.5) * (0.6 + 0.4 * noise(vec2(band * 30.0, 0.0))), ring * 0.8);
						}
					}
					if (style == 1 && r2 < 1.0) {
						float z = sqrt(1.0 - r2);
						vec2 wrap = p / (1.0 + z) * 2.2 + float(cell) * 3.1 + vec2(TIME * 0.02, 0.0);
						float n1 = fbm(wrap * 3.2);
						vec3 surface = land(t, wrap, n1);
						float lit1 = clamp(dot(vec3(p, z), normalize(vec3(-0.55, -0.6, 0.6))), 0.0, 1.0);
						vec3 air = t == 5 ? vec3(0.9, 0.3, 0.1) : mix(surface, vec3(0.5, 0.75, 1.0), 0.6);
						vec3 ball = surface * (0.12 + 1.15 * lit1) + air * pow(1.0 - z, 3.0) * 0.5 * (0.3 + lit1);
						tile = mix(tile, ball, smoothstep(1.0, 0.94, r2));
					} else if (r2 >= 1.0) {
						tile += glow * 0.3 * exp(-(sqrt(r2) - 1.0) * 14.0);
					}
					if (cell == raider) {
						float grey1 = dot(tile, vec3(0.3, 0.5, 0.2));
						tile = mix(vec3(grey1), vec3(0.55, 0.05, 0.08), 0.3) * 0.65;
					}
					col = mix(col, tile, smoothstep(0.0, 0.02, edge));
					COLOR = vec4(col, 1.0);
				} else {
				vec2 seed = u * 3.2 + float(cell) * 13.7;
				float n = fbm(seed);
				// Luce dall'alto a sinistra: il rilievo si legge.
				float lit = clamp(0.5 + (n - fbm(seed + vec2(0.12, 0.12))) * 4.0, 0.0, 1.0);
				vec3 ground = land(t, u + float(cell) * 3.1, n) * (0.72 + 0.56 * lit);
				// Spiaggia sottile sul bordo, e un solco scuro tra le caselle.
				ground = mix(vec3(0.85, 0.78, 0.55) * 0.8, ground, smoothstep(0.02, 0.09, edge));
				ground *= smoothstep(0.0, 0.035, edge) * 0.5 + 0.5;
				if (cell == raider) {
					float grey = dot(ground, vec3(0.3, 0.5, 0.2));
					ground = mix(vec3(grey), vec3(0.5, 0.05, 0.08), 0.25) * 0.6;
				}
				col = mix(col, ground, smoothstep(0.0, 0.02, edge));
				}
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
