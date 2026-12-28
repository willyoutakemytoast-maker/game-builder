shader_type canvas_item;
// Frozen enemy (Mark's notes, 2026-12-28): the character stays readable under
// a light icy tint, with patches of ice crusted on the clothes and frost on the
// top edges, so it looks frozen over rather than turned into a ghost.
uniform float tint : hint_range(0.0, 1.0) = 0.28;
uniform float patch_cover : hint_range(0.0, 1.0) = 0.42;
// Ice only on the legs (Mark): the frame's top and bottom in the sheet's UV,
// and where in the frame the legs start. The upper body keeps only the tint.
uniform float frame_v0 = 0.0;
uniform float frame_v1 = 1.0;
uniform float legs_from : hint_range(0.0, 1.0) = 0.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);          // sheet pixels: patches stay put on the body
	float n = noise(px / 9.0) * 0.8 + noise(px / 4.0) * 0.2;
	float t = (UV.y - frame_v0) / max(frame_v1 - frame_v0, 0.0001);
	float legs = smoothstep(legs_from - 0.04, legs_from + 0.04, t);
	float ice = smoothstep(1.0 - patch_cover, 1.0 - patch_cover + 0.08, n) * legs;
	float l = dot(tex.rgb, vec3(0.3, 0.59, 0.11));
	vec3 tinted = mix(tex.rgb, tex.rgb * vec3(0.8, 0.95, 1.1) + vec3(0.05, 0.1, 0.16), tint);
	// Crusted ice: pale blue-white with a darker blue crack line inside each patch.
	vec3 crust = mix(vec3(0.58, 0.82, 1.0), vec3(0.88, 0.97, 1.0), l);
	float crack = step(0.985, hash(floor(px / 2.0))) * ice;
	crust = mix(crust, vec3(0.45, 0.68, 0.9), crack);
	vec3 c = mix(tinted, crust, ice * 0.85);
	float above = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y * 2.0)).a;
	float rim = clamp(tex.a - above, 0.0, 1.0);
	c = mix(c, vec3(1.0), rim * 0.9 * legs);
	COLOR = vec4(c, tex.a);
}
