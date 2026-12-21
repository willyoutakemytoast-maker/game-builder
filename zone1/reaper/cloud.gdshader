shader_type canvas_item;
render_mode unshaded;
uniform float age;
uniform vec2 tip;
uniform vec2 field;
uniform float facing;

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 256.0), vec2(71.23, 43.57))) * 12345.67);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	// Crisp 2x2 pixel-art texel grid for authentic retro smoke breakup
	vec2 px = floor(UV * field * 0.5) * 2.0;
	vec2 p = px - tip;
	p.x *= facing;

	// Approved Midnight Requiem V2 timing:
	// age 0.00 -> 2.21 (t = 1.48 -> 3.69): smoke grows from rapier tip to fill screen
	// age 2.21 -> 3.49 (t = 3.69 -> 4.97): full churning black-smoke hold
	// age 3.49 -> 4.04 (t = 4.97 -> 5.52): billowing smoke breakup & clear
	float grow = clamp((age - 0.38) / 1.83, 0.0, 1.0);
	float clear_out = clamp((4.04 - age) / 0.55, 0.0, 1.0);
	float q = grow * clear_out;

	float radius = 11.0 * q + q * q * (length(field) * 0.94);
	float d = length(vec2(p.x - radius * 0.16, p.y * 1.28 - 43.0 * q));

	// Layer 1: Primary large billowing smoke puffs rolling slowly outward & upward
	float n = 0.0;
	float weight = 1.0;
	vec2 point = (p + age * vec2(13.0, 22.0)) / 46.0;
	for (int i = 0; i < 5; i++) {
		n += (noise2(point) - 0.5) * weight;
		point *= 2.0;
		weight *= 0.51;
	}

	// Layer 2: Counter-drifting turbulent smoke tendrils & curling cloud ridges
	float wisp = 0.0;
	float ww = 0.85;
	vec2 wp = (px + age * vec2(-22.0 * facing, -13.0)) / 56.0;
	for (int i = 0; i < 4; i++) {
		wisp += (noise2(wp) - 0.5) * ww;
		wp *= 2.05;
		ww *= 0.52;
	}

	// Layer 3: Domain-warped puffy smoke billows so the full-blackout screen clearly
	// reads as thick, heavy rolling black smoke clouds rather than a flat black fill
	vec2 warp = vec2(n, wisp) * 30.0;
	float billow = 0.0;
	float bw = 0.9;
	vec2 bp = (px + warp + age * vec2(9.0 * facing, -16.0)) / 76.0;
	for (int i = 0; i < 4; i++) {
		billow += noise2(bp) * bw;
		bp *= 2.0;
		bw *= 0.5;
	}
	billow = clamp((billow - 0.48) / 0.82, 0.0, 1.0);

	// Soft vignette: edges & bottom carry thicker lit charcoal smoke banks while center stays deep dark
	vec2 uv_c = UV - vec2(0.5, 0.48);
	float edge_boost = clamp(length(uv_c * vec2(1.15, 1.35)) * 0.72, 0.0, 0.52);

	// Posterize billowing smoke into crisp retro pixel-art shading steps
	float crest = clamp(billow * 0.78 + max(0.0, wisp) * 0.55 + edge_boost * billow, 0.0, 1.0);
	float band = floor(crest * 5.0) / 5.0;

	// Palette: Jet Black -> Charcoal -> Slate Gray -> subtle Smoke Blue curl highlight
	vec3 c_jet = vec3(0.015, 0.015, 0.028);
	vec3 c_charcoal = vec3(0.075, 0.080, 0.115);
	vec3 c_slate = vec3(0.145, 0.160, 0.225);
	vec3 c_highlight = vec3(0.24, 0.28, 0.39);

	vec3 smoke_body = mix(c_jet, c_charcoal, smoothstep(0.18, 0.42, band));
	smoke_body = mix(smoke_body, c_slate, smoothstep(0.45, 0.72, band));
	smoke_body = mix(smoke_body, c_highlight, smoothstep(0.75, 0.98, band) * 0.72);

	float depth = (radius - d) / min(84.0, 3.0 + radius * 0.72) + n * 1.18 + wisp * 0.34;
	float a = clamp(depth * 2.05 + 0.35, 0.0, 1.0) * clamp(radius / 10.0, 0.0, 1.0);

	// Lit billowing curl along the expanding and clearing cloud frontier
	float rim = clamp(1.0 - depth, 0.0, 1.0) * max(0.0, 0.24 + 0.18 * n + 0.14 * wisp);
	float full = smoothstep(0.86, 1.0, q);
	vec3 edge_col = vec3(0.38, 0.46, 0.68) * rim * (1.0 - full);

	COLOR = vec4(smoke_body + edge_col, mix(a, 1.0, full));
}
