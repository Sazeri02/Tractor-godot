shader_type spatial;
// Textured Sketchfab models: keeps the painted-on detail, swaps the red paint for the player's colour.
uniform sampler2D map : source_color, filter_linear_mipmap;
uniform vec4 paint : source_color = vec4(0.77, 0.15, 0.11, 1.0);
// For a loaded tyre: how hard it is pressed, 0 to 1, and the height of the ground under it.
uniform float squash = 0.0;
uniform float floor_y = 0.0;

void vertex() {
	if (squash > 0.0) {
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 axle = normalize(MODEL_MATRIX[0].xyz);
		float low = 1.0 - smoothstep(0.02, 0.5, at.y - floor_y);
		float side = sign((inverse(MODEL_MATRIX) * vec4(at, 1.0)).x);
		// The bottom flattens, the sidewalls bulge, and creases run round into the patch.
		at.y = max(at.y, floor_y + squash * 0.09 * low);
		at += axle * side * low * squash * (0.07 + 0.035 * sin((at.z + at.y) * 34.0));
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
}

void fragment() {
	vec3 texel = texture(map, UV).rgb;
	float red = smoothstep(0.03, 0.09, texel.r - max(texel.g, texel.b));
	// The file's paint is a dull maroon; its light and dark carry over to the new colour.
	float shade = clamp(texel.r / 0.25, 0.3, 0.95);
	ALBEDO = mix(texel * 1.25, paint.rgb * shade * 0.92, red);
	ROUGHNESS = mix(0.85, 0.5, red);
	SPECULAR = 0.3;
}
