shader_type spatial;
render_mode unshaded;
// Superficie della stella. `giant` cresce da 0 a 1 durante il collasso: la stella arrossa.

uniform vec3 star_color : source_color = vec3(1.0, 0.9, 0.65);
uniform float giant : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 1.0;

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
	float n = noise(local_pos * 4.0 + vec3(TIME * 0.2)) * 0.6 + noise(local_pos * 9.0 - vec3(TIME * 0.3)) * 0.4;
	vec3 color = mix(star_color, vec3(1.0, 0.3, 0.1), giant * 0.85);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = color * (0.75 + 0.5 * n) * brightness + color * rim * 0.4;
}
