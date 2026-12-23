shader_type canvas_item;
// Recolours the summon flames: keeps the fire's light and shape, swaps its
// colour for the support's tint. natural = 1 keeps real fire colours;
// smoke = 1 turns the flames into dark, soft smoke.
uniform vec4 tint : source_color = vec4(1.0, 0.3, 0.2, 1.0);
uniform float natural = 0.0;
uniform float smoke = 0.0;

void fragment() {
	vec4 c = COLOR;
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	// dark tint at the flame edges, full tint in the body, pale tint in the hot core
	vec3 col = mix(tint.rgb * 0.5, tint.rgb, smoothstep(0.25, 0.6, l));
	col = mix(col, mix(tint.rgb, vec3(1.0), 0.6), smoothstep(0.72, 0.95, l));
	vec3 smk = mix(tint.rgb * 0.25, tint.rgb * 0.75 + 0.15, l);
	col = mix(col, smk, smoke);
	c.rgb = mix(col, c.rgb, natural);
	c.a *= mix(1.0, 0.8, smoke);
	COLOR = c;
}
