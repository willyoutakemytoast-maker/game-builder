shader_type canvas_item;
// Pixel-art-preserving palette remap used for Speed & Heavy Thug archetypes
// whenever dedicated 7-sheet PNGs are not yet placed under res://enemies/<id>/.
// mode = 0: standard (pass-through), mode = 1: Speed Thug (cyan mohawk & track gear),
// mode = 2: Heavy Thug (crimson bandana, red tank, dark plum cargo pants).

uniform int palette_mode = 0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = tex.rgb;
	float lum = dot(rgb, vec3(0.299, 0.587, 0.114));

	if (palette_mode == 1 && tex.a > 0.05) {
		// SPEED THUG:
		// 1. Orange mohawk -> Electric Cyan mohawk
		if (rgb.r > 0.55 && rgb.g > 0.18 && rgb.g < 0.72 && rgb.b < 0.25 && (rgb.r - rgb.b) > 0.35) {
			float hi = clamp(lum * 1.45, 0.28, 1.0);
			rgb = vec3(hi * 0.14, hi * 0.92, hi * 1.0);
		}
		// 2. Olive cargo pants -> Dark charcoal-navy track pants with cyan highlight
		else if (rgb.g > rgb.b * 1.25 && rgb.r > rgb.b * 1.05 && rgb.g > 0.18 && rgb.r < 0.72) {
			if (lum > 0.42) {
				rgb = vec3(0.14, 0.78, 0.88);
			} else {
				rgb = vec3(lum * 0.44, lum * 0.48, lum * 0.62);
			}
		}
		// 3. Brown boots -> Cyan-accented streetwear sneakers
		else if (rgb.r > 0.32 && rgb.r < 0.62 && rgb.g > 0.16 && rgb.g < 0.40 && rgb.b < 0.22 && lum < 0.44) {
			rgb = vec3(lum * 0.35, lum * 1.25, lum * 1.45);
		}
	} else if (palette_mode == 2 && tex.a > 0.05) {
		// HEAVY THUG:
		// 1. Orange mohawk -> Crimson Bandana Red
		if (rgb.r > 0.55 && rgb.g > 0.18 && rgb.g < 0.72 && rgb.b < 0.25 && (rgb.r - rgb.b) > 0.35) {
			float hi = clamp(lum * 1.35, 0.25, 0.96);
			rgb = vec3(hi * 0.95, hi * 0.16, hi * 0.16);
		}
		// 2. Purple tank top -> Bold Crimson-Red Tank Top
		else if (rgb.b > rgb.g * 1.25 && rgb.r > rgb.g * 1.10 && rgb.b > 0.22) {
			float hi = clamp(lum * 1.55, 0.25, 0.92);
			rgb = vec3(hi * 0.92, hi * 0.18, hi * 0.18);
		}
		// 3. Olive cargo pants -> Dark Plum-Charcoal heavy cargo pants
		else if (rgb.g > rgb.b * 1.25 && rgb.r > rgb.b * 1.05 && rgb.g > 0.18 && rgb.r < 0.72) {
			rgb = vec3(lum * 0.68, lum * 0.46, lum * 0.62);
		}
	}

	COLOR = vec4(rgb, tex.a) * COLOR;
}
