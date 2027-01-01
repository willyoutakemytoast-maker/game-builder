extends Node2D
# LilReaperJR • Midnight Requiem V2 screen-space cinematic overlay.
# Place at (0, 44) on a CanvasLayer strictly below the HUD and above gameplay.
# Preserves the approved timing, weapon-tip smoke origin, 2.2s fill, pitch-black
# staggered silver strikes, behind-enemy reveal, sheath click impact, and dissolve.

signal impact
signal finished
signal locked(value: bool)

const HITS := [3.78, 3.96, 4.15, 4.33, 4.44, 4.54, 4.73]
const KNIGHT := preload("knight.png")
const CLOUD_SHADER := preload("cloud.gdshader")
const SEQUENCE_WAV := preload("sequence.wav")

const LOCK_AT := 1.55
const SMOKE_START := 1.48
const SMOKE_FULL := 3.69
const SMOKE_CLEAR_START := 4.97
const SMOKE_END := 5.52
const IMPACT_AT := 5.68
const END_AT := 7.50

var strikes := Node2D.new()
var audio := AudioStreamPlayer.new()
var cloud := ColorRect.new()
var clock: float = -1.0
var marks: Array = []
var entry := Vector2.ZERO
var exit_point := Vector2.ZERO
var field := Vector2(960.0, 496.0)
var side: int = 1
var tip := Vector2.ZERO
var sprite_scale: float = 0.145
var _lock_emitted := false
var _impact_emitted := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	audio.stream = SEQUENCE_WAV
	audio.bus = "SFX"
	add_child(audio)
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud.material = ShaderMaterial.new()
	cloud.material.shader = CLOUD_SHADER
	add_child(cloud)
	fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx_layer.draw.connect(_draw_v2)
	add_child(fx_layer)   # above the cloud, below the strike marks
	add_child(strikes)
	strikes.draw.connect(draw_marks)
	hide()


func _recompute_tip() -> void:
	var ratio := sprite_scale / 0.15
	tip = entry + Vector2(float(side) * 48.0 * ratio, -135.0 * ratio)
	if cloud.material is ShaderMaterial:
		cloud.material.set_shader_parameter("tip", tip)
		cloud.material.set_shader_parameter("field", field)
		cloud.material.set_shader_parameter("facing", float(side))


func start(area: Vector2, feet: Vector2, behind: Vector2, targets: Array, direction: int = 1, sound: bool = true, start_offset: float = 0.0, scale_override: float = 0.145) -> bool:
	if clock >= 0.0:
		return false
	# An empty screen still casts: the sweep plays with no one to mark.
	marks = targets.duplicate()
	field = area
	entry = feet
	exit_point = behind
	side = -1 if direction < 0 else 1
	sprite_scale = maxf(0.06, scale_override)
	cloud.size = area
	_recompute_tip()
	cloud.hide()
	clock = maxf(0.0, start_offset)
	_lock_emitted = false
	_impact_emitted = false
	show()
	if sound:
		audio.play(clock)
	strikes.queue_redraw()
	fx_layer.queue_redraw()
	queue_redraw()
	return true


func update_anchors(feet: Vector2, behind: Vector2, targets: Array) -> void:
	if clock < 0.0 or _lock_emitted:
		return
	entry = feet
	exit_point = behind
	if not targets.is_empty():
		marks = targets.duplicate()
	_recompute_tip()


# Same spots on the street after the camera moved; allowed at any point of the cast.
func place(feet: Vector2, behind: Vector2) -> void:
	if clock < 0.0 or (feet == entry and behind == exit_point):
		return
	entry = feet
	exit_point = behind
	_recompute_tip()


func is_active() -> bool:
	return clock >= 0.0


func is_blackout_active() -> bool:
	return clock >= 3.35 and clock < 5.32


func cancel() -> void:
	if clock < 0.0:
		return
	var needs_unlock := _lock_emitted and not _impact_emitted
	clock = -1.0
	_lock_emitted = false
	_impact_emitted = false
	audio.stop()
	cloud.hide()
	hide()
	marks.clear()
	if needs_unlock:
		locked.emit(false)
	finished.emit()


func _process(dt: float) -> void:
	step(dt)


func step(dt: float) -> void:
	if clock < 0.0:
		return
	var old := clock
	clock += dt
	if not _lock_emitted and old < LOCK_AT and clock >= LOCK_AT:
		_lock_emitted = true
		locked.emit(true)
	if not _impact_emitted and old < IMPACT_AT and clock >= IMPACT_AT:
		_impact_emitted = true
		impact.emit()
		if clock < 0.0:
			return
		if _lock_emitted:
			locked.emit(false)
	cloud.visible = clock >= SMOKE_START and clock < SMOKE_END
	if cloud.material is ShaderMaterial:
		cloud.material.set_shader_parameter("age", clock - SMOKE_START)
	if clock >= END_AT:
		cancel()
		return
	strikes.queue_redraw()
	fx_layer.queue_redraw()
	queue_redraw()


# Kane's glint (reaper/fx/requiem_glint.png, 6 x 48x48 at 12 fps, anchor
# 24,24; drawn cross ~35 px), sized to the old cross and faded the same way.
const REQUIEM_GLINT := preload("res://reaper/fx/requiem_glint.png")
# Midnight Requiem V2 native FX (Kane, test only), at the knight's ratio, mirrored with facing.
const TIP_SMOKE := preload("res://reaper/fx/mr_tip_smoke.png")        # 8 x 96x128, pivot 48,124
const PHANTOM := preload("res://reaper/fx/mr_phantom_skull.png")      # 4x4 of 256x192, pivot 24,168
const SURGE := preload("res://reaper/fx/mr_surge_waves.png")          # 8 x 480x280, pivot 40,140
const CRESCENT := preload("res://reaper/fx/mr_silver_crescent.png")   # 7 x 120x80, centre
const CHIPS := preload("res://reaper/fx/mr_sheath_chips.png")         # 6 x 48x48, centre
const PLUME := preload("res://reaper/fx/mr_exit_plume.png")           # 11 x 192x128, pivot 96,124
var fx_layer := Node2D.new()

func _cell(canvas: CanvasItem, tex: Texture2D, at: Vector2, pivot: Vector2, size: Vector2, col: int, row: int, sx: float, sy: float, alpha := 1.0) -> void:
	canvas.draw_set_transform(at.round(), 0.0, Vector2(sx, sy))
	canvas.draw_texture_rect_region(tex, Rect2(-pivot, size), Rect2(col * size.x, row * size.y, size.x, size.y), Color(1, 1, 1, alpha))
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_v2() -> void:
	var t := clock
	if t < 0.0:
		return
	var ratio := sprite_scale / 0.15
	var sx := float(side) * ratio
	# Surge waves: three roll outward from the tip at 180 px/s, fade with the clear.
	for st in [2.06, 2.50, 2.94]:
		if t >= st and t < SMOKE_END:
			var at := tip + Vector2(float(side) * 180.0 * (t - st), 0.0)
			_cell(fx_layer, SURGE, at, Vector2(40, 140), Vector2(480, 280), int(t * 10.0) % 8, 0, sx, ratio, 1.0 - smoothstep(SMOKE_CLEAR_START, SMOKE_END, t))
	# Phantom skull coalescing from the blade.
	if t >= 1.63 and t < 3.47:
		var pf := clampi(int((t - 1.63) / 1.84 * 16.0), 0, 15)
		_cell(fx_layer, PHANTOM, tip, Vector2(24, 168), Vector2(256, 192), pf % 4, pf / 4, sx, ratio)
	# Tip smoke.
	if t > SMOKE_START and t < 2.85:
		_cell(fx_layer, TIP_SMOKE, tip, Vector2(48, 124), Vector2(96, 128), int(t * 12.0) % 8, 0, sx, ratio)
	# Exit plume at the real exit point.
	if t > 6.35 and t < 7.45:
		_cell(fx_layer, PLUME, exit_point, Vector2(96, 124), Vector2(192, 128), clampi(int((t - 6.35) * 10.0), 0, 10), 0, sx, ratio)


func _draw_star(canvas: CanvasItem, p: Vector2, r: float, core: Color, _glow: Color) -> void:
	var span := maxf(4.0, roundf(r)) * 2.5
	var k := span / 35.0
	var f := int(Time.get_ticks_msec() / 83) % 6
	canvas.draw_texture_rect_region(REQUIEM_GLINT, Rect2(p.round() - Vector2(24, 24) * k, Vector2(48, 48) * k), Rect2(f * 48, 0, 48, 48), Color(1, 1, 1, core.a))


func flash(p: Vector2, angle: float, age: float) -> void:
	if age < 0.0 or age > 0.28:
		return
	var fade := clampf(1.45 - age * 5.2, 0.0, 1.0)
	var v := Vector2.from_angle(angle) * minf(64.0, 32.0 + age * 440.0)
	var widths := [8.5, 4.2, 1.8]
	var cols := ["304679", "88ceff", "ffffff"]
	strikes.draw_set_transform(p.round(), angle)
	strikes.draw_texture_rect_region(CRESCENT, Rect2(-60, -40, 120, 80), Rect2(mini(6, int(age * 25.0)) * 120, 0, 120, 80))
	strikes.draw_set_transform(Vector2.ZERO)
	if age < 0.14:
		_draw_star(strikes, p, 12.0 * fade, Color(1.0, 1.0, 1.0, fade), Color(0.55, 0.78, 1.0, fade * 0.8))
	for k in 12:
		strikes.draw_circle(p + Vector2.from_angle(float(k) * 2.4) * (6.0 + age * (88.0 + float(k) * 13.0)), 1.6 * fade, Color(1.0, 1.0, 1.0, fade))


func _draw() -> void:
	var t := clock
	if t < 0.0:
		return
	var ratio := sprite_scale / 0.15

	# 1. Red summon floor seal + back smoke plume surging up out of the circle (0.58 -> 2.45 s)
	var circle_q := 0.0
	if t > 0.58 and t < 2.45:
		circle_q = minf(1.0, minf((t - 0.58) * 3.0, (2.45 - t) * 2.0))
		draw_set_transform(entry, 0.0, Vector2(circle_q * ratio, circle_q * 0.32 * ratio))
		draw_circle(Vector2.ZERO, 54.0, Color("8a0018bf"))
		draw_arc(Vector2.ZERO, 54.0, 0.0, TAU, 64, Color("ff3542"), 3.0)
		for i in 5:
			draw_line(
				Vector2.from_angle(float(i) * TAU / 5.0 + t) * 48.0,
				Vector2.from_angle(float(i + 2) * TAU / 5.0 + t) * 48.0,
				Color("ff3542"),
				3.0
			)
		draw_set_transform(Vector2.ZERO)
		# Back layer: thick billowing black smoke flowing up and fanning out behind LilReaperJR
		for j in 24:
			var fj := float(j)
			var rise := fmod((t - 0.58) * 0.85 + fj * 0.19, 1.0)
			var ang := PI + fj * PI / 23.0 + sin(t * 1.6 + fj) * 0.18
			var spread := (24.0 + 46.0 * (0.35 + 0.65 * rise)) * circle_q * ratio
			var px := cos(ang) * spread + sin(t * 2.1 + fj * 1.7) * 9.0 * ratio
			var py := sin(ang) * 14.0 * circle_q * ratio - rise * 105.0 * ratio
			var puff_r := maxf(5.0, (18.0 - rise * 7.0) * circle_q * ratio)
			var puff_a := circle_q * (1.0 - rise * 0.88) * 0.94
			draw_circle(entry + Vector2(px, py) - Vector2(0.0, 2.0), puff_r + 2.0, Color(0.16, 0.19, 0.29, puff_a * 0.55))
			draw_circle(entry + Vector2(px, py), puff_r, Color(0.015, 0.015, 0.03, puff_a))

	# 2. Headless Knight three-pose atlas:
	#    pose 0 (0.66..1.29): appear, hand on hilt
	#    pose 1 (1.29..5.00): draw rapier
	#    pose 2 (5.00..6.92): revealed behind enemies, sheath click at 5.68, dissolve
	if t > 0.66 and t < 6.95:
		var j := 0 if t < 1.29 else (1 if t < 5.0 else 2)
		var anchor := entry if j < 2 else exit_point
		var start_x: int = [0, 428, 995][j]
		var w: int = [428, 640, 541][j]
		var pivot_x: int = [223, 731, 1310][j]
		draw_set_transform(anchor, 0.0, Vector2(sprite_scale * float(side), sprite_scale))
		var alpha := minf(1.0, minf((t - 0.66) * 5.0, (6.95 - t) * 2.4))
		for y in range(0, 1024, 8):
			var width := minf(float(w), 640.0 - 77.0 * minf(float(y) / 600.0, 1.0)) if j == 1 else float(w)
			draw_texture_rect_region(
				KNIGHT,
				Rect2(float(start_x - pivot_x), float(y - 990), width, 8.0),
				Rect2(float(start_x), float(y), width, 8.0),
				Color(1.0, 1.0, 1.0, alpha)
			)
		draw_set_transform(Vector2.ZERO)

	# 2b. Front layer: heavy black smoke billowing OUT over the red summon circle rim & around his boots
	if circle_q > 0.01:
		for j in 28:
			var fj := float(j)
			var rise := fmod((t - 0.58) * 0.92 + fj * 0.27, 1.0)
			var ang := fj * PI / 27.0 + sin(t * 1.4 + fj) * 0.14
			var rad_x := (14.0 + 48.0 * (0.4 + 0.6 * absf(sin(fj * 1.7)))) * circle_q * ratio * (0.85 + rise * 0.45)
			var rad_y := 16.0 * circle_q * ratio
			var px := cos(ang) * rad_x + sin(t * 2.0 + fj * 2.3) * 6.0 * ratio
			var py := sin(ang) * rad_y - rise * rise * 68.0 * ratio
			var puff_r := maxf(4.0, (15.5 - rise * 7.5) * circle_q * ratio)
			var puff_a := circle_q * (1.0 - rise * 0.86) * 0.95
			# Subtle slate-charcoal rim so black smoke pops visibly over both the red circle and dark street
			draw_circle(entry + Vector2(px, py - 1.5), puff_r + 1.8, Color(0.18, 0.21, 0.31, puff_a * 0.62))
			draw_circle(entry + Vector2(px, py), puff_r, Color(0.015, 0.015, 0.03, puff_a))

	# 3. Crisp silver glint star on rapier tip right as blade finishes drawing (1.29..1.58)
	if t >= 1.29 and t <= 1.62:
		var gu := clampf((t - 1.29) / 0.33, 0.0, 1.0)
		var gp := sin(gu * PI)
		_draw_star(self, tip, (5.0 + 13.0 * gp) * ratio, Color.WHITE, Color(0.55, 0.80, 1.0, 0.9 * gp))

	# 4. Blended weapon-originating black & smoke-blue wisps (1.48..2.85 s)
	if false and t > SMOKE_START and t < 2.85:   # replaced by Kane's tip smoke (fx_layer)
		var wisp_fade := clampf((2.85 - t) * 3.0, 0.0, 1.0)
		for j in 4:
			for i in 48:
				var v := float(i) / 48.0
				if t - SMOKE_START < v * 0.65 + float(j) * 0.065:
					continue
				var a := t * 6.0 - v * 7.5 + float(j) * 1.9
				var p := Vector2(
					float(side) * (-float(j) * 5.0 + v * (26.0 + 14.0 * cos(float(j) * 2.0)) + sin(a) * v * 16.0),
					float(j) * 6.0 - v * (47.0 + 15.0 * sin(float(j) * 3.0)) + cos(a) * v * 8.0
				) * ratio
				var col := Color(0.025, 0.028, 0.06, (1.0 - v) * wisp_fade) if (i + j) % 3 != 0 else Color(0.14, 0.19, 0.32, (1.0 - v) * wisp_fade * 0.85)
				draw_circle(tip + p, (1.7 + v * 9.5) * ratio, col)

	# 5. Blended shadow-smoke dissolve wisps when LilReaperJR vanishes behind the enemies (6.35..7.45 s)
	if false and t > 6.35 and t < 7.45:   # replaced by Kane's exit plume (fx_layer)
		var du := clampf((t - 6.35) / 1.10, 0.0, 1.0)
		var d_alpha := sin(du * PI)
		for j in 24:
			var fj := float(j)
			var rise := fmod(du * 1.4 + fj * 0.27, 1.0)
			var ox := sin(fj * 2.9 + t * 3.2) * (24.0 + rise * 18.0) * ratio
			var oy := (-12.0 - rise * 135.0) * ratio
			var r := maxf(2.0, (9.5 - rise * 6.5) * ratio)
			var col := Color(0.03, 0.03, 0.065, d_alpha * (1.0 - rise) * 0.9) if j % 3 != 0 else Color(0.22, 0.28, 0.44, d_alpha * (1.0 - rise) * 0.72)
			draw_circle(exit_point + Vector2(ox, oy), r, col)


func draw_marks() -> void:
	if clock < 0.0:
		return
	var ratio := sprite_scale / 0.15

	for i in marks.size():
		var slot := i % 3
		flash(marks[i], 0.54 if slot != 1 else -0.65, clock - float(HITS[slot]))
		flash(marks[i], -0.65 if slot != 1 else 0.54, clock - float(HITS[[4, 3, 5][slot]]))
		for a in [-0.74, 0.74]:
			flash(marks[i], a, clock - 4.73)

	# Sheath chips on each enemy the 5.68 impact really struck.
	var ca := clock - IMPACT_AT
	if ca >= 0.0 and ca < 0.3 and _impact_emitted:
		for m in marks:
			strikes.draw_texture_rect_region(CHIPS, Rect2(Vector2(m).round() - Vector2(24, 24), Vector2(48, 48)), Rect2(mini(5, int(ca * 20.0)) * 48, 0, 48, 48))
	# Crisp silver hilt glint star on the 5.68 s sheath click!
	if absf(clock - IMPACT_AT) < 0.15:
		var pulse := 1.0 - absf(clock - IMPACT_AT) / 0.15
		var p := exit_point + Vector2(7.0 * float(side), -77.0) * ratio
		_draw_star(strikes, p, (9.0 + 11.0 * pulse) * ratio, Color.WHITE, Color(0.58, 0.82, 1.0, 0.9 * pulse))
