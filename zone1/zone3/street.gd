extends Node2D
# Level 1 — Zone 3: the road to the Gate of Tartarus.
#
# Art (Club-Tartarus-Zone3 kit): backdrop.png 2560 x 496 at world (0,44); road
# from world y 374. gate_doors.png is the closed 464 x 187 composite, top-left at
# world (1848,178), split down the middle; each half slides outward and is
# clipped so the open club painted in the backdrop shows through.
# pillar / chain / brazier draw above actors, no collision, none in the arena.

const WIDTH := 2560
const LIMIT := WIDTH - 960
const BACKDROP_TEX := preload("res://zone3/backdrop.png")
const DOORS_TEX := preload("res://zone3/gate_doors.png")
const PROPS := [
	[preload("res://zone3/pillar.png"), Vector2(26, 345)],
	[preload("res://zone3/chain.png"), Vector2(693, 430)],
	[preload("res://zone3/brazier.png"), Vector2(1460, 375)],
]
const GATE_X := 2080.0
const DOORS_TOP_LEFT := Vector2(1848, 178)
const HALF := 232

var backdrop: Sprite2D
var door_l: Sprite2D
var door_r: Sprite2D
var fg_layer: Node2D
var open_amount := 0.0          # 0 closed .. 1 fully open
var _view_left := 0.0


func _ready() -> void:
	backdrop = _sprite(BACKDROP_TEX, Vector2(0, 44))
	add_child(backdrop)
	living = preload("res://fx/living_bg.gd").attach(self, backdrop, 1, 3, null)
	door_l = _sprite(DOORS_TEX, DOORS_TOP_LEFT)
	door_l.region_enabled = true
	add_child(door_l)
	door_r = _sprite(DOORS_TEX, DOORS_TOP_LEFT + Vector2(HALF, 0))
	door_r.region_enabled = true
	add_child(door_r)
	# One layer above the backdrop so "behind_gate" hall loops sit under them.
	door_l.z_index = 1
	door_r.z_index = 1
	# Living layers sit at the backdrop's layer (relative z 0), so the doors at
	# 1 stay above them and still below stage dressing and the fighters.
	fg_layer = Node2D.new()
	fg_layer.z_as_relative = false
	fg_layer.z_index = 12
	add_child(fg_layer)
	# Foreground props follow the same switch (Mark, Dec 30: off).
	fg_layer.visible = preload("res://fx/stage_dressing.gd").foreground_on
	for p in PROPS:
		fg_layer.add_child(_sprite(p[0], p[1]))
	set_open(0.0)


func _sprite(tex: Texture2D, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return s


func set_open(amount: float) -> void:
	open_amount = clampf(amount, 0.0, 1.0)
	var shift := roundi(float(HALF) * open_amount)
	var w := HALF - shift
	var h := DOORS_TEX.get_height()
	door_l.visible = w > 0
	door_r.visible = w > 0
	if w <= 0:
		return
	# Left half slides left: its visible slice is the right part of the leaf, pinned at x 1876.
	door_l.region_rect = Rect2(shift, 0, w, h)
	door_l.position = DOORS_TOP_LEFT
	# Right half slides right: its visible slice is the left part of the leaf.
	door_r.region_rect = Rect2(HALF, 0, w, h)
	door_r.position = DOORS_TOP_LEFT + Vector2(HALF + shift, 0)


func is_open() -> bool:
	return open_amount >= 1.0


var living: Node2D = null   # living-background layers, when the zone has them


func _process(dt: float) -> void:
	if living != null and is_visible_in_tree():
		living.step(dt)


func set_view(left: float) -> void:
	_view_left = clampf(left, 0.0, float(LIMIT))
	if living != null:
		living.set_view(_view_left)


func step_fx(_dt: float) -> void:
	pass
