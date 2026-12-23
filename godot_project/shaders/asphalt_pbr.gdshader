shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 asphalt_color : source_color = vec3(0.11, 0.12, 0.15);
uniform vec3 stripe_color : source_color = vec3(0.98, 0.78, 0.18);
uniform float wetness : hint_range(0.0, 1.0) = 0.26;
uniform bool dashed_z = true;
uniform bool is_intersection = false;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv_grain = is_intersection ? UV * 34.0 : (UV * vec2(dashed_z ? 24.0 : 320.0, dashed_z ? 320.0 : 24.0));
	float g = (noise(uv_grain) * 0.6 + noise(uv_grain * 2.6) * 0.4) * 0.075 - 0.038;
	vec2 uv_macro = is_intersection ? UV * 6.0 : (UV * vec2(dashed_z ? 4.5 : 54.0, dashed_z ? 54.0 : 4.5));
	float macro = noise(uv_macro);
	float puddle = smoothstep(0.65, 0.80, macro) * wetness;

	vec3 col = asphalt_color + vec3(g) - vec3(puddle * 0.045);

	if (is_intersection) {
		// Clean crosswalk zebra stripes on all 4 edges
		float edge_x = step(UV.x, 0.14) + step(0.86, UV.x);
		float edge_y = step(UV.y, 0.14) + step(0.86, UV.y);
		float sx = step(0.42, fract(UV.y * 8.0)) * edge_x;
		float sy = step(0.42, fract(UV.x * 8.0)) * edge_y;
		float zmask = clamp(sx + sy, 0.0, 1.0) * (1.0 - edge_x * edge_y);
		col = mix(col, vec3(0.88, 0.90, 0.93), zmask * 0.92);
	} else {
		float across = dashed_z ? UV.x : UV.y;
		float along = dashed_z ? UV.y : UV.x;
		// Subtle darker tire tracks in each lane
		float track_l = exp(-pow((across - 0.28) * 11.0, 2.0));
		float track_r = exp(-pow((across - 0.72) * 11.0, 2.0));
		col -= vec3((track_l + track_r) * 0.024);

		// Crisp double yellow center or dashed line + white side lines
		float center_l = step(abs(across - 0.478), 0.011);
		float center_r = step(abs(across - 0.522), 0.011);
		float dash = step(0.46, fract(along * 26.0));
		float edge_w = step(abs(across - 0.048), 0.016) + step(abs(across - 0.952), 0.016);
		float lane_dash = (step(abs(across - 0.26), 0.008) + step(abs(across - 0.74), 0.008)) * step(0.62, fract(along * 26.0));

		col = mix(col, stripe_color, clamp((center_l + center_r) * (0.45 + dash * 0.55), 0.0, 1.0) * 0.92);
		col = mix(col, vec3(0.86, 0.89, 0.94), clamp(edge_w + lane_dash * 0.55, 0.0, 1.0) * 0.88);
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.78 + g * 0.7, 0.12, puddle);
	METALLIC = mix(0.05, 0.42, puddle);
}
