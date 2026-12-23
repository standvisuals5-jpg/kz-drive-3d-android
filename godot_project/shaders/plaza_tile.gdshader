shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 tile_a : source_color = vec3(0.68, 0.70, 0.73);
uniform vec3 tile_b : source_color = vec3(0.58, 0.61, 0.66);
uniform vec3 grout_color : source_color = vec3(0.36, 0.39, 0.44);
uniform vec2 scale_uv = vec2(12.0, 12.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.2, 289.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * scale_uv;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float grout = step(0.05, f.x) * step(f.x, 0.95) * step(0.05, f.y) * step(f.y, 0.95);
	float rnd = hash(cell);
	vec3 col = mix(tile_a, tile_b, rnd);
	ALBEDO = mix(grout_color, col, grout);
	ROUGHNESS = mix(0.90, 0.55 + rnd * 0.18, grout);
	METALLIC = 0.05;
}
