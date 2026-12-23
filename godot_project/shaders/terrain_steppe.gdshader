shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_color_a : source_color = vec3(0.24, 0.42, 0.20);
uniform vec3 grass_color_b : source_color = vec3(0.38, 0.50, 0.24);
uniform float tile_scale = 28.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float n1 = noise(UV * tile_scale);
	float n2 = noise(UV * tile_scale * 3.8);
	float n3 = noise(UV * tile_scale * 11.0);
	float blend = clamp(n1 * 0.55 + n2 * 0.30 + n3 * 0.15, 0.0, 1.0);
	vec3 col = mix(grass_color_a, grass_color_b, blend);
	// Soft warm dry patches across the steppe
	col = mix(col, col * vec3(1.12, 1.04, 0.85), smoothstep(0.62, 0.90, n1) * 0.35);
	ALBEDO = col;
	ROUGHNESS = 0.88 + n3 * 0.10;
	METALLIC = 0.0;
}
