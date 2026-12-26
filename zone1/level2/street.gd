extends Node2D
# Level 2 zones (Level-2-Backdrops kit): one 2560 x 496 backdrop per zone,
# upper left at (0, 44). Floor from local y 330 (screen 374) down.
#
# Zone 1 (dance floor) has the shock floor: the kit's shock_tile.png, eight
# 80 x 55 frames at 8 fps. A tile sits at (80 * column, 330 + 55 * lane) in
# backdrop coordinates (columns 0-31, lanes 0-2). Frames 0-2 warn (frame 2 is
# held 0.25 s more), 3-6 discharge, 7 fades. During a discharge anyone whose
# feet are on a lit tile is shocked once (heroes and enemies alike).

const WIDTH := 2560
const LIMIT := WIDTH - 960
const TOP := 44.0
const FLOOR_LOCAL := 330.0
const TILE := Vector2(80, 55)
const COLS := 32
const LANES := 3
const FPS := 8.0
const WARN_HOLD := 0.25
const BACKDROPS := {
	1: preload("res://level2/zone1/backdrop.png"),
	2: preload("res://level2/zone2/backdrop.png"),
	3: preload("res://level2/zone3/backdrop.png"),
}
const SHOCK_TEX := preload("res://level2/zone1/shock_tile.png")
const SHOCK_EVERY := 3.2            # seconds between discharges while a wave is on
const PATTERNS := ["lane", "checker", "columns"]

var zone := 1
var backdrop: Sprite2D
var tiles_layer: Node2D           # above the backdrop, below the fighters
var _view_left := 0.0
var rng := RandomNumberGenerator.new()

# The current discharge.
var shock_on := false            # the floor is live (Zone 1, during a wave)
var shock_wait := 1.6            # until the next warning
var shock_t := -1.0              # time into the current discharge (-1 = none)
var shock_tiles: Array = []      # Vector2i(column, lane)
var shock_id := 0                # changes every discharge (one shock per victim each)
var _pattern_i := 0


func _ready() -> void:
	rng.randomize()
	backdrop = Sprite2D.new()
	backdrop.centered = false
	backdrop.position = Vector2(0, TOP)
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(backdrop)
	tiles_layer = Node2D.new()
	tiles_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tiles_layer.draw.connect(_draw_tiles)
	add_child(tiles_layer)
	set_zone(zone)


func set_zone(z: int) -> void:
	zone = clampi(z, 1, 3)
	if is_instance_valid(backdrop):
		backdrop.texture = BACKDROPS[zone]
	shock_t = -1.0
	shock_tiles.clear()
	shock_wait = 1.6
	_redraw_tiles()


func set_view(left: float) -> void:
	_view_left = clampf(left, 0.0, float(LIMIT))


func near_edge(_x: float) -> float:
	return 520.0


# ------------------------------------------------------------- shock floor

static func lane_of(y: float) -> int:
	return clampi(int(floor((y - (TOP + FLOOR_LOCAL)) / TILE.y)), 0, LANES - 1)


static func column_of(x: float) -> int:
	return clampi(int(floor(x / TILE.x)), 0, COLS - 1)


func frame() -> int:
	if shock_t < 0.0:
		return -1
	var warn_end := 3.0 / FPS + WARN_HOLD
	if shock_t < 2.0 / FPS:
		return int(shock_t * FPS)
	if shock_t < warn_end:
		return 2
	return mini(3 + int((shock_t - warn_end) * FPS), 8)


func discharging() -> bool:
	var f := frame()
	return f >= 3 and f <= 6


# live: the floor works (a wave is on). Call every frame.
func step_shock(dt: float, live: bool) -> void:
	shock_on = live and zone == 1
	if shock_t >= 0.0:
		shock_t += dt
		if frame() >= 8:
			shock_t = -1.0
			shock_tiles.clear()
		_redraw_tiles()
		return
	if not shock_on:
		return
	shock_wait -= dt
	if shock_wait <= 0.0:
		_start_discharge()
		shock_wait = SHOCK_EVERY


func _start_discharge() -> void:
	shock_id += 1
	shock_t = 0.0
	shock_tiles.clear()
	var c0 := column_of(_view_left)
	var c1 := mini(COLS - 1, column_of(_view_left + 959.0))
	var kind: String = PATTERNS[_pattern_i % PATTERNS.size()]
	_pattern_i += 1
	match kind:
		"lane":
			var lane := rng.randi_range(0, LANES - 1)
			for c in range(c0, c1 + 1):
				shock_tiles.append(Vector2i(c, lane))
		"checker":
			var odd := rng.randi_range(0, 1)
			for c in range(c0, c1 + 1):
				for l in LANES:
					if (c + l) % 2 == odd:
						shock_tiles.append(Vector2i(c, l))
		"columns":
			var span := c1 - c0 + 1
			var a := c0 + rng.randi_range(0, maxi(0, span / 2 - 2))
			var b := c0 + span / 2 + rng.randi_range(0, maxi(0, span / 2 - 2))
			for c in [a, a + 1, b, b + 1]:
				if c <= c1:
					for l in LANES:
						shock_tiles.append(Vector2i(c, l))
	_redraw_tiles()


# Is a fighter whose feet are at world position p standing on a live tile?
func shocks_at(p: Vector2) -> bool:
	if not discharging():
		return false
	return shock_tiles.has(Vector2i(column_of(p.x), lane_of(p.y)))


func _redraw_tiles() -> void:
	if is_instance_valid(tiles_layer):
		tiles_layer.queue_redraw()


func _draw_tiles() -> void:
	var f := frame()
	if f < 0 or f > 7:
		return
	for tl in shock_tiles:
		var at := Vector2(tl.x * TILE.x, TOP + FLOOR_LOCAL + tl.y * TILE.y)
		tiles_layer.draw_texture_rect_region(SHOCK_TEX, Rect2(at, TILE), Rect2(f * TILE.x, 0, TILE.x, TILE.y))
