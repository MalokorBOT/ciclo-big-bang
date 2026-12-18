shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Coda di una cometa, scia di un asteroide o aria strappata a un pianeta.
// La mesh è un cono lungo 1 sull'asse Y: stretto alla testa (y = -0.5), largo in fondo (y = 0.5).
// Compatibility (WebGL2): nessuna texture.

uniform vec3 tint : source_color = vec3(0.6, 0.85, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform float head_fade : hint_range(0.01, 0.5) = 0.05;   // quanto in fretta compare partendo dalla testa

varying float along;
varying float around;

void vertex() {
	along = VERTEX.y + 0.5;
	around = atan(VERTEX.z, VERTEX.x);
}

void fragment() {
	// Filamenti che scorrono verso il fondo della coda.
	float streak = 0.6 + 0.4 * sin(around * 5.0 + seed + along * 9.0 - TIME * 6.0);
	float body = pow(1.0 - along, 1.6) * smoothstep(0.0, head_fade, along);
	// Bordi morbidi: di taglio il cono sfuma invece di finire netto.
	body *= smoothstep(0.0, 0.55, abs(dot(normalize(NORMAL), normalize(VIEW))));
	ALBEDO = mix(tint, vec3(1.0), pow(1.0 - along, 6.0));
	ALPHA = clamp(body * streak * opacity, 0.0, 1.0);
}
