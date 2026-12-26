extends Node2D
# Inside-the-club and coast zones: one 2560 x 496 backdrop per zone, upper
# left at (0, 44), floor from local y 330 (screen 374) down.
#   Level 2 (Level-2-Backdrops kit): dance floor, VIP lounge, boiler room.
#   Level 3 (Crimson Coast kit, res://Level3): Devil's Boardwalk, Shipwreck
#   Beach, the Boiling Lagoon.
#
# Hazards (all hit heroes and enemies alike; the host applies the hits):
#   Level 2 Zone 1 shock floor: the kit's shock_tile.png, eight 80 x 55
#     frames at 8 fps, a tile at (80 * column, 330 + 55 * lane). Frames 0-2
#     warn (frame 2 held 0.25 s more), 3-6 discharge, 7 fades.
#   Level 3 Zone 2 surf: the lane is marked for 1 s, then a wave rolls in from
#     the right (390 px/s, 3.25 s). Every 5.3 s during a wave.
#   Level 3 Zone 3 steam: a patch by the hero is marked for 1 s, then erupts
#     (live for 0.68 s). Every 3.6 s during a wave.
#   Level 4 (Lemon kit, res://Level4), a flashing oval marks each one 1.05 s
#   ahead, by the hero, during waves:
#     Zone 1 falling fruit (every 4.4 s): Sour on impact (0.23 s).
#     Zone 2 hydraulic press (every 5.7 s): 2 damage and a knockdown (0.23 s);
#       four conveyor belts push fighters along at 59 px/s.
#     Zone 3 dripping pipe (every 4.8 s): an acid pool, Sour for 1.64 s.
#     Broken dispensers and barrels leave an acid pool too (add_pool).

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
	2: {
		1: preload("res://level2/zone1/backdrop.png"),
		2: preload("res://level2/zone2/backdrop.png"),
		3: preload("res://level2/zone3/backdrop.png"),
	},
	3: {
		1: preload("res://Level3/zone1/backdrop.png"),
		2: preload("res://Level3/zone2/backdrop.png"),
		3: preload("res://Level3/zone3/backdrop.png"),
	},
	4: {
		1: preload("res://Level4/zone1/backdrop.png"),
		2: preload("res://Level4/zone2/backdrop.png"),
		3: preload("res://Level4/zone3/backdrop.png"),
	},
}
const L4_ART := {
	"fall": preload("res://Level4/fx/fall.png"),       # 4 x 112x112, pivot (56,104)
	"splash": preload("res://Level4/fx/splash.png"),   # 4 x 160x126, pivot (80,118)
	"pool": preload("res://Level4/fx/pool.png"),       # 4 x 160x64, pivot (80,56)
	"belt": preload("res://Level4/fx/belt.png"),       # 3 x 256x48, pivot (128,24)
	"press": preload("res://Level4/fx/press.png"),     # 3 x 160x240, pivot (80,232)
	"pipe": preload("res://Level4/fx/pipe.png"),       # 3 x 160x240, pivot (108,232)
}
const L4_EVERY := {1: 4.4, 2: 5.7, 3: 4.8}
const L4_WARN := 1.05
const LANE_Y := [399.0, 450.0, 503.0]
# Zone 2 conveyors: [x, lane, direction]
const BELTS := [[470.0, 1, 1], [1020.0, 0, -1], [1450.0, 2, 1], [2060.0, 1, -1]]
const BELT_SPEED := 59.0
const SHOCK_TEX := preload("res://level2/zone1/shock_tile.png")
const SHOCK_EVERY := 3.2            # seconds between discharges while a wave is on
const PATTERNS := ["lane", "checker", "columns"]

const WAVE_TEX := preload("res://Level3/fx/wave.png")     # 4 x 224x144, pivot (112,136)
const STEAM_TEX := preload("res://Level3/fx/steam.png")   # 4 x 144x192, pivot (72,184)
const SURF_EVERY := 5.3
const STEAM_EVERY := 3.6
const HAZARD_WARN := 1.0
const SURF_SPEED := 390.0
const SURF_LIFE := 3.25
const SURF_HALF := Vector2(79.0, 27.0)
const STEAM_LIVE := 0.68
const STEAM_LIFE := 1.0
const STEAM_HALF := Vector2(34.0, 27.0)

var level := 2
var zone := 1
var backdrop: Sprite2D
var tiles_layer: Node2D           # above the backdrop, below the fighters
var top_layer: Node2D             # the press, the pipe, falling fruit: over the fighters
var clock := 0.0
# Level 4 hazards: {"type": fall/press/pipe/pool, "x", "y", "t" (from -warn), "id"}
var citrus: Array = []
var citrus_wait := 3.0
var _view_left := 0.0
var rng := RandomNumberGenerator.new()

# The current shock discharge (Level 2 Zone 1).
var shock_on := false            # the floor is live (during a wave)
var shock_wait := 1.6            # until the next warning
var shock_t := -1.0              # time into the current discharge (-1 = none)
var shock_tiles: Array = []      # Vector2i(column, lane)
var shock_id := 0                # changes every discharge (one shock per victim each)
var _pattern_i := 0

# Coast hazards (Level 3): {"type", "x", "y", "t" (from -HAZARD_WARN), "id"}
var coast: Array = []
var coast_wait := 3.0
var coast_id := 0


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
	top_layer = Node2D.new()
	top_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_layer.z_as_relative = false
	top_layer.z_index = 4
	top_layer.draw.connect(_draw_top)
	add_child(top_layer)
	set_zone(zone)


func set_level_zone(lv: int, z: int) -> void:
	level = clampi(lv, 2, 4)
	set_zone(z)


func set_zone(z: int) -> void:
	zone = clampi(z, 1, 3)
	if is_instance_valid(backdrop):
		backdrop.texture = BACKDROPS[level][zone]
	shock_t = -1.0
	shock_tiles.clear()
	shock_wait = 1.6
	coast.clear()
	coast_wait = 3.0
	citrus.clear()
	citrus_wait = 3.0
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
	shock_on = live and level == 2 and zone == 1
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


# ------------------------------------------------------------ coast hazards

# live: a wave is on. hero: the hero's feet; facing: +1 / -1.
func step_coast(dt: float, live: bool, hero: Vector2, facing: int) -> void:
	for h in coast.duplicate():
		h["t"] = float(h["t"]) + dt
		if h["type"] == "surf" and float(h["t"]) >= 0.0:
			h["x"] = float(h["x"]) - SURF_SPEED * dt
		var life := SURF_LIFE if h["type"] == "surf" else STEAM_LIFE
		if float(h["t"]) > life:
			coast.erase(h)
	if level == 3 and live and (zone == 2 or zone == 3):
		coast_wait -= dt
		if coast_wait <= 0.0:
			coast_id += 1
			if zone == 2:
				coast_wait = SURF_EVERY
				coast.append({"type": "surf", "x": _view_left + 1100.0, "y": hero.y, "t": -HAZARD_WARN, "id": coast_id})
			else:
				coast_wait = STEAM_EVERY
				var x := clampf(hero.x + facing * 38.0, _view_left + 50.0, _view_left + 900.0)
				coast.append({"type": "steam", "x": x, "y": hero.y, "t": -HAZARD_WARN, "id": coast_id})
	_redraw_tiles()


# The live hazards that would hit a fighter whose feet are at p: [ids].
func coast_hits(p: Vector2) -> Array:
	var out := []
	for h in coast:
		var t: float = h["t"]
		if t < 0.0:
			continue
		var surf: bool = h["type"] == "surf"
		if not surf and t >= STEAM_LIVE:
			continue
		var half := SURF_HALF if surf else STEAM_HALF
		if absf(p.x - float(h["x"])) < half.x and absf(p.y - float(h["y"])) < half.y:
			out.append(int(h["id"]))
	return out


# ------------------------------------------------------- Level 4 hazards

func step_citrus(dt: float, live: bool, hero: Vector2, facing: int) -> void:
	clock += dt
	for h in citrus.duplicate():
		h["t"] = float(h["t"]) + dt
		var life := 1.65 if (h["type"] == "pipe" or h["type"] == "pool") else 0.54
		if float(h["t"]) > life:
			citrus.erase(h)
	if level == 4 and live:
		citrus_wait -= dt
		if citrus_wait <= 0.0:
			citrus_wait = float(L4_EVERY[zone])
			var x := clampf(hero.x + facing * 36.0, _view_left + 68.0, _view_left + 892.0)
			_add_citrus(["fall", "press", "pipe"][zone - 1], x, hero.y, L4_WARN)
	_redraw_tiles()


func add_pool(x: float, y: float) -> void:
	_add_citrus("pool", x, y, 0.32)


func _add_citrus(kind: String, x: float, y: float, delay: float) -> void:
	coast_id += 1
	citrus.append({"type": kind, "x": x, "y": y, "t": -delay, "id": coast_id})


# Live Level 4 hazards at p: [[id, kind]] (kind "press" hits hard; the rest are Sour).
func citrus_hits(p: Vector2) -> Array:
	var out := []
	for h in citrus:
		var t: float = h["t"]
		if t < 0.0:
			continue
		var liquid: bool = h["type"] == "pipe" or h["type"] == "pool"
		if t >= (1.64 if liquid else 0.23):
			continue
		var w := 62.0 if h["type"] == "press" else (54.0 if liquid else 45.0)
		if absf(p.x - float(h["x"])) < w and absf(p.y - float(h["y"])) < 26.0:
			out.append([int(h["id"]), str(h["type"])])
	return out


# Zone 2 conveyor push at p (px/s along x).
func belt_push(p: Vector2) -> float:
	if level != 4 or zone != 2:
		return 0.0
	for b in BELTS:
		if absf(p.x - float(b[0])) < 117.0 and absf(p.y - LANE_Y[int(b[1])]) < 22.0:
			return float(b[2]) * BELT_SPEED
	return 0.0


func _redraw_tiles() -> void:
	if is_instance_valid(tiles_layer):
		tiles_layer.queue_redraw()
	if is_instance_valid(top_layer):
		top_layer.queue_redraw()


func _oval(cx: float, y: float, w: float) -> void:
	for i in 42:
		var a := float(i) * TAU / 42.0
		var col := Color("ffef4a") if int(clock * 8.0) % 2 else Color("f15a11")
		tiles_layer.draw_rect(Rect2(cx + cos(a) * w, y + 13.0 * sin(a), 5, 3), col)


func _draw_citrus_floor() -> void:
	if level == 4 and zone == 2:
		for b in BELTS:
			var bx: float = b[0]
			var by: float = LANE_Y[int(b[1])] + 7.0
			var d: int = int(b[2])
			var f := int(clock * 8.0) % 3
			tiles_layer.draw_set_transform(Vector2(bx, by), 0.0, Vector2(-1.0 if d < 0 else 1.0, 1.0))
			tiles_layer.draw_texture_rect_region(L4_ART["belt"], Rect2(Vector2(-128, -24), Vector2(256, 48)), Rect2(f * 256, 0, 256, 48))
			tiles_layer.draw_set_transform(Vector2.ZERO)
			for j in 8:
				var mx := bx + float(posmod(j * 28 + int(clock * BELT_SPEED) * d + 2800, 224)) - 112.0
				tiles_layer.draw_rect(Rect2(mx, by - 18.0, 6, 2), Color("ffdb62"))
	for h in citrus:
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		if t < 0.0:
			_oval(x, y, 62.0 if h["type"] == "press" else 46.0)
		match str(h["type"]):
			"fall":
				if t >= 0.0:
					tiles_layer.draw_texture_rect_region(L4_ART["splash"], Rect2(Vector2(x - 80, y - 118), Vector2(160, 126)), Rect2(mini(3, int(t * 8.0)) * 160, 0, 160, 126), Color(1, 1, 1, clampf((0.54 - t) / 0.2, 0.0, 1.0)))
			"pipe", "pool":
				if t >= 0.0:
					var pa := clampf(t / 0.1, 0.0, 1.0) * clampf((1.65 - t) / 0.3, 0.0, 1.0)
					tiles_layer.draw_texture_rect_region(L4_ART["pool"], Rect2(Vector2(x - 80, y + 9 - 56), Vector2(160, 64)), Rect2((int(t * 9.0) % 4) * 160, 0, 160, 64), Color(1, 1, 1, pa))


func _draw_top() -> void:
	for h in citrus:
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		match str(h["type"]):
			"fall":
				if t < 0.0:
					var fy := y - 477.0 * minf(1.0, absf(t) / 0.72)
					top_layer.draw_texture_rect_region(L4_ART["fall"], Rect2(Vector2(x - 56, fy - 104), Vector2(112, 112)), Rect2((int(clock * 9.0) % 4) * 112, 0, 112, 112))
			"press":
				var dist := clampf(maxf((-t - 0.01) * 3.5, (t - 0.21) * 3.4), 0.0, 1.0)
				var v := y - 217.0 * dist
				top_layer.draw_rect(Rect2(x - 15, 44, 30, maxf(0.0, v - 93.0)), Color("41233a"))
				top_layer.draw_rect(Rect2(x - 8, 44, 10, maxf(0.0, v - 93.0)), Color("9e6f5c"))
				var pf := 2 - roundi(dist * 2.0)
				top_layer.draw_texture_rect_region(L4_ART["press"], Rect2(Vector2(x - 80, v - 232), Vector2(160, 240)), Rect2(pf * 160, 0, 160, 240))
			"pipe":
				if t < 0.72:
					top_layer.draw_rect(Rect2(x - 70, 44, 27, maxf(0.0, y - 263.0)), Color("162b23"))
					top_layer.draw_rect(Rect2(x - 64, 44, 6, maxf(0.0, y - 263.0)), Color("588531"))
					var qf := 0 if t < -0.69 else (1 if t < 0.0 or t > 0.54 else 2)
					top_layer.draw_texture_rect_region(L4_ART["pipe"], Rect2(Vector2(x - 108, y - 232), Vector2(160, 240)), Rect2(qf * 160, 0, 160, 240))


func _draw_tiles() -> void:
	_draw_citrus_floor()
	var f := frame()
	if f >= 0 and f <= 7:
		for tl in shock_tiles:
			var at := Vector2(tl.x * TILE.x, TOP + FLOOR_LOCAL + tl.y * TILE.y)
			tiles_layer.draw_texture_rect_region(SHOCK_TEX, Rect2(at, TILE), Rect2(f * TILE.x, 0, TILE.x, TILE.y))
	for h in coast:
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		if h["type"] == "surf":
			if t < 0.0:
				# The lane lights up with chevrons rolling in from the right.
				var shift := int(-t * 80.0) % 40
				for i in range(int(_view_left) + 12, int(_view_left) + 950, 40):
					var j := i + shift
					for a in 5:
						tiles_layer.draw_rect(Rect2(j + a * 2, y - a * 2, 3, 3), Color("87f5fe"))
						tiles_layer.draw_rect(Rect2(j + a * 2, y + a * 2, 3, 3), Color("87f5fe"))
			else:
				var wf := int(t * 9.0) % 4
				var wa := clampf(t / 0.12, 0.0, 1.0) * clampf((SURF_LIFE - t) / 0.4, 0.0, 1.0)
				tiles_layer.draw_texture_rect_region(WAVE_TEX, Rect2(Vector2(x - 112, y - 136), Vector2(224, 144)), Rect2(wf * 224, 0, 224, 144), Color(1, 1, 1, wa))
		else:
			if t < 0.0:
				var col := Color("ffbd59") if int(t * 8.0) % 2 == 0 else Color("f25520")
				for i in 30:
					var a2 := float(i) * TAU / 30.0
					tiles_layer.draw_rect(Rect2(x + cos(a2) * 41.0, y + 12.0 * sin(a2), 4, 2), col)
			var sf := 0 if t < 0.0 else (1 if t < 0.16 else (2 if t < STEAM_LIVE else 3))
			var sa := clampf((STEAM_LIFE - t) / 0.3, 0.0, 1.0)
			tiles_layer.draw_texture_rect_region(STEAM_TEX, Rect2(Vector2(x - 72, y - 184), Vector2(144, 192)), Rect2(sf * 144, 0, 144, 192), Color(1, 1, 1, sa))
