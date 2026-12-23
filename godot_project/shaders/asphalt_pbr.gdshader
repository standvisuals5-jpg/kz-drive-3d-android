shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 asphalt_color : source_color = vec3(0.11, 0.13, 0.16);
uniform vec3 stripe_color : source_color = vec3(0.96, 0.72, 0.14);
uniform float wetness : hint_range(0.0, 1.0) = 0.22;
uniform float world_scale = 0.12;
uniform bool dashed_z = true;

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
	vec2 micro = UV * vec2(dashed_z ? 18.0 : 280.0, dashed_z ? 280.0 : 18.0);
	float g = noise(micro) * 0.08 - 0.04;
	float macro = noise(UV * vec2(dashed_z ? 4.0 : 48.0, dashed_z ? 48.0 : 4.0));
	float puddle = smoothstep(0.66, 0.80, macro) * wetness;

	vec3 col = asphalt_color + vec3(g) - vec3(puddle * 0.04);

	float coord_across = dashed_z ? UV.x : UV.y;
	float coord_along = dashed_z ? UV.y : UV.x;
	float center_mask = step(abs(coord_across - 0.5), 0.022);
	float double_line = step(abs(coord_across - 0.48), 0.012) + step(abs(coord_across - 0.52), 0.012);
	float dash = step(0.42, fract(coord_along * 22.0));
	float edge_mask = step(abs(coord_across - 0.055), 0.016) + step(abs(coord_across - 0.945), 0.016);

	col = mix(col, stripe_color, clamp((center_mask * dash + double_line * 0.0), 0.0, 1.0));
	col = mix(col, vec3(0.86, 0.89, 0.93), clamp(edge_mask, 0.0, 1.0));

	ALBEDO = col;
	ROUGHNESS = mix(0.76 + g * 0.6, 0.14, puddle);
	METALLIC = mix(0.06, 0.35, puddle);
}
