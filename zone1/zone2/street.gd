extends Node2D
# Level 1 — Zone 2: Run-Down Broken City scrolling stage with real pixel-art walk-behind foreground.

const WIDTH := 2560
const LIMIT := WIDTH - 960
const BACKDROP_TEX := preload("res://zone2/backdrop.png")
const BARRIER_TEX := preload("res://props/barrier.png")
const LAMP_TEX := preload("res://props/lamp.png")

var backdrop: Sprite2D
var fg_layer: Node2D
var _view_left := 0.0
var _clock := 0.0
var _lamp_glows: Array = []


func _ready() -> void:
	backdrop = Sprite2D.new()
	backdrop.centered = false
	backdrop.texture = BACKDROP_TEX
	backdrop.position = Vector2(0, 44)
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(backdrop)

	# Real pixel-art walk-behind foreground parallax layer (z_index = 12).
	fg_layer = Node2D.new()
	fg_layer.z_as_relative = false
	fg_layer.z_index = 12
	add_child(fg_layer)

	for bx in [240.0, 1080.0, 1890.0]:
		var barrier := Sprite2D.new()
		barrier.texture = BARRIER_TEX
		barrier.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		barrier.centered = false
		barrier.position = Vector2(bx, 540.0 - BARRIER_TEX.get_height() + 8.0)
		fg_layer.add_child(barrier)

	for lx in [580.0, 1520.0, 2340.0]:
		var lamp := Sprite2D.new()
		lamp.texture = LAMP_TEX
		lamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lamp.centered = false
		lamp.position = Vector2(lx, 540.0 - LAMP_TEX.get_height() + 18.0)
		fg_layer.add_child(lamp)
		_lamp_glows.append(lamp)


func set_view(left: float) -> void:
	_view_left = clampf(left, 0.0, float(LIMIT))
	if is_instance_valid(fg_layer):
		fg_layer.position.x = -roundf(_view_left * 0.12)


func step_fx(dt: float) -> void:
	_clock += dt
	for i in _lamp_glows.size():
		var lamp: Sprite2D = _lamp_glows[i]
		if not is_instance_valid(lamp):
			continue
		var flick := 0.92 + 0.08 * sin(_clock * 9.0 + float(i) * 2.1)
		if fmod(_clock * 1.4 + float(i) * 1.7, 4.7) < 0.12:
			flick = 0.72
		lamp.modulate = Color(flick, flick * 0.98, flick * 0.94, 1.0)


func near_edge(_x: float) -> float:
	return 520.0
