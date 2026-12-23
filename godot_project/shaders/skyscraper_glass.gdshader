shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 facade_color : source_color = vec3(0.16, 0.21, 0.30);
uniform vec3 frame_color : source_color = vec3(0.08, 0.11, 0.16);
uniform vec3 window_glow_color : source_color = vec3(1.0, 0.84, 0.52);
uniform vec3 cool_glow_color : source_color = vec3(0.46, 0.80, 1.0);
uniform vec2 grid_scale = vec2(6.0, 12.0);
uniform float emission_strength : hint_range(0.0, 3.0) = 0.55;
uniform float glass_roughness : hint_range(0.0, 1.0) = 0.10;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.2, 289.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * grid_scale);
	vec2 f = fract(UV * grid_scale);

	float win = step(0.10, f.x) * step(f.x, 0.90) * step(0.16, f.y) * step(f.y, 0.84);
	float slab = step(f.y, 0.12);
	float rnd = hash21(cell);
	float lit = step(0.38, rnd);
	float warm = step(0.38, hash21(cell + vec2(17.3, 9.1)));
	// Subtle vertical interior curtain gradient
	float blind = smoothstep(0.35, 0.85, f.y) * (0.45 + 0.55 * hash21(cell + vec2(5.4, 21.7)));
	float fresnel = pow(max(1.0 - max(dot(NORMAL, VIEW), 0.0), 0.0), 3.0);

	vec3 glow_col = mix(cool_glow_color, window_glow_color, warm);
	vec3 sky_refl = mix(vec3(0.12, 0.22, 0.36), vec3(0.42, 0.62, 0.86), fresnel);
	vec3 base = mix(facade_color, frame_color, slab * 0.65);
	base = mix(base, sky_refl, win);

	ALBEDO = base;
	METALLIC = mix(0.18, 0.88, win);
	ROUGHNESS = mix(0.62, glass_roughness, win);
	EMISSION = glow_col * win * lit * emission_strength * (0.42 + rnd * 0.62) * (1.0 - blind * 0.28);
}
