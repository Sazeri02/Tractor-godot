shader_type spatial;
// The pulling track. Dark dirt is damp and grippy, pale dirt is dry and slick.
// data.r = quality (0 dry, 1 damp), data.g = how dug up the wheel tracks are.

uniform sampler2D data : filter_linear, repeat_disable;
uniform float data_start = -8.0;
uniform float data_length = 125.0;
uniform float sled_front = 0.0;
uniform float sled_start = 0.0;
uniform float wheel_x = 0.85;

varying vec3 world;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = -world.z;
	vec2 ground = world.xz;
	// Ragged patch edges, so they do not look like painted stripes.
	float wobble = (value_noise(ground * 0.7) - 0.5) * 2.4;
	float quality = texture(data, vec2((along + wobble - data_start) / data_length, 0.5)).r;
	float dug = texture(data, vec2((along - data_start) / data_length, 0.5)).g;

	vec3 pale = vec3(0.60, 0.46, 0.30);
	vec3 dark = vec3(0.20, 0.115, 0.06);
	vec3 color = mix(pale, dark, smoothstep(0.12, 0.88, quality));
	float grain = value_noise(ground * 9.0) * 0.6 + value_noise(ground * 31.0) * 0.4;
	color *= 0.78 + 0.44 * grain;

	// The sled's skid wipes the surface smooth behind it.
	if (along < sled_front && along > sled_start && abs(world.x) < 1.15) {
		color = mix(color, color * 0.72 + vec3(0.03), 0.7);
	}
	// Wheel tracks.
	float across = abs(abs(world.x) - wheel_x);
	float track = 1.0 - smoothstep(0.19, 0.27, across);
	float churn = smoothstep(0.004, 0.25, dug) * track;
	float bars = 0.75 + 0.5 * step(0.5, fract(along * 3.6));
	color = mix(color, vec3(0.10, 0.055, 0.03) * bars * (0.7 + 0.7 * grain), churn * 0.9);

	ALBEDO = color;
	ROUGHNESS = mix(1.0, 0.75, quality);
	SPECULAR = 0.2;
}
