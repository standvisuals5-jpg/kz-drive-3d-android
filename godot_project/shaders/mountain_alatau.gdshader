shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 rock_color : source_color = vec3(0.26, 0.31, 0.42);
uniform vec3 rock_warm : source_color = vec3(0.36, 0.35, 0.39);
uniform vec3 snow_color : source_color = vec3(0.94, 0.97, 1.0);
uniform float snow_height = 46.0;
uniform float snow_blend = 18.0;

varying float v_world_y;
varying vec3 v_world_normal;
varying vec2 v_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_y = wp.y;
	v_xz = wp.xz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = noise(v_xz * 0.045) * 0.65 + noise(v_xz * 0.14) * 0.35;
	vec3 rock = mix(rock_color, rock_warm, n);
	float slope = clamp(v_world_normal.y, 0.0, 1.0);
	float h_mask = smoothstep(snow_height - snow_blend * 0.5, snow_height + snow_blend * 0.5, v_world_y + (n - 0.5) * 16.0);
	float snow = h_mask * smoothstep(0.28, 0.72, slope + n * 0.25);
	ALBEDO = mix(rock, snow_color, snow);
	ROUGHNESS = mix(0.92, 0.58, snow);
	METALLIC = 0.0;
}
