extends Node2D
# Level 6 · The Open Inferno: the animated upper scenery (rows 44-373 of the
# screen) drawn over the zone backdrop, ported from the kit's CPU reference
# renderer (Level6/scenery_reference.gd.txt) to ordinary draw calls so it
# costs next to nothing beside combat. Same art, clocks and placements:
#   zone 0 Boneyard   : volcano eruption, nine dragons, ejecta, comets, cinders
#   zone 1 Boiling Sea: lava falls and terraces, the serpent on its 8 s loop
#                       (160 frames at 20 fps), pool glints, rising cinders
#   zone 2 Final Rift : swirling portal with the club seal, floating rocks,
#                       four drifting spirits, spirit motes
# The parallax "plate" scrolls at (plate width - 960) / 1600 of the camera;
# the ground (lower 166 rows of the backdrop) scrolls at full speed as usual.
# motion_on = false holds the clock and shows the flat backdrop (the street
# then draws only the seal).

const ROOT := "res://Level6/motion/"
const SKY := [1728, 1808, 1912]
const TOP := 44
const LOOP_SEC := 8.0
const CELS := 160
const CELL := Vector2i(416, 80)
const ORIGIN := Vector2i(742, 222)
const SEAL := preload("res://Level6/seal.png")

static var motion_on := true

# Zone 1 (the Boneyard) is the redrawn full-width backdrop: its moving layers sit
# at fixed spots on the backdrop and scroll with it (no parallax plate). Values
# from Level6/zone1/motion/layer_manifest.txt. Draw order as listed.
const BONEYARD := "res://Level6/zone1/motion/"
const BONEYARD_LOOPS := [  # id, anchor on the backdrop, frame size, fps
	["lava_flow", Vector2i(1310, 190), Vector2i(610, 236), 10.0],
	["volcano_flow", Vector2i(2140, 60), Vector2i(418, 146), 10.0],
	["eruption", Vector2i(2255, -39), Vector2i(228, 190), 10.0],
]
const BONEYARD_DRAGONS := [[380.0, 38, 58.0], [1300.0, -33, 42.0], [2170.0, 66, 75.0]]  # start x, y, px/s leftwards
const BONEYARD_EMBERS := [Vector2i(70, 163), Vector2i(490, 185), Vector2i(1000, 157), Vector2i(1410, 183),
		Vector2i(1735, 175), Vector2i(2170, 125), Vector2i(2395, 185)]
var _bone := {}

var zone := 0
var view_left := 0.0
var clock := 0.0
var tex := {}
var _body: Image = null           # the serpent, for where its coils meet the pool
var _colors := {}
var _offset := 0
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for id in ["plate1", "plate2", "plate3", "west", "arch", "far", "terraces", "eruption", "whorl",
			"leviathan", "rock1", "rock2", "rock3", "rock4", "souls", "dragon"]:
		tex[id] = load(ROOT + id + ".png")
	for id in ["lava_flow", "volcano_flow", "eruption", "dragon", "embers"]:
		_bone[id] = load(BONEYARD + id + ".png")
	var img: Image = tex["leviathan"].get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		_body = img


func set_stage(z: int) -> void:
	zone = clampi(z, 0, 2)
	clock = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if motion_on:
		clock += delta
	queue_redraw()


func plate_offset() -> int:
	return roundi(roundf(view_left) * (SKY[zone] - 960) / 1600.0)


static func loop_frame(seconds: float) -> int:
	return floori(fposmod(seconds, LOOP_SEC) * CELS / LOOP_SEC + 0.000001) % CELS


func _c(hex: String) -> Color:
	if not _colors.has(hex):
		_colors[hex] = Color(hex)
	return _colors[hex]


func _draw() -> void:
	var cam := roundi(view_left)
	if not motion_on:
		if zone == 2:
			draw_texture(SEAL, Vector2(2080 - 48, 91))
		return
	_time = clock
	if zone == 0:
		_boneyard_v2(cam)
		return
	_offset = plate_offset()
	# Plate space: x as on the plate image, y from the top of the scenery.
	draw_set_transform(Vector2(cam - _offset, TOP))
	draw_texture_rect_region(tex["plate%d" % (zone + 1)], Rect2(_offset, 0, 960, 330), Rect2(_offset, 0, 960, 330))
	match zone:
		0: _boneyard()
		1: _sea()
		2: _rift()
	# Screen space: cinders, ash and the seal.
	draw_set_transform(Vector2(cam, 0))
	_environment(cam)
	draw_set_transform(Vector2.ZERO)


# One frame of a 4-wide atlas at a spot on the backdrop, cut at the backdrop's top edge.
func _bone_frame(t: Texture2D, k: int, size: Vector2i, at: Vector2i, cam: int) -> void:
	if at.x + size.x <= cam or at.x >= cam + 960:
		return
	var src := Rect2(k % 4 * size.x, int(k / 4) * size.y, size.x, size.y)
	var dst := Rect2(at.x, at.y + TOP, size.x, size.y)
	if at.y < 0:
		src.position.y -= at.y
		src.size.y += at.y
		dst.position.y -= at.y
		dst.size.y += at.y
	if src.size.y > 0:
		draw_texture_rect_region(t, dst, src)


func _boneyard_v2(cam: int) -> void:
	var k := int(_time * 10.0 + 0.000001) % 20
	for layer in BONEYARD_LOOPS:
		_bone_frame(_bone[layer[0]], k, layer[2], layer[1], cam)
	var dk := int(_time * 8.0 + 0.000001) % 8
	for d in BONEYARD_DRAGONS:
		var x := roundi(fposmod(d[0] - d[2] * _time + 160.0, 2720.0) - 160.0)
		_bone_frame(_bone["dragon"], dk, Vector2i(160, 144), Vector2i(x, d[1]), cam)
	for i in BONEYARD_EMBERS.size():
		_bone_frame(_bone["embers"], (dk + i) % 8, Vector2i(192, 120), BONEYARD_EMBERS[i], cam)


# Kane's sky cells (Level6/fx/sky): each particle is one cell of a strip,
# chosen by the same tone and size the code always picked.
const SKY_WARM := preload("res://Level6/fx/sky/cinders_warm.png")        # 12 x 8x8: size*4 + tone
const SKY_RIFT := preload("res://Level6/fx/sky/cinders_rift.png")        # 9 x 8x8: size*3 + tone
const SKY_GLINT := preload("res://Level6/fx/sky/lava_surface_glint.png") # 16 x 16x6: colour*8 + (length-2)
const SKY_PORTAL := preload("res://Level6/fx/sky/portal_spark.png")      # 6 x 8x8: form*2 + colour
const WARM_TONES := ["ff7015", "fcac36", "e33e16", "ffe598"]
const RIFT_TONES := ["66ffc7", "e96697", "87ebef"]


func _cell(t: Texture2D, frame: int, cw: int, ch: int, x: int, y: int) -> void:
	draw_texture_rect_region(t, Rect2(x, y, cw, ch), Rect2(frame * cw, 0, cw, ch))


func _pixel(x: float, y: float, w: int, h: int, hex: String) -> void:
	var u := roundi(x) - _offset
	var v := roundi(y)
	if u + w > 0 and u < 960 and v >= 0 and v + h <= 330:
		draw_rect(Rect2(roundi(x), v, w, h), _c(hex))


func _strip(id: String, x: int, y: int, fps: float) -> void:
	var t: Texture2D = tex[id]
	var w := int(t.get_width() / 4)
	var h := int(t.get_height() / 5)
	if x + w <= _offset or x >= _offset + 960:
		return
	var k := int(_time * fps + 0.000001) % 20
	draw_texture_rect_region(t, Rect2(x, y, w, h), Rect2(k % 4 * w, int(k / 4) * h, w, h))


func _boneyard() -> void:
	_strip("eruption", 1500, 0, 15)
	# Staggered wingbeats; each flock crosses the sky above the canyon.
	var dragon: Texture2D = tex["dragon"]
	for i in 9:
		var sid: int = [2, 0, 1, 3, 0, 1, 0, 1, 2][i]
		var speed: float = [54, 66, 87, 109][sid]
		var size: int = [29, 38, 51, 72][sid]
		var x := 1850.0 - fposmod(_time * speed + [950, 840, 783, 702, 523, 365, 267, 119, 1050][i], 2050.0)
		if x < _offset - 85 or x > _offset + 960:
			continue
		var w := size
		var h := roundi(size * 0.9)
		var k := int(_time * (11.3 - sid * 0.78) + i * 1.23) % 8
		var y := 78.0 + 31.0 * sin(i * 7.74 + _time * 0.88) + 19.0 * cos(i * 2.8 + _time * 0.52) + 3.5 * sin(k * TAU / 8.0)
		draw_texture_rect_region(dragon, Rect2(roundi(x), roundi(y) - int(h / 2), w, h), Rect2(k % 4 * 160, int(k / 4) * 144, 160, 144))
	# Far-off ejecta on ballistic arcs.
	if _offset > 404:
		for i in 63:
			var phase := fposmod(_time * (0.51 + 0.11 * (i % 5)) + i * 0.618, 1.0)
			var reach := float((i * 169 % 235) - 117)
			var height := float(48 + i * 23 % 95)
			var x := 1585.0 + reach * phase
			var y := 116.0 + phase * (32.0 + absf(reach) * 0.28) - 4.0 * height * phase * (1.0 - phase)
			var size := 1 + i % 3
			_pixel(x, y, size, size, "ffe998" if phase < 0.64 else "ff681a")
			_pixel(x - 2.0 * reach / 105.0, y + (1.0 - 2.0 * phase) * 4.0, 2, 2, "f34016")
	# Angled comets with granular wakes.
	for i in 5:
		var f := fposmod(_time * (0.22 + 0.036 * i) + 0.287 * i, 1.0)
		if f > 0.68:
			continue
		var x := 1490.0 - (i * 137 % 604) - f * 324.0
		var y := -15.0 + f * 233.0
		var size := 1 + roundi(sin(f * PI / 0.68) * (1 + i % 3))
		for j in range(29, -1, -1):
			var r := maxi(1, int(size * (1.0 - j / 27.0)))
			if j > 14 and (i * 77 + j * 37 + int(_time * 15)) % 4 < 2:
				continue
			_pixel(x + 3 * j - r, y - j * 2.1 - r, 2 * r, 2 * r, "e2481b" if j > 7 else "ff890a")
		_pixel(x - 1, y - 1, size, size, "ffffbd")


func _sea() -> void:
	var f := loop_frame(_time)
	var cycle := float(f) / CELS
	_time = cycle * LOOP_SEC          # everything here shares the serpent's loop
	# Placements for Kane's remade plate (Level6/zone2/layer_manifest.txt).
	_strip("west", 108, 0, 15)
	_strip("arch", 382, 102, 15)
	_strip("far", 604, 140, 10)
	_strip("terraces", 1490, 10, 12.5)
	_draw_serpent(ORIGIN, f)
	for j in 34:
		var phase := cycle * TAU * (1 + j % 2) + j * 3.87
		if cos(phase) < 0.12:
			continue
		var x := posmod(j * 437 + 89, 1790) + roundi(7.0 * sin(phase))
		var gl := clampi(1 + roundi((3 + j % 11) * cos(phase)), 2, 9)
		var gu := roundi(x) - _offset
		var gv := 288 + j * 17 % 38
		if gu + gl > 0 and gu < 960:
			_cell(SKY_GLINT, (0 if j % 3 else 1) * 8 + gl - 2, 16, 6, roundi(x) - 2, gv - 2)


# The two coils roll through the pool surface (local y 59) with wakes.
func _draw_serpent(origin: Vector2i, frame: int) -> void:
	if origin.x >= _offset + 960 or origin.x + CELL.x <= _offset:
		return
	var a := TAU * float(posmod(frame, CELS)) / CELS
	var surface := origin.y + 59
	var body: Texture2D = tex["leviathan"]
	var glide := 36.0 * sin(a - 0.16) + 3.0 * sin(2 * a + 0.23)
	for i in 2:
		var p := a - 1.52 * i
		var left := origin.x + (60 if i == 0 else 251) - roundi(glide + 5.0 * sin(p))
		var width := 181 if i == 0 else 105
		var submerge := 21.0 if i == 0 else 12.0
		var start := -1
		var stop := -1
		var run := 0
		var prev := -1
		for col in range(width + 1):
			var u := float(col) / width - 0.5
			var drop := roundi(submerge * (1.0 - cos(p - 1.08 * u)))
			if col == width or drop != prev:
				if col > run and prev >= 0:
					draw_texture_rect_region(body, Rect2(left + run, surface - 58 + prev, col - run, 58 - prev), Rect2(191 * i + run, 0, col - run, 58 - prev))
				run = col
				prev = drop
			if col == width:
				break
			if _body == null or _body.get_pixel(191 * i + col, clampi(55 - drop, 0, 57)).a > 0.4:
				if start < 0:
					start = col
				stop = col
		if start < 0:
			continue
		for side in 2:
			var edge := left + (start if side == 0 else stop)
			var sign_x := -1 if side == 0 else 1
			for j in 3:
				var t := fposmod(4 * a / TAU + 0.38 * i + 0.17 * side + j / 3.0, 1.0)
				var w := roundi((13.0 if i == 0 else 9.0) * sin(t * PI))
				if w <= 0:
					continue
				var center := edge + sign_x * roundi(15 * t - 3)
				var hex := "ffcb47" if t < 0.42 else ("ff7515" if t < 0.72 else "de3b0e")
				draw_rect(Rect2(center - (w >> 1), surface + floori(5 * t), w, 1), _c(hex))


func _rift() -> void:
	_strip("whorl", 1316, 0, 15)
	for i in 4:
		var r: Texture2D = tex["rock%d" % (i + 1)]
		var phase := _time * (0.92 + i * 0.18) + i * 1.74
		var x: int = [128, 500, 444, 1731][i] + roundi(4.0 * sin(phase * 0.6))
		var y: int = [75, 102, 173, 43][i] + roundi([9, 13, 7, 11][i] * cos(phase))
		draw_texture(r, Vector2(x, y))
	# Spirits: rise at different speeds, each trail lagging behind its head.
	var souls: Texture2D = tex["souls"]
	for i in 4:
		var clip: Rect2i = [Rect2i(0, 60, 138, 77), Rect2i(67, 91, 112, 62), Rect2i(171, 7, 165, 108), Rect2i(440, 86, 95, 58)][i]
		var p := _time * (0.56 + 0.09 * i) + 3.43 * i
		var x := 594 + clip.position.x + roundi(61.0 * sin(p * 0.47))
		var y := 62 + clip.position.y + roundi(-23.0 * sin(p * 0.47) + 8.0 * sin(p * 2.1))
		if x + clip.size.x > _offset and x < _offset + 960:
			for k in range(0, clip.size.x, 3):
				var wave := roundi(6.0 * (1.0 - float(k) / clip.size.x) * sin(_time * 4.0 + k * 0.063 + i))
				var cw := mini(3, clip.size.x - k)
				draw_texture_rect_region(souls, Rect2(x + k, y + wave, cw, clip.size.y), Rect2(k, 113 * i, cw, clip.size.y))
		for n in 15:
			var d := fposmod(_time * 0.73 + n * 0.73, 1.0)
			_pixel(x + clip.size.x - 14 - 80.0 * d, y + 9 + 44.0 * d + 8.0 * sin(n * 13 + d), 1 + n % 2, 1 + n % 2, "baf3ca" if d < 0.32 else "509aaf")
	for i in 82:
		var t := fposmod(_time * 0.35 + i * 0.617, 1.0)
		var a := i * 8.18 + _time * 2.0 + t
		var r := 62.0 + t * 32.0
		var px := roundi(1432.0 + r * cos(a))
		var py := roundi(95.0 + r * sin(a))
		if px - _offset + 3 > 0 and px - _offset < 960 and py >= 0 and py + 2 <= 330:
			_cell(SKY_PORTAL, (1 + i % 2) * 2 + (1 if i % 4 == 0 else 0), 8, 8, px - 3, py - 3)


func _spark(t: Texture2D, tones: int, tone: int, size: int, a: int, b: int) -> void:
	if a >= 0 and a < 958 and b > 44 and b < 372:
		_cell(t, size * tones + tone, 8, 8, a - 3, b - 3)


func _flicker(a: int, b: int, size: int, hex: String) -> void:
	if a >= 0 and a < 958 and b > 44 and b < 372:
		draw_rect(Rect2(a, b, size, size), _c(hex))


# Cinders and ash in front of the scenery (from the kit's tour.gd), and the
# club seal in the portal on the Final Rift.
func _environment(cam: int) -> void:
	if zone == 1:
		var cycle := float(loop_frame(clock)) / CELS
		for i in 32:
			var travel := fposmod(cycle + i * 0.618033989, 1.0)
			var wind := roundi(13.0 * sin(TAU * cycle * (1 + i % 2) + i))
			var u := posmod(i * 241 + wind - roundi(cam * (0.55 if i % 3 == 0 else 0.9)), 1347)
			var v := 377 - roundi(342.0 * travel)
			if travel < 0.035 or travel > 0.96:
				continue
			var ti := 2 if travel < 0.11 or travel > 0.88 else (0 if i % 3 else 3)
			_spark(SKY_WARM, 4, ti, i % 2, u, v)
		return
	for i in 116:
		var t := clock * (0.38 + 0.12 * (i % 5))
		var drift := 95.0 * t if zone == 0 else 14.0 * cos(t * 4.0 + i)
		var a := posmod(i * 241 + roundi(drift) - roundi(cam * (0.55 if i % 3 == 0 else 0.9)), 1347)
		var b := 370 - posmod(i * 53 + roundi(t * [26, 90, 49][zone]), 331)
		var size := 2 if i % 5 == 0 else i % 2      # a tail used to be a second pixel; Kane's size 2 has it
		if zone == 2:
			_spark(SKY_RIFT, 3, i % 3, size, a, b)
		else:
			_spark(SKY_WARM, 4, (i + int(t * 3)) % 4, size, a, b)
	if zone == 2:
		var portal := 1432 - _offset
		if portal < 910:
			var alpha := smoothstep(888.0, 615.0, float(portal))
			if alpha > 0.01:
				draw_texture(SEAL, Vector2(portal - 48, 91), Color(1, 1, 1, alpha))
