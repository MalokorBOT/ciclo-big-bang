shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Onda di luce piatta che si allarga (anello: UV.x = 0 bordo interno, 1 bordo esterno).

uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.45);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// Fronte netto verso l'esterno, coda morbida verso l'interno.
	float shape = pow(UV.x, 2.5) * smoothstep(1.0, 0.9, UV.x);
	ALBEDO = tint;
	ALPHA = clamp(shape * opacity, 0.0, 1.0);
}
