shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
// Lampo nel punto d'impatto e onda che si allarga sul pianeta (guscio sferico attorno al pianeta).
// Compatibility (WebGL2): nessuna texture.

uniform vec3 origin = vec3(0.0, 1.0, 0.0);              // direzione del punto colpito, nello spazio della mesh
uniform float progress : hint_range(0.0, 1.0) = 0.0;     // 0 = appena colpito, 1 = finito
uniform vec3 flash_color : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 wave_color : source_color = vec3(1.0, 0.55, 0.2);
uniform float power : hint_range(0.0, 1.0) = 1.0;

varying vec3 local_dir;

void vertex() {
	local_dir = normalize(VERTEX);
}

void fragment() {
	float angle = acos(clamp(dot(normalize(local_dir), normalize(origin)), -1.0, 1.0)) / PI;
	// L'onda parte dal punto colpito e arriva fino al lato opposto, sempre più debole.
	float front = progress * (0.35 + 0.65 * power);
	float ring = smoothstep(0.09, 0.0, abs(angle - front)) * (1.0 - progress) * (1.0 - progress);
	float inside = smoothstep(front, front - 0.25, angle) * 0.18 * (1.0 - progress);
	float core = smoothstep(0.07 + 0.13 * power, 0.0, angle) * pow(1.0 - progress, 3.0) * 2.5;
	// Alone sul bordo: il colpo si capisce anche se cade sul lato nascosto.
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float halo = rim * pow(1.0 - progress, 2.5) * (0.3 + 0.45 * power);
	// Additivo: il colore porta già l'intensità.
	ALBEDO = flash_color * (core + halo * 0.6) + wave_color * (ring * 1.5 + inside + halo * 0.6);
	ALPHA = 1.0;
}
