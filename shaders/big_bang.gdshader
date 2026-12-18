shader_type canvas_item;
// Transizione del Big Bang a tutto schermo: lampo bianco che si apre in un anello.
// progress: 0 = schermo bianco, 1 = finito (trasparente).

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.95, 0.85);

void fragment() {
	vec2 centered = UV - vec2(0.5);
	centered.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float dist = length(centered);
	float radius = progress * 1.6;
	float ring = 1.0 - smoothstep(0.0, 0.25, abs(dist - radius));
	float inside = (1.0 - smoothstep(radius - 0.05, radius, dist)) * (1.0 - progress) * (1.0 - progress);
	float flash = 1.0 - smoothstep(0.0, 0.25, progress);
	float alpha = clamp(flash + ring * (1.0 - progress) + inside * 0.8, 0.0, 1.0);
	COLOR = vec4(flash_color, alpha);
}
