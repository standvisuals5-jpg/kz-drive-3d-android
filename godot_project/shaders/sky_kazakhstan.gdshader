shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.05, 0.35, 0.78);
uniform vec3 sky_horizon_color : source_color = vec3(0.68, 0.85, 0.98);
uniform vec3 ground_color : source_color = vec3(0.32, 0.30, 0.22);
uniform vec3 sun_direction = vec3(0.45, 0.55, 0.70);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.72);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = clamp(dir.y, 0.0, 1.0);
	vec3 col = mix(sky_horizon_color, sky_top_color, pow(elev, 0.58));

	// Sun disc & atmospheric halo
	float sun_dot = max(dot(dir, normalize(sun_direction)), 0.0);
	float halo = pow(sun_dot, 10.0) * 0.45 * (1.0 - night_factor);
	float disc = smoothstep(0.9965, 0.9985, sun_dot) * (1.0 - night_factor);
	col += sun_color * (halo + disc * 2.2);

	// Procedural steppe stars at night
	if (night_factor > 0.05 && dir.y > 0.06) {
		vec2 grid = floor(dir.xz / (dir.y + 0.25) * 140.0);
		float s = hash(grid);
		if (s > 0.994) {
			float twinkle = 0.6 + 0.4 * sin(TIME * 2.5 + s * 90.0);
			col += vec3(0.9, 0.95, 1.0) * twinkle * night_factor * elev;
		}
	}

	// Ground hemisphere blend
	if (dir.y < 0.0) {
		col = mix(sky_horizon_color * 0.75, ground_color, clamp(-dir.y * 4.0, 0.0, 1.0));
	}

	COLOR = col;
}
