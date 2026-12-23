shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.05, 0.30, 0.76);
uniform vec3 sky_horizon_color : source_color = vec3(0.66, 0.84, 0.98);
uniform vec3 ground_color : source_color = vec3(0.24, 0.25, 0.22);
uniform vec3 sun_direction = vec3(0.45, 0.55, 0.70);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.78);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.98, 0.95);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_density : hint_range(0.0, 1.0) = 0.52;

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
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = clamp(dir.y, 0.0, 1.0);
	vec3 col = mix(sky_horizon_color, sky_top_color, pow(elev, 0.46));

	vec3 sdir = normalize(sun_direction);
	float sun_dot = max(dot(dir, sdir), 0.0);

	// Rayleigh/Mie atmospheric haze near horizon
	float haze = exp(-elev * 7.5);
	vec3 haze_col = mix(sky_horizon_color, sun_color, pow(sun_dot, 2.0) * 0.65 * (1.0 - night_factor * 0.85));
	col = mix(col, haze_col, haze * (0.48 + sunset_factor * 0.35));

	// Golden sunset / dawn belt
	float belt = exp(-elev * 4.5) * pow(sun_dot, 3.5) * (0.35 + sunset_factor * 1.15) * (1.0 - night_factor * 0.82);
	col += vec3(1.0, 0.52, 0.22) * belt;

	// Sun disc & soft corona
	float halo = pow(sun_dot, 18.0) * 0.48 * (1.0 - night_factor);
	float disc = smoothstep(0.9970, 0.9987, sun_dot) * (1.0 - night_factor);
	col += sun_color * (halo + disc * 2.8);

	// Moon + cool halo at night
	vec3 moon_dir = -sdir;
	float moon_dot = max(dot(dir, moon_dir), 0.0);
	float moon_halo = pow(moon_dot, 24.0) * 0.28 * night_factor;
	float moon_disc = smoothstep(0.9978, 0.9988, moon_dot) * night_factor;
	col += vec3(0.76, 0.86, 1.0) * (moon_halo + moon_disc * 1.55);

	// Two-layer volumetric-style drifting clouds
	if (dir.y > 0.025 && cloud_density > 0.01) {
		vec2 cuv1 = dir.xz / (dir.y + 0.14) * 1.25 + vec2(TIME * 0.007, TIME * 0.003);
		vec2 cuv2 = dir.xz / (dir.y + 0.22) * 2.15 - vec2(TIME * 0.004, TIME * 0.002);
		float n1 = fbm(cuv1);
		float n2 = fbm(cuv2);
		float n = n1 * 0.72 + n2 * 0.28;
		float cmask = smoothstep(0.56 - cloud_density * 0.26, 0.82, n);
		float fade = smoothstep(0.025, 0.26, dir.y);
		float rim = pow(sun_dot, 5.0) * (1.0 - night_factor);
		vec3 base_c = mix(cloud_color * (1.0 - night_factor * 0.78), vec3(1.0, 0.62, 0.36), sunset_factor * 0.72);
		vec3 lit_c = base_c * (0.72 + n2 * 0.38) + sun_color * rim * 0.42;
		col = mix(col, lit_c, cmask * fade * 0.78);
	}

	// Crisp steppe stars & subtle night sky glow
	if (night_factor > 0.06 && dir.y > 0.04) {
		vec2 grid = floor(dir.xz / (dir.y + 0.20) * 175.0);
		float s = hash(grid);
		if (s > 0.9938) {
			float twinkle = 0.60 + 0.40 * sin(TIME * 2.2 + s * 130.0);
			vec3 star_tint = mix(vec3(0.85, 0.92, 1.0), vec3(1.0, 0.94, 0.82), fract(s * 73.1));
			col += star_tint * twinkle * night_factor * smoothstep(0.04, 0.30, elev);
		}
		// Faint Milky Way dust band
		float band = exp(-pow((dir.x * 0.6 + dir.z * 0.4 - 0.15) * 4.2, 2.0)) * smoothstep(0.12, 0.55, elev);
		col += vec3(0.08, 0.12, 0.24) * band * night_factor * 0.55;
	}

	// Ground hemisphere blend
	if (dir.y < 0.0) {
		col = mix(sky_horizon_color * 0.65, ground_color * (1.0 - night_factor * 0.62), clamp(-dir.y * 5.0, 0.0, 1.0));
	}

	COLOR = col;
}
