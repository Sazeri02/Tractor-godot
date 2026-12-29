shader_type spatial;
// The pulling track: chunky red clay. Dark is damp and grippy, pale is dry and slick.
// data.r = quality (0 dry, 1 damp), data.g = how dug up it is. Across the track is x, along is y.
// trail.r = where across the track the tractor drove, trail.g = whether it has been there.

uniform sampler2D data : filter_linear, repeat_disable;
uniform sampler2D trail : filter_linear, repeat_disable;
uniform float data_left = -4.0;
uniform float data_width = 8.0;
uniform float data_start = -8.0;
uniform float data_length = 125.0;
uniform float sled_front = 0.0;
uniform float sled_start = 0.0;
uniform float wheel_x = 0.85;
// 1 at dusk, when the floodlights throw warm pools on the clay.
uniform float lamps = 0.0;

varying vec3 world;

vec2 hash2(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1.0, 0.0)).x, f.x),
			mix(hash2(i + vec2(0.0, 1.0)).x, hash2(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

// Flat-shaded pebbles: each cell gets its own shade, with a lit and a shaded side.
float pebbles(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 8.0;
	vec2 away = vec2(0.0);
	float shade = 0.5;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = vec2(float(x), float(y));
			vec2 r = hash2(i + cell);
			vec2 d = cell + r - f;
			float dist = dot(d, d);
			if (dist < best) {
				best = dist;
				away = d;
				shade = r.y;
			}
		}
	}
	float round_part = 1.0 - smoothstep(0.08, 0.22, best);
	return (shade - 0.5) * 0.55 + round_part * clamp(away.x + away.y, -0.5, 0.5) * 0.55;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = -world.z;
	vec2 ground = world.xz;
	vec2 spot = vec2((world.x - data_left) / data_width, (along - data_start) / data_length);
	// The edge of the good line is ragged, but only a little, so it can be trusted.
	vec2 wobble = vec2(value_noise(ground * 1.7) - 0.5, value_noise(ground * 1.7 + 40.0) - 0.5);
	float quality = texture(data, spot + wobble * vec2(0.6 / data_width, 1.2 / data_length)).r;
	// Beyond the driving strip the dirt is plain and dry.
	quality = mix(quality, 0.28, smoothstep(3.6, 4.6, abs(world.x)));
	float dug = texture(data, spot).g * step(abs(world.x), 4.2);
	vec4 driven = texture(trail, vec2(0.5, spot.y));
	float from_middle = world.x - (driven.r * data_width + data_left);

	vec3 pale = vec3(0.72, 0.52, 0.35);
	vec3 dark = vec3(0.21, 0.09, 0.062);
	// Three clear steps, so dust, clay and damp clay can be told apart well ahead.
	vec3 clay = vec3(0.47, 0.245, 0.16);
	vec3 color = mix(mix(pale, clay, smoothstep(0.34, 0.47, quality)), dark, smoothstep(0.6, 0.73, quality));
	// Fade the detail far away so it does not shimmer.
	float near = 1.0 - smoothstep(18.0, 60.0, length(VERTEX));
	float chunk = pebbles(ground * 7.0) * near;
	color *= 1.0 + chunk * 0.42 + (value_noise(ground * 1.6) - 0.5) * 0.1;

	// Grooves raked along the track.
	float groove = smoothstep(0.55, 0.9, value_noise(vec2(ground.x * 9.0, ground.y * 0.35)));
	color *= 1.0 - groove * 0.14;
	// The sled's skid wipes the surface smooth behind it.
	if (along < sled_front && along > sled_start && abs(from_middle) < 0.95) {
		color = mix(color, color * 0.8 + vec3(0.02, 0.008, 0.004), 0.7);
	}
	// Wheel ruts with tread marks.
	float across = abs(abs(from_middle) - wheel_x);
	float track = 1.0 - smoothstep(0.2, 0.3, across + (value_noise(ground * 5.0) - 0.5) * 0.1);
	float passed = driven.g * step(sled_start, along);
	float churn = max(smoothstep(0.004, 0.25, dug), passed * 0.55) * track;
	float bars = 0.78 + 0.42 * step(0.5, fract(along * 2.6 + across * 1.8));
	color = mix(color, vec3(0.21, 0.085, 0.05) * bars * (1.0 + chunk), churn * 0.9);

	// The ridges and holes carry their own light and dark (TrackView._bump_mesh).
	color *= COLOR.rgb;
	ALBEDO = color;
	float pool = 0.5 + 0.5 * cos((world.z - 8.0) * 6.2831853 / 24.0);
	float reach = 1.0 - smoothstep(2.0, 14.0, abs(world.x + 5.0));
	EMISSION = color * vec3(1.0, 0.62, 0.25) * lamps * pool * reach * 0.75;
	ROUGHNESS = mix(1.0, 0.82, quality);
	SPECULAR = 0.15;
}
