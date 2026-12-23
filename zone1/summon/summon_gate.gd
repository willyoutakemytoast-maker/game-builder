extends Node2D
# Rosa-style summon for every support: when the support is called, a sigil
# circle opens beside the player (the circle itself is the kit's own
# Circle.png, redrawn in Rosa's style), a wall of flames flares up and the
# character rises out of it, the flames settle while they work, and they
# flare again as the character leaves.
#
# The look can change per character: tint (any colour), and style
#   "fire"      flames (natural fire colours when natural = true)
#   "smoke"     dark rolling smoke instead of flames
#   "lightning" coloured flames plus bolts striking the circle
#   "water"     blue flames that read as a splash column
#
# Two of these nodes are made for each summon: a back layer drawn under the
# character and a front layer drawn over it. Both follow the kit node they
# are attached to (position, scale and z order). demo.step_summon_gates()
# steps them once a frame, next to the supports.

const FIRE := preload("res://props/ground_fire.png")   # 4 frames of 99x59
const FW := 99.0
const FH := 59.0
const SHADER := preload("res://summon/summon_tint.gdshader")

var style := "fire"
var tint := Color(1, 0.3, 0.2)
var natural := false
var front := true
var width := 96.0           # circle width in the kit's local units
var peak := 0.45            # time of the tallest flare as the character appears
var close_at := -1.0        # time the leaving flare starts (< 0: when the kit ends)
var close_len := 0.65
var target: Node2D = null   # the kit node the gate follows
var anchor := Vector2.ZERO  # circle centre in the kit node's local space
var scale_mult := 1.0       # extra scale on top of the kit node's
var circle_tex: Texture2D = null  # for kits with no circle of their own: drawn by the back layer
var active_check: Callable  # returns true while the kit is still casting

var t := -1.0
var _closing := -1.0
var _seed := 0
var _fx: Node2D             # bolts and smoke puffs, drawn without the tint shader
var _ring: Node2D           # the optional circle, also drawn without the shader


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	_fx = Node2D.new()
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_ring = Node2D.new()
	_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ring.show_behind_parent = true
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_apply_look()


func _apply_look() -> void:
	var mat := material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("natural", 1.0 if natural else 0.0)
	mat.set_shader_parameter("smoke", 1.0 if style == "smoke" else 0.0)


func start(kit: Node2D, checker: Callable = Callable()) -> void:
	target = kit
	active_check = checker
	t = 0.0
	_closing = -1.0
	_seed = randi()
	_apply_look()
	_follow()
	visible = true
	queue_redraw()


func stop() -> void:
	t = -1.0
	visible = false
	queue_redraw()
	if is_instance_valid(_fx):
		_fx.queue_redraw()
	if is_instance_valid(_ring):
		_ring.queue_redraw()


func is_running() -> bool:
	return t >= 0.0


func _follow() -> void:
	if not is_instance_valid(target):
		return
	global_position = target.to_global(anchor)
	scale = target.global_scale * scale_mult
	z_as_relative = false
	z_index = target.z_index + (1 if front else -1)


func step(dt: float) -> void:
	if t < 0.0:
		return
	t += dt
	_follow()
	var still := is_instance_valid(target) and (not active_check.is_valid() or bool(active_check.call()))
	if _closing < 0.0:
		if close_at >= 0.0 and t >= close_at:
			_closing = close_at
		elif not still and t > peak + 0.3:
			_closing = t
	if _closing >= 0.0 and t > _closing + close_len + 0.05:
		stop()
		return
	queue_redraw()
	_fx.queue_redraw()
	_ring.queue_redraw()


# The circle opens like Rosa's: it grows out from a point, holds, then shrinks away.
func _draw_ring() -> void:
	if t < 0.0 or front or circle_tex == null:
		return
	var grow := smoothstep(0.0, 0.3, t)
	var a := smoothstep(0.0, 0.15, t)
	if _closing >= 0.0:
		var u := (t - _closing) / close_len
		grow *= 1.0 - smoothstep(0.45, 1.0, u)
		a *= 1.0 - smoothstep(0.55, 1.0, u)
	if grow <= 0.01:
		return
	var sz := circle_tex.get_size() * (0.25 + 0.75 * grow)
	_ring.draw_texture_rect(circle_tex, Rect2(-sz * 0.5, sz), false, Color(1, 1, 1, a))


# 0..1 strength of the flames: a big flare as the character appears, a low
# lick while they work, and a second flare as they leave.
func flare() -> float:
	var open := smoothstep(0.0, peak, t) * (1.0 - smoothstep(peak + 0.22, peak + 0.85, t))
	var idle := 0.12 * smoothstep(0.0, peak, t)
	var leave := 0.0
	if _closing >= 0.0:
		var u := t - _closing
		leave = smoothstep(0.0, close_len * 0.4, u) * (1.0 - smoothstep(close_len * 0.55, close_len, u))
		idle *= 1.0 - smoothstep(0.0, close_len, u)
	return maxf(maxf(open, leave), idle)


func _rim(k: int, n: int) -> Vector2:
	var a := TAU * float(k) / float(n) + 0.3
	return Vector2(cos(a) * width * 0.42, sin(a) * width * 0.375 * 0.42)


# Rosa's flame shape: a tall wall along the back of the circle and low licks
# on the near left and right edges, leaving the middle open.
const BACK_FLAMES := [[-0.28, -0.08, 0.5, 0.78], [0.0, -0.13, 0.58, 1.15], [0.28, -0.08, 0.5, 0.78]]
const FRONT_FLAMES := [[-0.36, 0.10, 0.34, 0.42], [0.36, 0.10, 0.34, 0.42]]


func _draw() -> void:
	if t < 0.0:
		return
	var f := flare()
	if f <= 0.01:
		return
	var list: Array = FRONT_FLAMES if front else BACK_FLAMES
	var i := 0
	for fl in list:
		i += 1
		var p := Vector2(fl[0] * width, fl[1] * width)
		var wob := 0.88 + 0.12 * sin(t * 9.0 + float(i) * 2.1)
		var h := width * 1.04 * float(fl[3]) * (0.2 + 0.8 * f) * wob
		var w := width * float(fl[2])
		var fr := (int(t * 14.0) + i * 3) % 4
		var a := clampf(f * 1.8, 0.0, 1.0) * (0.8 if style == "smoke" else 1.0)
		draw_texture_rect_region(FIRE, Rect2(p.x - w * 0.5, p.y - h + 3.0, w, h), Rect2(fr * FW, 0.0, FW, FH), Color(1, 1, 1, a))


func _draw_fx() -> void:
	if t < 0.0:
		return
	var f := flare()
	if style == "smoke":
		# Rolling puffs rising from the rim.
		for k in 10:
			var q := fposmod(t * 0.9 + float(k) * 0.37, 1.0)
			var p := _rim(k * 7, 10)
			if (p.y < 0.0) == front:
				continue
			var pos := p + Vector2(sin(q * 5.0 + k) * 8.0, -q * 120.0 * (0.3 + f))
			var r := (6.0 + q * 16.0) * (0.4 + f)
			var c := tint.darkened(0.55)
			c.a = (1.0 - q) * f * 0.55
			_fx.draw_circle(pos, r, c)
			var hi := tint.lightened(0.15)
			hi.a = c.a * 0.5
			_fx.draw_circle(pos + Vector2(-r * 0.25, -r * 0.3), r * 0.55, hi)
	elif style == "lightning" and front and f > 0.35:
		# Bolts striking the circle, re-drawn every few frames.
		var rng := RandomNumberGenerator.new()
		rng.seed = _seed + int(t * 16.0)
		var core := Color(1, 1, 1, clampf(f, 0.0, 1.0))
		var glow := tint
		glow.a = clampf(f, 0.0, 1.0) * 0.8
		for b in 3:
			var end := _rim(rng.randi_range(0, 8), 9)
			var pts := PackedVector2Array()
			var top := Vector2(end.x + rng.randf_range(-30.0, 30.0), -170.0)
			for i in 8:
				var u := float(i) / 7.0
				var p := top.lerp(end, u)
				if i > 0 and i < 7:
					p.x += rng.randf_range(-11.0, 11.0)
				pts.append(p)
			_fx.draw_polyline(pts, glow, 4.0)
			_fx.draw_polyline(pts, core, 1.5)
