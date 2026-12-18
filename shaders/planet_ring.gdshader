shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
// Anelli: polvere e ghiaccio in fasce concentriche con divisioni vuote. UV.x = 0 bordo interno, 1 bordo esterno.

uniform vec3 tint : source_color = vec3(0.85, 0.8, 0.7);
uniform float seed = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.8;

float hash1(float x) {
	return fract(sin(x * 127.1 + seed) * 43758.5453);
}

float bands(float r) {
	float i = floor(r);
	float f = fract(r);
	return mix(hash1(i), hash1(i + 1.0), smoothstep(0.0, 1.0, f));
}

void fragment() {
	float r = UV.x;
	float coarse = bands(r * 9.0);
	float fine = bands(r * 46.0);
	float density = smoothstep(0.25, 0.6, coarse) * (0.55 + 0.45 * fine);
	float edge = smoothstep(0.0, 0.06, r) * (1.0 - smoothstep(0.92, 1.0, r));
	ALBEDO = tint * (0.7 + 0.5 * fine);
	ALPHA = density * edge * opacity;
}
