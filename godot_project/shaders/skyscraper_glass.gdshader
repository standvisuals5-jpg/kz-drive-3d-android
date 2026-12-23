shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 facade_color : source_color = vec3(0.14, 0.20, 0.30);
uniform vec3 window_glow_color : source_color = vec3(1.0, 0.86, 0.56);
uniform vec3 cool_glow_color : source_color = vec3(0.55, 0.84, 1.0);
uniform vec2 grid_scale = vec2(6.0, 12.0);
uniform float emission_strength : hint_range(0.0, 3.0) = 0.65;
uniform float glass_roughness : hint_range(0.0, 1.0) = 0.12;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.2, 289.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * grid_scale);
	vec2 f = fract(UV * grid_scale);
	float win = step(0.13, f.x) * step(f.x, 0.87) * step(0.18, f.y) * step(f.y, 0.82);
	float rnd = hash21(cell);
	float lit = step(0.36, rnd);
	float warm = step(0.45, hash21(cell + vec2(17.3, 9.1)));
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);

	vec3 glow_col = mix(cool_glow_color, window_glow_color, warm);
	vec3 glass_tint = mix(vec3(0.08, 0.16, 0.28), vec3(0.24, 0.42, 0.62), fresnel);
	vec3 base = mix(facade_color, glass_tint, win);

	ALBEDO = base;
	METALLIC = mix(0.2, 0.82, win);
	ROUGHNESS = mix(0.58, glass_roughness, win);
	EMISSION = glow_col * win * lit * emission_strength * (0.55 + rnd * 0.65);
}
