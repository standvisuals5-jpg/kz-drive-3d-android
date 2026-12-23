shader_type spatial;
render_mode unshaded;

uniform vec3 neon_color : source_color = vec3(0.08, 0.92, 1.0);
uniform float pulse_speed = 2.4;
uniform float intensity = 1.65;

void fragment() {
	float pulse = 0.75 + 0.25 * sin(TIME * pulse_speed + UV.x * 6.283);
	ALBEDO = neon_color * intensity * pulse;
}
