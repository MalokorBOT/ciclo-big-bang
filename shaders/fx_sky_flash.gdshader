shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never;
// Supernova vicina: il cielo si accende da una direzione (sfera grande attorno alla camera, vista da dentro).

uniform vec3 direction = vec3(0.0, 0.0, -1.0);          // da dove arriva la luce, nello spazio della mesh
uniform vec3 tint : source_color = vec3(0.7, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;       // lampo che riempie il cielo
uniform float point : hint_range(0.0, 1.0) = 0.0;        // la stella che esplode, visibile come punto

varying vec3 local_dir;

void vertex() {
	local_dir = normalize(VERTEX);
}

void fragment() {
	float d = dot(normalize(local_dir), normalize(direction));
	float near = max(d, 0.0);
	float wash = amount * (0.22 + 0.5 * pow(d * 0.5 + 0.5, 2.0) + 1.2 * pow(near, 6.0));
	float star = point * (pow(near, 900.0) * 3.0 + pow(near, 60.0) * 0.5);
	ALBEDO = mix(tint, vec3(1.0), clamp(pow(near, 20.0) * amount + star, 0.0, 1.0));
	ALPHA = clamp(wash + star, 0.0, 1.0);
}
