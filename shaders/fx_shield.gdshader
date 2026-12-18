shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
// Scudo attorno a un pianeta protetto: bolla con bordo luminoso e una trama che scorre.
// Compatibility (WebGL2): nessuna texture.

uniform vec3 tint : source_color = vec3(1.0, 0.85, 0.35);
uniform float strength : hint_range(0.0, 1.0) = 1.0;    // 0 = spento
uniform float pulse : hint_range(0.0, 1.0) = 0.0;       // lampo all'accensione

varying vec3 local_dir;

void vertex() {
	local_dir = normalize(VERTEX);
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.5);
	// Trama a celle: due fasci di linee incrociate sulla sfera.
	vec3 d = normalize(local_dir);
	float a = abs(fract((d.y + d.x * 0.6) * 5.0 + TIME * 0.08) - 0.5);
	float b = abs(fract((d.y - d.x * 0.6 + d.z * 0.5) * 5.0 - TIME * 0.06) - 0.5);
	float c = abs(fract(d.z * 5.0 + d.x * 2.0) - 0.5);
	float cells = smoothstep(0.06, 0.0, min(a, min(b, c)));
	float glow = rim * 0.9 + cells * (0.12 + 0.3 * rim) + 0.05 + pulse * 0.6;
	ALBEDO = mix(tint, vec3(1.0), pulse * 0.6);
	ALPHA = clamp(glow * strength, 0.0, 1.0);
}
