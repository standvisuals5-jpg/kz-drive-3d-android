shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 facade_color : source_color = vec3(0.18, 0.25, 0.36);
uniform vec3 window_glow_color : source_color = vec3(1.0, 0.88, 0.55);
uniform vec2 grid_scale = vec2(6.0, 10.0);
uniform float emission_strength : hint_range(0.0, 3.0) = 0.85;
uniform float glass_roughness : hint_range(0.0, 1.0) = 0.18;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.2, 289.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * grid_scale);
	vec2 f = fract(UV * grid_scale);
	float win = step(0.14, f.x) * step(f.x, 0.86) * step(0.18, f.y) * step(f.y, 0.82);
	float lit = step(0.32, hash21(cell));
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);

	vec3 base = mix(facade_color, facade_color * 0.6 + vec3(0.12, 0.22, 0.34), win);
	base += vec3(0.15, 0.28, 0.45) * fresnel * win;

	ALBEDO = base;
	METALLIC = mix(0.15, 0.72, win);
	ROUGHNESS = mix(0.62, glass_roughness, win);
	EMISSION = window_glow_color * win * lit * emission_strength;
}
