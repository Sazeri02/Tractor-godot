shader_type spatial;
// Textured Sketchfab models: keeps the painted-on detail, swaps the red paint for the player's colour.
uniform sampler2D map : source_color, filter_linear_mipmap;
uniform vec4 paint : source_color = vec4(0.77, 0.15, 0.11, 1.0);

void fragment() {
	vec3 texel = texture(map, UV).rgb;
	float red = smoothstep(0.03, 0.09, texel.r - max(texel.g, texel.b));
	// The file's paint is a dull maroon; its light and dark carry over to the new colour.
	float shade = clamp(texel.r / 0.25, 0.3, 0.95);
	ALBEDO = mix(texel * 1.25, paint.rgb * shade * 0.92, red);
	ROUGHNESS = mix(0.85, 0.5, red);
	SPECULAR = 0.3;
}
