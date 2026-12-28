shader_type spatial;
// Flat low-poly colour with worn paint: chips, grime and a little dust low down.
// The pattern is fixed to the model, so it does not swim when the part moves.

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 chip_color : source_color = vec3(0.2, 0.15, 0.12);
uniform float wear = 0.0;
uniform float mottle = 0.08;
uniform float roughness = 0.8;
uniform float metallic = 0.0;
uniform vec3 glow : source_color = vec3(0.0);

varying vec3 local;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	float soft = value_noise(local * 2.3);
	vec3 c = color * (1.0 + (soft - 0.5) * 2.0 * mottle);
	if (wear > 0.0) {
		float fine = value_noise(local * 17.0) * 0.65 + value_noise(local * 41.0) * 0.35;
		float patchy = fine + (value_noise(local * 4.0) - 0.5) * 0.35;
		c = mix(c, chip_color, smoothstep(0.86 - wear * 0.13, 0.9 - wear * 0.13, patchy) * 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = 0.3;
	EMISSION = glow;
}
