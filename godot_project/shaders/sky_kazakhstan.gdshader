shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.06, 0.34, 0.78);
uniform vec3 sky_horizon_color : source_color = vec3(0.68, 0.85, 0.98);
uniform vec3 ground_color : source_color = vec3(0.28, 0.27, 0.21);
uniform vec3 sun_direction = vec3(0.45, 0.55, 0.70);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.72);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.97, 0.94);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_density : hint_range(0.0, 1.0) = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = clamp(dir.y, 0.0, 1.0);
	vec3 col = mix(sky_horizon_color, sky_top_color, pow(elev, 0.52));

	// Warm sunset glow band near horizon
	float sun_dot = max(dot(dir, normalize(sun_direction)), 0.0);
	float horizon_glow = exp(-elev * 5.0) * pow(sun_dot, 3.0) * (1.0 - night_factor * 0.85);
	col += sun_color * horizon_glow * 0.45;

	// Sun disc & corona
	float halo = pow(sun_dot, 14.0) * 0.55 * (1.0 - night_factor);
	float disc = smoothstep(0.9968, 0.9986, sun_dot) * (1.0 - night_factor);
	col += sun_color * (halo + disc * 2.5);

	// Moon at night
	vec3 moon_dir = -normalize(sun_direction);
	float moon_dot = max(dot(dir, moon_dir), 0.0);
	float moon_disc = smoothstep(0.9978, 0.9988, moon_dot) * night_factor;
	col += vec3(0.85, 0.90, 1.0) * moon_disc * 1.4;

	// Drifting volumetric-style clouds
	if (dir.y > 0.03 && cloud_density > 0.01) {
		vec2 cuv = dir.xz / (dir.y + 0.16) * 1.35 + vec2(TIME * 0.008, TIME * 0.004);
		float n = fbm(cuv);
		float cmask = smoothstep(0.52 - cloud_density * 0.25, 0.78, n);
		float fade = smoothstep(0.03, 0.28, dir.y);
		vec3 lit_cloud = mix(cloud_color * (1.0 - night_factor * 0.78), sun_color, pow(sun_dot, 4.0) * 0.35 * (1.0 - night_factor));
		col = mix(col, lit_cloud, cmask * fade * 0.72);
	}

	// Crisp steppe stars
	if (night_factor > 0.08 && dir.y > 0.05) {
		vec2 grid = floor(dir.xz / (dir.y + 0.22) * 155.0);
		float s = hash(grid);
		if (s > 0.9935) {
			float twinkle = 0.65 + 0.35 * sin(TIME * 2.4 + s * 110.0);
			col += vec3(0.9, 0.95, 1.0) * twinkle * night_factor * smoothstep(0.05, 0.35, elev);
		}
	}

	// Ground hemisphere
	if (dir.y < 0.0) {
		col = mix(sky_horizon_color * 0.72, ground_color, clamp(-dir.y * 4.5, 0.0, 1.0));
	}

	COLOR = col;
}
