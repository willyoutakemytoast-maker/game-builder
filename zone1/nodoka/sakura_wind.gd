extends Node2D
# Sakura Wind (Kane, Twin Dragon Fire V2, Mark's visual YES Jan 1). Screen-space
# blossoms, petals and leaves from Kane's 64x48 atlas (4x3 of 16x16, anchor 8,8),
# moving exactly like his sakura.py reference: 142 fixed particles, no respawns in
# view, gust .20-.85 in, stronger with the breath from 1.10, settled before 4.15.
# Drawn under every fighter (z -1). Decoration only: no hits, no collision.

const ATLAS := preload("res://nodoka/Sakura-Wind-Atlas.png")
const COUNT := 142
var particles: Array = []
var t := -1.0
var reduced := false

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -1
	# Fixed seeded trajectories (same ranges and split as sakura.py).
	var rng := RandomNumberGenerator.new()
	rng.seed = 522712
	for i in COUNT:
		var kind := 0 if i < 24 else (1 if i < 112 else 2)
		particles.append({
			"k": kind, "x0": rng.randf_range(-140, 1000), "y0": rng.randf_range(48, 531),
			"v": rng.randf_range(90, 218), "fall": rng.randf_range(8, 28), "ph": rng.randf_range(0, TAU),
			"freq": rng.randf_range(0.8, 1.6), "delay": rng.randf_range(0.0, 0.55), "front": rng.randf() < 0.43})

static func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func step(time: float, reduced_flash: bool) -> void:
	t = time
	reduced = reduced_flash
	visible = t >= 0.0
	if visible:
		# Screen space: undo the camera so (0,0) is the top-left of the view.
		transform = get_viewport().get_canvas_transform().affine_inverse()
	queue_redraw()

func _draw() -> void:
	if t < 0.0:
		return
	var wind := _smooth((t - 0.20) / 0.65) * (1.0 - _smooth((t - 3.25) / 0.88))
	if wind <= 0.0:
		return
	# Back group first, then the front group; both stay under the fighters.
	for front in [false, true]:
		for i in COUNT:
			var p: Dictionary = particles[i]
			if p["front"] != front or (reduced and i % 3 == 1):
				continue
			var d: float = p["delay"]
			var a := _smooth((t - 0.18 - d) / 0.46) * (1.0 - _smooth((t - 3.25 - d * 0.25) / 0.70))
			if a <= 0.0:
				continue
			var active := maxf(0.0, t - 0.18 - d)
			var boost := pow(maxf(0.0, t - 1.10), 1.2) * 38.0
			var x := fposmod(p["x0"] + p["v"] * active + boost + 20.0 * sin(active * p["freq"] + p["ph"]) + 145.0, 1120.0) - 145.0
			var y: float = p["y0"] + p["fall"] * active + 13.0 * sin(active * 2.0 * p["freq"] + p["ph"])
			if front and x < 178.0:
				continue
			if y < 30.0 or y > 558.0 or x < -20.0 or x > 980.0:
				continue
			var k: int = p["k"]
			var s := 2.0 if k == 0 and i % 4 == 0 else 1.0
			var j := int(active * (3.1 + p["freq"]) + p["ph"] + i) % 4
			var alpha := a * wind * (0.92 if front else 0.76) * (0.78 if reduced else 1.0)
			if alpha * 255.0 < 8.0:
				continue
			var sz := Vector2(16, 16) * s
			draw_texture_rect_region(ATLAS, Rect2(Vector2(roundf(x), roundf(y)) - sz * 0.5, sz), Rect2(j * 16, k * 16, 16, 16), Color(1, 1, 1, alpha))
