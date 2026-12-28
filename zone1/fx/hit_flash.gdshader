shader_type canvas_item;
// White silhouette of the sprite's own frame (hit flash).
uniform float strength : hint_range(0.0, 1.0) = 0.85;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(1.0, 1.0, 1.0, tex.a * strength);
}
