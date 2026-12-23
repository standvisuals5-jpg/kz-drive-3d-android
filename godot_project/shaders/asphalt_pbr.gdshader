shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 asphalt_color : source_color = vec3(0.14, 0.16, 0.20);
uniform vec3 stripe_color : source_color = vec3(0.96, 0.68, 0.12);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.68;
uniform float grain_scale = 24.0;
uniform bool dashed_z = true;

float noise2d(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float grain = noise2d(floor(UV * grain_scale * 8.0)) * 0.08 - 0.04;
	vec3 col = asphalt_color + vec3(grain);

	float coord_across = dashed_z ? UV.x : UV.y;
	float coord_along = dashed_z ? UV.y : UV.x;
	float center_mask = step(abs(coord_across - 0.5), 0.025);
	float dash = step(0.45, fract(coord_along * 16.0));
	float edge_mask = step(abs(coord_across - 0.06), 0.015) + step(abs(coord_across - 0.94), 0.015);

	col = mix(col, stripe_color, clamp(center_mask * dash, 0.0, 1.0));
	col = mix(col, vec3(0.88, 0.90, 0.94), clamp(edge_mask, 0.0, 1.0));

	ALBEDO = col;
	ROUGHNESS = roughness_val + grain * 0.5;
	METALLIC = 0.08;
}
