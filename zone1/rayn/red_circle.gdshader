shader_type canvas_item;

// Remaps Rayn-Electric-Circle.png's cyan/blue rings into a vivid crimson-red summoning circle
// while preserving bright white-scarlet core highlights and full alpha.
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.01) {
		discard;
	}
	float lum = dot(c.rgb, vec3(0.25, 0.45, 0.30));
	vec3 deep_red = vec3(0.78, 0.05, 0.10);
	vec3 bright_red = vec3(1.0, 0.24, 0.18);
	vec3 core_hot = vec3(1.0, 0.76, 0.64);
	vec3 col = mix(deep_red, bright_red, smoothstep(0.10, 0.65, lum));
	col = mix(col, core_hot, smoothstep(0.72, 0.98, lum));
	COLOR = vec4(col, c.a) * COLOR;
}
