shader_type canvas_item;
// Frosted coat over a frozen enemy's own frame: pale icy blue, lighter where
// the sprite is light, with a white rim on the top edges like settled frost.
uniform float strength : hint_range(0.0, 1.0) = 0.7;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float l = dot(tex.rgb, vec3(0.3, 0.59, 0.11));
	vec3 ice = mix(vec3(0.55, 0.78, 0.95), vec3(0.93, 0.98, 1.0), l);
	float above = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y * 2.0)).a;
	float rim = clamp(tex.a - above, 0.0, 1.0);
	vec3 c = mix(ice, vec3(1.0), rim);
	COLOR = vec4(mix(tex.rgb, c, strength), tex.a);
}
