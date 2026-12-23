shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 fire_color_a : source_color = vec3(1.0, 0.28, 0.04);
uniform vec3 fire_color_b : source_color = vec3(1.0, 0.84, 0.16);
uniform float speed = 4.0;

void fragment() {
	float stripe = sin((UV.x * 18.0) - TIME * speed * 2.5) * 0.5 + 0.5;
	float pulse = 0.75 + 0.25 * sin(TIME * speed * 3.0);
	ALBEDO = mix(fire_color_a, fire_color_b, stripe) * pulse * 1.4;
}
