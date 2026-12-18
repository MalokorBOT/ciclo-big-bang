shader_type spatial;
render_mode unshaded;
// Nucleo incandescente di un pianeta, visibile dove le placche si sono staccate.

uniform float heat : hint_range(0.0, 1.0) = 0.5;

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
	float n = noise(local_pos * 5.0 + vec3(0.0, TIME * 0.15, 0.0)) * 0.6 + noise(local_pos * 11.0 - vec3(TIME * 0.1)) * 0.4;
	vec3 cool = vec3(0.55, 0.08, 0.02);
	vec3 hot = vec3(1.0, 0.75, 0.3);
	ALBEDO = mix(cool, hot, clamp(n * 0.8 + heat * 0.6, 0.0, 1.0)) * (0.9 + 0.6 * heat);
}
